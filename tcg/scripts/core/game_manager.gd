class_name GameManager
extends RefCounted
## Collega motore e IA: fa giocare una partita intera senza interfaccia (simulazioni)
## oppure fa decidere la CPU passo per passo (arena).

const MAX_ACTIONS := 3000


static func new_match(leader0: String, deck0: Array, leader1: String, deck1: Array, seed_value: int = 0, first: int = -1) -> RulesEngine:
	var eng := RulesEngine.new()
	eng.setup(leader0, deck0, leader1, deck1, seed_value, first)
	return eng


## Esegue una decisione dell'IA; se l'azione non è valida usa quella di riserva.
static func ai_step(eng: RulesEngine, ai: AIPlayer) -> Dictionary:
	var a := ai.decide(eng)
	if eng.apply(a):
		return a
	var fb := ai.fallback(eng)
	if eng.apply(fb):
		return fb
	# ultima riserva: fine turno o passa
	var last := {"type": "end_turn", "p": ai.p}
	if not eng.apply(last):
		last = {"type": "pass", "p": ai.p}
		eng.apply(last)
	return last


## Partita completa IA contro IA. Restituisce statistiche.
static func simulate(eng: RulesEngine, ai0: AIPlayer, ai1: AIPlayer) -> Dictionary:
	var ais := [ai0, ai1]
	var n := 0
	while not eng.state.is_over() and n < MAX_ACTIONS:
		var who := eng.acting_player()
		if who < 0:
			break
		ai_step(eng, ais[who])
		n += 1
		eng.state.events.clear()
	var s := eng.state
	var deck_out := false
	for pl in s.players:
		if pl.deck.is_empty() and pl.lost:
			deck_out = true
	return {"winner": s.winner, "turns": s.turn, "actions": n, "timeout": not s.is_over(), "deck_out": deck_out,
		"stats0": s.players[0].stats.duplicate(), "stats1": s.players[1].stats.duplicate()}
