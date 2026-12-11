extends Control
## Menu principale e preparazione della partita (Leader, mazzo, difficoltà).

var play_panel: Control
var sel_leader := ""
var sel_deck := -1
var sel_diff := "normal"
var sel_mv_deck := ""
var sel_custom := -1            # mazzo del giocatore scelto in «Gioca» (-1 = mazzo di prova)


func _ready() -> void:
	theme = UIKit.theme()
	UIKit.background(self, Color(0.3, 0.6, 1.0))
	sel_diff = UIKit.profile().settings().get("default_difficulty", "normal")
	var t := UIKit.title("MULTIVERSE TCG", 76)
	t.set_anchors_preset(Control.PRESET_TOP_WIDE)
	t.offset_top = 40
	add_child(t)
	var sub := UIKit.label("Multiverse · Expansion 0 · Playable Build 2.0", 22, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sub.offset_top = 130
	add_child(sub)
	var cr := MVEconomy.wallet_bar()   # GOLD, GEMS, SHARDS (Art Bible §10): sostituiscono i crediti del Digital TCG 1.x
	cr.position = Vector2(get_viewport_rect().size.x - 520, 20)
	add_child(cr)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	grid.set_anchors_preset(Control.PRESET_CENTER)
	var items := [
		["Play", _open_play], ["Collection", func(): UIKit.go(get_tree(), "mv_collection")],
		["Deck Builder", func(): UIKit.go(get_tree(), "mv_deck_builder")], ["Shop", func(): UIKit.go(get_tree(), "mv_shop")],
		["Profile", func(): UIKit.go(get_tree(), "profile")], ["Tutorial", func(): UIKit.go(get_tree(), "tutorial")],
		["Settings", func(): UIKit.go(get_tree(), "settings")], ["Exit", func(): get_tree().quit()],
	]
	for it in items:
		var b := UIKit.button(it[0], it[1], Vector2(280, 66), 26)
		if it[0] == "Play":
			b.add_theme_stylebox_override("normal", UIKit.box(Color(0.35, 0.22, 0.05), UIKit.GOLD, 14, 3))
		grid.add_child(b)
	add_child(grid)
	grid.position = Vector2(size.x * 0.5 - 289, 200)
	resized.connect(func(): grid.position = Vector2(size.x * 0.5 - 289, maxf(190, size.y * 0.5 - 150)))
	grid.position = Vector2(get_viewport_rect().size.x * 0.5 - 289, maxf(190, get_viewport_rect().size.y * 0.5 - 150))
	if not UIKit.profile().pd.data["tutorial"].get("done", false):
		var tip := UIKit.label("Prima partita? Apri il Tutorial: 7 pagine brevi.", 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		tip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tip.offset_top = -50
		add_child(tip)
	UIKit.fade_in(grid)
	_decor()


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
	var t := UIKit.title("CHOOSE YOUR DECK", 36)
	t.size = Vector2(w, 50)
	t.position = Vector2(0, 14)
	play_panel.add_child(t)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.position = Vector2(w * 0.5 - 3 * 270 * 0.5, 80)
	for d in MVCards.decks:
		var did: String = d["id"]
		var ld := MVCards.leader(d["leader"])
		var b := UIKit.button("%s · %s\n%s" % [did, MVCards.localize(String(d["name"])), MVCards.name(ld)], func():
			sel_mv_deck = did
			sel_custom = -1
			UIKit.sfx("click")
			_build_play(), Vector2(260, 70), 16)
		var col: Color = MVCardView.ARCH_COLORS.get(String(ld["arch"]), UIKit.ACCENT)
		var on := did == sel_mv_deck and sel_custom < 0
		b.add_theme_stylebox_override("normal", UIKit.box(col.darkened(0.7) if not on else col.darkened(0.35), col if on else col.darkened(0.3), 12, 3 if on else 2))
		grid.add_child(b)
	play_panel.add_child(grid)
	var mine := MVEconomy.decks()
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	mrow.position = Vector2(w * 0.5 - 3 * 270 * 0.5, 318)
	mrow.add_child(UIKit.label(tr("My decks:") if mine.size() > 0 else tr("My decks: build one in the Deck Builder"), 16, UIKit.MUTED))
	for i in mine.size():
		var di := i
		var mb := UIKit.button(String(mine[i]["name"]).left(16), _pick_custom.bind(di), Vector2(0, 40), 15)
		if i == sel_custom:
			mb.add_theme_stylebox_override("normal", UIKit.box(Color(0.3, 0.25, 0.08), MVEconomy.GOLD_COL, 10, 3))
		mrow.add_child(mb)
	play_panel.add_child(mrow)
	if sel_custom >= mine.size():
		sel_custom = -1
	var ld2 := MVCards.leader(MVCards.deck(sel_mv_deck)["leader"] if sel_custom < 0 else String(mine[sel_custom]["leader"]))
	var desc := UIKit.label(tr("Leader %s · ATK %d · %d Seals\n%s") % [MVCards.name(ld2), int(ld2["atk"]), int(ld2["seals"]), MVCards.text(ld2)], 16, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size = Vector2(minf(w - 40, 900), 70)
	desc.position = Vector2(w * 0.5 - desc.size.x * 0.5, 368)
	play_panel.add_child(desc)
	var fh := HBoxContainer.new()
	fh.position = Vector2(w * 0.5 - 330, 452)
	for dkey in ["easy", "normal", "hard"]:
		var dk: String = dkey
		var b2 := UIKit.button({"easy": "Easy", "normal": "Normal", "hard": "Hard"}[dk], func():
			sel_diff = dk
			_build_play(), Vector2(200, 52), 18)
		if dk == sel_diff:
			b2.add_theme_stylebox_override("normal", UIKit.box(Color(0.3, 0.25, 0.08), UIKit.GOLD, 12, 3))
		fh.add_child(b2)
	play_panel.add_child(fh)
	var go := HBoxContainer.new()
	go.position = Vector2(w * 0.5 - 250, h - 110)
	go.add_child(UIKit.button("Back", func():
		play_panel.queue_free()
		play_panel = null, Vector2(200, 64)))
	var start := UIKit.button("PLAY", _start, Vector2(280, 64), 28)
	start.add_theme_stylebox_override("normal", UIKit.box(Color(0.35, 0.22, 0.05), UIKit.GOLD, 14, 3))
	go.add_child(start)
	play_panel.add_child(go)


func _pick_custom(i: int) -> void:
	sel_custom = i
	UIKit.sfx("click")
	_build_play()


func _start() -> void:
	UIKit.profile().match_config = {"mv_deck": sel_mv_deck, "difficulty": sel_diff}
	var mine := MVEconomy.decks()
	if sel_custom >= 0 and sel_custom < mine.size() and MVEconomy.check_owned(mine[sel_custom]["cards"]) == "":
		UIKit.profile().match_config["mv_custom"] = mine[sel_custom]
	UIKit.go(get_tree(), "mv_battle")
