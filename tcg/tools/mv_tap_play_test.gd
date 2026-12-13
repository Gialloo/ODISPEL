extends SceneTree
## Giocare le carte dalla mano col solo tocco/click (senza trascinare): due tocchi su un Personaggio lo mettono in campo.
## xvfb-run -a godot --rendering-driver opengl3 -s tools/mv_tap_play_test.gd -- [mouse|touch]

var mode := "mouse"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: mode = a[0]
	_run.call_deferred()

func _tap(pos: Vector2) -> void:
	var e: InputEvent
	if mode == "touch":
		e = InputEventScreenTouch.new(); e.index = 0
	else:
		e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.global_position = pos
	e.position = pos
	e.pressed = true
	if mode == "touch":
		Input.parse_input_event(e)   # come un telefono vero: Godot crea anche il mouse emulato
		for i in 3: await process_frame
		var d := InputEventScreenDrag.new(); d.index = 0; d.position = pos + Vector2(4, 3); d.relative = Vector2(4, 3)
		Input.parse_input_event(d)
		for i in 3: await process_frame
		var u2 := e.duplicate(); u2.pressed = false; u2.position = pos + Vector2(4, 3)
		Input.parse_input_event(u2)
		for i in 6: await process_frame
		return
	root.push_input(e)
	for i in 3: await process_frame
	var u := e.duplicate(); u.pressed = false
	root.push_input(u)
	for i in 6: await process_frame

func _run() -> void:
	await process_frame
	Lang.apply("it")
	root.get_node("Profile").match_config = {"mv_deck": "A1", "mv_cpu_deck": "D1", "difficulty": "normal"}
	root.get_node("Profile").pd.data["settings"]["fast_mode"] = true
	change_scene_to_file(UIKit.SCENES["mv_battle"])
	await create_timer(1.0).timeout
	var b = current_scene
	b.ai.think_delay = 0.0
	var played := 0
	var tries := 0
	var attacks := 0
	for step in 1500:
		await create_timer(0.05).timeout
		var k = b.req.get("kind", "")
		match k:
			"hand_pick":
				b._answer([] if String(b.req.get("key", "")) == "mulligan" else [b.req["options"][0]]); continue
			"mulligan": b._answer(false); continue
			"dp": b._answer("2E"); continue
			"guard": b._answer(null)
			"counter_choice": b._answer("COUNTER"); continue
			"power": b._answer(false); continue
			"defend", "reaction": b._answer(null); continue
		if k == "main" and b._curtain == null and played >= 2 and attacks < 2:
			var me = b.g.players[0].leader
			var att = null
			for u in b.g.players[0].field:
				if u.ready and not b.g.attack_targets(0, u).is_empty(): att = u
			if att == null and me.ready and not b.g.attack_targets(0, me).is_empty(): att = me
			if att == null or not b._views.has(att):
				b._answer({"type": "end"}); continue
			await _tap(b._views[att].get_global_rect().get_center())
			var tg = b.g.attack_targets(0, att)[0]
			print("attack sel=", b.sel_attacker == att)
			if b._views.has(tg): await _tap(b._views[tg].get_global_rect().get_center())
			for i in 30: await process_frame
			print("attack done=", not att.ready)
			if not att.ready: attacks += 1
			continue
		if k == "main" and b._curtain == null and tries < 40 and played < 2:
			var target = null
			for c in b.hand_box.get_children():
				if c is MVCardView and String(c.card.get("type","")) == "CH" and b.g.can_play(0, c.inst):
					target = c; break
			if target == null:
				b._answer({"type": "end"}); continue
			tries += 1
			var n0: int = b.g.players[0].field.size()
			var inst = target.inst
			await _tap(target.get_global_rect().get_center())
			print("after tap1 sel=", b.sel_card == inst)
			var again = null
			for c in b.hand_box.get_children():
				if c is MVCardView and c.inst == inst: again = c
			if again == null:
				print("card gone after first tap"); continue
			await _tap(again.get_global_rect().get_center())
			for i in 20: await process_frame
			var n1: int = b.g.players[0].field.size()
			print("tap-play field ", n0, "->", n1)
			if n1 > n0: played += 1
		elif k != "main" and k != "" and b.has_method("_auto_answer_for_test"):
			pass
		if not b.g.result.is_empty() or attacks >= 2: break
	print("MVTAPPLAY ", mode, " played=", played, " attacks=", attacks, (" OK" if played >= 2 and attacks >= 2 else " FAIL"))
	quit()
