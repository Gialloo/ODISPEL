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
	var sub := UIKit.label("Expansion 0 · Playable Build 2.0", 16, Color("AEB9C6"), HORIZONTAL_ALIGNMENT_CENTER)
	sub.size = Vector2(vs.x, 20)
	sub.position = Vector2(0, 204)
	add_child(sub)
	var cr := MVEconomy.wallet_bar()   # GOLD, GEMS, SHARDS (Art Bible §10): sostituiscono i crediti del Digital TCG 1.x
	cr.position = Vector2(vs.x - 384, 12)
	add_child(cr)
	_showcase(vs)
	UIKit.music("play", "menu")
	var oy := maxf(0.0, (vs.y - 720.0) * 0.5)   # schermi più alti (4:3): il blocco centrale si sposta verso il centro
	var duel := UIKit.button(tr("DUEL"), _open_play, Vector2(340, 84), 36)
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
	var sub := UIKit.label("EXPANSION 0 · PLAYABLE BUILD 2.0", 11, Color("AEB9C6"), HORIZONTAL_ALIGNMENT_CENTER)
	content.add_child(sub)
	var wallet := CenterContainer.new()
	wallet.add_child(MVEconomy.wallet_bar())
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
	var duel := UIKit.button(tr("DUEL"), _open_play, Vector2(0, 66), 28)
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
	panel.add_theme_stylebox_override("panel", UIKit.box(Color("080E17", 0.94), Color(accent, 0.42), 14, 1))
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
	var sb := UIKit.box(Color(0.04, 0.05, 0.12, 0.88), Color(col, 0.65), 16, 2)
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
	# Multiverse TCG (11/12/2026): you choose one of the 9 preconstructed decks; the CPU gets another.
	# The old leader/deck picker is in git history (rules v1, archived by the author's choice).
	for ch in play_panel.get_children():
		ch.queue_free()
	MVCards.load_all()
	var w := get_viewport_rect().size.x
	var h := get_viewport_rect().size.y
	if sel_mv_deck == "":
		sel_mv_deck = "A1"
	(play_panel as ColorRect).color = Color(0.03, 0.03, 0.09, 1.0)
	UIKit.background(play_panel, Color(0.5, 0.35, 0.9))
	UIKit.header_band(play_panel, UIKit.GOLD, 66)
	var t := UIKit.title("CHOOSE YOUR DECK", 36)
	t.size = Vector2(w, 50)
	t.position = Vector2(0, 8)
	play_panel.add_child(t)
	var bw := minf(360.0, (w - 80.0) / 3.0 - 12.0)
	var gx := w * 0.5 - (3 * bw + 2 * 12) * 0.5
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.position = Vector2(gx, 84)
	for d in MVCards.decks:
		var did: String = d["id"]
		var ld := MVCards.leader(d["leader"])
		var b := UIKit.button("%s · %s\n%s" % [did, MVCards.localize(String(d["name"])), MVCards.name(ld)], func():
			sel_mv_deck = did
			sel_custom = -1
			UIKit.sfx("click")
			_build_play(), Vector2(bw, 70), 16)
		var col: Color = MVCardView.ARCH_COLORS.get(String(ld["arch"]), UIKit.ACCENT)
		var on := did == sel_mv_deck and sel_custom < 0
		if on:
			UIKit.select_style(b, col.lightened(0.15), 12)
		else:
			b.add_theme_stylebox_override("normal", UIKit.box(col.darkened(0.72), col.darkened(0.2), 12, 2))
		grid.add_child(b)
	play_panel.add_child(grid)
	var mine := MVEconomy.decks()
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	mrow.position = Vector2(gx, 324)
	mrow.add_child(UIKit.label(tr("My decks:") if mine.size() > 0 else tr("My decks: build one in the Deck Builder"), 16, UIKit.MUTED))
	for i in mine.size():
		var di := i
		var mb := UIKit.button(String(mine[i]["name"]).left(16), _pick_custom.bind(di), Vector2(0, 40), 15)
		if i == sel_custom:
			UIKit.select_style(mb, MVEconomy.GOLD_COL, 10)
		mrow.add_child(mb)
	play_panel.add_child(mrow)
	if sel_custom >= mine.size():
		sel_custom = -1
	var ld2 := MVCards.leader(MVCards.deck(sel_mv_deck)["leader"] if sel_custom < 0 else String(mine[sel_custom]["leader"]))
	var desc := UIKit.label(tr("Champion %s · ATK %d · %d Seals\n%s") % [MVCards.name(ld2), int(ld2["atk"]), int(ld2["seals"]), MVCards.text(ld2)], 16, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size = Vector2(minf(w - 40, 900), 70)
	desc.position = Vector2(w * 0.5 - desc.size.x * 0.5, 368)
	play_panel.add_child(desc)
	var fh := HBoxContainer.new()
	fh.position = Vector2(w * 0.5 - 330, 456)
	if sel_hotseat:
		# in Hotseat la difficoltà non serve: si sceglie il mazzo del Giocatore 2
		var ids: Array = MVCards.decks.map(func(d): return String(d["id"]))
		var ld3 := MVCards.leader(MVCards.deck(sel_p2_deck)["leader"])
		fh.add_child(UIKit.button("<", _cycle_p2.bind(-1, ids), Vector2(64, 52), 22))
		fh.add_child(UIKit.button(tr("Player 2: %s · %s") % [sel_p2_deck, MVCards.name(ld3)], _cycle_p2.bind(1, ids), Vector2(472, 52), 18))
		fh.add_child(UIKit.button(">", _cycle_p2.bind(1, ids), Vector2(64, 52), 22))
	for dkey in ([] if sel_hotseat else ["easy", "normal", "hard"]):
		var dk: String = dkey
		var b2 := UIKit.button({"easy": "Easy", "normal": "Normal", "hard": "Hard"}[dk], func():
			sel_diff = dk
			_build_play(), Vector2(200, 52), 18)
		if dk == sel_diff:
			UIKit.select_style(b2, UIKit.GOLD, 12)
		fh.add_child(b2)
	play_panel.add_child(fh)
	var mh := HBoxContainer.new()
	mh.position = Vector2(w * 0.5 - 330, 520)
	for m in [false, true]:
		var hs: bool = m
		var mb2 := UIKit.button(tr("Hotseat: 2 players, 1 device") if hs else tr("Versus CPU"), _set_hotseat.bind(hs), Vector2(330, 52), 18)
		if hs == sel_hotseat:
			UIKit.select_style(mb2, UIKit.GOLD, 12)
		mh.add_child(mb2)
	play_panel.add_child(mh)
	var go := HBoxContainer.new()
	go.position = Vector2(w * 0.5 - 250, h - 110)
	go.add_child(UIKit.button("Back", func():
		play_panel.queue_free()
		play_panel = null, Vector2(200, 64)))
	var start := UIKit.button("PLAY", _start, Vector2(280, 68), 30)
	UIKit.select_style(start, Color("E8C77E"), 14)
	start.add_theme_color_override("font_color", Color.WHITE)
	go.add_child(start)
	play_panel.add_child(go)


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
