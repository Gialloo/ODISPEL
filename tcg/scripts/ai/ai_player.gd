class_name AIPlayer
extends RefCounted
## IA a tre difficoltà. Usa solo informazioni pubbliche: della mano avversaria e dei Block
## coperti conosce soltanto il numero di carte, mai il contenuto.

const AVG_BLOCK := 1.15   # valore medio di Block del Set 01 (stima pubblica)

var p := 1
var difficulty := "normal"   # easy, normal, hard
var rng := RandomNumberGenerator.new()


func _init(player: int = 1, diff: String = "normal", seed_value: int = 0) -> void:
	p = player
	difficulty = diff
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()


## Decide una sola azione valida per il punto in cui si trova la partita.
func decide(eng: RulesEngine) -> Dictionary:
	match eng.decision_kind():
		"mulligan":
			return {"type": "mulligan", "p": p, "uids": _mulligan(eng)}
		"scry":
			return {"type": "scry", "p": p, "bottom": _scry_bottom(eng)}
		"discard":
			return {"type": "discard", "p": p, "uids": _discard(eng)}
		"intercept":
			var who := _intercept(eng)
			return {"type": "no_intercept", "p": p} if who < 0 else {"type": "intercept", "p": p, "uid": who}
		"block":
			return {"type": "block", "p": p, "uids": _blocks(eng)}
		"reaction":
			return _reaction(eng)
		"main":
			return _main(eng)
	return {"type": "pass", "p": p}


## Azione sicura se quella scelta non è valida (non deve mai bloccare la partita).
func fallback(eng: RulesEngine) -> Dictionary:
	match eng.decision_kind():
		"mulligan":
			return {"type": "mulligan", "p": p, "uids": []}
		"scry":
			return {"type": "scry", "p": p, "bottom": false}
		"discard":
			var ch: Dictionary = eng.state.choices[0]
			var hand: Array = me(eng).hand
			var uids: Array = []
			for i in int(ch["n"]):
				uids.append(hand[i]["uid"])
			return {"type": "discard", "p": p, "uids": uids}
		"intercept":
			return {"type": "no_intercept", "p": p}
		"block":
			return {"type": "block", "p": p, "uids": []}
		"reaction":
			return {"type": "pass", "p": p}
	return {"type": "end_turn", "p": p}


func me(eng: RulesEngine) -> GameState.PlayerState:
	return eng.state.players[p]


func foe(eng: RulesEngine) -> GameState.PlayerState:
	return eng.state.players[1 - p]


static func unit_value(u: GameState.Unit) -> float:
	if u.is_leader:
		return 100.0
	return u.atk() + u.def() * 0.7 + float(u.card().get("cost", 0)) * 0.5


static func card_score(c: Dictionary) -> float:
	var s := float(c.get("cost", 0)) + float(c.get("block", 0)) * 0.6
	if c.get("type", "") == "character":
		s += 1.5
	return s


# ------------------------------------------------------------------ inizio partita

func _mulligan(eng: RulesEngine) -> Array:
	if difficulty == "easy":
		return []
	var out: Array = []
	var cheap := 0
	for inst in me(eng).hand:
		var c := CardDB.card(inst["id"])
		if c["type"] == "character" and int(c["cost"]) <= 2:
			cheap += 1
	var kept_big := 0
	for inst in me(eng).hand:
		var c := CardDB.card(inst["id"])
		var cost := int(c["cost"])
		if cost >= 4:
			if kept_big >= 1 or cheap == 0:
				out.append(inst["uid"])
			else:
				kept_big += 1
		elif difficulty == "hard" and cheap == 0 and c["type"] != "character" and cost >= 2:
			out.append(inst["uid"])
	return out


func _scry_bottom(eng: RulesEngine) -> bool:
	if difficulty == "easy":
		return false
	var ch: Dictionary = eng.state.choices[0]
	var c := CardDB.card(ch["id"])
	var ps := me(eng)
	var reach := mini(ps.energy_max + 1, 6)
	if int(c.get("cost", 0)) > reach + 1:
		return true
	if c["type"] == "character" and ps.field.size() >= 3 and difficulty == "hard":
		return true
	return false


