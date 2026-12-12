extends SceneTree
## Strumento interno (HANDOVER 03 §16, HANDOVER 11 fase C): una carta per rarità (C → MR), una Tecnica e un
## Equipaggiamento, una carta grande per controllare la leggibilità e la variante premium. Schermata reale.
## xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/mv_card_sheet.gd -- <file.png> [it|en] [old]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var out: String = a[0] if a.size() > 0 else "/tmp/mv_card_sheet.png"
	if a.size() > 1:
		Lang.apply(a[1])
	if a.size() > 2 and a[2] == "old":
		MVCardView.style_h11 = false
	if a.size() > 2 and a[2] in ["A", "B", "C"]:
		MVCardView.full_art_layout = a[2]
	MVCards.load_all()
	var root_c := Control.new()
	root_c.theme = UIKit.theme()
	root.add_child(root_c)
	root_c.size = Vector2(1280, 720)
	var bg := ColorRect.new()
	bg.color = MVTheme.OBSIDIAN
	bg.size = root_c.size
	root_c.add_child(bg)
	# una carta Personaggio per ogni rarità, in ordine
	var picks: Array = []
	for r in ["C", "UC", "R", "SR", "SSR", "UR", "MR"]:
		for id in MVCards.cards:
			var c: Dictionary = MVCards.cards[id]
			if String(c.get("rarity", "")) == r and String(c.get("type", "")) == "CH":
				picks.append(c)
				break
	var x := 16.0
	for c in picks:
		var v := MVCardView.new().setup_card(c, Vector2(140, 196))
		v.position = Vector2(x, 24)
		root_c.add_child(v)
		_lbl(root_c, String(c["rarity"]), Vector2(x, 226), 140)
		x += 152
	# Tecnica, Equipaggiamento e variante premium, sotto
	var tc: Dictionary = {}
	var eq: Dictionary = {}
	for id in MVCards.cards:
		var c: Dictionary = MVCards.cards[id]
		if tc.is_empty() and String(c.get("type", "")) == "TC" and String(c.get("rarity", "")) == "R":
			tc = c
		if eq.is_empty() and String(c.get("type", "")) == "EQ" and String(c.get("rarity", "")) == "UC":
			eq = c
	var row2 := [[tc, false, "Tecnica R"], [eq, false, "Equip. UC"], [picks[3], true, "Variante premium"]]
	x = 16.0
	for it in row2:
		var v := MVCardView.new()
		v.variant = it[1]
		v.setup_card(it[0], Vector2(140, 196))
		v.position = Vector2(x, 270)
		root_c.add_child(v)
		_lbl(root_c, it[2], Vector2(x, 472), 140)
		x += 152
	# carta grande: leggibilità del testo
	var big := MVCardView.new().setup_card(picks[4], Vector2(300, 420))
	big.position = Vector2(500, 270)
	root_c.add_child(big)
	_lbl(root_c, "Ingrandita (300×420)", Vector2(500, 696), 300)
	for i in 30:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out)
	print("SHEET ", out)
	quit()


func _lbl(p: Control, t: String, at: Vector2, w: float) -> void:
	var l := UIKit.label(t, 14, MVTheme.SILVER_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	l.position = at
	l.size = Vector2(w, 20)
	p.add_child(l)
