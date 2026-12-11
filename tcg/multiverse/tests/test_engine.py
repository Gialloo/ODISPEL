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
        self.assertFalse(a.ready)              # exhausted on declaration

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
