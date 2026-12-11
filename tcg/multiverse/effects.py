"""Multiverse TCG — card behaviour for Expansion 0 v1.0, one entry per card text.

Every effect follows the printed English text literally. Where the text leaves a gap,
the choice is written next to it (# GAP) and listed in docs/CONTRADDIZIONI.md.
"""
from __future__ import annotations

from .engine import Combat, Game, Leader, Unit

# ---------------------------------------------------------------- helpers


def _choose(g: Game, p: int, key: str, options: list, n: int = 1):
    """Ask the agent; returns a list of at most n options."""
    if not options:
        return []
    return g.agents[p].choose_targets(g, p, key, options, n)[:n]


def _target_opposing(g: Game, p: int, kind: str, key: str, cond, n: int = 1, up_to=False):
    legal = g.legal_targets(p, kind, "opponent", cond)
    picked = _choose(g, p, key, legal, n)
    if not picked:
        return []
    final = g.apply_targeting(p, kind, picked, cond, key)
    if final is None:
        return []
    # re-check legality at resolution (STEP 1.16–1.17)
    return [u for u in final if u in g.players[g.opp(p)].field and cond(u)]


def _exhaust(g: Game, u: Unit):
    u.ready = False
    g.log(f"{u.card.name} is Exhausted")


# ---------------------------------------------------------------- On Enter


def on_enter(g: Game, p: int, u: Unit):
    cid = u.card.id
    me = g.players[p]
    opp = g.players[g.opp(p)]
    if cid == "E0-013":   # INFERNO CHARGER: another friendly Character +1 ATK EOT
        for t in _choose(g, p, "buff_atk", [x for x in me.field if x is not u]):
            g.add_mod(t, "atk", 1)
    elif cid == "E0-015":  # CROWN OF CINDERS: other friendly Characters +1 ATK EOT
        for t in me.field:
            if t is not u:
                g.add_mod(t, "atk", 1)
    elif cid in ("E0-036", "E0-038"):  # LAWKEEPER / EDICT BEARER
        lim = 2 if cid == "E0-036" else 3
        for t in _target_opposing(g, p, "ability", "exhaust", lambda x: g.atk(x) <= lim):
            _exhaust(g, t)
    elif cid == "E0-044":  # ETERNAL MAGISTRATE: up to two, ATK 3 or less
        for t in _target_opposing(g, p, "ability", "exhaust", lambda x: g.atk(x) <= 3, n=2):
            _exhaust(g, t)
    elif cid == "E0-064":  # MASKED INFORMANT: information only
        opp.hand_revealed_turn = g.turn
        g.log(f"P{opp.idx} reveals: {[c.card.name for c in opp.hand]}")
    elif cid == "E0-066":  # ECHO THIEF
        top = me.deck[:2]
        if len(top) == 2:
            keep = g.agents[p].order_top(g, p, top)
            me.deck = [keep] + me.deck[2:] + [c for c in top if c is not keep]
    elif cid == "E0-071":  # DOUBLE AGENT
        _random_discard(g, g.opp(p))
    elif cid == "E0-073":  # PARADOX HUNTER
        for t in _target_opposing(g, p, "ability", "bounce",
                                  lambda x: (not x.ready) and x.card.cost <= 3):
            g.bounce(t)
    elif cid == "E0-075":  # NULL SOVEREIGN
        for t in _target_opposing(g, p, "ability", "bounce", lambda x: x.card.cost <= 5):
            g.bounce(t)
    if "DISRUPT" in u.card.keywords:  # may give an opposing Character -1 ATK EOT
        for t in _target_opposing(g, p, "ability", "debuff_atk", lambda x: True):
            g.add_mod(t, "atk", -1)


def _random_discard(g: Game, p: int):
    pl = g.players[p]
    if pl.hand:
        c = g.rng.choice(pl.hand)
        pl.hand.remove(c)
        pl.discard.append(c)
        g.log(f"P{p} discards {c.card.name} at random")


# ---------------------------------------------------------------- Techniques (MAIN)

def _tech_spec(g: Game, p: int, cid: str):
    """(side, condition, max targets, mandatory) for targeted MAIN Techniques."""
    return {
        "E0-016": ("friendly", lambda x: True, 1),
        "E0-017": ("friendly", lambda x: True, 1),
        "E0-018": ("opponent", lambda x: g.defense(x) <= 2, 1),
        "E0-020": ("friendly", lambda x: True, 2),
        "E0-021": ("friendly", lambda x: True, 1),
        "E0-046": ("friendly", lambda x: True, 1),
        "E0-047": ("opponent", lambda x: g.atk(x) <= 2, 1),
        "E0-049": ("opponent", lambda x: True, 1),
        "E0-050": ("friendly", lambda x: True, 1),
        "E0-051": ("opponent", lambda x: g.atk(x) <= 3, 2),
        "E0-053": ("opponent", lambda x: (not x.ready) and x.card.cost <= 4, 1),
        "E0-078": ("friendly", lambda x: True, 1),
        "E0-079": ("opponent", lambda x: not x.ready, 1),
        "E0-082": ("opponent", lambda x: (not x.ready) and x.card.cost <= 4, 1),
        "E0-083": ("opponent", lambda x: True, 1),
    }.get(cid)


