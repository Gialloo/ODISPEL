extends Control
## Multiverse: Collezione. Copie possedute senza limite (il limite di 3 vale solo nel mazzo),
## conversione facoltativa delle copie in eccesso in SHARDS, crafting di qualsiasi carta con costi per rarità.

var arch_f := ""
var rar_f := ""
var owned_only := false
var type_f := ""
var query := ""
var search: LineEdit             # fuori da body: resta a fuoco mentre si scrive
var sel_id := ""
var body: Control
var _scroll := 0
var _sc: ScrollContainer


func _ready() -> void:
	theme = UIKit.theme()
	UIKit.background(self, Color(0.45, 0.35, 1.0))
	MVCards.load_all()
	search = LineEdit.new()
	search.placeholder_text = tr("Search name or text")
	search.clear_button_enabled = true
	search.text_changed.connect(_on_search)
	_build()
	add_child(search)


func _ids() -> Array:
	var ids: Array = MVCards.cards.keys()
	ids.sort()
	return ids.filter(func(id):
		var c := MVCards.card(id)
		return (arch_f == "" or MVCards.in_arch(c, arch_f)) and (rar_f == "" or c["rarity"] == rar_f) \
			and (type_f == "" or c["type"] == type_f) and MVCards.matches(c, query) \
			and (not owned_only or MVEconomy.owned(id) > 0))


func _build() -> void:
	if body != null:
		_scroll = _sc.scroll_vertical if _sc != null else 0
		body.queue_free()
	body = Control.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(body)
	var vs := get_viewport_rect().size
	UIKit.page_header(body, tr("COLLECTION") + "  %d/%d" % [MVEconomy.distinct_owned(), MVCards.cards.size()], func(): UIKit.go(get_tree(), "menu"), MVEconomy.wallet_bar(), Color("8E7BFF"))
	if vs.x < 900.0:
		_build_compact(vs)
		if search.get_parent() == self:
			move_child(search, get_child_count() - 1)
		return
	# filtri: riga 1 = Fazione + tipo, riga 2 = rarità + solo possedute + ricerca (nessuna chip finisce sotto il pannello)
	var fl := HBoxContainer.new()
	fl.position = Vector2(16, 76)
	fl.add_theme_constant_override("separation", 4)
	for a in [["", "All"], ["AS", "ASSAULT"], ["DO", "DOMINION"], ["DE", "DECEPTION"]]:
		fl.add_child(_chip(tr(a[1]), arch_f == a[0], _set_f.bind("arch", a[0])))
	fl.add_child(Control.new())
	for ty in [["", "All"], ["CH", "Character"], ["TC", "Technique"], ["EQ", "Equipment"]]:
		fl.add_child(_chip(tr(ty[1]), type_f == ty[0], _set_f.bind("type", ty[0])))
	body.add_child(fl)
	var fl2 := HBoxContainer.new()
	fl2.position = Vector2(16, 122)
	fl2.add_theme_constant_override("separation", 4)
	fl2.add_child(_chip(tr("All"), rar_f == "", _set_f.bind("rar", "")))
	for r in MVEconomy.RARITIES:
		fl2.add_child(_chip(r, rar_f == r, _set_f.bind("rar", r)))
	fl2.add_child(_chip(tr("Owned only"), owned_only, _set_f.bind("owned", "")))
	body.add_child(fl2)
	# ricerca su una riga dedicata: non invade il pannello dettagli sui display intermedi.
	search.position = Vector2(16, 166)
	search.size = Vector2(maxf(160.0, vs.x - 412.0), 40)
	# griglia
	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 216)
	sc.size = Vector2(vs.x - 380, vs.y - 226)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_sc = sc
	var keep := _scroll
	sc.ready.connect(func(): sc.set_deferred("scroll_vertical", keep))
	var grid := GridContainer.new()
	grid.columns = int((vs.x - 400) / 122)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)
	for id in _ids():
		grid.add_child(_cell(id))
	_side(vs)
	if search.get_parent() == self:
		move_child(search, get_child_count() - 1)


