"""Rule tests for the Multiverse TCG engine. Run from tcg/: python3 -m unittest discover -s multiverse/tests -t ."""
import unittest

from multiverse.ai import GreedyAgent
from multiverse.cards import CARDS
from multiverse.engine import Game, Unit, CardInst, IllegalAction, _check_deck
from multiverse.sim import load_decks, play_one, LEADER_OF


class Passive(GreedyAgent):
    """Never responds to attacks unless told to."""
    def __init__(self, block=False):
        super().__init__()
        self.block = block

    def defender_response(self, g, d, c, options):
        if self.block:
            return next((o for o in options if o[0] == "BLOCK"), None)
        return None


def new_game(d0="A1", d1="D1", a0=None, a1=None, **rules):
    decks = load_decks()
    g = Game([decks[d0][1], decks[d1][1]], [LEADER_OF[d0[0]], LEADER_OF[d1[0]]],
             [a0 or Passive(), a1 or Passive()], seed=1, rules=rules or None)
    g.turn = 3                      # attacks allowed
    g.active = 0
    for p in g.players:
        p.leader.seals = 5
    return g


def put(g, p, cid, ready=True, equip=None):
    u = Unit(CardInst(CARDS[cid], p), p, ready=ready)
    if equip:
        u.equip = CardInst(CARDS[equip], p)
    g.players[p].field.append(u)
    return u


class Combat(unittest.TestCase):
    def test_atk_equal_def_destroys(self):
        g = new_game()
        a = put(g, 0, "E0-003")                # 2/2
        t = put(g, 1, "E0-033", ready=False)   # 2/3
        g.add_mod(a, "atk", 1)                 # 3 vs 3
        g.declare_attack(0, a, t)
        self.assertNotIn(t, g.players[1].field)

    def test_atk_below_def_survives(self):
        g = new_game()
        a = put(g, 0, "E0-001")                # 2/1
        t = put(g, 1, "E0-033", ready=False)   # 2/3
        g.declare_attack(0, a, t)
        self.assertIn(t, g.players[1].field)
        self.assertNotIn(a, g.players[0].field)   # defender ATK 2 >= attacker DEF 1 (handoff v1.1 §5)

    def test_ready_target_needs_breach(self):
        g = new_game()
        a = put(g, 0, "E0-001")
        t = put(g, 1, "E0-033", ready=True)
        self.assertNotIn(t, g.attack_targets(0, a))
        b = put(g, 0, "E0-004")                # BREACH
        self.assertIn(t, g.attack_targets(0, b))

    def test_no_attacks_first_two_global_turns(self):
        g = new_game()
        a = put(g, 0, "E0-001")
        g.turn = 2
        self.assertEqual(g.attack_targets(0, a), [])
        g.turn = 3
        self.assertTrue(g.attack_targets(0, a))

    def test_block_reduces_atk(self):
        g = new_game(a1=Passive(block=True))
        a = put(g, 0, "E0-009")                # 4/3
        t = put(g, 1, "E0-033", ready=False)   # DEF 3
        g.players[1].hand = [CardInst(CARDS["E0-048"], 1)]   # BLOCK 3, cost 2
        g.players[1].temp_energy = 5
        g.declare_attack(0, a, t)
        self.assertIn(t, g.players[1].field)


class LeaderRules(unittest.TestCase):
    def test_threshold_and_seals(self):
        g = new_game(leader_counterattack=False)
        lead = g.players[1].leader             # Arbiter ATK 4
        weak = put(g, 0, "E0-003")             # ATK 2 < 4: fails
        g.declare_attack(0, weak, lead)
        self.assertEqual(lead.seals, 5)
        strong = put(g, 0, "E0-009")           # ATK 4 >= 4: hits
        g.declare_attack(0, strong, lead)
        self.assertEqual(lead.seals, 4)

    def test_defeat_after_last_seal(self):
        g = new_game(leader_counterattack=False)
        lead = g.players[1].leader
        lead.seals = 0
        a = put(g, 0, "E0-009")
        g.declare_attack(0, a, lead)
        self.assertTrue(lead.defeated)
        self.assertEqual(g.result[0:2], ("win", 0))

    def test_counterattack_kills_low_def_attacker(self):
        g = new_game()
        a = put(g, 0, "E0-009")                # 4/3, Arbiter ATK 4 >= DEF 3
        g.declare_attack(0, a, g.players[1].leader)
        self.assertNotIn(a, g.players[0].field)

    def test_intercept_protects_leader_from_breach(self):
        g = new_game()
        put(g, 1, "E0-035", ready=True)        # INTERCEPT, Ready
        b = put(g, 0, "E0-012")                # BREACH 4/3
        self.assertNotIn(g.players[1].leader, g.attack_targets(0, b))


