extends SceneTree
## Schermate di ogni pagina a più dimensioni di finestra (telefono, tablet, PC) per trovare pagine «rotte».
## xvfb-run -a godot --rendering-driver opengl3 -s tools/page_shots.gd -- <cartella> <WxH> [pagine...]

func _init() -> void:
	_run.call_deferred(OS.get_cmdline_user_args())

func _run(a: Array) -> void:
	var out: String = a[0]
	var wh: PackedStringArray = String(a[1]).split("x")
	DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
	await create_timer(0.3).timeout
	Lang.apply("it")
	DirAccess.make_dir_recursive_absolute(out)
	var pages: Array = a.slice(2) if a.size() > 2 else ["main_menu", "settings", "mv_online", "mv_shop", "mv_collection", "mv_deck_builder", "mv_season", "mv_leaders", "mv_story"]
	for pg in pages:
		if not UIKit.SCENES.has(pg):
			print("PAGESHOT manca ", pg); continue
		change_scene_to_file(UIKit.SCENES[pg])
		await create_timer(1.2).timeout
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s_%s.png" % [out, pg, a[1]])
		# controlli che escono dallo schermo
		var vis := root.get_visible_rect()
		var bad: Array = []
		_walk(current_scene, vis, bad)
		print("PAGESHOT %s %s vis=%s fuori=%d %s" % [pg, a[1], vis.size, bad.size(), str(bad.slice(0, 4))])
	quit()

func _walk(n: Node, vis: Rect2, bad: Array) -> void:
	for ch in n.get_children():
		if ch is Control and (ch as Control).is_visible_in_tree():
			var r := (ch as Control).get_global_rect()
			if r.size.x > 4 and (r.end.x > vis.end.x + 2 or r.end.y > vis.end.y + 2 or r.position.x < -2) and not (ch is ScrollContainer):
				bad.append("%s %s" % [ch.name, r])
			if not (ch is ScrollContainer):
				_walk(ch, vis, bad)
		elif not (ch is Control):
			_walk(ch, vis, bad)