func _discard(eng: RulesEngine) -> Array:
	var ch: Dictionary = eng.state.choices[0]
	var hand: Array = me(eng).hand.duplicate()
	hand.sort_custom(func(a, b): return card_score(CardDB.card(a["id"])) < card_score(CardDB.card(b["id"])))
	var out: Array = []
	for i in int(ch["n"]):
		out.append(hand[i]["uid"])
	return out


# ------------------------------------------------------------------ difesa

func _expected_foe_blocks(eng: RulesEngine, for_leader: bool) -> float:
	var n := foe(eng).hand.size()
	match difficulty:
		"easy":
			return 0.0
		"normal":
			return AVG_BLOCK if (for_leader and n >= 2) else 0.0
	var k := mini(n, 2 if for_leader else 1)
	return k * AVG_BLOCK


func _intercept(eng: RulesEngine) -> int:
	var cb: Dictionary = eng.state.combat
	var a := eng.state.find_unit(int(cb["attacker"]))
	var t := eng.state.find_unit(int(cb["target"]))
	var cands := eng.interceptors(p)
	if a == null or t == null or cands.is_empty():
		return -1
	var atk := a.atk()
	var my_block_pot := _block_potential(eng)
	if t.is_leader:
		var hurts := atk > t.def() + (my_block_pot if difficulty != "easy" else 0)
		if not hurts and difficulty != "easy":
			# il Block basta, ma meglio intercettare con chi sopravvive gratis
			var best_free := _best_survivor(eng, cands, atk)
			return best_free if difficulty == "hard" else -1
		if difficulty == "easy":
			return cands[rng.randi_range(0, cands.size() - 1)] if rng.randf() < 0.5 and atk > t.def() else -1
		var surv := _best_survivor(eng, cands, atk)
		if surv >= 0:
			return surv
		if me(eng).seals <= 1 or (difficulty == "hard" and me(eng).seals <= 2 and atk > t.def() + my_block_pot):
			return _cheapest(eng, cands)
		return -1
	# attacco a un Personaggio: intercetta solo se l'intercettore sopravvive e il bersaglio vale di più
	if difficulty == "easy":
		return -1
	if atk > t.def():
		var s2 := _best_survivor(eng, cands, atk)
		if s2 >= 0 and unit_value(eng.state.find_unit(s2)) <= unit_value(t) + 2:
			return s2
	return -1


func _best_survivor(eng: RulesEngine, cands: Array, atk: int) -> int:
	var best := -1
	var best_v := 9999.0
	for uid in cands:
		var u := eng.state.find_unit(uid)
		var d := u.def() + _intercept_bonus(u)
		if d >= atk and unit_value(u) < best_v:
			best_v = unit_value(u)
			best = uid
	return best


func _intercept_bonus(u: GameState.Unit) -> int:
	var tr: Dictionary = u.card().get("triggers", {}).get("on_intercept", {})
	var b := 0
	for o in tr.get("ops", []):
		if o.get("op", "") == "buff":
			b += int(o.get("def", 0))
	return b


func _cheapest(eng: RulesEngine, cands: Array) -> int:
	var best := -1
	var best_v := 9999.0
	for uid in cands:
		var v := unit_value(eng.state.find_unit(uid))
		if v < best_v:
			best_v = v
			best = uid
	return best


func _block_potential(eng: RulesEngine) -> int:
	var tot := 0
	for inst in me(eng).hand:
		tot += int(CardDB.card(inst["id"]).get("block", 0))
	return tot


func _defensive_reaction_power(eng: RulesEngine) -> int:
	var ps := me(eng)
	var best := 0
	for inst in ps.hand:
		var c := CardDB.card(inst["id"])
		if c.get("speed", "") == "reaction" and int(c["cost"]) <= ps.energy:
			best = maxi(best, _def_value_of_ops(c.get("ops", [])))
	return best


func _def_value_of_ops(ops: Array) -> int:
	var v := 0
	for o in ops:
		if o.get("op", "") == "cancel_attack":
			return 99
		if o.get("op", "") == "buff":
			if o.get("to", "") == "my_fighter":
				v += int(o.get("def", 0))
			elif o.get("to", "") == "foe_fighter":
				v -= int(o.get("atk", 0))
	return v


