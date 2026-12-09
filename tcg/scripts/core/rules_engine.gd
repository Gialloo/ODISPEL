class_name RulesEngine
extends RefCounted
## Motore delle regole, indipendente dall'interfaccia. Interfaccia, IA, test e simulazioni
## usano la stessa API: acting_player() dice chi deve decidere, apply(azione) esegue.
## Le regole sono quelle dell'handoff (identiche per il futuro TCG fisico).
##
## Azioni (Dictionary con "type" e "p"):
##   mulligan {uids}          play {uid, target, mode}     technique {target, mode}
##   attack {attacker, target} intercept {uid}             no_intercept
##   block {uids}             react {uid, mode}            pass
##   end_turn                 scry {bottom}                discard {uids}

var state: GameState
var last_error := ""


func _init() -> void:
	CardDB.load_all()
	state = GameState.new()


# ------------------------------------------------------------------ preparazione

## decks: Array di Printing ID (40). first: -1 = sorteggio.
func setup(leader0: String, deck0: Array, leader1: String, deck1: Array, seed_value: int = 0, first: int = -1) -> void:
	var s := state
	if seed_value != 0:
		s.rng.seed = seed_value
	else:
		s.rng.randomize()
	var leaders := [leader0, leader1]
	var decks := [deck0, deck1]
	for i in 2:
		var ps := GameState.PlayerState.new()
		ps.idx = i
		ps.leader_id = leaders[i]
		var ld := CardDB.leader(leaders[i])
		var lu := GameState.Unit.new()
		lu.uid = s.new_uid()
		lu.card_id = leaders[i]
		lu.owner = i
		lu.is_leader = true
		lu.base_atk = int(ld.get("atk", 6))
		lu.base_def = int(ld.get("def", 4))
		ps.leader = lu
		ps.seals = int(ld.get("seals", 2))
		for pid in decks[i]:
			ps.deck.append({"uid": s.new_uid(), "id": CardDB.card_of_printing(pid), "printing": pid})
		_shuffle(ps.deck)
		s.players.append(ps)
	s.first_player = s.rng.randi_range(0, 1) if first < 0 else first
	s.phase = "mulligan"
	emit({"t": "setup", "first": s.first_player})
	for i in 2:
		draw_cards(i, GameState.START_HAND)


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := state.rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func emit(ev: Dictionary) -> void:
	state.events.append(ev)


# ------------------------------------------------------------------ chi decide

func acting_player() -> int:
	var s := state
	if s.is_over():
		return -1
	if not s.choices.is_empty():
		return int(s.choices[0]["player"])
	if s.phase == "mulligan":
		for i in 2:
			if not s.players[i].mulligan_done:
				return i
	if not s.combat.is_empty():
		match String(s.combat["step"]):
			"intercept", "block":
				return int(s.combat["defender"])
			"reaction":
				return int(s.combat["priority"])
	return s.active


## mulligan, scry, discard, intercept, block, reaction, main, over
func decision_kind() -> String:
	var s := state
	if s.is_over():
		return "over"
	if not s.choices.is_empty():
		return String(s.choices[0]["kind"])
	if s.phase == "mulligan":
		return "mulligan"
	if not s.combat.is_empty():
		return String(s.combat["step"])
	return "main"


# ------------------------------------------------------------------ azioni

