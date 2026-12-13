extends Control
## Multiverse: Sfide (enigmi in un turno) e Arena (draft di 40 carte, fino a 7 vittorie o 3 sconfitte).

var body: Control


func _ready() -> void:
	theme = UIKit.theme()
	var bg := MVArenaBG.new()
	bg.cycle = true
	add_child(bg)
	MVCards.load_all()
	_build()


func _build() -> void:
	if body != null:
		body.queue_free()
	body = Control.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(body)
	var vs := get_viewport_rect().size
	UIKit.page_header(body, tr("CHALLENGES & ARENA"), func(): UIKit.go(get_tree(), "menu"), MVEconomy.wallet_bar(), Color("B98CFF"))
	var lw := clampf(vs.x * 0.36, 380.0, 520.0)
	_challenges(Rect2(20, 84, lw, vs.y - 104))
	_arena(Rect2(40 + lw, 84, vs.x - lw - 60, vs.y - 104))


func _panel(r: Rect2, title: String, col: Color) -> VBoxContainer:
	var p := PanelContainer.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", UIKit.box(Color(0.03, 0.04, 0.09, 0.9), Color(col, 0.6), 14, 2))
	body.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(UIKit.section_title(title, col))
	return v


func _challenges(r: Rect2) -> void:
	var v := _panel(r, tr("Challenges"), Color("B98CFF"))
	v.add_child(UIKit.label(tr("Win in one turn with the cards you have."), 16, Color(1, 1, 1, 0.7)))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	var done := MVChallenges.done()
	var all: Array = []
	var wk := MVChallenges.weekly()
	if not wk.is_empty():
		list.add_child(UIKit.label(tr("THIS WEEK · +%d GEMS each") % MVChallenges.WEEKLY_GEMS, 17, UIKit.GOLD))
		all.append_array(wk)
	all.append_array(MVChallenges.LIST)
	for c in all:
		if c == MVChallenges.LIST[0] and not wk.is_empty():
			list.add_child(UIKit.label(tr("TRAINING"), 17, Color("B98CFF")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ok := bool(done.get(c["id"], false))
		tv.add_child(UIKit.label(("✓ " if ok else "") + tr(String(c["title"])), 19, Color("5FD49A") if ok else Color.WHITE))
		var t := UIKit.label(tr(String(c["text"])), 15, Color(1, 1, 1, 0.7))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(t)
		row.add_child(tv)
		var id := String(c["id"])
		var pb := UIKit.button(tr("Play"), func(): _play({"mv_challenge": id, "difficulty": "normal"}), Vector2(110, 48), 18)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pb)
		list.add_child(row)


func _arena(r: Rect2) -> void:
	var s := MVArena.state()
	var stage := String(s.get("stage", "none"))
	var v := _panel(r, tr("Arena"), Color("FFB347"))
	match stage:
		"none":
			var t := UIKit.label(tr("Pick a Champion, then build a 40-card deck choosing 1 card out of 3, twenty times. Play until 7 wins or 3 losses: more wins, bigger prize."), 18)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(t)
			v.add_child(UIKit.button(tr("Start a run"), func(): MVArena.start(); _build()))
		"leader":
			v.add_child(UIKit.label(tr("Pick your Champion"), 20))
			_card_row(v, s["leader_opts"], true, func(id): MVArena.pick_leader(id); _build())
		"draft":
			var n := (s["cards"] as Array).size() / 2 + 1
			v.add_child(UIKit.label(tr("Pick %d/%d · 2 copies of the card you choose") % [n, MVArena.DECK_SIZE / 2], 20))
			_card_row(v, s["offers"], false, func(id): MVArena.pick(id); _build())
		"play":
			v.add_child(UIKit.label(tr("Wins %d/%d · Losses %d/%d") % [int(s["wins"]), MVArena.MAX_WINS, int(s["losses"]), MVArena.MAX_LOSSES], 22, Color("FFB347")))
			_card_row(v, [s["leader"]], true, Callable())
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 14)
			h.add_child(UIKit.button(tr("Play"), func(): _play({"mv_custom": MVArena.deck(), "mv_arena": true, "difficulty": "normal"})))
			h.add_child(UIKit.button(tr("Abandon run"), func(): MVArena.state()["stage"] = "none"; UIKit.profile().pd.save(); _build(), Vector2(200, 56), 18))
			v.add_child(h)
		"done":
			var p: Dictionary = s.get("prize", {})
			v.add_child(UIKit.label(tr("Run over: %d wins, %d losses.") % [int(s["wins"]), int(s["losses"])], 22, Color("FFB347")))
			v.add_child(UIKit.label(tr("Prize: %d GOLD, %d GEMS") % [int(p.get("gold", 0)), int(p.get("gems", 0))], 20))
			v.add_child(UIKit.button(tr("New run"), func(): MVArena.start(); _build()))


func _card_row(v: VBoxContainer, ids: Array, leaders: bool, cb: Callable) -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	for id in ids:
		var cd: Dictionary = MVCards.leader(id) if leaders else MVCards.card(id)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		var cv := MVCardView.new().setup_card(cd, Vector2(190, 266))
		cv.custom_minimum_size = Vector2(190, 266)
		col.add_child(cv)
		if cb.is_valid():
			var cid := String(id)
			cv.clicked.connect(func(_v): cb.call(cid))
			col.add_child(UIKit.button(tr("Choose"), func(): cb.call(cid), Vector2(190, 48), 18))
		h.add_child(col)


func _play(cfg: Dictionary) -> void:
	UIKit.profile().match_config = cfg
	UIKit.go(get_tree(), "mv_battle")
