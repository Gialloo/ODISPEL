extends SceneTree
## Tastiera/controller: nella battaglia il cursore raggiunge una carta della mano con le frecce,
## Invio la seleziona; nella Collezione Esc torna al menu. Schermata del cursore.
## xvfb-run -a godot --rendering-driver opengl3 -s tools/mv_pad_test.gd -- <png>

func _init() -> void:
	_run.call_deferred(OS.get_cmdline_user_args())

func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	root.push_input(e)
	var u := e.duplicate()
	u.pressed = false
	root.push_input(u)
	await process_frame
	await process_frame

func _run(a: Array) -> void:
	await process_frame
	Lang.apply("it")
	var fails: Array = []
	root.get_node("Profile").match_config = {"mv_deck": "A1", "mv_cpu_deck": "D1", "difficulty": "normal"}
	root.get_node("Profile").pd.data["settings"]["fast_mode"] = true
	change_scene_to_file(UIKit.SCENES["mv_battle"])
	await create_timer(1.0).timeout
	var b = current_scene
	b.ai.think_delay = 0.0
	# mulligan e DP con Invio sul pulsante a fuoco
	var reached := false
	for step in 120:
		await create_timer(0.05).timeout
		var r: Dictionary = b.req
		if r.get("kind") == "hand_pick":
			b._answer([] if String(r.get("key", "")) == "mulligan" else [r["options"][0]])
			continue
		if r.get("kind") == "mulligan":
			b._answer(false)
			continue
		if r.get("kind") == "dp":
			b._answer("2E")
			continue
		if r.get("kind") != "main":
			continue
		if b.g.players[0].hand.filter(func(c): return b.g.can_play(0, c)).is_empty():
			b.g.players[0].bonus_energy += 5  # solo per il test: serve una carta giocabile in mano
			b._dirty = true
			continue
		var fo := root.get_viewport().gui_get_focus_owner()
		if fo is MVCardView and fo.inst != null and b.g.can_play(0, fo.inst):
			reached = true
			break
		# in mano scorre a destra (poi a sinistra), altrove scende verso la mano
		var in_hand: bool = fo is MVCardView and fo.inst != null and b.g.players[0].hand.has(fo.inst)
		await _key((KEY_RIGHT if step % 20 < 10 else KEY_LEFT) if in_hand else (KEY_DOWN if step % 3 != 2 else KEY_LEFT))
	if not root.get_node("PadNav").active:
		fails.append("PadNav non attivo")
	if not reached and b.g.players[0].hand.filter(func(c): return b.g.can_play(0, c)).is_empty():
		print("MVPAD SKIP: nessuna carta giocabile in questa mano (scenario, non errore)")
	elif not reached:
		var fz := root.get_viewport().gui_get_focus_owner()
		fails.append("cursore non arrivato sulla mano: " + str(fz) + " " + (str(fz.get_path()) + " parent=" + str(fz.get_parent()) if fz else "") + " inhand=" + str(fz is MVCardView and b.g.players[0].hand.has(fz.inst)) + " playable=" + str(b.g.players[0].hand.filter(func(c): return b.g.can_play(0, c)).size()) + " kind=" + str(b.req.get("kind")))
	else:
		await _key(KEY_ENTER)
		await create_timer(0.3).timeout
		var fo2 := root.get_viewport().gui_get_focus_owner()
		if b.sel_card == null and b.big_ov.visible == false:
			fails.append("Invio sulla carta non ha fatto nulla: field=%d hand=%d" % [b.g.players[0].field.size(), b.g.players[0].hand.size()])
		if not (fo2 is MVCardView):
			fails.append("il cursore si è perso dopo Invio")
		root.get_viewport().get_texture().get_image().save_png(a[0] if a.size() > 0 else "/tmp/pad.png")
	# Collezione: Esc torna al menu
	change_scene_to_file(UIKit.SCENES["mv_collection"])
	await create_timer(0.8).timeout
	await _key(KEY_ESCAPE)
	await create_timer(0.8).timeout
	if current_scene == null or not current_scene.scene_file_path.contains("main_menu"):
		fails.append("Esc nella Collezione non torna al menu: " + (current_scene.scene_file_path if current_scene else "null"))
	print("MVPAD ", "OK" if fails.is_empty() else "FAIL ", fails)
	quit(0 if fails.is_empty() else 1)
