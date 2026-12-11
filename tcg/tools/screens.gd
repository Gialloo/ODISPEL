extends SceneTree
## Schermate automatiche: godot --path . -s tools/screens.gd -- <cartella> <scena> [secondi] [azioni_auto]
## scena: menu, battle, collection, deck_builder, shop, pack_opening, profile, tutorial, settings
## Con "auto" nella battaglia il giocatore umano è guidato dall'IA (partita intera, una schermata ogni N passi).

var out := "/tmp/tcg_shots"
var scene_key := "menu"
var secs := 2.0
var auto := false
var a_seed := 7

var lang := ""  # lang=it / lang=en: lingua delle schermate

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: scene_key = a[1]
	if a.size() > 2: secs = float(a[2])
	auto = "auto" in a
	for x in a:
		if x in ["lang=it", "lang=en"]: lang = String(x).substr(5)
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	if lang != "": Lang.apply(lang)
	if scene_key == "battle":
		root.get_node("Profile").match_config = {"deck": DeckValidator.starter_deck("starter_razor"), "difficulty": "normal", "opponent": DeckValidator.starter_deck("starter_nyx")}
	if scene_key == "pack_opening":
		var pd = root.get_node("Profile").pd
		pd.data["credits"] += 500
		var rng := RandomNumberGenerator.new()
		rng.seed = int(a_seed)
		root.get_node("Profile").last_pack = pd.buy_pack(rng)
	change_scene_to_file(UIKit.SCENES[scene_key])
	await create_timer(secs).timeout
	await _shot("01_" + scene_key)
	if scene_key == "pack_opening":
		current_scene._open()
		await create_timer(1.2).timeout
		await _shot("02_pack_reveal")
		await create_timer(3.5).timeout
		await _shot("03_pack_summary")
	if scene_key == "deck_builder":
		current_scene._edit(DeckValidator.starter_deck("starter_nyx"))
		await create_timer(1.0).timeout
		await _shot("02_deck_editor")
	if scene_key == "collection":
		current_scene._show_detail("S01-008")
		await create_timer(1.0).timeout
		await _shot("02_collection_detail")
	if scene_key == "battle" and auto:
		var b = current_scene
		root.get_node("Profile").pd.data["settings"]["fast_mode"] = true
		var helper := AIPlayer.new(0, "normal", 11)
		var n := 0
		var k := 2
		var shot_kinds := {}
		while not b.eng.state.is_over() and n < 400:
			await process_frame
			if b.animating or b.eng.acting_player() != 0:
				continue
			if "main" in OS.get_cmdline_user_args() and b.eng.decision_kind() in ["block", "reaction", "intercept"] and not shot_kinds.has(b.eng.decision_kind()):
				shot_kinds[b.eng.decision_kind()] = true
				await create_timer(0.5).timeout
				await _shot("fase_" + b.eng.decision_kind())
			if "main" in OS.get_cmdline_user_args() and b.eng.decision_kind() == "main" and b.eng.state.players[0].hand.size() > 0 and b.target_mode == "" and k < 8:
				# schermate della mano nel proprio turno: normale, con carta ingrandita, con attacco scelto
				await _shot("%02d_main" % k)
				var h: Array = b.eng.state.players[0].hand
				var pick: Dictionary = h[0]
				for c in h:
					if CardDB.card(c["id"])["type"] == "character" and b.eng.can_play(0, c):
						pick = c
						break
				b._show_zoom(pick["printing"])
				b.sel_hand = pick["uid"]
				b.refresh()
				await _shot("%02d_main_sel" % k)
				b.sel_hand = -1
				for u in b.eng.state.players[0].units():
					if b.eng.can_attack(0, u.uid):
						b._on_unit_clicked(b.unit_views[u.uid])
						await _shot("%02d_main_att" % k)
						b._cancel_selection()
						break
				b.refresh()
				k += 1
			var act := helper.decide(b.eng)
			if not b.eng.apply(act):
				b.eng.apply(helper.fallback(b.eng))
			b.refresh()
			await b._play_events()
			b.refresh()
			n += 1
			if n % 10 == 0:
				print("passi ", n, " turno ", b.eng.state.turn)
			if n % 12 == 0 and not "main" in OS.get_cmdline_user_args():
				await _shot("%02d_battle" % k)
				k += 1
		await create_timer(2.5).timeout
		await _shot("99_results")
	quit()

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("schermata ", name)