class Replacement(unittest.TestCase):
    def test_bulwark_prevents_first_combat_destruction(self):
        g = new_game()
        t = put(g, 1, "E0-031", ready=False, equip="E0-060")  # 1/2 +1/+2 -> DEF 4
        a = put(g, 0, "E0-012")
        g.add_mod(a, "atk", 2)                 # 6 vs 4
        g.declare_attack(0, a, t)
        self.assertIn(t, g.players[1].field)

    def test_veil_returns_to_hand_and_discards_equip(self):
        g = new_game("A1", "X1")
        t = put(g, 1, "E0-061", ready=False, equip="E0-090")
        a = put(g, 0, "E0-009")
        g.declare_attack(0, a, t)
        self.assertNotIn(t, g.players[1].field)
        self.assertIn(t.inst, g.players[1].hand)
        self.assertTrue(any(c.card.id == "E0-090" for c in g.players[1].discard))

    def test_equipment_discarded_when_character_destroyed(self):
        g = new_game()
        t = put(g, 1, "E0-031", ready=False, equip="E0-054")
        a = put(g, 0, "E0-009")
        g.declare_attack(0, a, t)
        ids = [c.card.id for c in g.players[1].discard]
        self.assertIn("E0-031", ids)
        self.assertIn("E0-054", ids)


class Resources(unittest.TestCase):
    def test_deck_out(self):
        g = new_game()
        g.players[0].deck = []
        g.draw(0, 1)
        self.assertTrue(g.loser_flags[0])

    def test_energy_carryover_default(self):
        g = new_game()
        self.assertTrue(g.R["energy_carryover"])

    def test_temp_energy_paid_first(self):
        g = new_game()
        pl = g.players[0]
        pl.temp_energy = 2
        g.pay(0, 1)
        self.assertEqual((pl.temp_energy, pl.exhausted_resources), (1, 0))
        with self.assertRaises(IllegalAction):
            g.pay(0, 99)

    def test_deck_rules(self):
        with self.assertRaises(Exception):
            _check_deck(["E0-001"] * 4 + ["E0-002"] * 36)
        with self.assertRaises(Exception):
            _check_deck(["E0-001"] * 3 + ["E0-002"] * 3)


class Fixed(GreedyAgent):
    """Chooses a fixed DP conversion and does nothing in the Main Phase."""
    def __init__(self, dp="2E", mull=False):
        super().__init__()
        self.dp, self.mull, self.mull_calls = dp, mull, 0

    def choose_dp(self, g, p):
        return self.dp

    def main_phase(self, g, p):
        pass

    def want_mulligan(self, g, p):
        self.mull_calls += 1
        return self.mull