func _blocks(eng: RulesEngine) -> Array:
	var cb: Dictionary = eng.state.combat
	var a := eng.state.find_unit(int(cb["attacker"]))
	var t := eng.state.find_unit(int(cb["target"]))
	if a == null or t == null:
		return []
	var need := a.atk() - t.def()   # servono Block >= need per sopravvivere
	var lethal := t.is_leader and me(eng).seals == 0
	if difficulty == "easy":
		return _pick_blocks(eng, need) if lethal and need > 0 else []
	if difficulty == "hard" and need >= 0 and foe(eng).energy >= 1 and t.is_leader:
		need += 1   # margine contro una Reazione d'attacco
	if need <= 0:
		return []
	var react := _defensive_reaction_power(eng)
	if react >= 99 and not lethal:
		return []   # ho un annullamento: lo userò nella finestra Reazioni
	need = maxi(need - react, 0) if difficulty == "hard" else need
	if need <= 0:
		return []
	var picked := _pick_blocks(eng, need)
	var total := 0
	for uid in picked:
		total += int(CardDB.card(_hand_id(eng, uid)).get("block", 0))
	if total < need:
		return picked if lethal else []
	if t.is_leader:
		return picked if (picked.size() <= 2 or me(eng).seals <= 1) else []
	# Personaggio: vale la pena solo se costa poche carte
	if picked.size() == 1 and unit_value(t) >= 5.0:
		return picked
	return []


func _hand_id(eng: RulesEngine, uid: int) -> String:
	for inst in me(eng).hand:
		if inst["uid"] == uid:
			return inst["id"]
	return ""


## Sceglie le carte meno preziose che raggiungono il valore di Block richiesto.
func _pick_blocks(eng: RulesEngine, need: int) -> Array:
	var hand: Array = me(eng).hand.duplicate()
	hand = hand.filter(func(i): return int(CardDB.card(i["id"]).get("block", 0)) > 0)
	hand.sort_custom(func(x, y):
		var cx := CardDB.card(x["id"])
		var cy := CardDB.card(y["id"])
		return (card_score(cx) - float(cx["block"]) * 2.0) < (card_score(cy) - float(cy["block"]) * 2.0))
	var out: Array = []
	var tot := 0
	for inst in hand:
		if tot >= need:
			break
		out.append(inst["uid"])
		tot += int(CardDB.card(inst["id"])["block"])
	return out


# ------------------------------------------------------------------ reazioni

## Stima ATK e DEF finali con le voci già in pila (i Block avversari coperti sono stimati).
func _project(eng: RulesEngine) -> Dictionary:
	var cb: Dictionary = eng.state.combat
	var a := eng.state.find_unit(int(cb["attacker"]))
	var t := eng.state.find_unit(int(cb["target"]))
	var atk := a.atk() if a != null else 0
	var def := t.def() if t != null else 0
	var cancelled := false
	var att_owner := int(cb["attacker_owner"])
	for e in cb["stack"]:
		var q := int(e["player"])
		for o in e["ops"]:
			if o.get("op", "") == "cancel_attack":
				cancelled = true
			elif o.get("op", "") == "buff":
				var to := String(o.get("to", ""))
				var hits_attacker := (to == "my_fighter" and q == att_owner) or (to == "foe_fighter" and q != att_owner)
				if to == "target":
					hits_attacker = int(e.get("target", -1)) == int(cb["attacker"])
				if hits_attacker:
					atk += int(o.get("atk", 0))
				else:
					def += int(o.get("def", 0))
	var blocks := 0.0
	if p == int(cb["defender"]):
		for inst in cb["blocks"]:
			blocks += int(CardDB.card(inst["id"]).get("block", 0))
	else:
		blocks = cb["blocks"].size() * (AVG_BLOCK if difficulty != "easy" else 0.5)
	return {"atk": maxi(atk, 0), "def": def + blocks, "cancelled": cancelled, "leader": t != null and t.is_leader, "target": t}


