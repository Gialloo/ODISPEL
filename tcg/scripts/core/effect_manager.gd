class_name EffectManager
extends RefCounted
## Esegue gli effetti strutturati delle carte. Una sola logica per tutte le carte:
## ogni effetto è una lista di op (buff, draw, energy, exhaust, ready, destroy, bounce,
## scry, cancel_attack, discard_random, next_attack) applicate a un selettore.


## ctx: {target: uid, self: uid, equipped: uid}
static func run(eng, ops: Array, controller: int, ctx: Dictionary) -> void:
	var s: GameState = eng.state
	for o in ops:
		if s.is_over():
			return
		var op: Dictionary = o
		match String(op.get("op", "")):
			"buff":
				for u in _select(eng, op.get("to", "target"), controller, ctx):
					var m := {"atk": int(op.get("atk", 0)), "def": int(op.get("def", 0)), "until": String(op.get("until", "turn")), "set_turn": s.turn}
					u.mods.append(m)
					eng.emit({"t": "buff", "uid": u.uid, "atk": m["atk"], "def": m["def"]})
			"draw":
				eng.draw_cards(controller, int(op.get("n", 1)))
			"energy":
				var ps: GameState.PlayerState = s.players[controller]
				var before := ps.energy
				ps.energy = mini(ps.energy_max, ps.energy + int(op.get("n", 1)))
				eng.emit({"t": "energy", "p": controller, "value": ps.energy, "gain": ps.energy - before})
			"exhaust":
				for u in _select(eng, op.get("to", "target"), controller, ctx):
					u.exhausted = true
					eng.emit({"t": "exhaust", "uid": u.uid})
			"ready":
				for u in _select(eng, op.get("to", "target"), controller, ctx):
					u.exhausted = false
					eng.emit({"t": "ready", "uid": u.uid})
			"destroy":
				for u in _select(eng, op.get("to", "target"), controller, ctx):
					if not u.is_leader:
						eng.eliminate(u, controller)
			"bounce":
				for u in _select(eng, op.get("to", "target"), controller, ctx):
					if not u.is_leader:
						eng.bounce(u)
			"scry":
				eng.queue_scry(controller)
			"cancel_attack":
				if not s.combat.is_empty():
					s.combat["cancelled"] = true
					eng.emit({"t": "cancel_attack"})
			"discard_random":
				var victim := s.opponent(controller) if op.get("who", "opponent") == "opponent" else controller
				var vp: GameState.PlayerState = s.players[victim]
				if vp.hand.size() > 0:
					var i := s.rng.randi_range(0, vp.hand.size() - 1)
					var inst: Dictionary = vp.hand[i]
					vp.hand.remove_at(i)
					vp.discard.append(inst)
					eng.emit({"t": "discard", "p": victim, "uid": inst["uid"], "id": inst["id"]})
			"next_attack":
				var ps2: GameState.PlayerState = s.players[controller]
				ps2.next_attack_bonus += int(op.get("atk", 0))
				eng.emit({"t": "next_attack", "p": controller, "atk": ps2.next_attack_bonus})


static func _select(eng, sel: String, controller: int, ctx: Dictionary) -> Array:
	var s: GameState = eng.state
	var out: Array = []
	match sel:
		"target":
			var u = s.find_unit(int(ctx.get("target", -1)))
			if u != null:
				out.append(u)
		"self":
			var u2 = s.find_unit(int(ctx.get("self", -1)))
			if u2 != null:
				out.append(u2)
		"equipped":
			var u3 = s.find_unit(int(ctx.get("equipped", -1)))
			if u3 != null:
				out.append(u3)
		"own_leader":
			out.append(s.players[controller].leader)
		"all_allies":
			out.append_array(s.players[controller].field)
		"all_enemies":
			out.append_array(s.players[s.opponent(controller)].field)
		"my_fighter", "foe_fighter":
			if not s.combat.is_empty():
				var mine := controller == int(s.combat["attacker_owner"])
				if sel == "foe_fighter":
					mine = not mine
				var uid: int = s.combat["attacker"] if mine else s.combat["target"]
				var u4 = s.find_unit(uid)
				if u4 != null:
					out.append(u4)
	return out
