class_name GameState
extends RefCounted
## Stato completo di una partita: l'unica fonte di verità. Nessun nodo, nessuna grafica.

const MAX_HAND := 6
const MAX_FIELD := 3
const START_HAND := 5
const DECK_SIZE := 40
const MAX_COPIES := 3
const ENERGY_TABLE := [2, 3, 4, 5, 6]   # turno personale 1..5+


class Unit extends RefCounted:
	var uid := 0
	var card_id := ""        # per il Leader: id del Leader
	var printing := ""
	var owner := 0
	var is_leader := false
	var base_atk := 0
	var base_def := 0
	var exhausted := false
	var mods: Array = []     # [{atk, def, until, set_turn}]
	var equip: Dictionary = {}   # istanza di carta equipaggiata {uid, id, printing}
	var keywords: Array = []
	var entered_turn := 0

	func card() -> Dictionary:
		return CardDB.leader(card_id) if is_leader else CardDB.card(card_id)

	func equip_card() -> Dictionary:
		return {} if equip.is_empty() else CardDB.card(equip["id"])

	func atk() -> int:
		var v := base_atk
		for m in mods:
			v += int(m.get("atk", 0))
		var e := equip_card()
		if not e.is_empty():
			v += int(e.get("static", {}).get("atk", 0))
		return maxi(v, 0)

	func def() -> int:
		var v := base_def
		for m in mods:
			v += int(m.get("def", 0))
		var e := equip_card()
		if not e.is_empty():
			v += int(e.get("static", {}).get("def", 0))
		return maxi(v, 0)

	func name() -> String:
		return String(card().get("name", card_id))


class PlayerState extends RefCounted:
	var idx := 0
	var leader_id := ""
	var leader: Unit
	var seals := 2
	var deck: Array = []      # istanze {uid, id, printing}; indice 0 = cima
	var hand: Array = []
	var discard: Array = []
	var field: Array = []     # Unit, massimo 3
	var energy := 0
	var energy_max := 0
	var personal_turn := 0
	var mulligan_done := false
	var technique_turn := -1  # turno globale in cui è stata usata la tecnica
	var passive_turn := -1
	var next_attack_bonus := 0
	var lost := false
	var stats := {"blocks": 0, "reactions": 0, "intercepts": 0, "attacks": 0, "eliminations": 0, "cards_played": 0, "seals_taken": 0}

	func find_in_hand(uid: int) -> int:
		for i in hand.size():
			if hand[i]["uid"] == uid:
				return i
		return -1

	func units() -> Array:
		var out: Array = [leader]
		out.append_array(field)
		return out


var players: Array = []
var active := 0
var first_player := 0
var turn := 0                 # turno globale (1 = primo turno della partita)
var phase := "mulligan"       # mulligan, main, combat, game_over
var combat: Dictionary = {}   # vuoto se nessun combattimento
var choices: Array = []       # scelte in sospeso [{kind, player, ...}] (scry, discard)
var winner := -1              # -1 in corso, 0/1 vincitore, 2 pareggio
var next_uid := 1
var rng := RandomNumberGenerator.new()
var events: Array = []        # registro eventi, consumato dall'interfaccia
var action_count := 0


func new_uid() -> int:
	next_uid += 1
	return next_uid - 1


func opponent(p: int) -> int:
	return 1 - p


func find_unit(uid: int) -> Unit:
	for pl in players:
		var ps: PlayerState = pl
		if ps.leader.uid == uid:
			return ps.leader
		for u in ps.field:
			if u.uid == uid:
				return u
	return null


func is_over() -> bool:
	return winner != -1