## Layout verticale per telefoni e finestre strette: filtri, griglia e dettagli condividono uno scroll.
func _build_compact(vs: Vector2) -> void:
	var filter_scroll := ScrollContainer.new()
	filter_scroll.position = Vector2(10, 76)
	filter_scroll.size = Vector2(vs.x - 20, 140)
	filter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var filters := VBoxContainer.new()
	filters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filters.add_theme_constant_override("separation", 4)
	filter_scroll.add_child(filters)
	var faction_row := HFlowContainer.new()
	faction_row.add_theme_constant_override("h_separation", 4)
	faction_row.add_theme_constant_override("v_separation", 4)
	for a in [["", "All"], ["AS", "ASSAULT"], ["DO", "DOMINION"], ["DE", "DECEPTION"]]:
		faction_row.add_child(_chip(tr(a[1]), arch_f == a[0], _set_f.bind("arch", a[0])))
	filters.add_child(faction_row)
	var type_row := HFlowContainer.new()
	type_row.add_theme_constant_override("h_separation", 4)
	type_row.add_theme_constant_override("v_separation", 4)
	for ty in [["", "All"], ["CH", "Character"], ["TC", "Technique"], ["EQ", "Equipment"]]:
		type_row.add_child(_chip(tr(ty[1]), type_f == ty[0], _set_f.bind("type", ty[0])))
	filters.add_child(type_row)
	var rarity_row := HFlowContainer.new()
	rarity_row.add_theme_constant_override("h_separation", 4)
	rarity_row.add_theme_constant_override("v_separation", 4)
	rarity_row.add_child(_chip(tr("All"), rar_f == "", _set_f.bind("rar", "")))
	for rarity in MVEconomy.RARITIES:
		rarity_row.add_child(_chip(rarity, rar_f == rarity, _set_f.bind("rar", rarity)))
	rarity_row.add_child(_chip(tr("Owned only"), owned_only, _set_f.bind("owned", "")))
	filters.add_child(rarity_row)
	body.add_child(filter_scroll)
	search.position = Vector2(10, 224)
	search.size = Vector2(vs.x - 20, 40)
	var sc := ScrollContainer.new()
	sc.position = Vector2(10, 272)
	sc.size = Vector2(vs.x - 20, vs.y - 282)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_sc = sc
	var keep := _scroll
	sc.ready.connect(func(): sc.set_deferred("scroll_vertical", keep))
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	sc.add_child(content)
	var grid := GridContainer.new()
	grid.columns = clampi(int((vs.x - 40) / 122.0), 2, 5)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(grid)
	var ids := _ids()
	for id in ids:
		grid.add_child(_cell(id))
	if ids.is_empty():
		var empty := UIKit.label(tr("No cards match these filters. Try changing your search or filters."), 16, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(vs.x - 44, 80)
		grid.add_child(empty)
	_side(vs, true, content)


func _set_f(kind: String, v: String) -> void:
	match kind:
		"arch":
			arch_f = v
			_sc = null
		"rar":
			rar_f = v
			_sc = null
		"type":
			type_f = v
			_sc = null
		"owned":
			owned_only = not owned_only
			_sc = null
		"sel": sel_id = v
	_build()


func _chip(text: String, on: bool, cb: Callable) -> Button:
	var b := UIKit.button(text, cb, Vector2(0, 40), 16)
	if on:
		UIKit.select_style(b, MVEconomy.GOLD_COL, 10)
	return b


func _cell(id: String) -> Control:
	var cs := Vector2(112, 157)
	var tile := Control.new()
	tile.custom_minimum_size = Vector2(120, 184)
	var card_data := MVCards.card(id)
	var accent: Color = MVEconomy.RARITY_COLOR[String(card_data.get("rarity", "Common"))]
	var frame := Panel.new()
	frame.size = Vector2(118, 180)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("080E17", 0.98), accent, 10, false))
	tile.add_child(frame)
	var cv := MVCardView.new()
	cv.position = Vector2(3, 3)
	cv.setup_card(card_data, cs)
	cv.clicked.connect(func(_v): _set_f("sel", id))
	var n := MVEconomy.owned(id)
	if n == 0:
		cv.modulate = Color(1, 1, 1, 0.3)
	tile.add_child(cv)
	var counter := PanelContainer.new()
	counter.position = Vector2(5, 164)
	counter.size = Vector2(108, 16)
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("050A11", 0.98), accent, 7, n > 0))
	var tag := UIKit.label("%s  ·  x%d%s" % [String(card_data["rarity"]).to_upper(), n, "  ★" if MVEconomy.variants(id) > 0 else ""], 9, accent if n > 0 else UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.add_child(tag)
	tile.add_child(counter)
	if id == sel_id:
		var selected := Panel.new()
		selected.mouse_filter = Control.MOUSE_FILTER_IGNORE
		selected.add_theme_stylebox_override("panel", UIKit.box(Color(0, 0, 0, 0), MVEconomy.GOLD_COL, 10, 3))
		selected.size = Vector2(118, 163)
		selected.position = Vector2(0, 0)
		tile.add_child(selected)
	return tile


func _wrap(vb: Control, l: Label, width: float = 310.0) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	vb.add_child(l)


func _side(vs: Vector2, compact: bool = false, target: Control = null) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("0B111A", 0.98), Color("8E7BFF"), 14, true))
	var parent := target if target != null else body
	var panel_w := maxf(0.0, minf(310.0, vs.x - 48.0)) if compact else 310.0
	if compact:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		p.position = Vector2(vs.x - 350, 78)
		p.size = Vector2(334, vs.y - 88)
	parent.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	vb.add_child(UIKit.section_title(tr("CARD DETAILS"), Color("8E7BFF"), 18))
	var ex := MVEconomy.excess_value()
	var ball := UIKit.button(tr("Convert all extra copies (+%d SHARDS)") % ex, func():
		MVEconomy.convert_all_excess()
		UIKit.sfx("pack")
		_build(), Vector2(panel_w, 46), 15)
	ball.disabled = ex == 0
	ball.clip_text = true
	ball.add_theme_font_size_override("font_size", 14)
	vb.add_child(ball)
	if sel_id == "":
		var h := UIKit.label(tr("Select a card to see copies, convert extras or craft it. Up to 3 copies per name go in a deck; you can own more."), 16, UIKit.MUTED)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.custom_minimum_size = Vector2(panel_w, 0)
		vb.add_child(h)
		return
	var c := MVCards.card(sel_id)
	var big := MVCardView.new()
	big.interactive = false
	big.setup_card(c, Vector2(150, 210))
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(panel_w, 212)
	holder.add_child(big)
	vb.add_child(holder)
	var r: String = c["rarity"]
	_wrap(vb, UIKit.label("%s · %s" % [MVCards.name(c), tr(MVEconomy.RARITY_NAME[r])], 17, MVEconomy.RARITY_COLOR[r]), panel_w)
	if MVCards.text(c) != "":
		_wrap(vb, UIKit.label(MVCards.text(c), 14, UIKit.TEXT), panel_w)
	_wrap(vb, UIKit.label(tr("Owned %d · Premium variants %d · Extra %d") % [MVEconomy.owned(sel_id), MVEconomy.variants(sel_id), MVEconomy.excess(sel_id)], 15, UIKit.TEXT), panel_w)
	var gain: int = MVEconomy.excess(sel_id) * int(MVEconomy.SHARD_VALUE[r])
	var bc := UIKit.button(tr("Convert extras (+%d SHARDS)") % gain, func():
		MVEconomy.convert_excess(sel_id)
		UIKit.sfx("pack")
		_build(), Vector2(panel_w, 44), 15)
	bc.disabled = gain == 0
	bc.clip_text = true
	bc.add_theme_font_size_override("font_size", 14)
	vb.add_child(bc)
	var cost := MVEconomy.craft_cost(sel_id)
	var bk := UIKit.button(tr("Craft (%d SHARDS)") % cost, func():
		if MVEconomy.craft(sel_id):
			UIKit.sfx("win", 1.3)
		_build(), Vector2(panel_w, 44), 15)
	bk.disabled = MVEconomy.shards() < cost
	bk.clip_text = true
	bk.add_theme_font_size_override("font_size", 14)
	vb.add_child(bk)


func _on_search(t: String) -> void:
	query = t
	_sc = null
	_build()
	move_child(search, get_child_count() - 1)
