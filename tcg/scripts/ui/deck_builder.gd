extends Control
## Deck Builder: elenco dei mazzi, creazione, modifica (Leader, carte, versioni cosmetiche),
## validazione (40 carte, 3 copie per Card ID, identità, carte possedute) e salvataggio.

var P
var editing := {}         # mazzo in modifica {id, name, leader, cards: {printing: n}}
var list_root: Control
var editor: Control
var grid: GridContainer
var deck_box: VBoxContainer
var count_label: Label
var err_label: Label
var name_edit: LineEdit
var type_filter := "all"
var rarity_filter := "all"


func _ready() -> void:
	P = UIKit.profile()
	theme = UIKit.theme()
	UIKit.background(self, Color(0.4, 0.9, 0.6), false)
	_show_list()


func _clear() -> void:
	for ch in get_children():
		if ch is ColorRect and ch.material != null:
			continue
		ch.queue_free()


# ------------------------------------------------------------------ elenco mazzi

func _show_list() -> void:
	_clear()
	UIKit.top_bar(self, "DECK BUILDER", func(): UIKit.go(get_tree(), "menu"))
	var vs := get_viewport_rect().size
	var sc := ScrollContainer.new()
	sc.position = Vector2(40, 90)
	sc.size = Vector2(vs.x - 80, vs.y - 190)
	add_child(sc)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(vs.x - 100, 0)
	sc.add_child(vb)
	var decks: Array = P.pd.decks()
	for i in decks.size():
		var dk: Dictionary = decks[i]
		var errs := DeckValidator.validate(dk, P.pd.owned())
		var row := HBoxContainer.new()
		var l := CardDB.leader(dk.get("leader", ""))
		var info := UIKit.label(tr("%s  ·  Leader %s  ·  %d carte  ·  %s") % [dk.get("name", "Mazzo"), l.get("name", "?"), _total(dk), "valido" if errs.is_empty() else "NON valido: " + String(errs[0])], 20, UIKit.TEXT if errs.is_empty() else UIKit.DANGER)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var idx := i
		row.add_child(UIKit.button("Modifica", func(): _edit(decks[idx].duplicate(true)), Vector2(150, 48), 18))
		row.add_child(UIKit.button("Copia", func():
			var cp: Dictionary = decks[idx].duplicate(true)
			cp["id"] = "deck_%d" % Time.get_ticks_msec()
			cp["name"] = String(cp.get("name", "Mazzo")) + " (copia)"
			P.pd.data["decks"].append(cp)
			P.pd.save()
			_show_list(), Vector2(120, 48), 18))
		row.add_child(UIKit.button("Elimina", func():
			P.pd.delete_deck(decks[idx].get("id", ""))
			_show_list(), Vector2(120, 48), 18))
		vb.add_child(row)
	var nb := HBoxContainer.new()
	nb.position = Vector2(40, vs.y - 86)
	nb.add_child(UIKit.label("Nuovo mazzo con Leader:", 20, UIKit.MUTED))
	for lid in CardDB.leader_order:
		var ll: String = lid
		nb.add_child(UIKit.button(CardDB.leader(ll)["name"], func():
			_edit({"id": "deck_%d" % Time.get_ticks_msec(), "name": "Nuovo mazzo %s" % CardDB.leader(ll)["name"], "leader": ll, "cards": {}}), Vector2(150, 56)))
	add_child(nb)


func _total(dk: Dictionary) -> int:
	var n := 0
	for pid in dk.get("cards", {}):
		n += int(dk["cards"][pid])
	return n


# ------------------------------------------------------------------ editor

