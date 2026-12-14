extends SceneTree
## Multiverse battle, played to the end by an AI driving the human side; screenshots of each kind
## of decision. xvfb-run -a godot --rendering-driver opengl3 -s tools/mv_screens.gd -- <folder> [deck] [cpu_deck]

var out := "/tmp/mv_shots"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred(a)

func _run(a: Array) -> void:
	await process_frame
	if a.size() > 3: Lang.apply(a[3])  # lingua: it / en
	root.get_node("Profile").match_config = {"mv_deck": a[1] if a.size() > 1 else "A2", "mv_cpu_deck": a[2] if a.size() > 2 else "X1", "difficulty": "normal"}
	root.get_node("Profile").pd.data["settings"]["fast_mode"] = true
	root.get_node("Profile").pd.data["settings"]["classic_table"] = OS.get_environment("MV_CLASSIC") == "1"   # tavolo classico o arena
	change_scene_to_file(UIKit.SCENES["mv_battle"])
	await create_timer(1.0).timeout
	var b = current_scene
	b.ai.think_delay = 0.02
	var driver := MVAI.new("ADAPTIVE")
	_watch(b)
	var shots := {}
	var n := 0
	var errors := 0
	while b.g.result.is_empty() and n < 3000:
		await process_frame
		n += 1
		var r: Dictionary = b.req
		if r.is_empty():
			if n % 600 == 0:
				print("MVSCREENS in attesa: turno ", b.g.turn, " attivo ", b.g.active)
			continue
		var k := String(r["kind"])
		var tag := k
		if k == "main" and b.g.turn >= 5:
			tag = "main_mid"
		if not shots.has(tag) or (k == "main" and b.g.turn in [7, 11] and not shots.has("main_t%d" % b.g.turn)):
			if k == "main" and b.g.turn in [7, 11]:
				shots["main_t%d" % b.g.turn] = true
			shots[tag] = true
			await create_timer(0.3).timeout
			await _shot("%02d_%s_t%d" % [shots.size(), tag, b.g.turn])
		var g = b.g
		match k:
			"hand_pick": b._answer([] if String(r.get("key", "")) == "mulligan" else [r["options"][0]])
			"mulligan": b._answer(driver.want_mulligan(g, 0))
			"dp": b._answer(driver.choose_dp(g, 0))
			"main":
				if b.g.turn >= 5 and not shots.has("select"):
					# show an attacker selection once
					for u in g.players[0].field + [g.players[0].leader]:
						if not g.attack_targets(0, u).is_empty():
							b.sel_attacker = u
							b._dirty = true
							await create_timer(0.3).timeout
							var tg = g.attack_targets(0, u)[0]
							if b._views.has(tg):
								b.arrow.snap = b._views[tg].get_global_rect().get_center()
								b.arrow.col = b._views[tg].highlight
							await create_timer(0.1).timeout
							shots["select"] = true
							await _shot("%02d_attack_select_t%d" % [shots.size(), g.turn])
							b._clear_sel()
							break
				if b.g.turn >= 3 and not shots.has("card_select"):
					# una carta scelta in mano: ingrandita, costo sulle gemme, dettaglio a sinistra
					for inst in g.players[0].hand:
						if g.can_play(0, inst):
							b.sel_card = inst
							b._set_detail(null, inst.card)
							b._dirty = true
							await create_timer(0.3).timeout
							shots["card_select"] = true
							await _shot("%02d_card_select_t%d" % [shots.size(), g.turn])
							b._clear_sel()
							b._hide_big()
							break
				if b.g.turn >= 3 and not shots.has("drag_play"):
					# prova del trascinamento: un Personaggio giocabile dalla mano al tavolo, con eventi veri del mouse
					for cv in b.hand_box.get_children():
						if cv.inst != null and String(cv.inst.card["type"]) == "CH" and g.can_play(0, cv.inst) and g.players[0].field.size() < 5:
							var n0: int = g.players[0].hand.size()
							var p0: Vector2 = cv.get_global_transform() * Vector2(22, cv.size.y * 0.4)
							var ev := InputEventMouseButton.new()
							ev.button_index = MOUSE_BUTTON_LEFT
							ev.pressed = true
							ev.position = p0
							ev.global_position = p0
							root.push_input(ev)
							await process_frame
							var tgt: Vector2 = b._board_rect.get_center() + Vector2(0, b._board_rect.size.y * 0.25)
							for i in 8:
								var mv := InputEventMouseMotion.new()
								mv.position = p0.lerp(tgt, (i + 1) / 8.0)
								mv.global_position = mv.position
								mv.button_mask = MOUSE_BUTTON_MASK_LEFT
								root.push_input(mv)
								await process_frame
							await create_timer(0.2).timeout
							shots["drag_play"] = true
							await _shot("%02d_drag_t%d" % [shots.size(), g.turn])
							var up := InputEventMouseButton.new()
							up.button_index = MOUSE_BUTTON_LEFT
							up.pressed = false
							up.position = tgt
							up.global_position = tgt
							root.push_input(up)
							await create_timer(0.5).timeout
							print("MVDRAG hand ", n0, " -> ", g.players[0].hand.size(), " field ", g.players[0].field.size())
							break
				if b.g.turn >= 7 and not shots.has("zoom_unit") and not g.players[1].field.is_empty():
					b._set_detail(g.players[1].field[0], null)
					await create_timer(0.3).timeout
					shots["zoom_unit"] = true
					await _shot("%02d_zoom_unit_t%d" % [shots.size(), g.turn])
					# zoom grande con le parole chiave a gettone; si apre la spiegazione della prima
					b._show_big()
					await create_timer(0.3).timeout
					var chips: Array = b.big_ov.find_children("*", "Button", true, false)
					if not chips.is_empty():
						(chips[0] as Button).pressed.emit()
						await create_timer(0.2).timeout
					shots["zoom_big"] = true
					await _shot("%02d_zoom_big_t%d" % [shots.size(), g.turn])
					b._hide_big()
				b.req = {}
				var did: bool = await driver._one_action(g, 0)
				if b.req.is_empty():
					b.req = r
				b._answer({"type": "noop"} if did else {"type": "end"})
			"targets": b._answer(driver.choose_targets(g, 0, r["key"], r["options"], r["n"]))
			"redirect": b._answer(driver.choose_redirect(g, 0, g.combat, r["options"], r.get("forced", false)) if g.combat != null else driver.mirror_sigil(g, r["target"], r["options"]))
			"defend": b._answer(driver.defender_response(g, 0, r["combat"], r["options"]))
			"guard": b._answer(driver.choose_guard(g, 0, g.combat, r["options"], r["need"]))
			"order_top": b._answer(driver.order_top(g, 0, r["cards"]))
			"bottom_top": b._answer(driver.bottom_top(g, 0, r["card"]))
			"yes_no": b._answer(true)
			"power": b._answer(true)   # richieste rimaste senza risposta: la prova si fermava
			"counter_choice": b._answer("COUNTER")
			"card_pick": b._answer(r["cards"][0] if not (r["cards"] as Array).is_empty() else null)
			_:
				if n % 200 == 0:
					print("MVSCREENS richiesta senza risposta: ", k, " ", r.get("key", ""))
	await create_timer(1.2).timeout
	await _shot("99_result")
	print("MVSCREENS result=", b.g.result, " turns=", b.g.turn, " frames=", n)
	quit(0)

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])


## Cane da guardia: alcune richieste (abilità del Champion, contrattacco) arrivano mentre il ciclo qui sopra
## aspetta la mossa dell'IA, e nessuno risponde: la prova si fermava. Se una resta ferma, risponde lui.
func _watch(b) -> void:
	var last := ""
	while is_instance_valid(b) and b.g.result.is_empty():
		await create_timer(1.0).timeout
		if not is_instance_valid(b):
			return
		var k := String(b.req.get("kind", ""))
		if k != "" and k == last and k in ["power", "counter_choice", "yes_no"]:
			print("MVSCREENS guardia: rispondo a ", k)
			b._answer("COUNTER" if k == "counter_choice" else true)
			k = ""
		last = k
