extends Control
## Multiverse: Deck Builder. Un Leader, 40-60 carte, massimo 3 copie per nome, solo carte possedute.
## I mazzi salvati si scelgono in «Gioca» accanto ai mazzi di prova.

var deck := {"name": "", "leader": "E0-L01", "cards": []}
var index := -1                 # -1 = mazzo nuovo
var arch_f := ""
var body: Control
var _sc: ScrollContainer
var _scroll := 0
var msg := ""
var type_f := ""
var query := ""
var search: LineEdit             # fuori da body: resta a fuoco mentre si scrive


func _ready() -> void:
	theme = UIKit.theme()
	UIKit.background(self, Color(0.3, 0.6, 1.0))
	MVCards.load_all()
	search = LineEdit.new()
	search.placeholder_text = tr("Search name or text")
	search.clear_button_enabled = true
	search.text_changed.connect(_on_search)
	if MVEconomy.decks().size() > 0:
		_load(0)
	else:
		deck["name"] = tr("My deck")
	_build()


func _load(i: int) -> void:
	index = i
	deck = MVEconomy.decks()[i].duplicate(true)
	msg = ""


func _count(id: String) -> int:
	return deck["cards"].count(id)


func _build() -> void:
	if body != null:
		_scroll = _sc.scroll_vertical if _sc != null else 0
		body.queue_free()
	body = Control.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(body)
	var vs := get_viewport_rect().size
	var bar := HBoxContainer.new()
	bar.position = Vector2(16, 10)
	bar.size = Vector2(vs.x - 32, 56)
	bar.add_theme_constant_override("separation", 8)
	bar.add_child(UIKit.button(tr("Back"), func(): UIKit.go(get_tree(), "menu"), Vector2(130, 50)))
	for i in MVEconomy.decks().size():
		var di := i
		var b := UIKit.button(String(MVEconomy.decks()[i]["name"]).left(14), _pick.bind(di), Vector2(0, 50), 15)
		if i == index:
			b.add_theme_stylebox_override("normal", UIKit.box(Color(0.3, 0.25, 0.08), MVEconomy.GOLD_COL, 10, 2))
		bar.add_child(b)
	bar.add_child(UIKit.button(tr("New deck"), _new_deck, Vector2(0, 50), 15))
	body.add_child(bar)
	# Leader e filtri
	var row := HBoxContainer.new()
	row.position = Vector2(16, 72)
	row.add_theme_constant_override("separation", 6)
	for lid in ["E0-L01", "E0-L02", "E0-L03"]:
		var ld := MVCards.leader(lid)
		var l2: String = lid
		var b := UIKit.button(MVCards.name(ld), _set_leader.bind(l2), Vector2(0, 40), 15)
		var col: Color = MVCardView.ARCH_COLORS.get(String(ld["arch"]), UIKit.ACCENT)
		b.add_theme_stylebox_override("normal", UIKit.box(col.darkened(0.35) if lid == deck["leader"] else col.darkened(0.75), col, 10, 3 if lid == deck["leader"] else 1))
		row.add_child(b)
	row.add_child(UIKit.label("   " + tr("Cards:"), 15, UIKit.MUTED))
	for a in [["", "All"], ["AS", "ASSAULT"], ["DO", "DOMINION"], ["DE", "DECEPTION"]]:
		var av: String = a[0]
		var b := UIKit.button(tr(a[1]), _set_arch.bind(av), Vector2(0, 40), 14)
		if arch_f == av:
			b.add_theme_stylebox_override("normal", UIKit.box(Color(0.3, 0.25, 0.08), MVEconomy.GOLD_COL, 8, 2))
		row.add_child(b)
	body.add_child(row)
	var row2 := HBoxContainer.new()
	row2.position = Vector2(16, 116)
	row2.add_theme_constant_override("separation", 4)
	for ty in [["", "All"], ["CH", "Character"], ["TC", "Technique"], ["EQ", "Equipment"]]:
		var tv: String = ty[0]
		var tb := UIKit.button(tr(ty[1]), _set_type.bind(tv), Vector2(0, 38), 14)
		if type_f == tv:
			tb.add_theme_stylebox_override("normal", UIKit.box(Color(0.3, 0.25, 0.08), MVEconomy.GOLD_COL, 8, 2))
		row2.add_child(tb)
	body.add_child(row2)
	if search.get_parent() == null:
		add_child(search)
	move_child(search, get_child_count() - 1)
	search.position = Vector2(16 + 4 * 150, 116)
	search.size = Vector2(maxf(220, vs.x - 380 - 16 - 4 * 150), 38)
	# carte possedute: un clic aggiunge
	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 164)
	sc.size = Vector2(vs.x - 380, vs.y - 174)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_sc = sc
	var keep := _scroll
	sc.ready.connect(func(): sc.set_deferred("scroll_vertical", keep))
	var grid := GridContainer.new()
	grid.columns = int((vs.x - 400) / 112)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 24)
	sc.add_child(grid)
	var ids: Array = MVCards.cards.keys()
	ids.sort()
	for id in ids:
		if MVEconomy.owned(id) == 0 or (arch_f != "" and MVCards.card(id)["arch"] != arch_f):
			continue
		if (type_f != "" and MVCards.card(id)["type"] != type_f) or not MVCards.matches(MVCards.card(id), query):
			continue
		grid.add_child(_cell(id))
	if grid.get_child_count() == 0:
		var e := UIKit.label(tr("No cards yet: buy a Structure Deck or a Booster in the Shop."), 18, UIKit.MUTED)
		grid.add_child(e)
	_side(vs)