func apply(a: Dictionary) -> bool:
	last_error = ""
	if state.is_over():
		return _fail("partita finita")
	var p := int(a.get("p", -1))
	if p != acting_player():
		return _fail("non tocca a questo giocatore")
	var kind := decision_kind()
	var t := String(a.get("type", ""))
	var ok := false
	match t:
		"mulligan":
			ok = kind == "mulligan" and _do_mulligan(p, a.get("uids", []))
		"scry":
			ok = kind == "scry" and _do_scry(p, bool(a.get("bottom", false)))
		"discard":
			ok = kind == "discard" and _do_discard(p, a.get("uids", []))
		"play":
			ok = kind == "main" and _do_play(p, int(a.get("uid", -1)), int(a.get("target", -1)), int(a.get("mode", 0)))
		"technique":
			ok = (kind == "main" or kind == "reaction") and _do_technique(p, int(a.get("target", -1)), int(a.get("mode", 0)))
		"attack":
			ok = kind == "main" and _do_attack(p, int(a.get("attacker", -1)), int(a.get("target", -1)))
		"intercept":
			ok = kind == "intercept" and _do_intercept(p, int(a.get("uid", -1)))
		"no_intercept":
			ok = kind == "intercept"
			if ok:
				emit({"t": "no_intercept", "p": p})
				_enter_block_step()
		"block":
			ok = kind == "block" and _do_block(p, a.get("uids", []))
		"react":
			ok = kind == "reaction" and _do_react(p, int(a.get("uid", -1)))
		"pass":
			ok = kind == "reaction"
			if ok:
				_do_pass(p)
		"end_turn":
			ok = kind == "main" and _do_end_turn(p)
		_:
			return _fail("azione sconosciuta: " + t)
	if ok:
		state.action_count += 1
	elif last_error == "":
		last_error = "azione non valida: " + t
	return ok


func _fail(msg: String) -> bool:
	last_error = msg
	return false


# ------------------------------------------------------------------ pesca e zone

func draw_cards(p: int, n: int) -> void:
	var ps: GameState.PlayerState = state.players[p]
	for i in n:
		if ps.deck.is_empty():
			ps.lost = true
			emit({"t": "deck_out", "p": p})
			check_end()
			return
		var inst: Dictionary = ps.deck.pop_front()
		ps.hand.append(inst)
		emit({"t": "draw", "p": p, "uid": inst["uid"], "id": inst["id"]})


func eliminate(u: GameState.Unit, _by: int) -> void:
	var ps: GameState.PlayerState = state.players[u.owner]
	var i := ps.field.find(u)
	if i < 0:
		return
	ps.field.remove_at(i)
	if not u.equip.is_empty():
		ps.discard.append(u.equip)
	ps.discard.append({"uid": u.uid, "id": u.card_id, "printing": u.printing})
	state.players[state.opponent(u.owner)].stats["eliminations"] += 1
	emit({"t": "eliminate", "uid": u.uid, "p": u.owner, "id": u.card_id})
	_fire_card_trigger(u, "on_eliminated")


func bounce(u: GameState.Unit) -> void:
	var ps: GameState.PlayerState = state.players[u.owner]
	var i := ps.field.find(u)
	if i < 0:
		return
	ps.field.remove_at(i)
	if not u.equip.is_empty():
		ps.discard.append(u.equip)
	ps.hand.append({"uid": u.uid, "id": u.card_id, "printing": u.printing})
	emit({"t": "bounce", "uid": u.uid, "p": u.owner, "id": u.card_id})


func queue_scry(p: int) -> void:
	var ps: GameState.PlayerState = state.players[p]
	if ps.deck.is_empty():
		return
	state.choices.append({"kind": "scry", "player": p, "uid": ps.deck[0]["uid"], "id": ps.deck[0]["id"]})


# ------------------------------------------------------------------ trigger

func _fire_card_trigger(u: GameState.Unit, trig: String, extra: Dictionary = {}) -> void:
	if state.is_over():
		return
	var ctx := {"self": u.uid, "equipped": u.uid}
	ctx.merge(extra)
	if not u.is_leader:
		var tr: Dictionary = CardDB.card(u.card_id).get("triggers", {})
		if tr.has(trig):
			emit({"t": "trigger", "uid": u.uid, "trigger": trig, "id": u.card_id})
			EffectManager.run(self, tr[trig].get("ops", []), u.owner, ctx)
	if not u.equip.is_empty():
		var etr: Dictionary = CardDB.card(u.equip["id"]).get("triggers", {})
		if etr.has(trig):
			emit({"t": "trigger", "uid": u.uid, "trigger": trig, "id": u.equip["id"]})
			EffectManager.run(self, etr[trig].get("ops", []), u.owner, ctx)