def technique_has_targets(g: Game, p: int, card) -> bool:
    """A Technique with mandatory targets cannot be declared without one (STEP 1.18)."""
    spec = _tech_spec(g, p, card.id)
    if spec is None:
        return True       # RED SUN, HAND OF SMOKE: no targets
    side, cond, _n = spec
    return bool(g.legal_targets(p, "technique", side, cond))


def main_technique_options(g: Game, p: int, card) -> list:
    spec = _tech_spec(g, p, card.id)
    if spec is None:
        return [[]]
    side, cond, n = spec
    return g.legal_targets(p, "technique", side, cond)


def resolve_technique(g: Game, p: int, inst, choice):
    cid = inst.card.id
    me = g.players[p]
    spec = _tech_spec(g, p, cid)
    targets = []
    if spec:
        side, cond, n = spec
        targets = [t for t in (choice or []) if t in g.legal_targets(p, "technique", side, cond)][:n]
        if not targets:
            g.log(f"{inst.card.name}: no legal target, no effect")
            return
        if side == "opponent":
            targets = g.apply_targeting(p, "technique", targets, cond, inst.card.name)
            if targets is None:
                return
        targets = [t for t in targets if t in g.all_units() and cond(t)]
    if cid == "E0-016":
        for t in targets: g.add_mod(t, "atk", 1)
    elif cid == "E0-017":
        for t in targets:
            g.add_mod(t, "atk", 2)
            t.breach_until = g.turn
    elif cid == "E0-018":
        for t in targets: g.destroy(t, "effect")
    elif cid == "E0-020":
        for t in targets: g.add_mod(t, "atk", 1)
    elif cid == "E0-021":
        for t in targets: g.add_mod(t, "atk", 2)
    elif cid == "E0-023":
        for t in me.field: g.add_mod(t, "atk", 2)
    elif cid == "E0-046":
        for t in targets: g.add_mod(t, "def", 2)
    elif cid in ("E0-047", "E0-051"):
        for t in targets: _exhaust(g, t)
    elif cid == "E0-049":
        for t in targets: t.no_ability_until = max(t.no_ability_until, g.turn)
    elif cid == "E0-050":
        k = min(2, sum(1 for x in me.field if g.defense(x) > x.card.defense))
        for t in targets: g.add_mod(t, "atk", k)
    elif cid == "E0-053":
        for t in targets: g.destroy(t, "effect")
    elif cid == "E0-078":
        for t in targets: g.bounce(t)
    elif cid == "E0-079":
        for t in targets: t.skip_ready += 1
    elif cid == "E0-080":
        _random_discard(g, g.opp(p))
    elif cid == "E0-082":
        for t in targets: g.bounce(t)
    elif cid == "E0-083":
        # until the end of its controller's next turn: that is the next global turn
        for t in targets:
            t.no_attack_until = g.turn + 1
            t.no_ability_until = g.turn + 1


# ---------------------------------------------------------------- combat

def _abilities_on(g: Game, u) -> bool:
    if isinstance(u, Leader):
        return True
    if not g.R["silence_blocks_triggered"]:
        return True
    return u.no_ability_until < g.turn


def _look_top(g: Game, p: int):
    pl = g.players[p]
    if pl.deck and g.agents[p].bottom_top(g, p, pl.deck[0]):
        pl.deck.append(pl.deck.pop(0))
        g.log(f"P{p} puts the top card on the bottom")


def _redirect_options(g: Game, c: Combat, only_characters: bool) -> list:
    """Other legal targets on the defending side (REDIRECT, v1.1 §12.8)."""
    d = g.opp(c.att_player)
    # point 06 APPROVED (11/12): only legal targets; the old "any" option was removed on the author's request
    opts = [x for x in g.attack_targets_ignoring_turn(c.att_player, c.attacker) if x is not c.target]
    if only_characters:
        opts = [x for x in opts if isinstance(x, Unit)]
    return opts


def _do_redirect(g: Game, c: Combat, new, source: str):
    g.log(f"{source}: the attack is redirected from {c.target} to {new}")
    c.target = new
    c.redirected = True
    g.stats["redirects"] += 1


