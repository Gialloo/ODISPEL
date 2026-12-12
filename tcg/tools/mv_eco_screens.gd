extends SceneTree
## Schermate di negozio, apertura del Booster, Collezione, Deck Builder e «Gioca» (Multiverse).
## Uso: xvfb-run -a godot --rendering-driver opengl3 -s tools/mv_eco_screens.gd -- <cartella> [it|en]

var out := "/tmp/S"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	call_deferred("_run")


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _wait(8)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("MVECOSHOT ", name)


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 1:
		Lang.apply(a[1])
	root.size = Vector2i(1280, 720)
	var pd = UIKit.profile().pd
	var backup = pd.data.get("mv", null)
	pd.data["mv"] = {}
	MVEconomy.buy_structure("X1")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	MVEconomy.buy_booster("standard", rng)
	MVEconomy.state()["coll"]["E0-001"] = 5
	MVEconomy.save_deck({"name": "Redirect mio", "leader": "E0-L03", "cards": MVCards.deck("X1")["cards"].duplicate()})
	change_scene_to_file(UIKit.SCENES["mv_shop"])
	await _wait(4)
	await _shot("01_shop")
	var shop = current_scene
	shop._open("premium")
	await _wait(2)
	await _shot("02_booster_closed")
	for ch in shop.overlay.get_children():
		if ch is Control and ch.get_child_count() >= 2 and ch.get_child(0) is MVCardView:
			var it_cv: MVCardView = ch.get_child(0)
			ch.get_child(1).pressed.emit()
	await _wait(30)
	await _shot("03_booster_open")
	change_scene_to_file(UIKit.SCENES["mv_collection"])
	await _wait(4)
	current_scene._set_f("sel", "E0-001")
	await _shot("04_collection")
	current_scene.search.text = "fortify"
	current_scene._on_search("fortify")
	await create_timer(0.4).timeout
	await _shot("04b_collection_search")
	change_scene_to_file(UIKit.SCENES["mv_deck_builder"])
	await _wait(4)
	await _shot("05_deck_builder")
	change_scene_to_file(UIKit.SCENES["menu"])
	await _wait(4)
	await create_timer(0.5).timeout
	await _shot("06a_logo_reveal")
	await create_timer(3.5).timeout
	await _shot("06_menu")
	current_scene._open_play()
	current_scene._pick_custom(0)
	await _shot("07_play")
	MVSeasonData.on_match("win", {"seals": 5, "destroyed": 6})
	MVSeasonData.on_match("win", {"seals": 5, "destroyed": 6})
	change_scene_to_file(UIKit.SCENES["mv_season"])
	await _wait(4)
	await _shot("08_season")
	change_scene_to_file(UIKit.SCENES["mv_leaders"])
	await _wait(4)
	await _shot("09_leaders")
	change_scene_to_file(UIKit.SCENES["settings"])
	await _wait(4)
	await _shot("10_settings")
	change_scene_to_file(UIKit.SCENES["mv_tutorial"])
	await _wait(4)
	for i in 6:   # tutorial del Multiverse, una schermata per pagina
		current_scene.page = i
		current_scene._show()
		await _wait(3)
		await _shot("11_tutorial_%d" % (i + 1))
	if backup == null:
		pd.data.erase("mv")
	else:
		pd.data["mv"] = backup
	pd.save()
	quit()