func _fire_passive(p: int, trig: String) -> void:
	var ps: GameState.PlayerState = state.players[p]
	var pas: Dictionary = CardDB.leader(ps.leader_id).get("passive", {})
	if pas.get("trigger", "") != trig or ps.passive_turn == state.turn:
		return
	ps.passive_turn = state.turn
	emit({"t": "passive", "p": p, "leader": ps.leader_id})
	EffectManager.run(self, pas.get("ops", []), p, {"self": ps.leader.uid})


# ------------------------------------------------------------------ bersagli

func valid_targets(p: int, spec, self_uid: int = -1) -> Array:
	var d := CardDB.normalize_target(spec)
	if d.is_empty():
		return []
	var me: GameState.PlayerState = state.players[p]
	var foe: GameState.PlayerState = state.players[state.opponent(p)]
	var pool: Array = []
	match String(d["who"]):
		"ally_character":
			pool = me.field.duplicate()
		"enemy_character":
			pool = foe.field.duplicate()
		"any_character":
			pool = me.field + foe.field
		"ally_combatant":
			pool = me.units()
		"other_ally_combatant":
			pool = me.units()
		"enemy_combatant":
			pool = foe.units()
	var out: Array = []
	for u in pool:
		var unit: GameState.Unit = u
		if unit.uid == self_uid:
			continue
		if d.has("max_def") and unit.def() > int(d["max_def"]):
			continue
		if d.has("max_cost") and (unit.is_leader or int(unit.card().get("cost", 0)) > int(d["max_cost"])):
			continue
		out.append(unit.uid)
	return out


func play_target_spec(c: Dictionary):
	match String(c.get("type", "")):
		"tactic":
			return c.get("target", null)
		"character":
			return c.get("triggers", {}).get("on_play", {}).get("target", null)
		"equipment":
			return "equip"
	return null


func equip_targets(p: int, c: Dictionary) -> Array:
	var me: GameState.PlayerState = state.players[p]
	var out: Array = []
	if c.get("leader_ok", false):
		out.append(me.leader.uid)
	for u in me.field:
		out.append(u.uid)
	return out


## Bersagli validi per giocare la carta in mano (vuoto = nessun bersaglio richiesto o nessuno disponibile).
func targets_for_card(p: int, inst_id: String) -> Array:
	var c := CardDB.card(inst_id)
	var spec = play_target_spec(c)
	if spec == null:
		return []
	if typeof(spec) == TYPE_STRING and spec == "equip":
		return equip_targets(p, c)
	return valid_targets(p, spec)


func can_play(p: int, inst: Dictionary) -> bool:
	if decision_kind() != "main" or acting_player() != p:
		return false
	var c := CardDB.card(inst["id"])
	var ps: GameState.PlayerState = state.players[p]
	if int(c.get("cost", 0)) > ps.energy:
		return false
	match String(c.get("type", "")):
		"character":
			return ps.field.size() < GameState.MAX_FIELD
		"equipment":
			return not equip_targets(p, c).is_empty()
		"tactic":
			if c.get("speed", "main") != "main":
				return false
			if c.get("target", null) != null:
				return not valid_targets(p, c["target"]).is_empty()
			return true
	return false


func can_react_with(p: int, inst: Dictionary) -> bool:
	var c := CardDB.card(inst["id"])
	return c.get("type", "") == "tactic" and c.get("speed", "") == "reaction" and int(c.get("cost", 0)) <= state.players[p].energy


func technique_available(p: int, in_combat: bool) -> bool:
	var ps: GameState.PlayerState = state.players[p]
	var tech: Dictionary = CardDB.leader(ps.leader_id).get("technique", {})
	if tech.is_empty() or ps.technique_turn == state.turn or ps.energy < int(tech.get("cost", 0)):
		return false
	var timing := String(tech.get("timing", "main"))
	if in_combat and timing == "main":
		return false
	if not in_combat and timing == "combat":
		return false
	if tech.has("target") and valid_targets(p, tech["target"]).is_empty():
		return false
	return true


func has_reaction_options(p: int) -> bool:
	for inst in state.players[p].hand:
		if can_react_with(p, inst):
			return true
	return technique_available(p, true)


