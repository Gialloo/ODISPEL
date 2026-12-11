"""Multiverse TCG — rules engine (Core Rules v1.1 + Handover STEP 1.1–1.113 + Combat C).

Precedence when documents disagree (see docs/CONTRADDIZIONI.md): the most recent approved
document wins; every point where a choice had to be made is a RULES option, so simulations
can compare the alternatives instead of hiding them.

The engine is UI-free and deterministic for a given seed. Agents (ai.py) make every choice.
"""
from __future__ import annotations

import random
from dataclasses import dataclass, field

from .cards import CARDS, LEADERS, Card, LeaderCard

RULES = {
    "deck_size": 40,               # Core Rules v1.1 §3.2 (50/60 only for tests)
    "max_copies": 3,
    "opening_hand": 5,             # v1.1 §5.1 (proposal), System C §6
    "field_slots": 5,
    "base_energy_start": 0,        # Reconciliation 11/12 point 03 (System C): no automatic Energy. Old: 1 (STEP 1.1)
    "auto_resource": False,        # point 03: no +1 Energy per turn from the deck. Old (v1.1): True
    "base_energy_max": 10,         # only used when auto_resource is True
    "seals_from_deck": True,       # System C §6.3: Seals are taken from the Main Deck
    "no_attack_global_turns": 2,   # v1.1 §5.3 (APPROVED) — conflicts with STEP 1.6, see doc
    "intercept_mode": "literal",   # literal (v1.1 §9.11) | ready_blocks (any Ready INTERCEPT protects)
    "redirect_rule": "legal",      # point 06 APPROVED: new target must be legally attackable (only value)
    "counter_requires_ready": True,  # handoff v1.1 point 07: the Leader counterattacks only if Ready
    "defender_strikes_back": True,   # handoff v1.1 §5: Character vs Character checks are simultaneous
    "new_object_rule": True,         # point 11 APPROVED: a card that changes zone is a new object
    "leader_counterattack": True,  # point 07 APPROVED: ATK >= attacker DEF, no exhaust; Ready needed (counter_requires_ready)
    "silence_blocks_triggered": True,   # E0 v1.0.2 proposal A (11/12): Silence Decree / Perfect Deception stop all the Character's abilities
    "warpath_eot": True,                # E0 v1.0.2 proposal A (11/12): Warpath Captain bonus lasts until end of turn
    "energy_carryover": True,      # point 01 APPROVED (11/12): unused Energy carries over, never reset at END
    "turn_limit": 80,              # global turns; reaching it is recorded as an anomaly, not a result
}


class IllegalAction(Exception):
    pass


_iid = 0


def _next_iid() -> int:
    global _iid
    _iid += 1
    return _iid


@dataclass(eq=False)
class CardInst:
    """A physical card. iid survives zone changes (used for Once per Turn, v1.1 §13.3)."""
    card: Card
    owner: int
    iid: int = field(default_factory=_next_iid)

    def __repr__(self):
        return f"{self.card.name}#{self.iid}"


@dataclass(eq=False)
class Unit:
    inst: CardInst
    controller: int
    ready: bool = False
    equip: CardInst | None = None
    mods: list = field(default_factory=list)  # (stat, value, expires_after_global_turn)
    breach_until: int = -1
    skip_ready: int = 0
    no_attack_until: int = -1
    no_ability_until: int = -1
    entered_turn: int = 0

    @property
    def card(self) -> Card:
        return self.inst.card

    def __repr__(self):
        return f"{self.card.name}({'R' if self.ready else 'X'})"


@dataclass(eq=False)
class Leader:
    card: LeaderCard
    seals: int = 0
    ready: bool = True
    defeated: bool = False

    @property
    def atk(self) -> int:
        return max(0, self.card.atk)

    def __repr__(self):
        return f"Leader:{self.card.name}"


