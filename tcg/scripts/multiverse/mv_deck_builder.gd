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
	if vs.x < 900.0:
		_build_compact(vs)
		return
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
	# i Leader (anche quelli dei Special Deck) scorrono in orizzontale: la ricerca ha sempre il suo posto
	# e non finisce più sopra il pannello «IL TUO MAZZO» (telefono in orizzontale, 13/12/2026)
	var search_w := 230.0
	var row_w := maxf(200.0, vs.x - 364.0 - 16.0 - search_w - 10.0)
	var row_sc := ScrollContainer.new()
	row_sc.position = Vector2(16, 76)
	row_sc.size = Vector2(minf(row_w, row.get_combined_minimum_size().x), 46)
	row_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.position = Vector2.ZERO
	row_sc.add_child(row)
	body.add_child(row_sc)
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
	if search.get_parent() != null:
		search.get_parent().remove_child(search)
	add_child(search)
	move_child(search, get_child_count() - 1)
	var sx := 16.0 + row_sc.size.x + 10.0
	search.position = Vector2(sx, 76)
	search.size = Vector2(maxf(160.0, vs.x - 364.0 - 16.0 - sx), 40)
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
		var empty_text := tr("No cards match these filters. Try changing your search or filters.") if _has_owned_cards() else tr("No cards yet: buy a Structure Deck or a Booster in the Shop.")
		var e := UIKit.label(empty_text, 20, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ev.add_child(e)
		if not _has_owned_cards():
			var eb := UIKit.button(tr("Go to the Shop"), func(): UIKit.go(get_tree(), "mv_shop"), Vector2(260, 52), 20)
			eb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			UIKit.select_style(eb, MVEconomy.GOLD_COL, 12)
			ev.add_child(eb)
		else:
			var reset := UIKit.button(tr("Clear filters"), _clear_filters, Vector2(220, 46), 17)
			reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ev.add_child(reset)
		ep.add_child(ev)
		grid.add_child(ep)
	_side(vs)


## Deck Builder verticale per telefoni e finestre strette: filtri, carte e lista del mazzo in un unico flusso.
func _build_compact(vs: Vector2) -> void:
	UIKit.page_header(body, tr("DECK BUILDER"), func(): UIKit.go(get_tree(), "menu"), null, Color("5CA8FF"))
	var sc := ScrollContainer.new()
	sc.position = Vector2(10, 74)
	sc.size = Vector2(vs.x - 20, vs.y - 84)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	sc.add_child(content)

	var deck_tabs := HFlowContainer.new()
	deck_tabs.add_theme_constant_override("h_separation", 6)
	deck_tabs.add_theme_constant_override("v_separation", 6)
	for i in MVEconomy.decks().size():
		var di := i
		var tab := UIKit.button(String(MVEconomy.decks()[i]["name"]).left(14), _pick.bind(di), Vector2(0, 38), 13)
		if i == index:
			UIKit.select_style(tab, MVEconomy.GOLD_COL, 9)
		deck_tabs.add_child(tab)
	var new_tab := UIKit.button("+ " + tr("New deck"), _new_deck, Vector2(0, 38), 13)
	deck_tabs.add_child(new_tab)
	content.add_child(deck_tabs)

	content.add_child(UIKit.section_title(tr("CHOOSE YOUR CHAMPION"), MVEconomy.GOLD_COL, 15))
	var leaders := HFlowContainer.new()
	leaders.add_theme_constant_override("h_separation", 8)
	leaders.add_theme_constant_override("v_separation", 8)
	content.add_child(leaders)
	for lid in MVCards.leader_ids(MVEconomy.owns_leader):
		var leader_id := String(lid)
		var ld := MVCards.leader(leader_id)
		var sig: Color = MVFx.LEADER_SIGNATURE.get(leader_id, {"col": UIKit.ACCENT})["col"]
		var lb := Button.new()
		lb.custom_minimum_size = Vector2(112, 166)
		lb.add_theme_stylebox_override("normal", UIKit.box(Color("0A111B", 0.96), Color(sig, 0.85) if leader_id == deck["leader"] else Color(sig, 0.32), 10, 2 if leader_id == deck["leader"] else 1))
		lb.add_theme_stylebox_override("hover", UIKit.box(Color("172333", 0.98), Color(sig, 0.9), 10, 2))
		lb.pressed.connect(_set_leader.bind(leader_id))
		var lv := VBoxContainer.new()
		lv.set_anchors_preset(Control.PRESET_FULL_RECT)
		lv.offset_left = 5
		lv.offset_top = 5
		lv.offset_right = -5
		lv.offset_bottom = -5
		lv.alignment = BoxContainer.ALIGNMENT_CENTER
		lv.add_theme_constant_override("separation", 3)
		lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var champ := MVGame.Leader.new()
		champ.card_data = ld
		champ.seals = int(ld.get("seals", 0))
		var lcv := MVCardView.new()
		lcv.interactive = false
		lcv.setup_unit(null, champ, Vector2(82, 115))
		lcv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv.add_child(lcv)
		var ln := UIKit.label(MVCards.name(ld), 11, sig, HORIZONTAL_ALIGNMENT_CENTER)
		ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv.add_child(ln)
		lb.add_child(lv)
		leaders.add_child(lb)

	content.add_child(UIKit.section_title(tr("CARD FILTERS"), Color("AEB9C6"), 15))
	var arch_row := HFlowContainer.new()
	arch_row.add_theme_constant_override("h_separation", 5)
	arch_row.add_theme_constant_override("v_separation", 5)
	for a in [["", "All"], ["AS", "ASSAULT"], ["DO", "DOMINION"], ["DE", "DECEPTION"]]:
		var av := String(a[0])
		var ab := UIKit.button(tr(String(a[1])), _set_arch.bind(av), Vector2(0, 36), 12)
		if arch_f == av:
			UIKit.select_style(ab, MVEconomy.GOLD_COL, 8)
		arch_row.add_child(ab)
	content.add_child(arch_row)
	var type_row := HFlowContainer.new()
	type_row.add_theme_constant_override("h_separation", 5)
	type_row.add_theme_constant_override("v_separation", 5)
	for ty in [["", "All"], ["CH", "Character"], ["TC", "Technique"], ["EQ", "Equipment"]]:
		var tv := String(ty[0])
		var tb := UIKit.button(tr(String(ty[1])), _set_type.bind(tv), Vector2(0, 36), 12)
		if type_f == tv:
			UIKit.select_style(tb, Color("5CA8FF"), 8)
		type_row.add_child(tb)
	content.add_child(type_row)
	var cost_row := HBoxContainer.new()
	var co := OptionButton.new()
	co.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	co.custom_minimum_size = Vector2(0, 38)
	co.add_item(tr("Cost: all"))
	for cv in range(1, 7):
		co.add_item(tr("Cost %s") % (str(cv) if cv < 6 else "6+"))
	co.select(0 if cost_f < 0 else cost_f)
	co.item_selected.connect(func(i):
		cost_f = -1 if i == 0 else i
		_sc = null
		_build())
	cost_row.add_child(co)
	content.add_child(cost_row)
	if search.get_parent() != null:
		search.get_parent().remove_child(search)
	search.custom_minimum_size = Vector2(0, 40)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(search)

	var ids: Array = MVCards.cards.keys()
	ids.sort_custom(func(a, b): return int(MVCards.card(a)["cost"]) < int(MVCards.card(b)["cost"]) or (int(MVCards.card(a)["cost"]) == int(MVCards.card(b)["cost"]) and a < b))
	var grid := GridContainer.new()
	grid.columns = 2 if vs.x < 390 else 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(grid)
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
		var empty_text := tr("No cards match these filters. Try changing your search or filters.") if _has_owned_cards() else tr("No cards yet: buy a Structure Deck or a Booster in the Shop.")
		content.add_child(UIKit.label(empty_text, 14, UIKit.MUTED))
		if not _has_owned_cards():
			var shop := UIKit.button(tr("Go to the Shop"), func(): UIKit.go(get_tree(), "mv_shop"), Vector2(0, 40), 14)
			shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			content.add_child(shop)
		else:
			var reset := UIKit.button(tr("Clear filters"), _clear_filters, Vector2(0, 40), 14)
			reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			content.add_child(reset)

	_mobile_deck_summary(content, vs)


func _mobile_deck_summary(parent: VBoxContainer, vs: Vector2) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("080E17", 0.98), Color("5CA8FF"), 14, true))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	panel.add_child(vb)
	vb.add_child(UIKit.section_title(tr("YOUR DECK"), Color("5CA8FF"), 16))
	var name_e := LineEdit.new()
	name_e.text = String(deck.get("name", ""))
	name_e.max_length = 24
	name_e.placeholder_text = tr("Deck name")
	name_e.text_changed.connect(func(t): deck["name"] = t)
	vb.add_child(name_e)
	var n: int = deck["cards"].size()
	vb.add_child(UIKit.label(tr("%d / 40 cards · max 3 copies per name") % n, 15, Color("5FD49A") if n >= MVGame.DECK_MIN else UIKit.TEXT))
	var pb := ProgressBar.new()
	pb.max_value = MVGame.DECK_MAX
	pb.value = n
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 12)
	pb.add_theme_stylebox_override("background", UIKit.box(Color("050A11"), Color("5CA8FF", 0.35), 6, 1))
	pb.add_theme_stylebox_override("fill", UIKit.box(Color("5FD49A") if n >= MVGame.DECK_MIN else Color("5CA8FF"), Color(0, 0, 0, 0), 6, 0))
	vb.add_child(pb)
	vb.add_child(_curve())
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, minf(240.0, vs.y * 0.34))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	sc.add_child(list)
	var uniq: Array = []
	for id in deck["cards"]:
		if not uniq.has(id):
			uniq.append(id)
	uniq.sort_custom(func(a, b): return int(MVCards.card(a)["cost"]) < int(MVCards.card(b)["cost"]) or (int(MVCards.card(a)["cost"]) == int(MVCards.card(b)["cost"]) and a < b))
	if uniq.is_empty():
		list.add_child(UIKit.label(tr("Tap cards above to add them to your deck."), 14, UIKit.MUTED))
	for id in uniq:
		var cid := String(id)
		var c := MVCards.card(cid)
		var rm := UIKit.button("%d  %s  ×%d" % [int(c["cost"]), MVCards.name(c), _count(cid)], func(): _remove(cid), Vector2(0, 34), 13)
		rm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rm.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list.add_child(rm)
	vb.add_child(sc)
	if msg != "":
		var ml := UIKit.label(msg, 13, UIKit.DANGER if not msg.begins_with("OK") else Color("5FD49A"))
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(ml)
	var save_row := HFlowContainer.new()
	save_row.add_theme_constant_override("h_separation", 6)
	save_row.add_theme_constant_override("v_separation", 6)
	var save := UIKit.button(tr("Save"), _save, Vector2(0, 42), 14)
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(save)
	var del := UIKit.button(tr("Delete"), func():
		MVEconomy.delete_deck(index)
		_new_deck(), Vector2(0, 42), 14)
	del.disabled = index < 0
	del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(del)
	var complete := UIKit.button(tr("Complete"), _complete, Vector2(0, 42), 14)
	complete.disabled = n >= MVGame.DECK_MAX
	complete.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(complete)
	vb.add_child(save_row)
	var code_row := HFlowContainer.new()
	code_row.add_theme_constant_override("h_separation", 6)
	var copy := UIKit.button(tr("Copy code"), _copy_code, Vector2(0, 38), 12)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_child(copy)
	var paste := UIKit.button(tr("Paste code"), _paste_code, Vector2(0, 38), 12)
	paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_child(paste)
	vb.add_child(code_row)
	parent.add_child(panel)