class Reconciliation(unittest.TestCase):
    """Handoff «Rules Reconciliation & Engine Corrections» (11/12/2026), mandatory tests."""

    def _turn(self, g, p, dp):
        g.agents[p] = Fixed(dp)
        g.turn += 1
        g.take_turn(p)

    def test_01_energy_kept_between_turns(self):
        g = new_game()
        pl = g.players[0]
        self._turn(g, 0, "2E")
        self._turn(g, 0, "2E")
        self.assertEqual(pl.energy_available, 4)

    def test_dp_conversions(self):
        for dp, (e, d) in {"2E": (2, 0), "1E1D": (1, 1), "2D": (0, 2)}.items():
            g = new_game()
            pl = g.players[0]
            h, en = len(pl.hand), pl.energy_available
            self._turn(g, 0, dp)
            self.assertEqual((pl.energy_available - en, len(pl.hand) - h), (e, d), dp)

    def test_03_no_automatic_energy(self):
        g = new_game()
        pl = g.players[0]
        deck = len(pl.deck)
        for _ in range(4):
            self._turn(g, 0, "2D")
        self.assertEqual(pl.energy_available, 0)
        self.assertEqual(len(pl.deck), deck - 8)       # only the 8 draws left the deck

    def test_02_order_develop_recharge_restand(self):
        g = new_game()
        u = put(g, 0, "E0-001", ready=False)
        self._turn(g, 0, "1E1D")
        self.assertEqual([x[0] for x in g.phase_log], ["DEVELOP", "RECHARGE", "RESTAND"])
        self.assertTrue(u.ready)

    def test_04_intercept_without_breach(self):
        g = new_game()
        put(g, 1, "E0-035", ready=True)                 # Ready INTERCEPT: not a legal target
        a = put(g, 0, "E0-009")                         # no BREACH
        self.assertIn(g.players[1].leader, g.attack_targets(0, a))

    def test_04_intercept_exhausted_does_not_protect(self):
        g = new_game()
        put(g, 1, "E0-035", ready=False)
        b = put(g, 0, "E0-012")                         # BREACH
        self.assertIn(g.players[1].leader, g.attack_targets(0, b))

    def test_05_fortify_counts_against_breach(self):
        g = new_game()
        t = put(g, 1, "E0-034", ready=True)             # 1/3 FORTIFY -> DEF 4 while Ready
        self.assertEqual(g.defense(t), 4)
        b = put(g, 0, "E0-012")                         # BREACH 4/3: 4 >= 4
        g.declare_attack(0, b, t)
        self.assertNotIn(t, g.players[1].field)
        t2 = put(g, 1, "E0-034", ready=True)
        b2 = put(g, 0, "E0-008")                        # BREACH 2/1: 2 < 4
        g.declare_attack(0, b2, t2)
        self.assertIn(t2, g.players[1].field)

    def test_06_redirect_only_to_legal_targets(self):
        from multiverse.effects import _redirect_options
        from multiverse.engine import Combat as C
        g = new_game()
        t = put(g, 1, "E0-061", ready=False)
        ready = put(g, 1, "E0-063", ready=True)          # Ready, attacker has no BREACH: illegal
        a = put(g, 0, "E0-009")
        opts = _redirect_options(g, C(a, 0, t), only_characters=True)
        self.assertNotIn(ready, opts)
        self.assertEqual(opts, [])                       # no legal alternative: attack stays

    def test_07_counterattack_scenarios(self):
        g = new_game()                                   # Arbiter ATK 4
        lo = put(g, 0, "E0-009")                         # DEF 3 <= 4: destroyed
        g.declare_attack(0, lo, g.players[1].leader)
        self.assertNotIn(lo, g.players[0].field)
        hi = put(g, 0, "E0-042")                         # 5/6: DEF 6 > 4, survives
        g.declare_attack(0, hi, g.players[1].leader)
        self.assertIn(hi, g.players[0].field)

    def test_07_leader_attacking_character_takes_no_counter(self):
        g = new_game()
        t = put(g, 1, "E0-042", ready=False)             # ATK 5 > Warlord ATK 5? no counter anyway
        lead = g.players[0].leader
        g.declare_attack(0, lead, t)
        self.assertFalse(lead.defeated)
        self.assertEqual(lead.seals, 5)
        self.assertFalse(lead.ready)

    def test_10_implicit_target_and_magistrates_seal(self):
        g = new_game()
        u = put(g, 1, "E0-031", ready=True, equip="E0-056")
        self.assertTrue(g.protected_from(u, 0, "technique"))

    def test_11_new_object_after_zone_change(self):
        g = new_game()
        u = put(g, 1, "E0-067", ready=False, equip="E0-057")
        g.use_once(u.inst, "misdirect")
        g.use_once(u.equip, "mantle")
        g.bounce(u)                                      # back to hand: new object
        self.assertFalse(g.once_used(u.inst, "misdirect"))

    def test_11_once_per_turn_same_object(self):
        g = new_game()
        u = put(g, 1, "E0-067", ready=False)
        g.use_once(u.inst, "misdirect")
        self.assertTrue(g.once_used(u.inst, "misdirect"))

    def test_mutual_destruction(self):
        g = new_game()
        a = put(g, 0, "E0-009")                          # 4/3
        t = put(g, 1, "E0-037", ready=False)             # 3/4: 4>=4 and 3>=3
        g.declare_attack(0, a, t)
        self.assertNotIn(a, g.players[0].field)
        self.assertNotIn(t, g.players[1].field)

    def test_leader_attack_takes_no_strike_back(self):
        g = new_game()
        t = put(g, 1, "E0-044", ready=False)             # 5/7
        lead = g.players[0].leader
        g.declare_attack(0, lead, t)
        self.assertFalse(lead.defeated)
        self.assertEqual(lead.seals, 5)

    def test_07_exhausted_leader_cannot_counter(self):
        g = new_game()
        g.players[1].leader.ready = False
        a = put(g, 0, "E0-009")                          # DEF 3 <= Arbiter 4, but Leader Exhausted
        g.declare_attack(0, a, g.players[1].leader)
        self.assertIn(a, g.players[0].field)
        self.assertEqual(g.players[1].leader.seals, 4)

    def test_07_counter_and_seal_are_independent(self):
        g = new_game("D1", "A1")                         # defender Warlord ATK 5, Ready
        a = put(g, 0, "E0-042")                          # 5/6: hits (5>=5), DEF 6 > 5 survives
        g.add_mod(a, "atk", 1)
        g.declare_attack(0, a, g.players[1].leader)
        self.assertEqual(g.players[1].leader.seals, 4)
        self.assertTrue(g.players[1].leader.ready)       # the counter does not exhaust

    def test_12_leader_vs_leader(self):
        g = new_game()
        a, d = g.players[0].leader, g.players[1].leader  # Warlord 5 vs Arbiter 4
        g.declare_attack(0, a, d)
        self.assertEqual(d.seals, 4)
        self.assertFalse(a.defeated)
        g2 = new_game("D1", "A1")
        g2.declare_attack(0, g2.players[0].leader, g2.players[1].leader)   # 4 vs 5: fails
        self.assertEqual(g2.players[1].leader.seals, 5)

    def test_14_single_full_mulligan(self):
        decks = load_decks()
        a0, a1 = Fixed(mull=True), Fixed()
        g = Game([decks["A1"][1], decks["D1"][1]], [LEADER_OF["A"], LEADER_OF["D"]], [a0, a1], seed=3)
        g.setup()
        self.assertEqual(a0.mull_calls, 1)
        self.assertEqual(len(g.players[0].hand), 5)
        total = len(g.players[0].hand) + len(g.players[0].deck) + len(g.players[0].seal_cards)
        self.assertEqual(total, 40)                      # no card lost

    def test_rush_cannot_attack_in_first_two_turns(self):
        g = new_game()
        g.turn = 1
        g.players[0].temp_energy = 5
        inst = CardInst(CARDS["E0-002"], 0)
        g.players[0].hand.append(inst)
        g.play_character(0, inst)
        u = g.players[0].field[-1]
        self.assertTrue(u.ready)
        self.assertEqual(g.attack_targets(0, u), [])
        g.turn = 2
        self.assertEqual(g.attack_targets(0, u), [])


