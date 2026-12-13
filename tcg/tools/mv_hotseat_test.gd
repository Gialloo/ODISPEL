extends SceneTree
## Closed Alpha M3: una partita Hotseat intera, guidata dall'IA per entrambi i giocatori.
## Verifica: il tavolo si gira verso chi deve scegliere, la tenda copre lo schermo a ogni passaggio,
## la mano mostrata è sempre e solo quella del giocatore in basso, la partita finisce con un risultato.
## xvfb-run -a godot --rendering-driver opengl3 -s tools/mv_hotseat_test.gd -- <cartella> [mazzo1] [mazzo2]

var out := "/tmp/mv_hotseat"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred(a)

func _run(a: Array) -> void:
	await process_frame
	Lang.apply("it")
	root.get_node("Profile").match_config = {"mv_deck": a[1] if a.size() > 1 else "A1", "mv_cpu_deck": a[2] if a.size() > 2 else "D2", "difficulty": "normal", "mv_hotseat": true}
	root.get_node("Profile").pd.data["settings"]["fast_mode"] = true

	change_scene_to_file(UIKit.SCENES["mv_battle"])
	await create_timer(1.0).timeout
	var b = current_scene
	var driver := MVAI.new("ADAPTIVE")
	var n := 0
	var curtains := 0
	var fails: Array = []
	var shot_c := false
	var last_viewer := -1
	var seen := false
	var t0 := Time.get_ticks_msec()
	while b.g.result.is_empty() and n < 6000 and Time.get_ticks_msec() - t0 < 240000:
		await process_frame
		n += 1
		if b._curtain != null:
			curtains += 1
			seen = true
			if b._hand_visible_cards() > 0 and b._curtain.visible == false:
				fails.append("mano visibile sotto la tenda")
			if not shot_c:
				shot_c = true
				await create_timer(0.3).timeout
				await _shot("01_tenda")
			b._hide_curtain()
			continue
		var r: Dictionary = b.req
		if r.is_empty():
			if n % 300 == 0:
				print("WAIT turn=", b.g.turn, " active=", b.g.active, " HUMAN=", b.HUMAN, " p0=", b.agents[0].pending.get("kind", ""), " p1=", b.agents[1].pending.get("kind", ""))
			continue
		var p: int = b.HUMAN
		var g = b.g
		if last_viewer != -1 and p != last_viewer:
			if not seen:
				fails.append("cambio giocatore senza tenda")
			seen = false
		last_viewer = p
		# la mano mostrata deve essere quella di chi sta in basso
		for cv in b.hand_box.get_children():
			if cv.inst != null and not (cv.inst in g.players[p].hand):
				fails.append("in mano una carta che non è del giocatore %d" % (p + 1))
				break
		match String(r["kind"]):
			"hand_pick": b._answer([] if String(r.get("key", "")) == "mulligan" else [r["options"][0]])
			"mulligan": b._answer(driver.want_mulligan(g, p))
			"dp": b._answer(driver.choose_dp(g, p))
			"main":
				if g.turn == 6 and p == 1:
					await create_timer(0.3).timeout
					await _shot("02_giocatore2_turno6")
				# risposte come quelle della UI: si gioca un Personaggio, si attacca, si chiude il turno
				b._answer(_main_choice(driver, g, p))
			"targets": b._answer(driver.choose_targets(g, p, r["key"], r["options"], r["n"]))
			"redirect": b._answer(driver.choose_redirect(g, p, g.combat, r["options"], r.get("forced", false)) if g.combat != null else driver.mirror_sigil(g, r["target"], r["options"]))
			"defend": b._answer(driver.defender_response(g, p, r["combat"], r["options"]))
			"order_top": b._answer(driver.order_top(g, p, r["cards"]))
			"bottom_top": b._answer(driver.bottom_top(g, p, r["card"]))
			"yes_no", "power": b._answer(true)
			"guard": b._answer(null)
			"counter_choice": b._answer("COUNTER")
	await create_timer(1.2).timeout
	await _shot("99_risultato")
	if b.g.result.is_empty():
		fails.append("partita non finita: req=%s curtain=%s turn=%d active=%d combat=%s" % [str(b.req.get("kind", "")), str(b._curtain != null), b.g.turn, b.g.active, str(b.g.combat != null)])
	print("MVHOTSEAT result=", b.g.result, " turns=", b.g.turn, " frames=", n, " curtain_frames=", curtains, " fails=", fails.size())
	for f in fails.slice(0, 5):
		print("  FAIL ", f)
	print("MVHOTSEAT OK" if fails.is_empty() else "MVHOTSEAT FAIL")
	quit(0 if fails.is_empty() else 1)

func _main_choice(driver, g, p: int) -> Dictionary:
	if g.players[p].field.size() < 5:
		for inst in g.players[p].hand:
			if String(inst.card["type"]) == "CH" and g.can_play(p, inst):
				return {"type": "play", "card": inst}
	var best: Array = driver.best_attack(g, p)
	if not best.is_empty():
		return {"type": "attack", "attacker": best[1], "target": best[2]}
	return {"type": "end"}

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
