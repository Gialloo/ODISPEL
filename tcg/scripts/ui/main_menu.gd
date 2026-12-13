extends Control
## Menu principale e preparazione della partita (Leader, mazzo, difficoltà).

var play_panel: Control
var sel_leader := ""
var sel_deck := -1
var sel_diff := "normal"
var sel_mv_deck := ""
var sel_hotseat := false      # Closed Alpha M3: due giocatori sullo stesso dispositivo
var sel_p2_deck := "X1"        # mazzo del Giocatore 2 in Hotseat
var sel_custom := -1            # mazzo del giocatore scelto in «Gioca» (-1 = mazzo di prova)


static var _splash_done := false   # il reveal del logo si vede una volta per avvio


## Menu principale cinematico (Art Bible §9): arena viva dietro, logo in alto, Leader in vetrina al centro,
## DUEL sempre evidente, il resto ai lati. Il vecchio menu a griglia è nella storia git (commit 7a26dca).
func _ready() -> void:
	theme = UIKit.theme()
	sel_diff = UIKit.profile().settings().get("default_difficulty", "normal")
	MVCardView.apply_palette()
	var vs := get_viewport_rect().size
	var arena := MVArenaBG.new()
	arena.cycle = true
	add_child(arena)
	if vs.x < 900.0:
		_build_mobile_menu(vs)
		UIKit.music("play", "menu")
		if not _splash_done:
			_splash_done = true
			var st_mobile: Dictionary = UIKit.profile().pd.data["settings"]
			var first_mobile := not bool(st_mobile.get("mv_logo_seen", false))
			st_mobile["mv_logo_seen"] = true
			UIKit.profile().pd.save()
			MVLogo.splash(self, first_mobile)
		return
	var logo := MVLogo.new()
	logo.size = Vector2(520, 176)
	logo.position = Vector2(vs.x * 0.5 - 260, 6)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	var sub := UIKit.label("TACTICAL CARD BATTLES  ·  EXPANSION 0", 14, Color("C4CBD5"), HORIZONTAL_ALIGNMENT_CENTER)
	sub.size = Vector2(vs.x, 20)
	sub.position = Vector2(0, 204)
	add_child(sub)
	var cr := MVEconomy.wallet_bar()   # GOLD, GEMS, SHARDS (Art Bible §10): sostituiscono i crediti del Digital TCG 1.x
	cr.position = Vector2(vs.x - 384, 12)
	add_child(cr)
	_showcase(vs)
	UIKit.music("play", "menu")
	var oy := maxf(0.0, (vs.y - 720.0) * 0.5)   # schermi più alti (4:3): il blocco centrale si sposta verso il centro
	var duel := UIKit.premium_button(tr("DUEL"), _open_play, Vector2(340, 84), 36, UIKit.GOLD, true)
	duel.add_theme_font_override("font", UIKit.font("display"))
	UIKit.select_style(duel, Color("E8C77E"), 18)
	duel.add_theme_color_override("font_color", Color.WHITE)
	duel.set_meta("pulse", true)
	duel.position = Vector2(vs.x * 0.5 - 170, vs.y - 120 - oy * 0.3)
	add_child(duel)
	# QoL: «Gioca ancora» con l'ultimo mazzo e «Partita veloce» con due mazzi a caso, senza passare dalla scelta
	var last: Dictionary = UIKit.profile().pd.data["settings"].get("mv_last", {})
	var qb := HBoxContainer.new()
	qb.add_theme_constant_override("separation", 10)
	if not last.is_empty():
		qb.add_child(UIKit.button(tr("Play again"), _play_again, Vector2(165, 44), 17))
	qb.add_child(UIKit.button(tr("Quick match"), _quick_match, Vector2(165, 44), 17))
	add_child(qb)
	qb.position = Vector2(vs.x * 0.5 - qb.get_combined_minimum_size().x * 0.5, duel.position.y - 54)
	var pulse := duel.create_tween().set_loops()
	duel.pivot_offset = Vector2(170, 42)
	pulse.tween_property(duel, "scale", Vector2(1.04, 1.04), 0.9).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(duel, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE)
	var left := _menu_panel(tr("PLAY AND BUILD"), UIKit.ACCENT, [
		["Online", "mv_online", Color("3FD0E0")], ["Collection", "mv_collection", Color("8E7BFF")],
		["Deck Builder", "mv_deck_builder", Color("5CA8FF")], ["Shop", "mv_shop", Color("E8C77E")], ["Season", "mv_season", Color("FFB347")], ["Challenges & Arena", "mv_modes", Color("B98CFF")]])
	left.position = Vector2(28, 196 + oy * 0.6)
	add_child(left)
	var right := _menu_panel(tr("EXPLORE"), Color("FF7A8A"), [
		["Story", "mv_story", Color("FF7A8A")], ["Leaders", "mv_leaders", Color("E8C77E")], ["Profile", "profile", Color("5FD49A")],
		["Tutorial", "tutorial", Color("9BE15D")], ["Settings", "settings", Color("AEB9C6")], ["Exit", "", Color("FF5C5C")]])
	right.position = Vector2(vs.x - 28 - 290, 196 + oy * 0.6)
	add_child(right)
	if not UIKit.profile().pd.data["tutorial"].get("done", false):
		var tip := UIKit.label("Prima partita? Apri il Tutorial: 8 pagine e una partita guidata.", 16, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		tip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tip.offset_top = -32
		add_child(tip)
	if not _splash_done:
		_splash_done = true
		var st: Dictionary = UIKit.profile().pd.data["settings"]
		var first := not bool(st.get("mv_logo_seen", false))
		st["mv_logo_seen"] = true
		UIKit.profile().pd.save()
		MVLogo.splash(self, first)


## Layout verticale per telefono e finestre strette: niente pannelli laterali tagliati o pulsanti fuori schermo.
func _build_mobile_menu(vs: Vector2) -> void:
	MVCards.load_all()
	var sc := ScrollContainer.new()
	sc.position = Vector2(10, 8)
	sc.size = Vector2(vs.x - 20, vs.y - 16)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	sc.add_child(content)
	var logo_holder := CenterContainer.new()
	logo_holder.custom_minimum_size = Vector2(0, 112)
	var logo := MVLogo.new()
	logo.size = Vector2(minf(vs.x - 48, 340), 108)
	logo.show_tcg = true
	logo_holder.add_child(logo)
	content.add_child(logo_holder)
	var sub := UIKit.label("TACTICAL CARD BATTLES  ·  EXPANSION 0", 11, Color("C4CBD5"), HORIZONTAL_ALIGNMENT_CENTER)
	content.add_child(sub)
	var wallet := HFlowContainer.new()
	wallet.add_theme_constant_override("h_separation", 6)
	wallet.add_theme_constant_override("v_separation", 6)
	for currency in [["GOLD", MVEconomy.gold(), MVEconomy.GOLD_COL], ["GEMS", MVEconomy.gems(), MVEconomy.GEMS_COL], ["SHARDS", MVEconomy.shards(), MVEconomy.SHARDS_COL]]:
		wallet.add_child(UIKit.currency_chip(String(currency[0]), int(currency[1]), currency[2]))
	content.add_child(wallet)
	var showcase := CenterContainer.new()
	showcase.custom_minimum_size = Vector2(0, 196)
	var lid := "E0-L01"
	var ld := MVGame.Leader.new()
	ld.card_data = MVCards.leader(lid)
	ld.seals = int(ld.card_data["seals"])
	var cv := MVCardView.new()
	cv.interactive = false
	cv.setup_unit(null, ld, Vector2(126, 176))
	showcase.add_child(cv)
	MVFx.attach_aura(cv, lid).boost = 0.35
	content.add_child(showcase)
	var champion_name := UIKit.label(MVCards.name(ld.card_data), 17, MVFx.LEADER_SIGNATURE[lid]["col"], HORIZONTAL_ALIGNMENT_CENTER)
	content.add_child(champion_name)
	var duel := UIKit.premium_button(tr("DUEL"), _open_play, Vector2(0, 66), 28, UIKit.GOLD, true)
	duel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.select_style(duel, Color("E8C77E"), 16)
	duel.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(duel)
	var quick := HFlowContainer.new()
	quick.add_theme_constant_override("h_separation", 8)
	quick.add_theme_constant_override("v_separation", 8)
	var last: Dictionary = UIKit.profile().pd.data["settings"].get("mv_last", {})
	if not last.is_empty():
		var again := UIKit.button(tr("Play again"), _play_again, Vector2(0, 44), 15)
		again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick.add_child(again)
	var quick_match := UIKit.button(tr("Quick match"), _quick_match, Vector2(0, 44), 15)
	quick_match.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick.add_child(quick_match)
	content.add_child(quick)
	_add_mobile_menu_group(content, tr("PLAY AND BUILD"), Color("5CA8FF"), [
		["Online", "mv_online"], ["Collection", "mv_collection"], ["Deck Builder", "mv_deck_builder"],
		["Shop", "mv_shop"], ["Season", "mv_season"], ["Challenges & Arena", "mv_modes"]])
	_add_mobile_menu_group(content, tr("EXPLORE"), Color("FF7A8A"), [
		["Story", "mv_story"], ["Leaders", "mv_leaders"], ["Profile", "profile"],
		["Tutorial", "tutorial"], ["Settings", "settings"]])
	var exit := UIKit.button(tr("Exit"), func(): get_tree().quit(), Vector2(0, 42), 15)
	exit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(exit)
	if not UIKit.profile().pd.data["tutorial"].get("done", false):
		var tip := UIKit.label(tr("Prima partita? Apri il Tutorial: 8 pagine e una partita guidata."), 13, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(tip)


func _add_mobile_menu_group(parent: VBoxContainer, title: String, accent: Color, items: Array) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("080E17", 0.96), accent, 16, false))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	vb.add_child(UIKit.section_title(title, accent, 16))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for item in items:
		var key: String = item[1]
		var accent_item := accent
		var b := UIKit.menu_button(item[0], func(): UIKit.go(get_tree(), key), accent_item, Vector2(0, 46), 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	parent.add_child(panel)


## Pannello di menu: intestazione sfumata e voci con barretta colorata (stile store Shadowverse / Master Duel).
func _menu_panel(title: String, col: Color, items: Array) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UIKit.premium_surface(Color("080D16", 0.97), col, 18, true)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	p.add_child(v)
	v.add_child(UIKit.section_title(title, col, 18))
	for it in items:
		var key: String = it[1]
		var cb: Callable = (func(): get_tree().quit()) if key == "" else (func(): UIKit.go(get_tree(), key))
		v.add_child(UIKit.menu_button(it[0], cb, it[2], Vector2(266, 56), 22))
	UIKit.fade_in(p)
	return p


var _show_i := 0
var _show_box: Control


## Leader in vetrina al centro: uno alla volta, con la sua aura e il suo nome; cambia da solo ogni 6 secondi.
func _showcase(vs: Vector2) -> void:
	MVCards.load_all()
	_show_box = Control.new()
	_show_box.position = Vector2(vs.x * 0.5 - 95, 236 + maxf(0.0, (vs.y - 720.0) * 0.3))
	_show_box.size = Vector2(190, 300)
	add_child(_show_box)
	_show_leader()
	var tm := Timer.new()
	tm.wait_time = 6.0
	tm.autostart = true
	tm.timeout.connect(func():
		_show_i = (_show_i + 1) % 3
		_show_leader())
	add_child(tm)


func _show_leader() -> void:
	for ch in _show_box.get_children():
		var old: Node = ch
		var tw0 := old.create_tween()
		tw0.tween_property(old, "modulate:a", 0.0, 0.3)
		tw0.tween_callback(old.queue_free)
	var lid: String = ["E0-L01", "E0-L02", "E0-L03"][_show_i]
	var holder := Control.new()
	holder.size = _show_box.size
	holder.modulate.a = 0.0
	_show_box.add_child(holder)
	var ld := MVGame.Leader.new()
	ld.card_data = MVCards.leader(lid)
	ld.seals = int(ld.card_data["seals"])
	var cv := MVCardView.new()
	cv.interactive = false
	cv.setup_unit(null, ld, Vector2(176, 246))
	holder.add_child(cv)
	MVFx.attach_aura(cv, lid).boost = 0.6
	var nm := UIKit.label(MVCards.name(ld.card_data), 16, MVFx.LEADER_SIGNATURE[lid]["col"], HORIZONTAL_ALIGNMENT_CENTER)
	nm.position = Vector2(-60, 268)
	nm.size = Vector2(310, 22)
	holder.add_child(nm)
	var tw := holder.create_tween()
	tw.tween_property(holder, "modulate:a", 1.0, 0.4)
	var fl := cv.create_tween().set_loops()
	fl.tween_property(cv, "position:y", -6.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fl.tween_property(cv, "position:y", 0.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Leader in vetrina ai lati del menu: lo schermo non resta vuoto e si capisce subito che è un gioco di carte.
func _decor() -> void:
	var vs := get_viewport_rect().size
	MVCards.load_all()
	var spots := [["E0-L01", Vector2(40, 250), -10.0], ["E0-L02", Vector2(150, 300), 6.0], ["E0-L03", Vector2(vs.x - 210, 270), 8.0]]
	for i in spots.size():
		var sp: Array = spots[i]
		var ld := MVGame.Leader.new()
		ld.card_data = MVCards.leader(sp[0])
		ld.seals = int(ld.card_data["seals"])
		var cv := MVCardView.new()
		cv.interactive = false
		cv.setup_unit(null, ld, Vector2(150, 210))
		cv.position = sp[1]
		cv.pivot_offset = Vector2(75, 105)
		cv.rotation_degrees = sp[2]
		cv.modulate.a = 0.0
		add_child(cv)
		move_child(cv, 1)
		var tw := cv.create_tween()
		tw.tween_property(cv, "modulate:a", 0.85, 0.5).set_delay(0.15 * i)
		var fl := cv.create_tween().set_loops()
		fl.tween_property(cv, "position:y", sp[1].y - 8, 1.6 + 0.3 * i).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fl.tween_property(cv, "position:y", sp[1].y, 1.6 + 0.3 * i).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _open_play() -> void:
	if play_panel != null:
		play_panel.queue_free()
	play_panel = ColorRect.new()
	(play_panel as ColorRect).color = Color(0.02, 0.02, 0.07, 0.97)
	play_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(play_panel)
	if sel_leader == "":
		sel_leader = CardDB.leader_order[0]
	_build_play()


func _build_play() -> void:
	for ch in play_panel.get_children():
		ch.queue_free()
	MVCards.load_all()
	var vs := get_viewport_rect().size
	var w := vs.x
	var h := vs.y
	if sel_mv_deck == "":
		sel_mv_deck = "A1"
	if sel_custom >= MVEconomy.decks().size():
		sel_custom = -1
	(play_panel as ColorRect).color = Color("03070D", 0.99)
	UIKit.background(play_panel, Color("4B3B77"))
	UIKit.header_band(play_panel, UIKit.GOLD, 62)
	var top := HBoxContainer.new()
	top.position = Vector2(16, 8)
	top.size = Vector2(w - 32, 48)
	top.add_theme_constant_override("separation", 12)
	var back_top := UIKit.button("‹", func():
		play_panel.queue_free()
		play_panel = null, Vector2(48, 42), 25)
	top.add_child(back_top)
	var title := UIKit.title(tr("CHOOSE YOUR DECK"), 30 if w > 600 else 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(title)
	play_panel.add_child(top)

	# Tutte le opzioni sono vere carte Leader, non semplici pulsanti testuali.
	var sc := ScrollContainer.new()
	sc.position = Vector2(14, 70)
	sc.size = Vector2(w - 28, maxf(90.0, h - 154))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	play_panel.add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	sc.add_child(content)
	content.add_child(UIKit.section_title(tr("STARTER DECKS"), Color("C6A15B"), 17))
	var columns := 1 if w < 520 else (2 if w < 980 else 3)
	var gap := 10.0
	var cell_w := (w - 56.0 - gap * (columns - 1)) / columns
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", int(gap))
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(grid)
	for d in MVCards.decks:
		var did: String = String(d["id"])
		var leader_id: String = String(d["leader"])
		var deck_name := MVCards.localize(String(d["name"]))
		var chosen := did == sel_mv_deck and sel_custom < 0
		grid.add_child(_deck_option(did, deck_name, leader_id, chosen, func():
			sel_mv_deck = did
			sel_custom = -1
			UIKit.sfx("click")
			_build_play(), cell_w))

	var mine: Array = MVEconomy.decks()
	if not mine.is_empty():
		content.add_child(UIKit.section_title(tr("YOUR DECKS"), Color("5CA8FF"), 17))
		var own_grid := GridContainer.new()
		own_grid.columns = columns
		own_grid.add_theme_constant_override("h_separation", int(gap))
		own_grid.add_theme_constant_override("v_separation", 10)
		own_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(own_grid)
		for i in mine.size():
			var di := i
			var md: Dictionary = mine[i]
			var custom_leader_id := String(md.get("leader", "E0-L01"))
			own_grid.add_child(_deck_option("CUSTOM", String(md.get("name", tr("My deck"))), custom_leader_id, di == sel_custom, func():
				sel_custom = di
				UIKit.sfx("click")
				_build_play(), cell_w))

	var chosen_ld: Dictionary
	if sel_custom >= 0 and sel_custom < mine.size():
		chosen_ld = MVCards.leader(String(mine[sel_custom].get("leader", "E0-L01")))
	else:
		chosen_ld = MVCards.leader(String(MVCards.deck(sel_mv_deck)["leader"]))
	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", UIKit.box(Color("0A111B", 0.96), Color(MVCardView.ARCH_COLORS.get(String(chosen_ld.get("arch", "")), UIKit.GOLD), 0.58), 14, 1))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	summary.add_child(sv)
	sv.add_child(UIKit.label(tr("SELECTED CHAMPION"), 11, UIKit.MUTED))
	sv.add_child(UIKit.label(MVCards.name(chosen_ld), 19, MVCardView.ARCH_COLORS.get(String(chosen_ld.get("arch", "")), UIKit.GOLD)))
	var desc_text := tr("ATK %d · %d Seals") % [int(chosen_ld.get("atk", 0)), int(chosen_ld.get("seals", 0))]
	if MVCards.text(chosen_ld) != "":
		desc_text += "  ·  " + MVCards.text(chosen_ld)
	var desc := UIKit.label(desc_text, 14, UIKit.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.add_child(desc)
	content.add_child(summary)

	content.add_child(UIKit.section_title(tr("MATCH SETTINGS"), Color("AEB9C6"), 16))
	var mode_row := HFlowContainer.new()
	mode_row.add_theme_constant_override("h_separation", 8)
	mode_row.add_theme_constant_override("v_separation", 8)
	for dk in ["easy", "normal", "hard"]:
		var diff_key := String(dk)
		var db := UIKit.button(tr({"easy": "Easy", "normal": "Normal", "hard": "Hard"}[diff_key]), func():
			sel_diff = diff_key
			_build_play(), Vector2(112, 42), 15)
		if diff_key == sel_diff:
			UIKit.select_style(db, UIKit.GOLD, 10)
		mode_row.add_child(db)
	for m in [false, true]:
		var hs: bool = m
		var mb := UIKit.button(tr("Hotseat: 2 players") if hs else tr("Versus CPU"), _set_hotseat.bind(hs), Vector2(0, 42), 14)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if hs == sel_hotseat:
			UIKit.select_style(mb, Color("5CA8FF"), 10)
		mode_row.add_child(mb)
	content.add_child(mode_row)
	if sel_hotseat:
		var ids: Array = MVCards.decks.map(func(d): return String(d["id"]))
		var p2ld := MVCards.leader(MVCards.deck(sel_p2_deck)["leader"])
		var p2row := HBoxContainer.new()
		p2row.add_child(UIKit.button("‹", _cycle_p2.bind(-1, ids), Vector2(42, 42), 20))
		var p2name := UIKit.label(tr("PLAYER 2 · %s · %s") % [sel_p2_deck, MVCards.name(p2ld)], 14, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		p2name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p2row.add_child(p2name)
		p2row.add_child(UIKit.button("›", _cycle_p2.bind(1, ids), Vector2(42, 42), 20))
		content.add_child(p2row)

	var footer := HBoxContainer.new()
	footer.position = Vector2(14, h - 70)
	footer.size = Vector2(w - 28, 54)
	footer.add_theme_constant_override("separation", 10)
	var back := UIKit.button(tr("Back"), func():
		play_panel.queue_free()
		play_panel = null, Vector2(0, 52), 17)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(back)
	var start_btn := UIKit.button(tr("PLAY"), _start, Vector2(0, 52), 23)
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.select_style(start_btn, Color("E8C77E"), 12)
	start_btn.add_theme_color_override("font_color", Color.WHITE)
	footer.add_child(start_btn)
	play_panel.add_child(footer)


func _deck_option(tag: String, deck_name: String, leader_id: String, chosen: bool, cb: Callable, cell_w: float) -> Button:
	var ld := MVCards.leader(leader_id)
	var col: Color = MVCardView.ARCH_COLORS.get(String(ld.get("arch", "")), UIKit.GOLD)
	var b := Button.new()
	b.custom_minimum_size = Vector2(cell_w, 124)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var normal := UIKit.box(Color("0B121C", 0.96), Color(col, 0.44), 12, 1)
	var hover := UIKit.box(Color("172333", 0.99), Color(col.lightened(0.25), 0.9), 12, 2)
	var pressed := UIKit.box(Color("050A11", 1.0), Color(UIKit.GOLD, 0.9), 12, 2)
	b.add_theme_stylebox_override("normal", UIKit.box(Color("111C29", 0.98), Color(UIKit.GOLD, 0.9) if chosen else Color(col, 0.5), 12, 2) if chosen else normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.pressed.connect(cb)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_top = 7
	row.offset_right = -8
	row.offset_bottom = -7
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var champ := MVGame.Leader.new()
	champ.card_data = ld
	champ.seals = int(ld.get("seals", 0))
	var cv := MVCardView.new()
	cv.interactive = false
	cv.setup_unit(null, champ, Vector2(76, 106))
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cv)
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 4)
	var tag_label := UIKit.label(tag, 10, col.lightened(0.3))
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(tag_label)
	var name_label := UIKit.label(deck_name, 16, UIKit.TEXT)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(name_label)
	var leader_label := UIKit.label(MVCards.name(ld), 12, UIKit.MUTED)
	leader_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(leader_label)
	var stat := UIKit.label(tr("ATK %d · %d Seals") % [int(ld.get("atk", 0)), int(ld.get("seals", 0))], 11, col.lightened(0.35))
	stat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(stat)
	row.add_child(info)
	b.add_child(row)
	return b

func _pick_custom(i: int) -> void:
	sel_custom = i
	UIKit.sfx("click")
	_build_play()


func _set_hotseat(on: bool) -> void:
	sel_hotseat = on
	UIKit.sfx("click")
	_build_play()


func _cycle_p2(step: int, ids: Array) -> void:
	var i := ids.find(sel_p2_deck)
	sel_p2_deck = String(ids[(i + step + ids.size()) % ids.size()])
	UIKit.sfx("click")
	_build_play()


func _start() -> void:
	# ultimo mazzo ricordato (QoL 13/12/2026): la prossima volta «Gioca ancora» riparte da qui
	UIKit.profile().set_setting("mv_last", {"deck": sel_mv_deck, "custom": sel_custom, "diff": sel_diff})
	UIKit.profile().match_config = {"mv_deck": sel_mv_deck, "difficulty": sel_diff}
	if sel_hotseat:
		UIKit.profile().match_config["mv_hotseat"] = true
		UIKit.profile().match_config["mv_cpu_deck"] = sel_p2_deck
	var mine := MVEconomy.decks()
	if sel_custom >= 0 and sel_custom < mine.size() and MVEconomy.check_owned(mine[sel_custom]["cards"]) == "":
		UIKit.profile().match_config["mv_custom"] = mine[sel_custom]
	UIKit.go(get_tree(), "mv_battle")


func _play_again() -> void:
	var last: Dictionary = UIKit.profile().pd.data["settings"].get("mv_last", {})
	MVCards.load_all()
	sel_mv_deck = String(last.get("deck", "A1"))
	sel_custom = int(last.get("custom", -1))
	sel_diff = String(last.get("diff", "normal"))
	sel_hotseat = false
	if sel_custom >= MVEconomy.decks().size():
		sel_custom = -1
	_start()


func _quick_match() -> void:
	MVCards.load_all()
	var ids: Array = MVCards.decks.map(func(d): return String(d["id"]))
	ids.shuffle()
	UIKit.profile().match_config = {"mv_deck": ids[0], "mv_cpu_deck": ids[1], "difficulty": sel_diff}
	UIKit.go(get_tree(), "mv_battle")