func _cell(id: String) -> Control:
	var cs := Vector2(102, 143)
	var tile := Control.new()
	tile.custom_minimum_size = Vector2(110, 174)
	var card_data := MVCards.card(id)
	var accent: Color = MVCardView.ARCH_COLORS.get(String(card_data.get("arch", "")), UIKit.ACCENT)
	# Cornice obsidian discreta: la carta resta il fulcro e conserva tutta la propria area interattiva.
	var frame := Panel.new()
	frame.position = Vector2(0, 0)
	frame.size = Vector2(108, 170)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("080E17", 0.98), accent, 10, false))
	tile.add_child(frame)
	var cv := MVCardView.new()
	cv.position = Vector2(3, 3)
	cv.setup_card(card_data, cs)
	var n := _count(id)
	var cap := mini(MVEconomy.DECK_LIMIT, MVEconomy.owned(id))
	if n >= cap:
		cv.modulate = Color(1, 1, 1, 0.4)
	cv.clicked.connect(func(_v): _add(id))
	tile.add_child(cv)
	# Contatore possedute/inserite sempre leggibile, senza coprire illustrazione o testo.
	var counter := PanelContainer.new()
	counter.position = Vector2(5, 148)
	counter.size = Vector2(98, 18)
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("050A11", 0.98), accent, 7, n > 0))
	var tag := UIKit.label("%d / %d IN DECK" % [n, cap], 10, MVEconomy.GOLD_COL if n > 0 else UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.add_child(tag)
	tile.add_child(counter)
	return tile


func _has_owned_cards() -> bool:
	for id in MVCards.cards.keys():
		if MVEconomy.owned(String(id)) > 0:
			return true
	return false


func _clear_filters() -> void:
	arch_f = ""
	type_f = ""
	cost_f = -1
	query = ""
	search.set_block_signals(true)
	search.text = ""
	search.set_block_signals(false)
	_sc = null
	_build()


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
	p.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("0B111A", 0.98), Color("5CA8FF"), 14, true))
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