@dataclass(eq=False)
class Player:
    idx: int
    leader: Leader
    deck: list = field(default_factory=list)
    hand: list = field(default_factory=list)
    discard: list = field(default_factory=list)
    exile: list = field(default_factory=list)
    resources: list = field(default_factory=list)  # cards moved by Resource Development
    seal_cards: list = field(default_factory=list)
    exhausted_resources: int = 0
    temp_energy: int = 0           # Energy from DP: carries over (point 01)
    bonus_energy: int = 0          # "temporary Energy" from card text (E0-028): expires at END
    field: list = field(default_factory=list)
    own_turns: int = 0
    hand_revealed_turn: int = -1

    @property
    def base_energy(self) -> int:
        return RULES_ACTIVE["base_energy_start"] + len(self.resources)

    @property
    def ready_energy(self) -> int:
        return self.base_energy - self.exhausted_resources

    @property
    def energy_available(self) -> int:
        return self.ready_energy + self.temp_energy + self.bonus_energy


RULES_ACTIVE = dict(RULES)


@dataclass(eq=False)
class Combat:
    attacker: object            # Unit or Leader
    att_player: int
    target: object              # Unit or Leader
    atk_mod: int = 0
    def_mod: int = 0
    redirected: bool = False
    defender_used: str | None = None   # 'BLOCK' | 'REACTION' | 'PASS'
    attacker_reaction: bool = False
    failed_early: bool = False