func _reaction(eng: RulesEngine) -> Dictionary:
	var cb: Dictionary = eng.state.combat
	var pr := _project(eng)
	if pr["cancelled"] or pr["target"] == null:
		return {"type": "pass", "p": p}
	var defending := p == int(cb["defender"])
	var success: bool = float(pr["atk"]) > float(pr["def"])
	var ps := me(eng)
	var options: Array = []   # [{action, delta, cost}]
	for inst in ps.hand:
		if eng.can_react_with(p, inst):
			var c := CardDB.card(inst["id"])
			options.append({"action": {"type": "react", "p": p, "uid": inst["uid"]}, "ops": c.get("ops", []), "cost": int(c["cost"]), "draw": _has_draw(c.get("ops", []))})
	if eng.technique_available(p, true):
		var tech: Dictionary = CardDB.leader(ps.leader_id)["technique"]
		if tech.has("modes"):
			for i in tech["modes"].size():
				options.append({"action": {"type": "technique", "p": p, "mode": i}, "ops": tech["modes"][i]["ops"], "cost": int(tech["cost"]), "draw": false})
		elif tech.has("target"):
			var tt := eng.valid_targets(p, tech["target"])
			var my_uid := int(cb["target"]) if defending else int(cb["attacker"])
			if my_uid in tt:
				var ops2: Array = []
				for o in tech["ops"]:
					var o2: Dictionary = o.duplicate()
					if o2.get("to", "") == "target":
						o2["to"] = "my_fighter"
					ops2.append(o2)
				options.append({"action": {"type": "technique", "p": p, "target": my_uid}, "ops": ops2, "cost": int(tech["cost"]), "draw": false})
	if options.is_empty():
		return {"type": "pass", "p": p}
	var t: GameState.Unit = pr["target"]
	var stakes_high: bool = pr["leader"] or unit_value(t) >= 6.0
	if difficulty == "easy" and rng.randf() < 0.6:
		return {"type": "pass", "p": p}
	options.sort_custom(func(x, y): return int(x["cost"]) < int(y["cost"]))
	if defending and success and (stakes_high or difficulty == "hard"):
		for o in options:
			var gain := _def_value_of_ops(o["ops"])
			if gain >= 99 or float(pr["atk"]) <= float(pr["def"]) + gain:
				return o["action"]
		if pr["leader"] and ps.seals == 0:
			return options[0]["action"]
	if not defending and not success:
		var foe_block_risk := 0.0 if difficulty == "easy" else (0.5 if difficulty == "normal" else 1.0)
		for o in options:
			var g := _atk_value_of_ops(o["ops"])
			if g > 0 and float(pr["atk"]) + g > float(pr["def"]) + foe_block_risk and (stakes_high or unit_value(t) >= 4.0):
				return o["action"]
	# carte che pescano: usale se avanza Energia e la mano è corta
	if difficulty != "easy" and ps.hand.size() <= 3:
		for o in options:
			if o["draw"] and int(o["cost"]) <= ps.energy - (0 if eng.state.active != p else 2):
				return o["action"]
	return {"type": "pass", "p": p}


func _atk_value_of_ops(ops: Array) -> int:
	var v := 0
	for o in ops:
		if o.get("op", "") == "buff":
			if o.get("to", "") == "my_fighter":
				v += int(o.get("atk", 0))
			elif o.get("to", "") == "foe_fighter":
				v -= int(o.get("def", 0))
	return v


func _has_draw(ops: Array) -> bool:
	for o in ops:
		if o.get("op", "") == "draw":
			return true
	return false


# ------------------------------------------------------------------ fase principale

func _main(eng: RulesEngine) -> Dictionary:
	var ps := me(eng)
	var reserve := _reserve(eng)
	# 1. Personaggi
	var play := _choose_character(eng, ps.energy - reserve)
	if not play.is_empty():
		return play
	# 2. Tattiche utili prima degli attacchi
	var tac := _choose_tactic(eng, ps.energy - reserve, true)
	if not tac.is_empty():
		return tac
	# 3. Equipaggiamenti
	var eq := _choose_equipment(eng, ps.energy - reserve)
	if not eq.is_empty():
		return eq
	# 4. Tecnica in fase principale
	var tech := _choose_main_technique(eng, ps.energy - reserve)
	if not tech.is_empty():
		return tech
	# 5. Attacchi
	var atk := _choose_attack(eng)
	if not atk.is_empty():
		return atk
	# 6. Tattiche difensive di fine turno
	var tac2 := _choose_tactic(eng, ps.energy - reserve, false)
	if not tac2.is_empty():
		return tac2
	return {"type": "end_turn", "p": p}