func can_attack(p: int, uid: int) -> bool:
	if decision_kind() != "main" or acting_player() != p:
		return false
	var u := state.find_unit(uid)
	return u != null and u.owner == p and not u.exhausted


# ------------------------------------------------------------------ mulligan

func _do_mulligan(p: int, uids: Array) -> bool:
	var ps: GameState.PlayerState = state.players[p]
	if ps.mulligan_done:
		return _fail("mulligan già fatto")
	var back: Array = []
	for uid in uids:
		var i := ps.find_in_hand(int(uid))
		if i < 0:
			return _fail("carta non in mano")
		back.append(i)
	back.sort()
	back.reverse()
	var returned: Array = []
	for i in back:
		returned.append(ps.hand[i])
		ps.hand.remove_at(i)
	ps.deck.append_array(returned)
	_shuffle(ps.deck)
	ps.mulligan_done = true
	emit({"t": "mulligan", "p": p, "n": returned.size()})
	draw_cards(p, returned.size())
	if state.players[0].mulligan_done and state.players[1].mulligan_done and not state.is_over():
		state.phase = "main"
		state.active = state.first_player
		state.turn = 1
		_start_turn(state.active)
	return true


# ------------------------------------------------------------------ turno

func _start_turn(p: int) -> void:
	var ps: GameState.PlayerState = state.players[p]
	ps.personal_turn += 1
	ps.energy_max = GameState.ENERGY_TABLE[mini(ps.personal_turn - 1, GameState.ENERGY_TABLE.size() - 1)]
	ps.energy = ps.energy_max
	for u in ps.units():
		var unit: GameState.Unit = u
		unit.mods = unit.mods.filter(func(m): return m["until"] != "next_turn")
		unit.exhausted = false
	emit({"t": "turn_start", "p": p, "turn": state.turn, "energy": ps.energy})
	if not (p == state.first_player and ps.personal_turn == 1):
		draw_cards(p, 1)


func _do_end_turn(p: int) -> bool:
	var ps: GameState.PlayerState = state.players[p]
	if ps.hand.size() > GameState.MAX_HAND:
		state.choices.append({"kind": "discard", "player": p, "n": ps.hand.size() - GameState.MAX_HAND, "then": "end_turn"})
		return true
	_finish_end_turn(p)
	return true


func _finish_end_turn(p: int) -> void:
	for pl in state.players:
		for u in pl.units():
			var unit: GameState.Unit = u
			unit.mods = unit.mods.filter(func(m): return m["until"] != "turn")
	state.players[p].next_attack_bonus = 0
	emit({"t": "turn_end", "p": p})
	state.active = state.opponent(p)
	state.turn += 1
	_start_turn(state.active)


func _do_discard(p: int, uids: Array) -> bool:
	var ch: Dictionary = state.choices[0]
	var ps: GameState.PlayerState = state.players[p]
	if uids.size() != int(ch["n"]):
		return _fail("numero di carte da scartare sbagliato")
	var idx: Array = []
	for uid in uids:
		var i := ps.find_in_hand(int(uid))
		if i < 0 or i in idx:
			return _fail("carta non valida")
		idx.append(i)
	idx.sort()
	idx.reverse()
	for i in idx:
		var inst: Dictionary = ps.hand[i]
		ps.hand.remove_at(i)
		ps.discard.append(inst)
		emit({"t": "discard", "p": p, "uid": inst["uid"], "id": inst["id"]})
	state.choices.pop_front()
	if ch.get("then", "") == "end_turn":
		_finish_end_turn(p)
	return true


func _do_scry(p: int, bottom: bool) -> bool:
	var ch: Dictionary = state.choices.pop_front()
	var ps: GameState.PlayerState = state.players[p]
	if not ps.deck.is_empty() and ps.deck[0]["uid"] == ch["uid"] and bottom:
		ps.deck.append(ps.deck.pop_front())
	emit({"t": "scry", "p": p, "bottom": bottom})
	_resume()
	return true


func _resume() -> void:
	if state.choices.is_empty() and not state.combat.is_empty() and state.combat["step"] == "reaction":
		_advance_reaction()


# ------------------------------------------------------------------ fase principale