def on_attack_declared(g: Game, c: Combat):
    a = c.attacker
    p = c.att_player
    d = g.opp(p)
    # ---- attacking side triggers (active player first, STEP 1.15)
    if isinstance(a, Unit) and _abilities_on(g, a):
        cid = a.card.id
        if cid == "E0-003" and isinstance(c.target, Unit):
            c.atk_mod += 1
        if cid == "E0-007":
            c.atk_mod += 1
        if cid == "E0-010" and g.R["warpath_eot"]:
            # E0 v1.0.2 (proposal A, approved 11/12 «aggiusta le contraddizioni»):
            # "When this Character attacks, another friendly Character gets +1 ATK until end of turn."
            opts = [u for u in g.players[p].field if u is not a]
            pick = g.agents[p].choose_targets(g, p, "warpath", opts, 1) if opts else []
            for u in pick:
                g.add_mod(u, "atk", 1)
                g.log(f"WARPATH CAPTAIN: {u} +1 ATK until end of turn")
        if cid == "E0-040" and g.defense(a) > a.card.defense:
            c.atk_mod += 1
        if cid == "E0-062":
            _look_top(g, p)
        if a.equip and a.equip.card.id == "E0-086" and not g.once_used(a.equip, "token"):
            g.use_once(a.equip, "token")
            _look_top(g, p)
        if a.equip and a.equip.card.id == "E0-030" and isinstance(c.target, Leader):
            c.atk_mod += 1
        for o in g.players[p].field:      # REDLINE COMMANDER
            if o is not a and o.card.id == "E0-014" and _abilities_on(g, o) and not g.once_used(o.inst, "cmd"):
                if g.agents[p].want_bonus(g, p, c):
                    g.use_once(o.inst, "cmd")
                    c.atk_mod += 1
        L = g.players[p].leader            # WARLORD OF THE REDLINE
        if L.card.id == "E0-L01" and not g.once_used_leader(p, "warlord"):
            if g.agents[p].want_bonus(g, p, c):
                g.use_leader_once(p, "warlord")
                c.atk_mod += 1
    # ---- defending side triggers on "an opposing Character declares an attack"
    if isinstance(a, Unit):
        for o in g.players[d].field:
            if o.card.id == "E0-043" and _abilities_on(g, o) and not g.once_used(o.inst, "arbiter"):
                g.use_once(o.inst, "arbiter")   # mandatory
                c.atk_mod -= 1
                g.log("CROWN ARBITER: attacker -1 ATK")
        for o in g.players[d].field:
            if o.card.id == "E0-074" and _abilities_on(g, o) and not c.redirected and not g.once_used(o.inst, "illus"):
                opts = _redirect_options(g, c, only_characters=True)
                new = g.agents[d].choose_redirect(g, d, c, opts) if opts else None
                if new is not None:
                    g.use_once(o.inst, "illus")
                    _do_redirect(g, c, new, "GRAND ILLUSIONIST")
        L = g.players[d].leader
        if L.card.id == "E0-L03" and not c.redirected and not g.once_used_leader(d, "regent"):
            opts = _redirect_options(g, c, only_characters=False)
            new = g.agents[d].choose_redirect(g, d, c, opts) if opts else None
            if new is not None:
                g.use_leader_once(d, "regent")
                _do_redirect(g, c, new, "THE VEILED REGENT")


def _is_attacked_triggers(g: Game, c: Combat):
    """'When this/equipped Character is attacked' — checked for the current target."""
    d = g.opp(c.att_player)
    t = c.target
    if isinstance(t, Unit):
        if t.card.id == "E0-067" and _abilities_on(g, t) and not c.redirected and not g.once_used(t.inst, "misdir"):
            opts = _redirect_options(g, c, only_characters=True)
            new = g.agents[d].choose_redirect(g, d, c, opts) if opts else None
            if new is not None:
                g.use_once(t.inst, "misdir")
                _do_redirect(g, c, new, "MISDIRECTOR")
                t = c.target
        if t.equip and t.equip.card.id == "E0-059" and not g.once_used(t.equip, "aegis"):
            g.use_once(t.equip, "aegis")
            c.atk_mod -= 1
            g.log("AEGIS ENGINE: attacker -1 ATK")
        if "SPIKES" in t.card.keywords:
            c.atk_mod -= 1
        L = g.players[d].leader
        if L.card.id == "E0-L02" and not g.once_used_leader(d, "arbiter"):
            if g.agents[d].want_def_bonus(g, d, c):
                g.use_leader_once(d, "arbiter")
                c.def_mod += 1


