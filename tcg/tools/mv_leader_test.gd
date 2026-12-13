extends SceneTree
## Leader col mouse: lo zoom del Leader si chiude toccando fuori; il Leader attacca in ogni turno, non solo nel primo.
## xvfb-run -a godot --rendering-driver opengl3 -s tools/mv_leader_test.gd

func _init() -> void:
	_run.call_deferred()

func _click(pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = pos
	e.global_position = pos
	e.pressed = true
	root.push_input(e)
	await process_frame
	var u := e.duplicate()
	u.pressed = false
	root.push_input(u)
	await process_frame
	await process_frame

func _center(b, unit) -> Vector2:
	var v: Control = b._views.get(unit)
	return v.get_global_rect().get_center() if v != null else Vector2(-1, -1)

func _run() -> void:
	await process_frame
	Lang.apply("it")
	var fails: Array = []
	root.get_node("Profile").match_config = {"mv_deck": "A1", "mv_cpu_deck": "D1", "difficulty": "normal"}
	root.get_node("Profile").pd.data["settings"]["fast_mode"] = true
	change_scene_to_file(UIKit.SCENES["mv_battle"])
	await create_timer(1.0).timeout
	var b = current_scene
	b.ai.think_delay = 0.0
	var me = b.g.players[0].leader
	var zoom_checked := false
	var attacks := 0
	var powers := 0
	var tried_turns := {}
	for step in 600:
		await create_timer(0.05).timeout
		if not b.g.result.is_empty():
			break
		var r: Dictionary = b.req
		match r.get("kind"):
			"hand_pick":
				b._answer([] if String(b.req.get("key", "")) == "mulligan" else [b.req["options"][0]]); continue
			"mulligan":
				b._answer(false); continue
			"dp":
				b._answer("2E"); continue
			"guard":
				b._answer(null); continue
			"counter_choice":
				b._answer("COUNTER"); continue
			"power":
				powers += 1
				b._answer(true); continue
			"main":
				pass
			_:
				if r.has("kind") and r.get("kind") != "main":
					b._answer(null) if r.get("kind") in ["defend", "reaction"] else null
				continue
		if not zoom_checked and b.g.turn <= 2:
			await _click(_center(b, me))
			var opened: bool = b.big_ov.visible
			await _click(Vector2(b.W() * 0.6, b.H() * 0.45))
			if opened and b.big_ov.visible:
				fails.append("lo zoom del Leader non si chiude toccando fuori")
			if not opened:
				print("MVLEADER nota: il tocco sul Leader non apre lo zoom")
			# zoom grande dall'ispettore (colonna sinistra): si chiude toccando fuori, toccandolo o toccando il Leader
			for where in ["fuori", "zoom", "leader"]:
				var iv: Control = null
				for ch in b.viewer.get_children():
					if ch is MVCardView:
						iv = ch
				if iv == null:
					fails.append("ispettore vuoto"); break
				await _click(iv.get_global_rect().get_center())
				if not b.big_ov.visible:
					fails.append("toccando l'ispettore lo zoom non si apre"); break
				var pt: Vector2 = Vector2(b.W() * 0.85, b.H() * 0.45)
				if where == "zoom":
					pt = b.big_ov.get_global_rect().position + Vector2(300, 200)
				elif where == "leader":
					pt = _center(b, me)
				await _click(pt)
				print("MVLEADER zoom dopo tocco %s: aperto=%s" % [where, b.big_ov.visible])
				if b.big_ov.visible:
					fails.append("lo zoom non si chiude toccando " + where)
			# chiusura toccando lo zoom stesso
			await _click(_center(b, me))
			if b.big_ov.visible:
				await _click(b.big_ov.get_global_rect().get_center() + Vector2(0, 40))
				if b.big_ov.visible:
					fails.append("lo zoom del Leader non si chiude toccandolo")
			zoom_checked = true
		if b.g.turn > 2 and not tried_turns.has(b.g.turn) and me.ready:
			tried_turns[b.g.turn] = true
			# come al telefono: prima si guarda una carta della mano, poi si tocca il Leader
			if tried_turns.size() % 2 == 0 and not b.g.players[0].hand.is_empty():
				for cv in b.hand_box.get_children():
					if cv is MVCardView:
						await _click(cv.get_global_rect().get_center())
						break
			await _click(_center(b, me))
			if b.sel_attacker != me:
				fails.append("turno %d: il Leader non si seleziona per attaccare (pronto=%s, bersagli=%d, zoom=%s)" % [b.g.turn, me.ready, b.g.attack_targets(0, me).size(), b.big_ov.visible])
			else:
				var foe = b.g.players[1].leader
				var tgt = foe if foe in b.g.attack_targets(0, me) else b.g.attack_targets(0, me)[0]
				await _click(_center(b, tgt))
				await create_timer(0.3).timeout
				if me.ready:
					fails.append("turno %d: il tocco sul bersaglio non fa attaccare il Leader" % b.g.turn)
				else:
					attacks += 1
		if tried_turns.size() >= 4:
			break
		if b.req.get("kind") == "main":
			b._answer({"type": "end"})
	print("MVLEADER richieste «attivare l'abilità?»: %d (Champion %s)" % [powers, b.g.players[0].leader.cid()])
	print("MVLEADER attacchi riusciti: %d su %d turni" % [attacks, tried_turns.size()])
	for f in fails:
		print("MVLEADER FAIL ", f)
	print("MVLEADER OK" if fails.is_empty() else "MVLEADER KO")
	quit(0)