func _do_play(p: int, uid: int, target: int, _mode: int) -> bool:
	var ps: GameState.PlayerState = state.players[p]
	if not state.combat.is_empty():
		return _fail("combattimento in corso")
	var i := ps.find_in_hand(uid)
	if i < 0:
		return _fail("carta non in mano")
	var inst: Dictionary = ps.hand[i]
	if not can_play(p, inst):
		return _fail("carta non giocabile ora")
	var c := CardDB.card(inst["id"])
	var spec = play_target_spec(c)
	var targets := targets_for_card(p, inst["id"])
	if spec != null:
		if not targets.is_empty() and not (target in targets):
			return _fail("bersaglio non valido")
		if targets.is_empty() and c["type"] != "character":
			return _fail("nessun bersaglio valido")
	ps.energy -= int(c.get("cost", 0))
	ps.hand.remove_at(i)
	ps.stats["cards_played"] += 1
	emit({"t": "play", "p": p, "uid": uid, "id": inst["id"], "printing": inst["printing"], "target": target})
	match String(c["type"]):
		"character":
			var u := GameState.Unit.new()
			u.uid = uid
			u.card_id = inst["id"]
			u.printing = inst["printing"]
			u.owner = p
			u.base_atk = int(c.get("atk", 0))
			u.base_def = int(c.get("def", 0))
			u.keywords = c.get("keywords", [])
			u.exhausted = not ("scatto" in u.keywords)
			u.entered_turn = state.turn
			ps.field.append(u)
			emit({"t": "summon", "p": p, "uid": uid, "id": inst["id"], "printing": inst["printing"]})
			var tr: Dictionary = c.get("triggers", {})
			if tr.has("on_play"):
				emit({"t": "trigger", "uid": uid, "trigger": "on_play", "id": inst["id"]})
				EffectManager.run(self, tr["on_play"].get("ops", []), p, {"self": uid, "target": target})
		"equipment":
			var holder := state.find_unit(target)
			if not holder.equip.is_empty():
				ps.discard.append(holder.equip)
				emit({"t": "unequip", "uid": holder.uid, "id": holder.equip["id"]})
			holder.equip = inst
			emit({"t": "equip", "p": p, "uid": holder.uid, "id": inst["id"], "printing": inst["printing"]})
		"tactic":
			EffectManager.run(self, c.get("ops", []), p, {"target": target})
			ps.discard.append(inst)
	check_end()
	return true


func _do_technique(p: int, target: int, mode: int) -> bool:
	var ps: GameState.PlayerState = state.players[p]
	var in_combat := not state.combat.is_empty()
	if in_combat and (state.combat["step"] != "reaction" or int(state.combat["priority"]) != p):
		return _fail("non puoi usare la tecnica ora")
	if not in_combat and (state.active != p):
		return _fail("non è il tuo turno")
	if not technique_available(p, in_combat):
		return _fail("tecnica non disponibile")
	var tech: Dictionary = CardDB.leader(ps.leader_id)["technique"]
	if tech.has("target") and not (target in valid_targets(p, tech["target"])):
		return _fail("bersaglio non valido")
	var ops: Array = tech.get("ops", [])
	if tech.has("modes"):
		var modes: Array = tech["modes"]
		mode = clampi(mode, 0, modes.size() - 1)
		ops = modes[mode].get("ops", [])
	ps.energy -= int(tech.get("cost", 0))
	ps.technique_turn = state.turn
	emit({"t": "technique", "p": p, "leader": ps.leader_id, "target": target, "mode": mode})
	if in_combat:
		state.combat["stack"].append({"player": p, "kind": "technique", "ops": ops, "target": target, "name": tech.get("name", "Tecnica")})
		state.combat["passes"] = 0
		state.combat["priority"] = state.opponent(p)
		_advance_reaction()
	else:
		EffectManager.run(self, ops, p, {"target": target})
		check_end()
	return true


# ------------------------------------------------------------------ combattimento

