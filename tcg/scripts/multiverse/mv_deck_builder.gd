extends Control
## Multiverse: Deck Builder. Un Leader, 40 carte (regole 0.7), massimo 3 copie per nome, solo carte possedute.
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
var cost_f := -1                 # filtro per costo (QoL 13/12/2026): -1 tutti, 6 = 6 o più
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
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	for i in MVEconomy.decks().size():
		var di := i
		var b := UIKit.button(String(MVEconomy.decks()[i]["name"]).left(10), _pick.bind(di), Vector2(0, 50), 16)
		if i == index:
			UIKit.select_style(b, MVEconomy.GOLD_COL, 10)
		tabs.add_child(b)
	tabs.add_child(UIKit.button("+ " + tr("New deck"), _new_deck, Vector2(0, 50), 16))
	UIKit.page_header(body, tr("DECK BUILDER"), func(): UIKit.go(get_tree(), "menu"), tabs, Color("5CA8FF"))
	# Leader e filtri
	var row := HBoxContainer.new()
	row.position = Vector2(16, 76)
	row.add_theme_constant_override("separation", 6)
	for lid in MVCards.leader_ids(MVEconomy.owns_leader):   # i Leader dei Special Deck solo se posseduti
		var ld := MVCards.leader(lid)
		var l2: String = lid
		var b := UIKit.button(MVCards.name(ld), _set_leader.bind(l2), Vector2(0, 40), 15)
		var col: Color = MVCardView.ARCH_COLORS.get(String(ld["arch"]), UIKit.ACCENT)
		if lid == deck["leader"]:
			UIKit.select_style(b, col.lightened(0.2), 10)
		else:
			b.add_theme_stylebox_override("normal", UIKit.box(col.darkened(0.75), col.darkened(0.15), 10, 2))
		row.add_child(b)
	body.add_child(row)
	var rowa := HBoxContainer.new()
	rowa.position = Vector2(16, 122)
	rowa.add_theme_constant_override("separation", 4)
	rowa.add_child(UIKit.label(tr("Cards:") + " ", 16, UIKit.MUTED))
	for a in [["", "All"], ["AS", "ASSAULT"], ["DO", "DOMINION"], ["DE", "DECEPTION"]]:
		var av: String = a[0]
		var b := UIKit.button(tr(a[1]), _set_arch.bind(av), Vector2(0, 40), 15)
		if arch_f == av:
			UIKit.select_style(b, MVEconomy.GOLD_COL, 10)
		rowa.add_child(b)
	rowa.add_child(Control.new())
	var row2 := rowa
	for ty in [["", "All"], ["CH", "Character"], ["TC", "Technique"], ["EQ", "Equipment"]]:
		var tv: String = ty[0]
		var tb := UIKit.button(tr(ty[1]), _set_type.bind(tv), Vector2(0, 38), 15)
		if type_f == tv:
			UIKit.select_style(tb, MVEconomy.GOLD_COL, 10)
		row2.add_child(tb)
	# filtro costo: menu compatto in fondo alla riga
	var co := OptionButton.new()
	co.custom_minimum_size = Vector2(0, 38)
	co.add_theme_font_size_override("font_size", 15)
	co.add_item(tr("Cost: all"))
	for cv in range(1, 7):
		co.add_item(tr("Cost %s") % (str(cv) if cv < 6 else "6+"))
	co.select(0 if cost_f < 0 else cost_f)
	co.item_selected.connect(func(i):
		cost_f = -1 if i == 0 else i
		_sc = null
		_build())
	rowa.add_child(co)
	body.add_child(rowa)
	if search.get_parent() == null:
		add_child(search)
	move_child(search, get_child_count() - 1)
	var sx := 16.0 + row.get_combined_minimum_size().x + 10.0
	search.position = Vector2(sx, 76)
	search.size = Vector2(maxf(160, vs.x - 364 - sx), 40)
	# carte possedute: un clic aggiunge
	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 172)
	sc.size = Vector2(vs.x - 380, vs.y - 182)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_sc = sc
	var keep := _scroll
	sc.ready.connect(func(): sc.set_deferred("scroll_vertical", keep))
	var grid := GridContainer.new()
	grid.columns = int((vs.x - 400) / 112)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)
	var ids: Array = MVCards.cards.keys()
	# ordine per costo, poi per numero di carta (QoL): la curva si legge scorrendo
	ids.sort_custom(func(a, b): return int(MVCards.card(a)["cost"]) < int(MVCards.card(b)["cost"]) or (int(MVCards.card(a)["cost"]) == int(MVCards.card(b)["cost"]) and a < b))
	for id in ids:
		var cc := int(MVCards.card(id)["cost"])
		if cost_f > 0 and (cc != cost_f if cost_f < 6 else cc < 6):
			continue
		if MVEconomy.owned(id) == 0 or (arch_f != "" and not MVCards.in_arch(MVCards.card(id), arch_f)):
			continue
		if (type_f != "" and MVCards.card(id)["type"] != type_f) or not MVCards.matches(MVCards.card(id), query):
			continue
		grid.add_child(_cell(id))
	if grid.get_child_count() == 0:
		grid.columns = 1
		var ep := PanelContainer.new()
		ep.custom_minimum_size = Vector2(vs.x - 420, 170)
		var ev := VBoxContainer.new()
		ev.alignment = BoxContainer.ALIGNMENT_CENTER
		ev.add_theme_constant_override("separation", 14)
		var e := UIKit.label(tr("No cards yet: buy a Structure Deck or a Booster in the Shop."), 20, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ev.add_child(e)
		var eb := UIKit.button(tr("Go to the Shop"), func(): UIKit.go(get_tree(), "mv_shop"), Vector2(260, 52), 20)
		eb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		UIKit.select_style(eb, MVEconomy.GOLD_COL, 12)
		ev.add_child(eb)
		ep.add_child(ev)
		grid.add_child(ep)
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
	p.position = Vector2(vs.x - 350, 78)
	p.size = Vector2(334, vs.y - 88)
	body.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	vb.add_child(UIKit.section_title(tr("YOUR DECK"), Color("5CA8FF"), 18))
	var name_e := LineEdit.new()
	name_e.text = deck["name"]
	name_e.max_length = 24
	name_e.text_changed.connect(func(t): deck["name"] = t)
	vb.add_child(name_e)
	var n: int = deck["cards"].size()
	vb.add_child(UIKit.label(tr("%d cards (40) · max 3 per name") % n, 16, Color("5FD49A") if n >= MVGame.DECK_MIN else UIKit.TEXT))
	var pb := ProgressBar.new()
	pb.max_value = MVGame.DECK_MAX
	pb.value = n
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(310, 12)
	var okc := Color("5FD49A") if n >= MVGame.DECK_MIN else Color("5CA8FF")
	pb.add_theme_stylebox_override("background", UIKit.box(Color(0.04, 0.05, 0.1), Color(okc, 0.5), 6, 2))
	var fillb := UIKit.box(okc, Color(0, 0, 0, 0), 6, 0)
	fillb.shadow_color = Color(okc, 0.5)
	fillb.shadow_size = 6
	pb.add_theme_stylebox_override("fill", fillb)
	vb.add_child(pb)
	vb.add_child(_curve())
	var tc := {}
	for id in deck["cards"]:
		var t := String(MVCards.card(id)["type"])
		tc[t] = int(tc.get(t, 0)) + 1
	vb.add_child(UIKit.label(tr("Characters %d · Techniques %d · Equipment %d") % [int(tc.get("CH", 0)), int(tc.get("TC", 0)), int(tc.get("EQ", 0))], 14, UIKit.MUTED))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(310, vs.y - 548)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var list := VBoxContainer.new()
	sc.add_child(list)
	var uniq: Array = []
	for id in deck["cards"]:
		if not uniq.has(id):
			uniq.append(id)
	uniq.sort_custom(func(a, b): return int(MVCards.card(a)["cost"]) < int(MVCards.card(b)["cost"]) or (int(MVCards.card(a)["cost"]) == int(MVCards.card(b)["cost"]) and a < b))
	if uniq.is_empty():
		var hint := UIKit.label(tr("Click a card in the collection to add it here."), 16, UIKit.MUTED)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(300, 0)
		list.add_child(hint)
	for id in uniq:
		var c := MVCards.card(id)
		var cid: String = id
		var b := UIKit.button("%d  %s  x%d" % [int(c["cost"]), MVCards.name(c), _count(id)], func(): _remove(cid), Vector2(300, 36), 16)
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
	# codice del mazzo e completamento automatico (QoL 13/12/2026)
	var hb2 := HBoxContainer.new()
	hb2.add_child(UIKit.button(tr("Copy code"), _copy_code, Vector2(100, 40), 14))
	hb2.add_child(UIKit.button(tr("Paste code"), _paste_code, Vector2(100, 40), 14))
	var cb := UIKit.button(tr("Complete"), _complete, Vector2(100, 40), 14)
	cb.disabled = n >= MVGame.DECK_MAX
	hb2.add_child(cb)
	vb.add_child(hb2)


func _copy_code() -> void:
	DisplayServer.clipboard_set(MVDeckCode.encode(deck))
	msg = "OK: " + tr("Deck code copied.")
	_build()


func _paste_code() -> void:
	var r := MVDeckCode.decode(DisplayServer.clipboard_get())
	if r.has("error"):
		msg = tr(String(r["error"]))
		_build()
		return
	var d: Dictionary = r["deck"]
	var kept := []
	var missing := 0
	for id in d["cards"]:
		if kept.count(id) < MVEconomy.owned(id):
			kept.append(id)
		else:
			missing += 1
	index = -1
	deck = {"name": tr("Imported deck"), "leader": d["leader"], "cards": kept}
	msg = ("OK: " + tr("Deck imported.")) if missing == 0 else tr("Deck imported: %d cards you don't own were left out.") % missing
	_build()


func _complete() -> void:
	var n := MVDeckCode.complete(deck)
	msg = "OK: " + tr("Added %d cards.") % n
	_build()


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


## Curva dei costi del mazzo: una barra per costo 0-6+, con il numero sopra.
func _curve() -> Control:
	var counts := [0, 0, 0, 0, 0, 0, 0]
	for id in deck["cards"]:
		counts[mini(6, int(MVCards.card(id)["cost"]))] += 1
	var top := 1
	for n in counts:
		top = maxi(top, n)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.custom_minimum_size = Vector2(310, 66)
	for i in 7:
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_END
		col.custom_minimum_size = Vector2(38, 66)
		col.add_theme_constant_override("separation", 1)
		var lab := UIKit.label(str(counts[i]) if counts[i] > 0 else "", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		col.add_child(lab)
		var bar := ColorRect.new()
		bar.color = Color("5CA8FF") if counts[i] > 0 else Color(1, 1, 1, 0.08)
		bar.custom_minimum_size = Vector2(38, maxf(3.0, 34.0 * counts[i] / top))
		col.add_child(bar)
		col.add_child(UIKit.label(str(i) if i < 6 else "6+", 12, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
		hb.add_child(col)
	return hb