class OpenPointsFixed(unittest.TestCase):
    """«Aggiusta le contraddizioni» (11/12/2026): recommendations applied."""

    def test_warpath_gives_eot_bonus_to_another(self):
        g = new_game()
        cap = put(g, 0, "E0-010")
        mate = put(g, 0, "E0-001")
        t = put(g, 1, "E0-061", ready=False)
        before = g.atk(mate)
        g.declare_attack(0, cap, t)
        self.assertEqual(g.atk(mate), before + 1)

    def test_ember_energy_expires_dp_energy_stays(self):
        g = new_game()
        pl = g.players[0]
        pl.bonus_energy = 1
        g.agents[0] = Fixed("2E")
        g.turn += 1
        g.take_turn(0)
        self.assertEqual((pl.bonus_energy, pl.temp_energy), (0, 2))

    def test_silence_stops_triggered_abilities(self):
        g = new_game("A1", "X1")
        m = put(g, 1, "E0-067", ready=False)             # Misdirector
        m.no_ability_until = g.turn
        from multiverse.effects import _abilities_on
        self.assertFalse(_abilities_on(g, m))


class WholeGames(unittest.TestCase):
    def test_all_nine_decks_are_legal(self):
        for did, (_, ids) in load_decks().items():
            self.assertEqual(len(ids), 40, did)
            _check_deck(ids)

    def test_games_finish_and_are_deterministic(self):
        r1, g1 = play_one("A1", "X3", "ADAPTIVE", "ADAPTIVE", 7)
        r2, g2 = play_one("A1", "X3", "ADAPTIVE", "ADAPTIVE", 7)
        self.assertEqual(r1, r2)
        self.assertEqual(g1.turn, g2.turn)
        self.assertNotEqual(r1[0], "timeout")


if __name__ == "__main__":
    unittest.main()