func _do_attack(p: int, attacker_uid: int, target_uid: int) -> bool:
	if not state.combat.is_empty():
		return _fail("combattimento in corso")
	var a := state.find_unit(attacker_uid)
	var t := state.find_unit(target_uid)
	if a == null or a.owner != p or a.exhausted:
		return _fail("attaccante non valido")
	if t == null or t.owner == p:
		return _fail("bersaglio non valido")
	var ps: GameState.PlayerState = state.players[p]
	a.exhausted = true
	ps.stats["attacks"] += 1
	var d := state.opponent(p)
	state.combat = {"attacker": a.uid, "attacker_owner": p, "target": t.uid, "original_target": t.uid, "defender": d,
		"intercepted": false, "blocks": [], "stack": [], "priority": d, "passes": 0, "cancelled": false, "step": "declare"}
	emit({"t": "attack", "p": p, "attacker": a.uid, "target": t.uid})
	if ps.next_attack_bonus > 0:
		a.mods.append({"atk": ps.next_attack_bonus, "def": 0, "until": "combat", "set_turn": state.turn})
		emit({"t": "buff", "uid": a.uid, "atk": ps.next_attack_bonus, "def": 0})
		ps.next_attack_bonus = 0
	_fire_card_trigger(a, "on_attack")
	if state.is_over():
		return true
	if interceptors(d).is_empty():
		_enter_block_step()
	else:
		state.combat["step"] = "intercept"
	return true


func interceptors(d: int) -> Array:
	var out: Array = []
	if state.combat.is_empty():
		return out
	for u in state.players[d].field:
		var unit: GameState.Unit = u
		if not unit.exhausted and unit.uid != int(state.combat["target"]):
			out.append(unit.uid)
	return out


func _do_intercept(p: int, uid: int) -> bool:
	if not (uid in interceptors(p)):
		return _fail("intercettore non valido")
	var u := state.find_unit(uid)
	u.exhausted = true
	state.combat["target"] = uid
	state.combat["intercepted"] = true
	state.players[p].stats["intercepts"] += 1
	emit({"t": "intercept", "p": p, "uid": uid, "original": state.combat["original_target"], "name": u.name()})
	_fire_card_trigger(u, "on_intercept")
	_fire_passive(p, "ally_intercept")
	_enter_block_step()
	return true


func _enter_block_step() -> void:
	if state.is_over():
		return
	var d := int(state.combat["defender"])
	if state.players[d].hand.is_empty():
		_enter_reaction_step()
	else:
		state.combat["step"] = "block"


func _do_block(p: int, uids: Array) -> bool:
	var ps: GameState.PlayerState = state.players[p]
	var idx: Array = []
	for uid in uids:
		var i := ps.find_in_hand(int(uid))
		if i < 0 or i in idx:
			return _fail("carta Block non valida")
		idx.append(i)
	idx.sort()
	idx.reverse()
	for i in idx:
		state.combat["blocks"].append(ps.hand[i])
		ps.hand.remove_at(i)
	ps.stats["blocks"] += idx.size()
	emit({"t": "block", "p": p, "count": idx.size()})
	_enter_reaction_step()
	return true


func _enter_reaction_step() -> void:
	state.combat["step"] = "reaction"
	state.combat["priority"] = state.combat["defender"]
	state.combat["passes"] = 0
	_advance_reaction()


## Chi non ha Reazioni giocabili passa da solo; due passaggi consecutivi chiudono la finestra.
func _advance_reaction() -> void:
	var guard := 0
	while not state.combat.is_empty() and state.combat["step"] == "reaction" and state.choices.is_empty() and not state.is_over():
		guard += 1
		if guard > 10:
			break
		if int(state.combat["passes"]) >= 2:
			_close_reaction_window()
			return
		var pr := int(state.combat["priority"])
		if has_reaction_options(pr):
			return
		state.combat["passes"] = int(state.combat["passes"]) + 1
		state.combat["priority"] = state.opponent(pr)


