class_name MVChallenges
## Sfide (13/12/2026): posizioni preparate da risolvere in un solo turno. Insegnano le regole senza spiegarle:
## il colpo al Champion, i bonus di ATK, il DP giusto, la Guardia. Ognuna ha la sua soluzione provata in
## tests/test_mv_rules.gd (test_challenges_solvable). Il giocatore guida THE VEILED REGENT, che non dà bonus
## in attacco, così la soluzione dipende solo dalle carte in campo e in mano.

const FILLER := "E0-045"   # carte di riempimento del mazzo: costano troppo per cambiare la soluzione

const LIST := [
	{"id": "c1", "title": "The final blow", "text": "Their Champion has no Seals left. Win the match.",
		"seals": 0, "field": ["E0-009"], "hand": [], "own_turns": 1, "opp_hand": []},
	{"id": "c2", "title": "A push", "text": "Your Ash Hound is not strong enough. Yet.",
		"seals": 0, "field": ["E0-003"], "hand": ["E0-017"], "own_turns": 1, "opp_hand": []},
	{"id": "c3", "title": "Red Sun", "text": "Three hits needed, three weak Characters. Choose your DP well.",
		"seals": 2, "field": ["E0-003", "E0-003", "E0-003"], "hand": ["E0-023"], "own_turns": 4, "opp_hand": []},
	{"id": "c4", "title": "Past the Guard", "text": "They hold a Guard in hand. Win anyway.",
		"seals": 0, "field": ["E0-009", "E0-009"], "hand": [], "own_turns": 1, "opp_hand": ["E0-031"]},
	{"id": "c5", "title": "Too strong to stop", "text": "One attacker, one Guard waiting for it. Make the hit unstoppable.",
		"seals": 0, "field": ["E0-009"], "hand": ["E0-016"], "own_turns": 1, "opp_hand": ["E0-033"]},
]


static func get_def(id: String) -> Dictionary:
	for c in LIST:
		if c["id"] == id:
			return c
	for c in weekly():
		if c["id"] == id:
			return c
	return {}


# ---- Sfide della settimana: 3 posizioni nuove ogni lunedì, prese da data/multiverse/weekly_challenges.json
# (generate e risolte da tools/mv_weekly_gen.gd). Premio: WEEKLY_GEMS a sfida, una volta sola.
const WEEKLY_GEMS := 5
static var _weekly_all: Array = []


static func _load_weekly() -> Array:
	if _weekly_all.is_empty():
		var f := FileAccess.open("res://data/multiverse/weekly_challenges.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_weekly_all = d.get("list", [])
	return _weekly_all


## Numero della settimana dal lunedì 14/12/2026 (la prima): cambia ogni lunedì, ricomincia a fine lista.
static func week_index() -> int:
	var t := Time.get_unix_time_from_system()
	var start := Time.get_unix_time_from_datetime_string("2026-12-14T00:00:00")
	return maxi(0, int(floor((t - start) / 604800.0)))


static func weekly() -> Array:
	var all := _load_weekly()
	if all.size() < 3:
		return []
	var weeks := all.size() / 3
	var w := week_index() % weeks
	var out := []
	for k in 3:
		var c: Dictionary = all[w * 3 + k].duplicate(true)
		c["id"] = "w%d_%d" % [week_index(), k + 1]
		c["title"] = "Weekly challenge %d" % (k + 1)
		var hits := int(c["seals"]) + 1
		c["text"] = "Their Champion needs %d hits. Win this turn." % hits if hits > 1 else "One hit wins. Find it."
		out.append(c)
	return out


## Premio della Sfida della settimana: la prima volta che la vinci.
static func reward_weekly(id: String) -> int:
	if not id.begins_with("w") or done().has(id):
		return 0
	var e := MVEconomy.state()
	e["gems"] = int(e["gems"]) + WEEKLY_GEMS
	return WEEKLY_GEMS


## I due mazzi della sfida: Champion e riempitivo (le carte vere vengono messe da apply()).
static func decks(id: String) -> Array:
	var filler: Array = []
	for i in 10:
		filler.append(FILLER)
	return [{"id": "challenge", "name": "", "leader": "E0-L03", "cards": filler.duplicate()},
		{"id": "challenge_cpu", "name": "", "leader": "E0-L02", "cards": filler.duplicate()}]


## Prepara la posizione: un solo turno del giocatore (P0), che inizia; la partita finisce alla fine del turno.
static func apply(g: MVGame, id: String) -> void:
	apply_def(g, get_def(id))


static func apply_def(g: MVGame, c: Dictionary) -> void:
	g.first = 0
	g.active = 0
	g.turn = MVGame.NO_ATTACK_GLOBAL_TURNS     # il prossimo turno è il primo in cui si attacca
	g.max_turn = g.turn + 1
	var me: MVGame.Player = g.players[0]
	var op: MVGame.Player = g.players[1]
	me.own_turns = int(c["own_turns"]) - 1     # take_turn() lo porta a own_turns: Energia base = own_turns
	op.leader.seals = int(c["seals"])
	me.leader.seals = 5
	for cid in c["field"]:
		var u := MVGame.Unit.new()
		u.inst = MVGame.CardInst.new(MVCards.card(cid), 0)
		u.controller = 0
		u.ready = true
		me.field.append(u)
	for cid in c["hand"]:
		me.hand.append(MVGame.CardInst.new(MVCards.card(cid), 0))
	for cid in c["opp_hand"]:
		op.hand.append(MVGame.CardInst.new(MVCards.card(cid), 1))
	g.changed.emit()


static func done() -> Dictionary:
	return UIKit.profile().pd.data.get("mv_challenges", {})


static func mark_done(id: String) -> void:
	var d := done()
	d[id] = true
	UIKit.profile().pd.data["mv_challenges"] = d
	UIKit.profile().pd.save()