func _reserve(eng: RulesEngine) -> int:
	if difficulty != "hard":
		return 0
	var ps := me(eng)
	if ps.field.size() < 2:
		return 0
	var cheapest := 99
	for inst in ps.hand:
		var c := CardDB.card(inst["id"])
		if c.get("speed", "") == "reaction":
			cheapest = mini(cheapest, int(c["cost"]))
	return 0 if cheapest == 99 else mini(cheapest, 2)


func _choose_character(eng: RulesEngine, budget: int) -> Dictionary:
	var ps := me(eng)
	if ps.field.size() >= GameState.MAX_FIELD:
		return {}
	var best: Dictionary = {}
	var best_s := -1.0
	for inst in ps.hand:
		var c := CardDB.card(inst["id"])
		if c["type"] != "character" or int(c["cost"]) > budget or not eng.can_play(p, inst):
			continue
		var s := float(c["atk"]) + float(c["def"]) * 0.8 + float(c["cost"]) * 0.6
		if difficulty == "easy":
			s = rng.randf()
		if s > best_s:
			best_s = s
			best = inst
	if best.is_empty():
		return {}
	var targets := eng.targets_for_card(p, best["id"])
	return {"type": "play", "p": p, "uid": best["uid"], "target": _pick_effect_target(eng, CardDB.card(best["id"]), targets)}


func _pick_effect_target(eng: RulesEngine, c: Dictionary, targets: Array) -> int:
	if targets.is_empty():
		return -1
	var spec = eng.play_target_spec(c)
	var d := CardDB.normalize_target(spec) if typeof(spec) != TYPE_STRING or spec != "equip" else {"who": "ally_combatant"}
	var enemy := String(d.get("who", "")).begins_with("enemy")
	var best := int(targets[0])
	var best_v := -9999.0
	for uid in targets:
		var u := eng.state.find_unit(uid)
		var v := float(u.atk()) if not u.is_leader else 4.0
		if enemy:
			v = unit_value(u) + (3.0 if not u.exhausted else 0.0)
		elif not u.exhausted:
			v += 3.0
		if v > best_v:
			best_v = v
			best = uid
	return best


func _choose_equipment(eng: RulesEngine, budget: int) -> Dictionary:
	var ps := me(eng)
	for inst in ps.hand:
		var c := CardDB.card(inst["id"])
		if c["type"] != "equipment" or int(c["cost"]) > budget or not eng.can_play(p, inst):
			continue
		var best := -1
		var best_v := -1.0
		for uid in eng.equip_targets(p, c):
			var u := eng.state.find_unit(uid)
			if not u.equip.is_empty():
				continue
			var v := float(u.atk()) + (2.0 if not u.exhausted else 0.0) + (1.0 if u.is_leader else 0.0)
			if v > best_v:
				best_v = v
				best = uid
		if best >= 0:
			return {"type": "play", "p": p, "uid": inst["uid"], "target": best}
	return {}


func _choose_tactic(eng: RulesEngine, budget: int, before_attacks: bool) -> Dictionary:
	var ps := me(eng)
	var fo := foe(eng)
	for inst in ps.hand:
		var c := CardDB.card(inst["id"])
		if c["type"] != "tactic" or c.get("speed", "main") != "main" or int(c["cost"]) > budget or not eng.can_play(p, inst):
			continue
		var ops: Array = c.get("ops", [])
		var first := String(ops[0].get("op", "")) if not ops.is_empty() else ""
		var targets := eng.targets_for_card(p, inst["id"])
		var act := {"type": "play", "p": p, "uid": inst["uid"], "target": -1}
		if before_attacks:
			match first:
				"destroy":
					act["target"] = _pick_effect_target(eng, c, targets)
					return act
				"exhaust":
					var ready_foes := targets.filter(func(uid): return not eng.state.find_unit(uid).exhausted)
					if not ready_foes.is_empty() and _ready_attackers(eng).size() > 0:
						act["target"] = _pick_effect_target(eng, c, ready_foes)
						return act
				"draw":
					if ps.hand.size() <= 4:
						return act
				"discard_random":
					if fo.hand.size() >= 2 and difficulty != "easy":
						return act
				"ready":
					var tired: Array = targets.filter(func(uid): return eng.state.find_unit(uid).exhausted)
					if not tired.is_empty():
						act["target"] = _pick_effect_target(eng, c, tired)
						return act
				"buff":
					var atk_gain := int(ops[0].get("atk", 0))
					if atk_gain > 0 and _ready_attackers(eng).size() >= (2 if ops[0].get("to", "") == "all_allies" else 1):
						var rdy: Array = targets.filter(func(uid): return not eng.state.find_unit(uid).exhausted)
						if ops[0].get("to", "") == "all_allies" or not rdy.is_empty():
							if not rdy.is_empty():
								act["target"] = _pick_effect_target(eng, c, rdy)
							return act
		else:
			if first == "buff" and int(ops[0].get("def", 0)) > 0 and String(ops[0].get("until", "")) == "next_turn":
				if ops[0].get("to", "") == "all_allies" and ps.field.size() < 2:
					continue
				act["target"] = _pick_effect_target(eng, c, targets) if not targets.is_empty() else -1
				return act
			if first == "draw" and difficulty != "easy":
				return act
	return {}