func _edit(dk: Dictionary) -> void:
	editing = dk
	_clear()
	var vs := get_viewport_rect().size
	UIKit.top_bar(self, "MODIFICA MAZZO", _show_list)
	# riga dei comandi
	var top := HBoxContainer.new()
	top.position = Vector2(16, 78)
	name_edit = LineEdit.new()
	name_edit.text = editing.get("name", "Mazzo")
	name_edit.custom_minimum_size = Vector2(260, 44)
	name_edit.text_changed.connect(func(t): editing["name"] = t)
	top.add_child(name_edit)
	var lsel := OptionButton.new()
	for i in CardDB.leader_order.size():
		lsel.add_item("Leader: " + CardDB.leader(CardDB.leader_order[i])["name"], i)
		if CardDB.leader_order[i] == editing["leader"]:
			lsel.select(i)
	lsel.custom_minimum_size = Vector2(200, 44)
	lsel.item_selected.connect(func(i):
		editing["leader"] = CardDB.leader_order[i]
		_refresh())
	top.add_child(lsel)
	for t in [["all", "Tutte"], ["character", "Personaggi"], ["equipment", "Equip."], ["tactic", "Tattiche"]]:
		var key: String = t[0]
		top.add_child(UIKit.button(t[1], func():
			type_filter = key
			_refresh(), Vector2(108, 44), 15))
	var rsel := OptionButton.new()
	rsel.add_item("Rarità: tutte")
	for r in CardDB.RARITIES:
		rsel.add_item(CardDB.RARITY_NAMES[r])
	rsel.custom_minimum_size = Vector2(170, 44)
	rsel.item_selected.connect(func(i):
		rarity_filter = "all" if i == 0 else CardDB.RARITIES[i - 1]
		_refresh())
	top.add_child(rsel)
	add_child(top)
	# griglia delle carte possedute
	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 132)
	sc.size = Vector2(vs.x - 420, vs.y - 140)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	grid = GridContainer.new()
	grid.columns = maxi(3, int((sc.size.x - 10) / 132))
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 22)
	sc.add_child(grid)
	# elenco del mazzo
	var right := VBoxContainer.new()
	right.position = Vector2(vs.x - 396, 132)
	right.custom_minimum_size = Vector2(384, vs.y - 140)
	add_child(right)
	count_label = UIKit.label("", 22, UIKit.GOLD)
	right.add_child(count_label)
	var ds := ScrollContainer.new()
	ds.custom_minimum_size = Vector2(384, vs.y - 330)
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(ds)
	deck_box = VBoxContainer.new()
	deck_box.add_theme_constant_override("separation", 4)
	deck_box.custom_minimum_size = Vector2(370, 0)
	ds.add_child(deck_box)
	err_label = UIKit.label("", 15, UIKit.DANGER)
	err_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	err_label.custom_minimum_size = Vector2(380, 40)
	right.add_child(err_label)
	var sb := HBoxContainer.new()
	sb.add_child(UIKit.button("Salva", _save, Vector2(180, 54)))
	sb.add_child(UIKit.button("Svuota", func():
		editing["cards"] = {}
		_refresh(), Vector2(150, 54)))
	right.add_child(sb)
	_refresh()


func _in_deck(cid: String) -> int:
	var n := 0
	for pid in editing["cards"]:
		if CardDB.card_of_printing(pid) == cid:
			n += int(editing["cards"][pid])
	return n