func _cell(id: String) -> Control:
	var cs := Vector2(102, 143)
	var box := Control.new()
	box.custom_minimum_size = cs + Vector2(0, 18)
	var cv := MVCardView.new()
	cv.setup_card(MVCards.card(id), cs)
	var n := _count(id)
	var cap := mini(MVEconomy.DECK_LIMIT, MVEconomy.owned(id))
	if n >= cap:
		cv.modulate = Color(1, 1, 1, 0.4)
	cv.clicked.connect(func(_v): _add(id))
	box.add_child(cv)
	var tag := UIKit.label("%d/%d" % [n, cap], 14, MVEconomy.GOLD_COL if n > 0 else UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tag.position = Vector2(0, cs.y)
	tag.size = Vector2(cs.x, 18)
	box.add_child(tag)
	return box


func _pick(i: int) -> void:
	_load(i)
	_sc = null
	_build()


func _set_leader(l: String) -> void:
	deck["leader"] = l
	_build()


func _set_arch(a: String) -> void:
	arch_f = a
	_sc = null
	_build()


func _add(id: String) -> void:
	if _count(id) >= mini(MVEconomy.DECK_LIMIT, MVEconomy.owned(id)) or deck["cards"].size() >= MVGame.DECK_MAX:
		return
	deck["cards"].append(id)
	msg = ""
	UIKit.sfx("click")
	_build()


func _remove(id: String) -> void:
	deck["cards"].erase(id)
	msg = ""
	_build()


func _new_deck() -> void:
	index = -1
	deck = {"name": tr("My deck") + " %d" % (MVEconomy.decks().size() + 1), "leader": "E0-L01", "cards": []}
	msg = ""
	_sc = null
	_build()


func _side(vs: Vector2) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(Color("11151B"), 0.92), Color("AEB9C6", 0.4), 12, 2))
	p.position = Vector2(vs.x - 350, 120)
	p.size = Vector2(334, vs.y - 130)
	body.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	var name_e := LineEdit.new()
	name_e.text = deck["name"]
	name_e.max_length = 24
	name_e.text_changed.connect(func(t): deck["name"] = t)
	vb.add_child(name_e)
	var n: int = deck["cards"].size()
	vb.add_child(UIKit.label(tr("%d cards (40-60) · max 3 per name") % n, 16, Color("5FD49A") if n >= MVGame.DECK_MIN else UIKit.TEXT))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(310, vs.y - 380)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var list := VBoxContainer.new()
	sc.add_child(list)
	var uniq: Array = []
	for id in deck["cards"]:
		if not uniq.has(id):
			uniq.append(id)
	uniq.sort_custom(func(a, b): return int(MVCards.card(a)["cost"]) < int(MVCards.card(b)["cost"]) or (int(MVCards.card(a)["cost"]) == int(MVCards.card(b)["cost"]) and a < b))
	for id in uniq:
		var c := MVCards.card(id)
		var cid: String = id
		var b := UIKit.button("%d  %s  x%d" % [int(c["cost"]), MVCards.name(c), _count(id)], func(): _remove(cid), Vector2(300, 32), 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", MVCardView.ARCH_COLORS.get(String(c["arch"]), UIKit.TEXT))
		list.add_child(b)
	if msg != "":
		var m := UIKit.label(msg, 14, UIKit.DANGER if not msg.begins_with("OK") else Color("5FD49A"))
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.custom_minimum_size = Vector2(300, 0)
		vb.add_child(m)
	var hb := HBoxContainer.new()
	hb.add_child(UIKit.button(tr("Save"), _save, Vector2(150, 46), 17))
	var del := UIKit.button(tr("Delete"), func():
		MVEconomy.delete_deck(index)
		_new_deck(), Vector2(150, 46), 17)
	del.disabled = index < 0
	hb.add_child(del)
	vb.add_child(hb)


func _save() -> void:
	if String(deck["name"]).strip_edges() == "":
		deck["name"] = tr("My deck")
	var err := MVEconomy.save_deck(deck.duplicate(true), index)
	if err == "":
		if index < 0:
			index = MVEconomy.decks().size() - 1
		msg = "OK: " + tr("Deck saved: you can pick it in Play.")
	else:
		msg = tr("Not saved: %s") % tr(err)
	_build()


func _set_type(v: String) -> void:
	type_f = v
	_sc = null
	_build()


func _on_search(t: String) -> void:
	query = t
	_sc = null
	_build()
