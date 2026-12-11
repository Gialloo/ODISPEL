extends Control
## Collezione: archivio personale con filtri, quantità, silhouette delle carte mancanti,
## versioni speciali, NEW e percentuale di completamento del set.

const FILTERS := [
	["all", "Tutte"], ["C", "Common"], ["U", "Uncommon"], ["R", "Rare"], ["E", "Epic"], ["L", "Legendary"],
	["variant", "Variant"], ["alt_art", "Alternative Art"],
	["character", "Personaggi"], ["equipment", "Equipaggiamenti"], ["tactic", "Tattiche"],
	["assalto", "Assalto"], ["guardia", "Guardia"], ["inganno", "Inganno"], ["neutrale", "Neutrale"],
]

var P
var filter := "all"
var grid: GridContainer
var summary: Label
var detail: Control
var newly: Dictionary = {}


func _ready() -> void:
	P = UIKit.profile()
	theme = UIKit.theme()
	UIKit.background(self, Color(0.3, 0.8, 0.7), false)
	UIKit.top_bar(self, "COLLECTION", func():
		_mark_viewed()
		UIKit.go(get_tree(), "menu"))
	# quali versioni sono nuove (mai viste in collezione)
	for pid in P.pd.owned():
		if int(P.pd.owned()[pid]) > 0 and not P.pd.data["viewed"].has(pid):
			newly[pid] = true
	var side := ScrollContainer.new()
	side.position = Vector2(12, 84)
	side.size = Vector2(210, get_viewport_rect().size.y - 96)
	side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(side)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 6)
	side.add_child(fv)
	for f in FILTERS:
		var key: String = f[0]
		var b := UIKit.button(f[1], func():
			filter = key
			_fill(), Vector2(190, 40), 16)
		fv.add_child(b)
	summary = UIKit.label("", 17, UIKit.ACCENT)
	summary.position = Vector2(240, 76)
	add_child(summary)
	var sc := ScrollContainer.new()
	sc.position = Vector2(236, 108)
	sc.size = get_viewport_rect().size - Vector2(248, 116)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	grid = GridContainer.new()
	grid.columns = maxi(3, int((sc.size.x - 10) / 158))
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 16)
	sc.add_child(grid)
	_fill()


func _mark_viewed() -> void:
	for pid in P.pd.owned():
		if int(P.pd.owned()[pid]) > 0:
			P.pd.data["viewed"][pid] = true
	P.pd.save()


func _best_printing(cid: String) -> String:
	var owned: Dictionary = P.pd.owned()
	for suffix in ["-A", "-V", ""]:
		if int(owned.get(cid + suffix, 0)) > 0:
			return cid + suffix
	return ""


func _fill() -> void:
	for ch in grid.get_children():
		ch.queue_free()
	var owned: Dictionary = P.pd.owned()
	var s := Collection.summary(owned)
	summary.text = tr("Possedute %d / %d · Mancanti %d · Versioni speciali %d / %d · Completamento %.0f%% · Filtro: %s") % [
		s["owned_unique"], s["set_size"], s["missing"], s["specials_owned"], s["specials_total"], s["completion"], _filter_name()]
	var entries: Array = []   # [printing_id, silhouette, count]
	if filter == "variant" or filter == "alt_art":
		var suffix := "-V" if filter == "variant" else "-A"
		for cid in CardDB.card_order:
			var pid: String = cid + suffix
			if CardDB.printings.has(pid):
				entries.append([pid, int(owned.get(pid, 0)) == 0, int(owned.get(pid, 0))])
	else:
		for cid in CardDB.card_order:
			var c := CardDB.card(cid)
			if filter in CardDB.RARITIES and c["rarity"] != filter:
				continue
			if filter in ["character", "equipment", "tactic"] and c["type"] != filter:
				continue
			if filter in CardDB.IDENTITIES and c["identity"] != filter:
				continue
			var best := _best_printing(cid)
			entries.append([best if best != "" else cid, best == "", Collection.count_card(owned, cid)])
	for e in entries:
		var pid: String = e[0]
		var cv := CardView.new()
		cv.silhouette = e[1]
		cv.setup(pid, Vector2(146, 204))
		var is_new := false
		for p2 in CardDB.printings_of(CardDB.card_of_printing(pid)):
			if newly.has(p2):
				is_new = true
		cv.badge = "NEW" if is_new and not e[1] else ("x%d" % e[2] if e[2] > 0 else "")
		cv.clicked.connect(func(_v):
			UIKit.hide_preview(self)
			_show_detail(CardDB.card_of_printing(pid)))
		UIKit.attach_preview(self, cv)
		grid.add_child(cv)


func _filter_name() -> String:
	for f in FILTERS:
		if f[0] == filter:
			return f[1]
	return ""


func _show_detail(cid: String) -> void:
	if detail != null:
		detail.queue_free()
	var vs := get_viewport_rect().size
	detail = ColorRect.new()
	(detail as ColorRect).color = Color(0.01, 0.01, 0.05, 0.92)
	detail.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(detail)
	var owned: Dictionary = P.pd.owned()
	var best := _best_printing(cid)
	var big := CardView.new()
	big.interactive = false
	big.silhouette = best == ""
	big.setup(best if best != "" else cid, Vector2(300, 420))
	big.position = Vector2(60, maxf(20, vs.y * 0.5 - 210))
	detail.add_child(big)
	var c := CardDB.card(cid)
	var vb := VBoxContainer.new()
	vb.position = Vector2(400, 40)
	detail.add_child(vb)
	vb.add_child(UIKit.title(c["name"] if best != "" else "Carta non ancora trovata", 34))
	vb.add_child(UIKit.label("%s · %s · %s · Card ID %s" % [CardDB.RARITY_NAMES[c["rarity"]], CardDB.TYPE_NAMES[c["type"]], CardDB.IDENTITY_NAMES[c["identity"]], cid], 18, UIKit.MUTED))
	vb.add_child(UIKit.label("Versioni (tutte con costo, statistiche ed effetto identici):", 18, UIKit.TEXT))
	var hb := HBoxContainer.new()
	for pid in CardDB.printings_of(cid):
		var col := VBoxContainer.new()
		var n := int(owned.get(pid, 0))
		var sm := CardView.new()
		sm.silhouette = n == 0
		sm.setup(pid, Vector2(130, 182))
		var ppid: String = pid
		sm.clicked.connect(func(_v):
			if n > 0:
				big.printing_id = ppid
				big.card_id = cid
				big.silhouette = false
				big.refresh())
		col.add_child(sm)
		col.add_child(UIKit.label("%s\nx%d · %s" % [CardDB.printing(pid)["label"], n, pid], 14, UIKit.GOLD if n > 0 else UIKit.MUTED))
		hb.add_child(col)
	vb.add_child(hb)
	vb.add_child(UIKit.button("Chiudi", func():
		detail.queue_free()
		detail = null, Vector2(200, 56)))