def defender_response(g: Game, c: Combat):
    _is_attacked_triggers(g, c)
    d = g.opp(c.att_player)
    pl = g.players[d]
    # Defender Response: BLOCK or REACTION or PASS (only one)
    options = []
    for inst in pl.hand:
        k = inst.card
        if k.type == "TC" and k.timing == "REACTION" and k.cost <= pl.energy_available:
            if k.block:
                options.append(("BLOCK", inst))
            elif k.id == "E0-077" and isinstance(c.attacker, Unit) and not c.redirected:
                opts = _redirect_options(g, c, only_characters=False)
                if opts:
                    options.append(("REACTION", inst))
    pick = g.agents[d].defender_response(g, d, c, options)
    if pick is None:
        c.defender_used = "PASS"
        return
    kind, inst = pick
    g.pay(d, inst.card.cost)
    pl.hand.remove(inst)
    pl.discard.append(inst)
    c.defender_used = kind
    if kind == "BLOCK":
        c.atk_mod -= inst.card.block
        g.stats["blocks"] += 1
        g.log(f"P{d} BLOCK {inst.card.block} ({inst.card.name})")
    else:
        opts = _redirect_options(g, c, only_characters=False)
        new = g.agents[d].choose_redirect(g, d, c, opts, forced=True)
        if new is not None and opts:
            _do_redirect(g, c, new, "MISDIRECTION")
    # Attacker Response: at most one REACTION. No Expansion 0 REACTION can be used by the
    # attacker in its own combat (BLOCK cards defend, MISDIRECTION needs an opposing attack,
    # MIRROR TRAP needs an opposing Technique), so the window opens and closes empty.


def resolve_attack(g: Game, c: Combat):
    a, t, p = c.attacker, c.target, c.att_player
    d = g.opp(p)
    if isinstance(a, Unit) and a not in g.players[p].field:
        return
    if isinstance(t, Unit) and t not in g.players[d].field:
        g.log("the target left the Field: the attack ends")
        return
    atk = g.atk(a, c)
    if atk <= 0:
        g.log(f"final ATK {atk}: the attack fails")
        if (isinstance(t, Unit) and isinstance(a, Unit) and g.R["defender_strikes_back"]
                and g.atk(t) >= g.defense(a)):
            g.destroy(a, "combat")          # the defender's check is independent (handoff v1.1 §5)
        _survived(g, c)
        return
    attacker_dies = False
    if isinstance(t, Leader):
        hit = atk >= t.atk
        # Leader counterattack (v1.1 §9.6): only against an attacking Character
        # point 07 APPROVED (handoff v1.1): Leader must be Ready, does not exhaust, ATK >= attacker DEF;
        # Seal removal and the counterattack are independent
        if (g.R["leader_counterattack"] and isinstance(a, Unit) and t.atk >= g.defense(a)
                and (t.ready or not g.R["counter_requires_ready"])):
            attacker_dies = True
        if hit:
            if t.seals > 0:
                t.seals -= 1
                pl = g.players[d]
                if pl.seal_cards:
                    pl.discard.append(pl.seal_cards.pop())
                g.stats["seals_broken"] += 1
                g.log(f"hit: P{d} loses a Seal ({t.seals} left)")
            else:
                t.defeated = True
                g.log(f"hit: P{d}'s Leader is defeated")
        else:
            g.log(f"ATK {atk} < Leader ATK {t.atk}: the attack fails")
        if attacker_dies:
            g.stats["counter_kills"] += 1
            g.log(f"Leader counterattack: {a} (DEF {g.defense(a)}) is destroyed")
            g.destroy(a, "combat")
        return
    df = g.defense(t, c)
    # Character vs Character (handoff v1.1 §5): the defender checks its ATK against the attacker's DEF
    # at the same time; both can be destroyed. A Leader attacking a Character takes no counter.
    back = (g.R["defender_strikes_back"] and isinstance(a, Unit)
            and g.atk(t) >= g.defense(a))
    if back:
        g.log(f"{t} strikes back: ATK {g.atk(t)} >= DEF {g.defense(a)}")
        g.destroy(a, "combat")
    if atk >= df:
        if g.destroy(t, "combat"):
            if isinstance(a, Unit) and a in g.players[p].field:
                if "MOMENTUM" in a.card.keywords:
                    g.add_mod(a, "atk", 1)
                if a.equip and a.equip.card.id == "E0-028" and not g.once_used(a.equip, "ember"):
                    g.use_once(a.equip, "ember")
                    g.players[p].bonus_energy += 1      # temporary: expires at END (11/12)
                    g.log("EMBER ENGINE: +1 temporary Energy")
        else:
            _survived(g, c)
    else:
        g.log(f"ATK {atk} < DEF {df}: {t} survives")
        _survived(g, c)


def _survived(g: Game, c: Combat):
    t = c.target
    if not isinstance(t, Unit) or t not in g.all_units():
        return
    if t.card.id == "E0-039" and _abilities_on(g, t):
        g.add_mod(t, "atk", 1)
    if t.equip and t.equip.card.id == "E0-057" and not g.once_used(t.equip, "mantle"):
        g.use_once(t.equip, "mantle")
        g.add_mod(t, "atk", 1)