func _refresh() -> void:
	for ch in grid.get_children():
		ch.queue_free()
	var owned: Dictionary = P.pd.owned()
	for cid in CardDB.card_order:
		var c := CardDB.card(cid)
		if not CardDB.legal_for_leader(cid, editing["leader"]):
			continue
		if type_filter != "all" and c["type"] != type_filter:
			continue
		if rarity_filter != "all" and c["rarity"] != rarity_filter:
			continue
		var have := Collection.count_card(owned, cid)
		if have == 0:
			continue
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		var cv := CardView.new().setup(_display_printing(cid), Vector2(122, 171))
		var used := _in_deck(cid)
		cv.badge = "%d/%d" % [used, mini(have, 3)]
		cv.dim = used >= mini(have, 3)
		var ccid: String = cid
		cv.clicked.connect(func(_v): _add(ccid))
		UIKit.attach_preview(self, cv)
		box.add_child(cv)
		grid.add_child(box)
	# elenco a destra
	for ch in deck_box.get_children():
		ch.queue_free()
	var by_card := {}
	for pid in editing["cards"]:
		var n := int(editing["cards"][pid])
		if n <= 0:
			continue
		var cid2 := CardDB.card_of_printing(pid)
		if not by_card.has(cid2):
			by_card[cid2] = []
		by_card[cid2].append([pid, n])
	var ids := by_card.keys()
	ids.sort_custom(func(a, b): return int(CardDB.card(a)["cost"]) * 1000 + CardDB.card_order.find(a) < int(CardDB.card(b)["cost"]) * 1000 + CardDB.card_order.find(b))
	for cid3 in ids:
		for entry in by_card[cid3]:
			var pid2: String = entry[0]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			var c3 := CardDB.card(cid3)
			var lbl := UIKit.label("%d× (%d) %s" % [entry[1], int(c3["cost"]), c3["name"]], 15, CardDB.RARITY_COLORS[c3["rarity"]])
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.clip_text = true
			row.add_child(lbl)
			var vlabel: String = String(CardDB.printing(pid2)["label"]).replace("Alternative Art", "Alt Art").replace("Legendary ", "L. ")
			row.add_child(UIKit.button(vlabel, func(): _cycle_version(pid2), Vector2(104, 34), 12))
			row.add_child(UIKit.button("−", func(): _remove(pid2), Vector2(40, 34), 18))
			row.add_child(UIKit.button("+", func(): _add(cid3), Vector2(40, 34), 18))
			deck_box.add_child(row)
	var total := _total(editing)
	count_label.text = tr("%s · %d / 40 carte") % [CardDB.leader(editing["leader"])["name"], total]
	count_label.add_theme_color_override("font_color", UIKit.GOLD if total == 40 else UIKit.ACCENT)
	var errs := DeckValidator.validate(editing, owned)
	err_label.text = "Mazzo valido." if errs.is_empty() else " · ".join(PackedStringArray(errs.slice(0, 3)))
	err_label.add_theme_color_override("font_color", Color(0.5, 1, 0.6) if errs.is_empty() else UIKit.DANGER)


func _display_printing(cid: String) -> String:
	for pid in editing["cards"]:
		if CardDB.card_of_printing(pid) == cid and int(editing["cards"][pid]) > 0:
			return pid
	var owned: Dictionary = P.pd.owned()
	for suffix in ["-A", "-V", ""]:
		if int(owned.get(cid + suffix, 0)) > 0:
			return cid + suffix
	return cid


func _add(cid: String) -> void:
	var owned: Dictionary = P.pd.owned()
	if _in_deck(cid) >= GameState.MAX_COPIES or _total(editing) >= GameState.DECK_SIZE:
		UIKit.sfx("error")
		return
	# usa la versione già nel mazzo se ne restano copie, altrimenti un'altra posseduta
	var order: Array = []
	for pid in editing["cards"]:
		if CardDB.card_of_printing(pid) == cid:
			order.append(pid)
	for pid in CardDB.printings_of(cid):
		if not (pid in order):
			order.append(pid)
	for pid in order:
		if int(owned.get(pid, 0)) > int(editing["cards"].get(pid, 0)):
			editing["cards"][pid] = int(editing["cards"].get(pid, 0)) + 1
			UIKit.sfx("draw")
			_refresh()
			return
	UIKit.sfx("error")


func _remove(pid: String) -> void:
	var n := int(editing["cards"].get(pid, 0)) - 1
	if n <= 0:
		editing["cards"].erase(pid)
	else:
		editing["cards"][pid] = n
	_refresh()


## Cambia la versione cosmetica di queste copie con la prossima posseduta disponibile.
func _cycle_version(pid: String) -> void:
	var cid := CardDB.card_of_printing(pid)
	var owned: Dictionary = P.pd.owned()
	var all := CardDB.printings_of(cid)
	var start := all.find(pid)
	for k in range(1, all.size()):
		var cand: String = all[(start + k) % all.size()]
		var free := int(owned.get(cand, 0)) - int(editing["cards"].get(cand, 0))
		if free > 0:
			_remove(pid)
			editing["cards"][cand] = int(editing["cards"].get(cand, 0)) + 1
			UIKit.sfx("click")
			_refresh()
			return
	UIKit.sfx("error")


func _save() -> void:
	var errs: Array = P.pd.save_deck(editing.duplicate(true))
	if errs.is_empty():
		UIKit.sfx("coins")
		_show_list()
	else:
		UIKit.sfx("error")
		err_label.text = " · ".join(PackedStringArray(errs.slice(0, 3)))