func _ready_attackers(eng: RulesEngine) -> Array:
	var out: Array = []
	for u in me(eng).units():
		if not u.exhausted:
			out.append(u)
	return out


func _choose_main_technique(eng: RulesEngine, budget: int) -> Dictionary:
	var ps := me(eng)
	var tech: Dictionary = CardDB.leader(ps.leader_id).get("technique", {})
	if tech.get("timing", "") != "main" or int(tech.get("cost", 0)) > budget or not eng.technique_available(p, false):
		return {}
	# Razor: +2 ATK al prossimo attacco, se cambia l'esito di un attacco al Leader
	for o in tech.get("ops", []):
		if o.get("op", "") == "next_attack" and ps.next_attack_bonus == 0:
			var fl := foe(eng).leader
			for u in _ready_attackers(eng):
				var need := float(fl.def()) + _expected_foe_blocks(eng, true)
				if float(u.atk()) <= need and float(u.atk() + int(o.get("atk", 0))) > need:
					return {"type": "technique", "p": p}
			if difficulty == "easy" and _ready_attackers(eng).size() > 0:
				return {"type": "technique", "p": p}
	return {}


func _choose_attack(eng: RulesEngine) -> Dictionary:
	var attackers := _ready_attackers(eng)
	if attackers.is_empty():
		return {}
	var fo := foe(eng)
	var fl := fo.leader
	var keep_back := _keep_back(eng)
	var best := {}
	var best_s := 0.0
	for u in attackers:
		if u.uid == keep_back:
			continue
		var atk := float(u.atk())
		# bersagli: Personaggi avversari
		for e in fo.field:
			var need := float(e.def()) + (_expected_foe_blocks(eng, false) * 0.5)
			if atk > need:
				var s := unit_value(e) + (4.0 if not e.exhausted else 1.0)
				if not u.is_leader:
					s -= unit_value(u) * 0.1
				if s > best_s:
					best_s = s
					best = {"type": "attack", "p": p, "attacker": u.uid, "target": e.uid}
		# Leader avversario
		var need_l := float(fl.def()) + _expected_foe_blocks(eng, true)
		var ready_def := 0
		for e in fo.field:
			if not e.exhausted:
				ready_def += 1
		var sl := 0.0
		if atk > need_l:
			sl = 8.0 + (3 - fo.seals) * 4.0
			if ready_def > 0:
				sl -= 3.0   # probabile intercettazione
		elif atk > float(fl.def()):
			sl = 3.5    # obbliga a usare Block
		else:
			sl = 1.0 if u.is_leader or difficulty == "easy" else 0.0   # solo il Leader attacca per pressione: i Personaggi restano pronti a intercettare
		if difficulty == "easy":
			sl += rng.randf() * 3.0
		if sl > best_s:
			best_s = sl
			best = {"type": "attack", "p": p, "attacker": u.uid, "target": fl.uid}
	return best


## Difficile: tiene indietro un difensore se il Leader è in pericolo.
func _keep_back(eng: RulesEngine) -> int:
	if difficulty != "hard":
		return -1
	var ps := me(eng)
	if ps.seals > 1:
		return -1
	var threat := 0
	for e in foe(eng).units():
		if e.atk() > ps.leader.def():
			threat += 1
	if threat == 0:
		return -1
	var best := -1
	var best_d := -1
	for u in ps.field:
		if not u.exhausted and u.def() > best_d:
			best_d = u.def()
			best = u.uid
	return best
