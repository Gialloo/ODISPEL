extends SceneTree
## Vetrina delle illustrazioni: carte normali, Full Art e Champion con l'arte vera, in una schermata.
## xvfb-run -a godot --rendering-driver opengl3 -s tools/mv_art_gallery.gd -- <out.png> E0-001,E0-002,...

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var out: String = a[0] if a.size() > 0 else "/tmp/mv_art.png"
	var ids: Array = (a[1] if a.size() > 1 else "E0-001,E0-002,E0-003,E0-004").split(",")
	root.size = Vector2i(1800, 1000)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.08)
	bg.size = Vector2(1800, 1000)
	root.add_child(bg)
	var x := 20.0
	var y := 20.0
	var sz := Vector2(250, 350)
	var leader := MVGame.Leader.new()
	leader.card_data = MVCards.leader("E0-L01")
	leader.seals = int(leader.card_data.get("seals", 5))
	var lv := MVCardView.new()
	lv.setup_unit(null, leader, sz)
	lv.position = Vector2(x, y)
	root.add_child(lv)
	x += sz.x + 16
	var n := 0
	for id in ids:
		for full in [false, true]:
			var v := MVCardView.new()
			v.setup_card(MVCards.card(String(id)), sz)
			v.variant = full
			v.position = Vector2(x, y)
			root.add_child(v)
			x += sz.x + 16
			if x + sz.x > 1800:
				x = 20.0
				y += sz.y + 20
		n += 1
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("MVART saved ", out)
	quit()
