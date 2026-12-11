"""Multiverse TCG — automated players for simulation.

GreedyAgent is a heuristic player: it is good enough to exercise every rule and card, not a
strong player. Results from it measure the cards *as played by this policy*.
Economy policies (Core Rules v1.1 §19): ENERGY (2E), DRAW (2D), BALANCED (1E1D), ADAPTIVE.
"""
from __future__ import annotations

from .effects import main_technique_options
from .engine import Combat, Game, IllegalAction, Leader, Unit

MAIN_REMOVAL = {"E0-018", "E0-053", "E0-082"}
MAIN_EXHAUST = {"E0-047", "E0-051", "E0-079", "E0-083"}
MAIN_BUFF = {"E0-016", "E0-017", "E0-020", "E0-021", "E0-023", "E0-050"}


class GreedyAgent:
    def __init__(self, econ: str = "ADAPTIVE", reserve_block: bool = True):
        self.econ = econ
        self.reserve_block = reserve_block

    # -------------------------------------------------------------- setup / economy
    def want_mulligan(self, g: Game, p: int) -> bool:
        return not any(c.card.type == "CH" and c.card.cost <= 3 for c in g.players[p].hand)

    def choose_dp(self, g: Game, p: int) -> str:
        if self.econ == "ENERGY":
            return "2E"
        if self.econ == "DRAW":
            return "2D"
        if self.econ == "BALANCED":
            return "1E1D"
        pl = g.players[p]
        if len(pl.hand) <= 1:
            return "2D"
        castable_with_2 = [c for c in pl.hand if c.card.cost <= pl.energy_available + 2 and c.card.cost > pl.energy_available]
        if len(pl.hand) >= 4 and castable_with_2:
            return "2E"
        return "1E1D"

    # -------------------------------------------------------------- helpers
    def _reserve(self, g: Game, p: int) -> int:
        if not self.reserve_block:
            return 0
        blocks = [c.card.cost for c in g.players[p].hand
                  if c.card.type == "TC" and c.card.timing == "REACTION"]
        return min(blocks) if blocks else 0

    def _affordable(self, g: Game, p: int, cost: int, keep_reserve=True) -> bool:
        pl = g.players[p]
        reserve = self._reserve(g, p) if keep_reserve else 0
        return pl.temp_energy + max(0, pl.ready_energy - reserve) >= cost

    def _unit_value(self, g: Game, u: Unit) -> int:
        return u.card.cost + (u.equip.card.cost if u.equip else 0)

    # -------------------------------------------------------------- main phase
    def main_phase(self, g: Game, p: int):
        for _ in range(40):
            if g.result:
                return
            if not self._one_action(g, p):
                return

    def _one_action(self, g: Game, p: int) -> bool:
        pl = g.players[p]
        o = g.opp(p)
        hand = list(pl.hand)
        # 1. removal and exhaust (exhausting a Ready Character makes it attackable)
        for inst in hand:
            c = inst.card
            if c.type == "TC" and c.id in MAIN_REMOVAL | MAIN_EXHAUST and g.can_play(p, inst) \
                    and self._affordable(g, p, c.cost):
                opts = main_technique_options(g, p, c)
                if c.id in MAIN_EXHAUST:
                    opts = [u for u in opts if u.ready or c.id in ("E0-079", "E0-083")]
                if not opts:
                    continue
                opts.sort(key=lambda u: -self._unit_value(g, u))
                g.play_technique(p, inst, opts[:2])
                return True
        # 2. Characters, most expensive first
        chars = sorted([i for i in hand if i.card.type == "CH"], key=lambda i: -i.card.cost)
        for inst in chars:
            if g.can_play(p, inst) and self._affordable(g, p, inst.card.cost):
                g.play_character(p, inst)
                return True
        # 3. Equipment on the best Character without one
        for inst in sorted([i for i in hand if i.card.type == "EQ"], key=lambda i: -i.card.cost):
            if g.can_play(p, inst) and self._affordable(g, p, inst.card.cost):
                free = [u for u in pl.field if u.equip is None]
                if free:
                    best = max(free, key=lambda u: (g.atk(u), g.defense(u)))
                    g.play_equipment(p, inst, best)
                    return True
        # 4. HAND OF SMOKE when the opponent has cards
        for inst in hand:
            if inst.card.id == "E0-080" and g.players[o].hand and g.can_play(p, inst) \
                    and self._affordable(g, p, inst.card.cost):
                g.play_technique(p, inst, [])
                return True
        # 5. attacks (buff first if it turns a failing attack on the Leader into a hit)
        if self._attack(g, p):
            return True
        return False

    def _best_attack(self, g: Game, p: int):
        pl = g.players[p]
        o = g.players[g.opp(p)]
        best = None
        attackers = [u for u in pl.field if u.ready] + ([pl.leader] if pl.leader.ready else [])
        for a in attackers:
            targets = g.attack_targets(p, a)
            for t in targets:
                est = g.atk(a, Combat(a, p, t, atk_mod=self._est_bonus(g, a, t)))
                if isinstance(t, Leader):
                    if est < t.atk:
                        continue
                    v = 6 if t.seals == 0 else 4
                    v += 100 if t.seals == 0 else 0
                    if (isinstance(a, Unit) and g.R["leader_counterattack"] and t.atk >= g.defense(a)
                            and (t.ready or not g.R["counter_requires_ready"])):
                        v -= self._unit_value(g, a) * 0.7
                else:
                    if est < g.defense(t):
                        continue
                    v = self._unit_value(g, t) + 1
                    if isinstance(a, Unit) and g.R["defender_strikes_back"] and g.atk(t) >= g.defense(a):
                        v -= self._unit_value(g, a) * 0.9      # trade: the defender hits back
                if best is None or v > best[0]:
                    best = (v, a, t)
        return best

    def _est_bonus(self, g: Game, a, t) -> int:
        if not isinstance(a, Unit):
            return 0
        b = 0
        if a.card.id == "E0-007":
            b += 1
        if a.card.id == "E0-003" and isinstance(t, Unit):
            b += 1
        if a.equip and a.equip.card.id == "E0-030" and isinstance(t, Leader):
            b += 1
        return b

    def _attack(self, g: Game, p: int) -> bool:
        best = self._best_attack(g, p)
        if best is None:
            # try a buff that enables a Leader hit or a kill
            for inst in list(g.players[p].hand):
                c = inst.card
                if c.id in MAIN_BUFF and g.can_play(p, inst) and self._affordable(g, p, c.cost):
                    opts = main_technique_options(g, p, c)
                    ready = [u for u in opts if isinstance(u, Unit) and u.ready] if opts != [[]] else []
                    if c.id == "E0-023" and len([u for u in g.players[p].field if u.ready]) >= 2:
                        g.play_technique(p, inst, [])
                        return True
                    if ready and self._buff_helps(g, p, ready[0], 2 if c.id in ("E0-017", "E0-021") else 1):
                        g.play_technique(p, inst, sorted(ready, key=lambda u: -g.atk(u))[:2])
                        return True
            return False
        if best[0] <= 0:
            return False
        _, a, t = best
        try:
            g.declare_attack(p, a, t)
        except IllegalAction:
            return False
        return True

    def _buff_helps(self, g: Game, p: int, u: Unit, x: int) -> bool:
        if g.turn <= g.R["no_attack_global_turns"]:
            return False
        for t in g.attack_targets(p, u):
            need = t.atk if isinstance(t, Leader) else g.defense(t)
            if g.atk(u) < need <= g.atk(u) + x:
                return True
        return False

    # -------------------------------------------------------------- choices asked by the engine
    def choose_targets(self, g: Game, p: int, key: str, options: list, n: int) -> list:
        if key in ("buff_atk", "warpath"):
            return sorted(options, key=lambda u: (not u.ready, -g.atk(u)))[:n]
        if key in ("exhaust",):
            return sorted(options, key=lambda u: (not u.ready, -g.atk(u)))[:n]
        if key == "bounce":
            return sorted(options, key=lambda u: -self._unit_value(g, u))[:n]
        if key == "debuff_atk":
            return sorted(options, key=lambda u: -g.atk(u))[:n]
        return options[:n]

    def order_top(self, g: Game, p: int, two: list):
        pl = g.players[p]
        fits = [c for c in two if c.card.cost <= pl.energy_available + 2]
        return (fits or two)[0]

    def bottom_top(self, g: Game, p: int, inst) -> bool:
        return inst.card.cost > g.players[p].energy_available + 2

    def mirror_trap(self, g: Game, target: Unit, alts: list):
        return min(alts, key=lambda u: self._unit_value(g, u)) if self._unit_value(g, target) >= 3 else None

    def mirror_sigil(self, g: Game, target: Unit, alts: list):
        return min(alts, key=lambda u: self._unit_value(g, u))

    def want_veil(self, g: Game, u: Unit) -> bool:
        return True

    def want_bonus(self, g: Game, p: int, c: Combat) -> bool:
        return True

    def want_def_bonus(self, g: Game, p: int, c: Combat) -> bool:
        return True

    def _fails_against(self, g: Game, c: Combat, t) -> bool:
        atk = g.atk(c.attacker, c)
        if isinstance(t, Leader):
            return atk < t.atk
        return atk < g.defense(t)

    def choose_redirect(self, g: Game, d: int, c: Combat, opts: list, forced=False):
        if not opts:
            return None
        if self._fails_against(g, c, c.target):
            return None if not forced else opts[0]
        good = [t for t in opts if self._fails_against(g, c, t)]
        if good:
            return good[0]
        if isinstance(c.target, Leader) and c.target.seals == 0:
            units = [t for t in opts if isinstance(t, Unit)]
            if units:
                return min(units, key=lambda u: self._unit_value(g, u))
        if forced:
            units = [t for t in opts if isinstance(t, Unit)]
            return min(units, key=lambda u: self._unit_value(g, u)) if units else None
        return None

    def defender_response(self, g: Game, d: int, c: Combat, options: list):
        if not options or self._fails_against(g, c, c.target):
            return None
        atk = g.atk(c.attacker, c)
        t = c.target
        need = (atk - t.atk + 1) if isinstance(t, Leader) else (atk - g.defense(t, c) + 1)
        worth = isinstance(t, Leader) or self._unit_value(g, t) >= 2
        if not worth:
            return None
        blocks = sorted([o for o in options if o[0] == "BLOCK"], key=lambda o: o[1].card.block)
        for o in blocks:
            if o[1].card.block >= need:
                return o
        for o in options:
            if o[0] == "REACTION":
                if any(self._fails_against(g, c, x) for x in g.attack_targets_ignoring_turn(c.att_player, c.attacker) if x is not t):
                    return o
        return None