class Game:
    def __init__(self, decks, leader_ids, agents, seed=0, rules=None, log=False):
        RULES_ACTIVE.clear()
        RULES_ACTIVE.update(RULES)
        if rules:
            RULES_ACTIVE.update(rules)
        self.R = RULES_ACTIVE
        self.rng = random.Random(seed)
        self.agents = agents
        self.turn = 0            # global turn counter (1 = first turn of the game)
        self.active = 0
        self.once: dict = {}     # (iid, key) -> global turn used
        self.wraith_hit: dict = {}
        self.result = None       # ('win', p) | ('draw', reason) | ('timeout',)
        self.loser_flags = [False, False]
        self.events: list = []
        self.phase_log: list = []
        self.combat: Combat | None = None
        self.verbose = log
        self.stats = {"attacks": 0, "blocks": 0, "redirects": 0, "seals_broken": 0,
                      "destroyed": 0, "counter_kills": 0, "techniques": 0}
        self.players = []
        for i in range(2):
            lc = LEADERS[leader_ids[i]]
            p = Player(i, Leader(lc))
            p.deck = [CardInst(CARDS[cid], i) for cid in decks[i]]
            self.players.append(p)
        for i, p in enumerate(self.players):
            _check_deck(decks[i])

    # ------------------------------------------------------------------ utility
    def log(self, *msg):
        line = " ".join(str(m) for m in msg)
        self.events.append(line)
        if self.verbose:
            print(line)

    def opp(self, p: int) -> int:
        return 1 - p

    def units(self, p: int) -> list:
        return list(self.players[p].field)

    def all_units(self) -> list:
        return self.players[0].field + self.players[1].field

    def once_used(self, inst: CardInst, key: str) -> bool:
        return self.once.get((inst.iid, key)) == self.turn

    def use_once(self, inst: CardInst, key: str):
        self.once[(inst.iid, key)] = self.turn

    # ------------------------------------------------------------------ stats
    def has_kw(self, u: Unit, kw: str) -> bool:
        if kw in u.card.keywords:
            return True
        if kw == "BREACH":
            if u.breach_until >= self.turn:
                return True
            if u.equip and u.equip.card.id == "E0-025":
                return True
        return False

    def atk(self, u, combat: Combat | None = None) -> int:
        if isinstance(u, Leader):
            v = u.atk
            if combat and combat.attacker is u:
                v += combat.atk_mod
            return max(0, v)
        v = u.card.atk + sum(m[1] for m in u.mods if m[0] == "atk")
        if u.equip:
            v += EQUIP_STATS.get(u.equip.card.id, (0, 0))[0]
        if combat and combat.attacker is u:
            v += combat.atk_mod
            # BATTLE STANDARD: other friendly Characters get +1 ATK during their own attacks
            for o in self.players[u.controller].field:
                if o is not u and o.ready and o.equip and o.equip.card.id == "E0-029":
                    v += 1
        return max(0, v)

    def defense(self, u: Unit, combat: Combat | None = None) -> int:
        v = u.card.defense + sum(m[1] for m in u.mods if m[0] == "def")
        if u.equip:
            v += EQUIP_STATS.get(u.equip.card.id, (0, 0))[1]
        if "FORTIFY" in u.card.keywords and u.ready:
            v += 1
        for o in self.players[u.controller].field:   # CITADEL STANDARD
            if o is not u and o.ready and o.equip and o.equip.card.id == "E0-058":
                v += 1
        if combat and combat.target is u:
            v += combat.def_mod
        return max(0, v)

    def add_mod(self, u: Unit, stat: str, value: int):
        u.mods.append((stat, value, self.turn))

    # ------------------------------------------------------------------ zones
    def draw(self, p: int, n: int):
        """Deck-Out: a player who must draw N and cannot draw all N loses (STEP 1.4, 1.113)."""
        pl = self.players[p]
        for _ in range(n):
            if not pl.deck:
                self.loser_flags[p] = True
                self.log(f"P{p} cannot complete a draw: Deck-Out")
                return
            pl.hand.append(pl.deck.pop(0))

    def leave_field(self, u: Unit, dest: str):
        pl = self.players[u.controller]
        if u not in pl.field:
            return
        pl.field.remove(u)
        owner = self.players[u.inst.owner]
        if self.R["new_object_rule"]:       # point 11: Once per Turn of the old object is not kept
            u.inst.iid = _next_iid()
            if u.equip:
                u.equip.iid = _next_iid()
        if u.equip:                     # Equipment goes to its owner's Discard (v1.1 §10)
            self.players[u.equip.owner].discard.append(u.equip)
            u.equip = None
        {"discard": owner.discard, "hand": owner.hand, "exile": owner.exile}[dest].append(u.inst)

    def destroy(self, u: Unit, cause: str) -> bool:
        """Returns True if the Character actually left the Field as destroyed.
        Order (v1.1 §14): replacement, then prevention, then removal."""
        if u not in self.players[u.controller].field:
            return False
        e = u.equip.card.id if u.equip else None
        if cause == "combat" and e == "E0-090" and not self.once_used(u.equip, "veil"):
            if self.agents[u.controller].want_veil(self, u):
                self.use_once(u.equip, "veil")
                self.log(f"VEIL OF THE UNSEEN: {u} returns to hand instead of being destroyed")
                self.leave_field(u, "hand")
                return False
        if cause == "combat" and e == "E0-060" and not self.once_used(u.equip, "bulwark"):
            self.use_once(u.equip, "bulwark")
            self.log(f"SOVEREIGN BULWARK prevents the destruction of {u}")
            return False
        self.log(f"{u} is destroyed ({cause})")
        self.stats["destroyed"] += 1
        self.leave_field(u, "discard")
        return True

    def bounce(self, u: Unit):
        self.log(f"{u} returns to its owner's hand")
        self.leave_field(u, "hand")

    # ------------------------------------------------------------------ energy
    def pay(self, p: int, n: int):
        pl = self.players[p]
        if n > pl.energy_available:
            raise IllegalAction(f"P{p} cannot pay {n} (has {pl.energy_available})")
        b = min(pl.bonus_energy, n)          # temporary Energy first: it expires at END
        pl.bonus_energy -= b
        n -= b
        t = min(pl.temp_energy, n)
        pl.temp_energy -= t
        pl.exhausted_resources += n - t

    # ------------------------------------------------------------------ setup
    def setup(self):
        first = self.rng.randrange(2)
        self.active = first
        for p in self.players:
            self.rng.shuffle(p.deck)
        for p in self.players:
            self.draw(p.idx, self.R["opening_hand"])
            if self.agents[p.idx].want_mulligan(self, p.idx):
                p.deck.extend(p.hand)
                p.hand.clear()
                self.rng.shuffle(p.deck)
                self.draw(p.idx, self.R["opening_hand"])
                self.log(f"P{p.idx} mulligans")
        for p in self.players:
            n = p.leader.card.seals
            if self.R["seals_from_deck"]:
                for _ in range(n):
                    if p.deck:
                        p.seal_cards.append(p.deck.pop(0))
                p.leader.seals = len(p.seal_cards)
            else:
                p.leader.seals = n
        self.first = first

    # ------------------------------------------------------------------ turn
    def play(self) -> tuple:
        self.setup()
        while self.result is None:
            self.turn += 1
            if self.turn > self.R["turn_limit"]:
                self.result = ("timeout",)
                break
            self.take_turn(self.active)
            self.active = self.opp(self.active)
        return self.result

    def check_end(self) -> bool:
        lost = [self.loser_flags[i] or self.players[i].leader.defeated for i in range(2)]
        if lost[0] and lost[1]:
            self.result = ("draw", "simultaneous")      # v1.1 §16.4
        elif lost[0] or lost[1]:
            self.result = ("win", 1 if lost[0] else 0)
        return self.result is not None

    def take_turn(self, p: int):
        pl = self.players[p]
        pl.own_turns += 1
        self.log(f"--- turn {self.turn}: P{p} ({pl.leader.card.name}) ---")
        # START PHASE, point 02 APPROVED: A. DEVELOP -> B. RECHARGE -> C. RESTAND
        pl.exhausted_resources = 0
        if self.R["auto_resource"] and pl.own_turns > 1 and pl.base_energy < self.R["base_energy_max"] and pl.deck:
            pl.resources.append(pl.deck.pop(0))          # old v1.1 rule, off by default
        # A. DEVELOP: 2 DP -> 2E / 1E+1D / 2D, chosen in full before drawing (STEP 1.7)
        choice = self.agents[p].choose_dp(self, p)
        e, d = {"2E": (2, 0), "1E1D": (1, 1), "2D": (0, 2)}[choice]
        self.phase_log.append(("DEVELOP", p, choice))
        self.draw(p, d)
        if self.check_end():
            return
        # B. RECHARGE: the Energy from DEVELOP becomes available; nothing else is generated
        pl.temp_energy += e
        self.phase_log.append(("RECHARGE", p, e))
        # C. RESTAND: own Exhausted Characters (and the Leader) become Ready, unless an effect says otherwise
        for u in pl.field:
            if u.skip_ready > 0:
                u.skip_ready -= 1
            else:
                u.ready = True
        pl.leader.ready = True
        self.phase_log.append(("RESTAND", p, None))
        # MAIN: free sequence of actions
        self.agents[p].main_phase(self, p)
        if self.result:
            return
        # END
        pl.bonus_energy = 0                  # card "temporary Energy" always expires
        if not self.R["energy_carryover"]:
            pl.temp_energy = 0
        for u in self.all_units():
            u.mods = [m for m in u.mods if m[2] > self.turn]
        self.check_end()

    # ------------------------------------------------------------------ targeting
    def protected_from(self, u: Unit, by_player: int, kind: str) -> bool:
        """kind: 'technique' or 'ability'. Only opposing effects are restricted."""
        if u.controller == by_player:
            return False
        e = u.equip.card.id if u.equip else None
        if kind == "technique" and e == "E0-056":
            return True
        if kind == "technique" and e == "E0-087" and u.ready:
            return True
        return False

    def legal_targets(self, by_player: int, kind: str, side: str, cond=None) -> list:
        side_p = by_player if side == "friendly" else self.opp(by_player)
        res = []
        for u in self.players[side_p].field:
            if self.protected_from(u, by_player, kind):
                continue
            if cond and not cond(u):
                continue
            res.append(u)
        return res

    def apply_targeting(self, by_player: int, kind: str, targets: list, cond=None,
                        effect_name: str = "") -> list | None:
        """Target-change and negation responses of the targeted player.
        Returns the final target list, or None if the whole effect is negated."""
        opp = self.opp(by_player)
        targets = list(targets)
        mine = [t for t in targets if t.controller == opp]
        # MIRROR TRAP (REACTION, one per window): opposing Technique targets exactly one of my Characters
        if kind == "technique" and len(mine) == 1:
            alts = [u for u in self.legal_targets(by_player, kind, "opponent", cond) if u not in targets]
            trap = self._find_hand(opp, "E0-081")
            if trap and alts and self.players[opp].energy_available >= trap.card.cost:
                new = self.agents[opp].mirror_trap(self, mine[0], alts)
                if new is not None:
                    self.pay(opp, trap.card.cost)
                    self.players[opp].hand.remove(trap)
                    self.players[opp].discard.append(trap)
                    self.log(f"P{opp} MIRROR TRAP: {effect_name} now targets {new} instead of {mine[0]}")
                    targets[targets.index(mine[0])] = new
                    mine = [new]
        # MIRROR SIGIL (once per turn, may change the target)
        for t in list(mine):
            if t.equip and t.equip.card.id == "E0-089" and not self.once_used(t.equip, "sigil"):
                alts = [u for u in self.legal_targets(by_player, kind, "opponent", cond)
                        if u not in targets]
                if alts:
                    new = self.agents[opp].mirror_sigil(self, t, alts)
                    if new is not None:
                        self.use_once(t.equip, "sigil")
                        self.log(f"MIRROR SIGIL: target changes from {t} to {new}")
                        targets[targets.index(t)] = new
        # MIRROR WRAITH: the first time each turn it becomes the target of an opposing effect, negate it
        for t in targets:
            if (t.controller == opp and t.card.id == "E0-072" and self.wraith_hit.get(t.inst.iid) != self.turn
                    and (not self.R["silence_blocks_triggered"] or t.no_ability_until < self.turn)):
                self.wraith_hit[t.inst.iid] = self.turn
                self.log(f"MIRROR WRAITH negates {effect_name}")
                return None
        return targets

    def _find_hand(self, p: int, cid: str):
        for c in self.players[p].hand:
            if c.card.id == cid:
                return c
        return None

    # ------------------------------------------------------------------ playing cards
    def can_play(self, p: int, inst: CardInst) -> bool:
        pl = self.players[p]
        c = inst.card
        if inst not in pl.hand or c.cost > pl.energy_available:
            return False
        if c.type == "CH":
            return len(pl.field) < self.R["field_slots"]
        if c.type == "EQ":
            return bool(pl.field)
        if c.type == "TC":
            if c.timing != "MAIN":
                return False
            from .effects import technique_has_targets
            return technique_has_targets(self, p, c)
        return False

    def play_character(self, p: int, inst: CardInst):
        if not self.can_play(p, inst) or inst.card.type != "CH":
            raise IllegalAction(f"cannot play {inst}")
        pl = self.players[p]
        self.pay(p, inst.card.cost)
        pl.hand.remove(inst)
        u = Unit(inst, p, ready=("RUSH" in inst.card.keywords), entered_turn=self.turn)
        pl.field.append(u)
        self.log(f"P{p} plays {inst.card.name} ({inst.card.cost})")
        from .effects import on_enter
        on_enter(self, p, u)
        self.check_end()
        return u

    def play_equipment(self, p: int, inst: CardInst, u: Unit):
        if not self.can_play(p, inst) or inst.card.type != "EQ" or u not in self.players[p].field:
            raise IllegalAction(f"cannot equip {inst}")
        pl = self.players[p]
        self.pay(p, inst.card.cost)
        pl.hand.remove(inst)
        if u.equip:                         # one Equipment per Character: the old one is discarded
            self.players[u.equip.owner].discard.append(u.equip)
        u.equip = inst
        self.log(f"P{p} equips {inst.card.name} to {u}")

    def play_technique(self, p: int, inst: CardInst, choice):
        c = inst.card
        if not self.can_play(p, inst) or c.type != "TC":
            raise IllegalAction(f"cannot play {inst}")
        from .effects import resolve_technique
        pl = self.players[p]
        self.pay(p, c.cost)                 # costs are paid at declaration (STEP 1.10)
        pl.hand.remove(inst)
        self.stats["techniques"] += 1
        self.log(f"P{p} plays {c.name}")
        resolve_technique(self, p, inst, choice)
        pl.discard.append(inst)             # all Techniques go to the Discard (STEP 1.11)
        self.check_end()

    # ------------------------------------------------------------------ combat
    def attack_targets(self, p: int, attacker) -> list:
        if self.turn <= self.R["no_attack_global_turns"]:
            return []
        if isinstance(attacker, Leader):
            if not attacker.ready:
                return []
            breach = False
        else:
            if not attacker.ready or attacker.no_attack_until >= self.turn:
                return []
            breach = self.has_kw(attacker, "BREACH")
        o = self.opp(p)
        res = [u for u in self.players[o].field if (not u.ready) or breach]
        if self.leader_attackable(p, attacker, res):
            res.append(self.players[o].leader)
        return res

    def attack_targets_ignoring_turn(self, p: int, attacker) -> list:
        """Legal targets for an attack already declared (used by REDIRECT)."""
        breach = (not isinstance(attacker, Leader)) and self.has_kw(attacker, "BREACH")
        o = self.opp(p)
        res = [u for u in self.players[o].field if (not u.ready) or breach]
        if self.leader_attackable(p, attacker, res):
            res.append(self.players[o].leader)
        return res

    def once_used_leader(self, p: int, key: str) -> bool:
        return self.once.get(("L", p, key)) == self.turn

    def use_leader_once(self, p: int, key: str):
        self.once[("L", p, key)] = self.turn

    def leader_attackable(self, p: int, attacker, legal_units) -> bool:
        if isinstance(attacker, Leader):
            return True                       # INTERCEPT stops opposing Characters only
        o = self.opp(p)
        for u in self.players[o].field:
            if u.ready and "INTERCEPT" in u.card.keywords:
                if self.R["intercept_mode"] == "ready_blocks" or u in legal_units:
                    return False
        return True

    def declare_attack(self, p: int, attacker, target):
        legal = self.attack_targets(p, attacker)
        if target not in legal:
            raise IllegalAction(f"illegal attack {attacker} -> {target}")
        from .effects import on_attack_declared, defender_response, resolve_attack
        attacker.ready = False                # exhausted on declaration
        c = Combat(attacker, p, target)
        self.combat = c
        self.stats["attacks"] += 1
        self.log(f"P{p} attacks {target} with {attacker}")
        on_attack_declared(self, c)
        defender_response(self, c)
        resolve_attack(self, c)
        self.combat = None
        self.check_end()


EQUIP_STATS = {
    "E0-024": (1, 0), "E0-025": (1, 0), "E0-026": (1, 1), "E0-027": (2, -1),
    "E0-029": (1, 0), "E0-030": (2, 1),
    "E0-054": (0, 1), "E0-055": (0, 2), "E0-056": (0, 1), "E0-057": (0, 1), "E0-058": (0, 1),
    "E0-060": (1, 2),
    "E0-084": (0, 1), "E0-085": (1, 0), "E0-088": (1, 1),
}


def _check_deck(ids: list):
    from collections import Counter
    n = len(ids)
    if n < 40 or n > 60:
        raise ValueError(f"deck size {n} outside 40–60")
    for cid, k in Counter(ids).items():
        if cid not in CARDS:
            raise ValueError(f"unknown card {cid}")
        if k > RULES_ACTIVE["max_copies"]:
            raise ValueError(f"{k} copies of {cid}")