func _do_react(p: int, uid: int) -> bool:
	var ps: GameState.PlayerState = state.players[p]
	var i := ps.find_in_hand(uid)
	if i < 0:
		return _fail("carta non in mano")
	var inst: Dictionary = ps.hand[i]
	if not can_react_with(p, inst):
		return _fail("non è una Reazione giocabile")
	var c := CardDB.card(inst["id"])
	ps.energy -= int(c.get("cost", 0))
	ps.hand.remove_at(i)
	ps.stats["reactions"] += 1
	ps.stats["cards_played"] += 1
	state.combat["stack"].append({"player": p, "kind": "card", "inst": inst, "ops": c.get("ops", []), "target": -1, "name": c.get("name", "")})
	emit({"t": "reaction", "p": p, "uid": uid, "id": inst["id"], "printing": inst["printing"]})
	if p != state.active:
		_fire_passive(p, "reaction_opp_turn")
	state.combat["passes"] = 0
	state.combat["priority"] = state.opponent(p)
	_advance_reaction()
	return true


func _do_pass(p: int) -> void:
	emit({"t": "pass", "p": p})
	state.combat["passes"] = int(state.combat["passes"]) + 1
	state.combat["priority"] = state.opponent(p)
	_advance_reaction()


func _close_reaction_window() -> void:
	var cb: Dictionary = state.combat
	cb["step"] = "resolve"
	var d := int(cb["defender"])
	var block_total := 0
	var ids: Array = []
	for inst in cb["blocks"]:
		block_total += int(CardDB.card(inst["id"]).get("block", 0))
		ids.append(inst["id"])
	if not ids.is_empty():
		emit({"t": "reveal_blocks", "p": d, "ids": ids, "total": block_total})
	# Reazioni risolte in ordine LIFO
	var stack: Array = cb["stack"]
	while not stack.is_empty() and not state.is_over():
		var e: Dictionary = stack.pop_back()
		emit({"t": "resolve", "p": e["player"], "kind": e["kind"], "name": e["name"], "id": e.get("inst", {}).get("id", "")})
		EffectManager.run(self, e["ops"], int(e["player"]), {"target": int(e.get("target", -1))})
		if e["kind"] == "card":
			state.players[int(e["player"])].discard.append(e["inst"])
	if state.is_over():
		return
	var a := state.find_unit(int(cb["attacker"]))
	var t := state.find_unit(int(cb["target"]))
	if not cb["cancelled"] and a != null and t != null:
		var atk := a.atk()
		var def := t.def() + block_total
		var success := atk > def
		emit({"t": "clash", "attacker": a.uid, "target": t.uid, "atk": atk, "def": def, "block": block_total, "success": success})
		if success:
			if t.is_leader:
				_hit_leader(d)
			else:
				eliminate(t, a.owner)
				if not state.is_over():
					_fire_card_trigger(a, "on_eliminate_enemy")
					if not a.is_leader:
						_fire_passive(a.owner, "ally_kill_attacking")
		else:
			emit({"t": "survive", "uid": t.uid})
	_end_combat()


func _hit_leader(d: int) -> void:
	var ps: GameState.PlayerState = state.players[d]
	if ps.seals > 0:
		ps.seals -= 1
		ps.stats["seals_taken"] += 1
		emit({"t": "seal", "p": d, "left": ps.seals})
	else:
		ps.lost = true
		emit({"t": "leader_down", "p": d})
	check_end()


func _end_combat() -> void:
	var cb: Dictionary = state.combat
	if cb.is_empty():
		return
	var d := int(cb["defender"])
	for inst in cb["blocks"]:
		state.players[d].discard.append(inst)
	for pl in state.players:
		for u in pl.units():
			var unit: GameState.Unit = u
			unit.mods = unit.mods.filter(func(m): return m["until"] != "combat")
	state.combat = {}
	emit({"t": "combat_end"})
	check_end()


# ------------------------------------------------------------------ vittoria

func check_end() -> void:
	if state.is_over():
		return
	var l0: bool = state.players[0].lost
	var l1: bool = state.players[1].lost
	if not l0 and not l1:
		return
	if l0 and l1:
		state.winner = 2
	elif l0:
		state.winner = 1
	else:
		state.winner = 0
	state.phase = "game_over"
	state.combat = {}
	state.choices.clear()
	emit({"t": "game_over", "winner": state.winner})
