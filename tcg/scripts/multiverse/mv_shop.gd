extends Control
## Multiverse: negozio. Booster Standard (GOLD) e Premium (GEMS) da 8 carte con probabilità pubbliche,
## Structure Deck (Starter, Thematic, Competitive): prima copia in GOLD, seconda e terza in GEMS.
## Nessun acquisto in denaro reale in questa build: le GEMS si guadagnano solo giocando.

var rng := RandomNumberGenerator.new()
var body: Control
var wallet: Control
var overlay: Control


var _tab := "structure"   # sezione aperta: «booster» o «structure»

func _ready() -> void:
	theme = UIKit.theme()
	rng.randomize()
	UIKit.background(self, Color(0.78, 0.63, 0.36))
	MVCards.load_all()
	_build()


func _build() -> void:
	if body != null:
		body.queue_free()
	body = Control.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(body)
	UIKit.page_header(body, tr("SHOP"), func(): UIKit.go(get_tree(), "menu"), MVEconomy.wallet_bar(), MVEconomy.GOLD_COL)
	# due sezioni, come negli store di Shadowverse e Yu-Gi-Oh: Booster e Structure Deck (richiesta dell'autore, 11/12/2026)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	if get_viewport_rect().size.x < 900.0:
		var tab_scroll := ScrollContainer.new()
		tab_scroll.position = Vector2(12, 78)
		tab_scroll.size = Vector2(get_viewport_rect().size.x - 24, 54)
		tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		body.add_child(tab_scroll)
		tab_scroll.add_child(tabs)
	else:
		tabs.position = Vector2(24, 78)
		body.add_child(tabs)
	for tb in [["booster", tr("BOOSTER")], ["structure", tr("STRUCTURE DECKS")], ["special", tr("SPECIAL DECKS")]]:
		var key: String = tb[0]
		var b := UIKit.button(tb[1], func(): _tab = key; _build(), Vector2(220 if get_viewport_rect().size.x < 900.0 else 260, 48), 18)
		if _tab == key:
			UIKit.select_style(b, MVEconomy.GOLD_COL, 10)
		tabs.add_child(b)
	if _tab == "booster":
		_build_boosters()
	elif _tab == "special":
		_build_special()
	else:
		_build_structures()


## Special Deck DARK MOLA CHAMPIONS: i tre mazzi e il Mega Pack, ognuno acquistabile da solo.
func _build_special() -> void:
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 132
	sc.offset_left = 16
	sc.offset_right = -16
	sc.offset_bottom = -8
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	vb.add_child(UIKit.section_title("DARK MOLA CHAMPIONS", Color("9B6BFF"), 20))
	var product_scroll := ScrollContainer.new()
	product_scroll.custom_minimum_size = Vector2(0, 430)
	product_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	product_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(product_scroll)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 16)
	product_scroll.add_child(row)
	for p in MVCards.products:
		row.add_child(_special_cell(p))
	var note := UIKit.label(tr("Each Special Deck: FOIL Leader + 40-card Main Deck, ready in My decks. The Mega Pack contains the three Special Decks. Prices not decided yet: free in the Closed Alpha."), 14, UIKit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(maxf(0.0, get_viewport_rect().size.x - 64.0), 0)
	vb.add_child(note)


func _special_cell(p: Dictionary) -> VBoxContainer:
	var pid := String(p["product_id"])
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 6)
	cell.custom_minimum_size = Vector2(240, 0)
	var did = p.get("deck")
	if did != null:
		var bx := MVDeckBox.new().setup(MVCards.deck(String(did)))
		bx.custom_minimum_size = Vector2(230, 280)
		var d2 := String(did)
		bx.gui_input.connect(func(e): if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed: _show_list(d2))
		cell.add_child(bx)
	else:
		# Mega Pack: i tre Leader FOIL in copertina
		var mega := Control.new()
		mega.custom_minimum_size = Vector2(230, 280)
		var k := 0
		for sub in p.get("contains", []):
			var d0 := MVCards.deck(String(MVCards.product(String(sub)).get("deck", "")))
			if d0.is_empty():
				continue
			var u := MVGame.Leader.new()
			u.card_data = MVCards.leader(String(d0["leader"]))
			u.seals = int(u.card_data["seals"])
			var lv := MVCardView.new()
			lv.interactive = false
			lv.variant = true
			lv.setup_unit(null, u, Vector2(110, 154))
			lv.position = Vector2(4 + k * 58, 20 + k * 40)
			mega.add_child(lv)
			k += 1
		cell.add_child(mega)
		cell.add_child(UIKit.label(tr("3 FOIL Leaders · 120 Main Deck cards"), 14, UIKit.MUTED))
	var nm := UIKit.label(String(p["display_name"]), 16, MVEconomy.GOLD_COL)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cell.add_child(nm)
	cell.add_child(UIKit.label(tr("Owned %d") % MVEconomy.product_copies(pid), 15, UIKit.TEXT))
	var pr := MVEconomy.product_price(pid)
	var label := tr("Get (Alpha)") if pr.is_empty() else "%d %s" % [pr[1], String(pr[0]).to_upper()]
	var b := UIKit.button(label, func(): _buy_special(pid), Vector2(230, 44), 16)
	b.disabled = not MVEconomy.can_acquire(pid)
	cell.add_child(b)
	if did != null:
		var d3 := String(did)
		cell.add_child(UIKit.button(tr("Card list"), func(): _show_list(d3), Vector2(230, 40), 16))
	return cell


func _buy_special(pid: String) -> void:
	if MVEconomy.acquire_product(pid):
		UIKit.sfx("pack")
		_build()
		_reveal_leaders(pid)
		return
	_build()


## Dopo l'acquisto: i Leader FOIL del prodotto, grandi, con la loro aura. Tocca per chiudere.
func _reveal_leaders(pid: String) -> void:
	var p := MVCards.product(pid)
	var lids: Array = []
	for pr in p.get("leader_prints", []):
		lids.append(String(pr).trim_suffix("-VF"))
	for sub in p.get("contains", []):
		for pr2 in MVCards.product(String(sub)).get("leader_prints", []):
			lids.append(String(pr2).trim_suffix("-VF"))
	var vs := get_viewport_rect().size
	var compact := vs.x < 900.0
	var cols := mini(3, lids.size())
	var cw := minf(300.0, (vs.x - 80.0 - 20.0 * maxf(0, cols - 1)) / maxf(1, cols))
	if compact:
		cw = minf(180.0, (vs.x - 48.0) * 0.5)
	var sz := Vector2(cw, cw * 1.4)
	var ov := ColorRect.new()
	ov.color = Color(0.02, 0.01, 0.06, 0.94)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var t := UIKit.title(String(p["display_name"]).to_upper(), 24 if compact else 34)
	t.position = Vector2(0, 24)
	t.size = Vector2(vs.x, 50)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(t)
	var card_parent: Control = ov
	var x0 := vs.x * 0.5 - (lids.size() * (sz.x + 20) - 20) * 0.5
	if compact:
		var scroll := ScrollContainer.new()
		scroll.position = Vector2(0, 88)
		scroll.size = Vector2(vs.x, sz.y + 24)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		ov.add_child(scroll)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		scroll.add_child(row)
		card_parent = row
	for i in lids.size():
		var u := MVGame.Leader.new()
		u.card_data = MVCards.leader(String(lids[i]))
		u.seals = int(u.card_data["seals"])
		var cv := MVCardView.new()
		cv.interactive = false
		cv.variant = true
		cv.setup_unit(null, u, sz)
		if compact:
			cv.custom_minimum_size = sz
		else:
			cv.position = Vector2(x0 + i * (sz.x + 20), 96)
		card_parent.add_child(cv)
		MVFx.attach_aura(cv, String(lids[i])).boost = 0.6
		cv.modulate.a = 0.0
		cv.create_tween().tween_property(cv, "modulate:a", 1.0, 0.5).set_delay(0.25 * i)
	var info := UIKit.label(tr("FOIL Leader unlocked · 40 cards in the Collection · deck ready in My decks") if lids.size() == 1 else tr("3 FOIL Leaders unlocked · 120 cards in the Collection · decks ready in My decks"), 13 if compact else 18, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.position = Vector2(10 if compact else 0, 96 + sz.y + 24)
	info.size = Vector2(vs.x - 20 if compact else vs.x, 48 if compact else 30)
	ov.add_child(info)
	var b := UIKit.button(tr("Continue"), func(): ov.queue_free(), Vector2(220, 52), 18)
	b.position = Vector2(vs.x * 0.5 - 110, vs.y - 66)
	ov.add_child(b)

func _build_boosters() -> void:
	var viewport := get_viewport_rect().size
	if viewport.x < 900.0:
		var stack_scroll := ScrollContainer.new()
		stack_scroll.position = Vector2(16, 136)
		stack_scroll.size = Vector2(viewport.x - 32, viewport.y - 144)
		stack_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		body.add_child(stack_scroll)
		var stack := VBoxContainer.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation", 14)
		stack_scroll.add_child(stack)
		stack.add_child(_booster_panel("standard", true))
		stack.add_child(_booster_panel("premium", true))
		var odds_mobile := UIKit.label(_odds_text(), 13, UIKit.MUTED)
		odds_mobile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stack.add_child(odds_mobile)
	else:
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_TOP_WIDE)
		row.offset_top = 136
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 24)
		body.add_child(row)
		row.add_child(_booster_panel("standard"))
		row.add_child(_booster_panel("premium"))
		var odds := UIKit.label(_odds_text(), 14, UIKit.MUTED)
		odds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		odds.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		odds.offset_left = 40
		odds.offset_right = -40
		odds.offset_top = -70
		body.add_child(odds)


## Scaffale degli Structure Deck: una fila per linea, ogni mazzo è una scatola fisica con la carta più rara
## in copertina; sotto, copie possedute, acquisto e lista delle carte.
func _build_structures() -> void:
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 132
	sc.offset_left = 16
	sc.offset_right = -16
	sc.offset_bottom = -8
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	for line in ["Starter", "Thematic", "Competitive"]:
		vb.add_child(UIKit.section_title(tr(line).to_upper(), {"Starter": UIKit.ACCENT, "Thematic": Color("B07CFF"), "Competitive": Color("FF6A5C")}.get(line, UIKit.ACCENT), 20))
		var row_scroll := ScrollContainer.new()
		row_scroll.custom_minimum_size = Vector2(0, 420)
		row_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		row_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(row_scroll)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_theme_constant_override("separation", 18)
		row_scroll.add_child(row)
		for d in MVCards.decks:
			if MVEconomy.LINE.get(d["id"], "") == line:
				row.add_child(_structure_cell(d))
	var note := UIKit.label(tr("First copy with GOLD, second and third with GEMS. Every card can also be obtained by playing and crafting. No real-money purchases in this build."), 14, UIKit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(700, 0)
	vb.add_child(note)


func _structure_cell(d: Dictionary) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 6)
	var bx := MVDeckBox.new().setup(d)
	bx.custom_minimum_size = Vector2(250, 300)
	var did: String = d["id"]
	bx.gui_input.connect(func(e): if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed: _show_list(did))
	cell.add_child(bx)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 8)
	cell.add_child(info)
	info.add_child(UIKit.label(tr("Copies %d/%d") % [MVEconomy.structure_copies(did), MVEconomy.STRUCTURE_MAX], 16, UIKit.TEXT))
	var pr := MVEconomy.structure_price(did)
	if pr.is_empty():
		info.add_child(UIKit.label(tr("Complete"), 16, UIKit.MUTED))
	else:
		var b := UIKit.button("%d %s" % [pr[1], String(pr[0]).to_upper()], func(): _buy_structure(did), Vector2(130, 40), 16)
		b.disabled = (MVEconomy.gold() if pr[0] == "gold" else MVEconomy.gems()) < int(pr[1])
		info.add_child(b)
	cell.add_child(UIKit.button(tr("Card list"), func(): _show_list(did), Vector2(250, 40), 16))
	return cell


## Lista consultabile delle carte del mazzo: miniature con il numero di copie, raggruppate per tipo.
func _show_list(did: String) -> void:
	var d := MVCards.deck(did)
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.82)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var panel := PanelContainer.new()
	var ld := MVCards.leader(String(d["leader"]))
	var col: Color = MVCardView.ARCH_COLORS.get(String(ld["arch"]), UIKit.ACCENT)
	panel.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("090F18", 0.99), col, 16, true))
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 30
	panel.offset_right = -30
	panel.offset_top = 20
	panel.offset_bottom = -20
	ov.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := UIKit.label("%s · %s" % [did, MVCards.localize(String(d["name"]))], 24, col.lightened(0.3))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UIKit.button(tr("Close"), func(): ov.queue_free(), Vector2(140, 44), 18))
	vb.add_child(UIKit.label(tr("Champion: %s · 40 cards") % MVCards.name(ld) + "   ·   " + tr("Cover: %s") % MVCards.name(MVCards.card(MVDeckBox.top_card(d))), 16, UIKit.MUTED))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(inner)
	var counts := {}
	for id in d["cards"]:
		counts[id] = int(counts.get(id, 0)) + 1
	for t in ["CH", "EQ", "TC"]:
		var ids: Array = counts.keys().filter(func(x): return String(MVCards.card(x).get("type", "")) == t)
		if ids.is_empty():
			continue
		ids.sort_custom(func(a, b): return int(MVCards.card(a).get("cost", 0)) < int(MVCards.card(b).get("cost", 0)))
		var n := 0
		for x in ids:
			n += int(counts[x])
		inner.add_child(UIKit.label("%s (%d)" % [tr(String(MVCards.TYPE_NAME.get(t, t))), n], 19, UIKit.GOLD))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 10)
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.add_child(flow)
		for x in ids:
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(120, 186)
			var cv := MVCardView.new().setup_card(MVCards.card(x), Vector2(120, 168))
			holder.add_child(cv)
			var cnt := UIKit.label("×%d" % int(counts[x]), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
			cnt.position = Vector2(0, 166)
			cnt.size = Vector2(120, 20)
			holder.add_child(cnt)
			flow.add_child(holder)


func _booster_panel(kind: String, compact: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	var col: Color = MVEconomy.GOLD_COL if kind == "standard" else MVEconomy.GEMS_COL
	p.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("0B111A", 0.98), col, 16, true))
	if compact:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(0, 150)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	vb.add_child(UIKit.label(tr("STANDARD BOOSTER") if kind == "standard" else tr("PREMIUM BOOSTER"), 22, col))
	var description := UIKit.label(tr("Expansion 0 · 8 cards") + ("" if kind == "standard" else "\n" + tr("Same cards and odds, more premium variants")), 15, UIKit.TEXT)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(description)
	var price := "%d GOLD" % MVEconomy.BOOSTER_GOLD if kind == "standard" else "%d GEMS" % MVEconomy.BOOSTER_GEMS
	var can := MVEconomy.gold() >= MVEconomy.BOOSTER_GOLD if kind == "standard" else MVEconomy.gems() >= MVEconomy.BOOSTER_GEMS
	var b := UIKit.button(tr("Open") + " · " + price, func(): _open(kind), Vector2( minf(300.0, get_viewport_rect().size.x - 72.0) if compact else 300.0, 52), 20)
	b.disabled = not can
	vb.add_child(b)
	return p


func _odds_text() -> String:
	var s := tr("Published odds. Slots 1-4 Common, 5-6 Uncommon, 7 Rare, 8 Rare or higher:") + " "
	var parts: Array = []
	for k in MVEconomy.TOP_SLOT_ODDS:
		parts.append("%s %s%%" % [k, str(MVEconomy.TOP_SLOT_ODDS[k])])
	s += ", ".join(parts) + ". "
	s += tr("Premium variant per card: %s%% (Standard), %s%% (Premium). A variant replaces the standard card and plays exactly the same.") % [str(MVEconomy.VARIANT_ODDS["standard"]), str(MVEconomy.VARIANT_ODDS["premium"])]
	return s


func _structure_row_old(d: Dictionary) -> HBoxContainer:   # vecchia riga di testo, tenuta per riferimento
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var ld := MVCards.leader(d["leader"])
	var col: Color = MVCardView.ARCH_COLORS.get(String(ld["arch"]), UIKit.ACCENT)
	var n := UIKit.label("%s · %s" % [d["id"], MVCards.localize(String(d["name"]))], 17, col)
	n.custom_minimum_size = Vector2(380, 0)
	hb.add_child(n)
	hb.add_child(UIKit.label(tr("Copies %d/%d") % [MVEconomy.structure_copies(d["id"]), MVEconomy.STRUCTURE_MAX], 16, UIKit.TEXT))
	var pr := MVEconomy.structure_price(d["id"])
	var did: String = d["id"]
	if pr.is_empty():
		hb.add_child(UIKit.label(tr("Complete"), 16, UIKit.MUTED))
	else:
		var b := UIKit.button("%d %s" % [pr[1], String(pr[0]).to_upper()], func(): _buy_structure(did), Vector2(160, 40), 16)
		b.disabled = (MVEconomy.gold() if pr[0] == "gold" else MVEconomy.gems()) < int(pr[1])
		hb.add_child(b)
	return hb


func _buy_structure(did: String) -> void:
	if MVEconomy.buy_structure(did):
		UIKit.sfx("pack")
		_toast(tr("Structure Deck added to your Collection: 40 cards."))
	_build()


func _toast(text: String) -> void:
	var l := UIKit.label(text, 20, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -48
	add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


## Apertura: 8 dorsi, si girano uno per uno (o tutti). Le rarità alte e le varianti hanno il loro momento.
func _open(kind: String) -> void:
	var res := MVEconomy.buy_booster(kind, rng)
	if res.is_empty():
		return
	UIKit.sfx("pack")
	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(Color("11151B"), 0.96)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var viewport := get_viewport_rect().size
	var cols := 2 if viewport.x < 900.0 else 4
	var rows := int(ceil(8.0 / float(cols)))
	var gap := 10.0 if cols == 2 else 18.0
	var card_w := minf(140.0, (viewport.x - 40.0 - gap * (cols - 1)) / float(cols))
	var card_h := minf(card_w * 1.4, (viewport.y - 150.0 - gap * (rows - 1)) / float(rows))
	card_w = card_h / 1.4
	var cs := Vector2(card_w, card_h)
	var grid_w := cols * cs.x + (cols - 1) * gap
	var grid_h := rows * cs.y + (rows - 1) * gap
	var x0 := (viewport.x - grid_w) * 0.5
	var y0 := maxf(24.0, (viewport.y - grid_h - 96.0) * 0.5)
	var backs: Array = []
	for i in 8:
		var it: Dictionary = res["cards"][i]
		var slot := Control.new()
		slot.position = Vector2(x0 + (i % cols) * (cs.x + gap), y0 + (i / cols) * (cs.y + gap))
		slot.size = cs
		slot.pivot_offset = cs * 0.5
		overlay.add_child(slot)
		var rarity_col: Color = MVEconomy.RARITY_COLOR[String(it["rarity"])]
		var frame := Panel.new()
		frame.position = Vector2(-4, -4)
		frame.size = cs + Vector2(8, 8)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("070D16", 0.99), rarity_col, 14, true))
		slot.add_child(frame)
		var back := MVCardView.new()
		back.interactive = false
		back.setup_card(MVCards.card(it["id"]), cs)
		back.face_up = false
		back.variant = bool(it["variant"])
		slot.add_child(back)
		var btn := Button.new()
		btn.flat = true
		btn.size = cs
		btn.pressed.connect(func(): _flip(slot, back, it, res["new"].has(it["id"])))
		slot.add_child(btn)
		backs.append([slot, back, it])
	var button_w := minf(240.0, (viewport.x - 40.0) * 0.5)
	var hb := HBoxContainer.new()
	hb.position = Vector2((viewport.x - button_w * 2.0 - 12.0) * 0.5, viewport.y - 68.0)
	hb.add_theme_constant_override("separation", 12)
	hb.add_child(UIKit.button(tr("Reveal all"), func():
		for b in backs:
			_flip(b[0], b[1], b[2], res["new"].has(b[2]["id"])), Vector2(button_w, 52), 16))
	hb.add_child(UIKit.button(tr("Done"), func():
		overlay.queue_free()
		_build(), Vector2(button_w, 52), 16))
	overlay.add_child(hb)

func _flip(slot: Control, cv: MVCardView, it: Dictionary, is_new: bool) -> void:
	if slot.has_meta("open"):
		return
	slot.set_meta("open", true)
	var rar: String = it["rarity"]
	var high := MVEconomy.RARITIES.find(rar) >= 3
	var tw := slot.create_tween()
	tw.tween_property(slot, "scale:x", 0.0, 0.12)
	tw.tween_callback(func():
		cv.face_up = true
		cv._layout()
		cv.queue_redraw()
		var col: Color = MVEconomy.RARITY_COLOR[rar]
		var tag := UIKit.label(rar + ("  " + tr("NEW") if is_new else ""), 16, col, HORIZONTAL_ALIGNMENT_CENTER)
		tag.position = Vector2(0, slot.size.y + 2)
		tag.size = Vector2(slot.size.x, 20)
		slot.add_child(tag)
		if bool(it["variant"]):
			var fr := Panel.new()
			fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fr.add_theme_stylebox_override("panel", UIKit.box(Color(0, 0, 0, 0), MVEconomy.GOLD_COL, 12, 4))
			fr.size = slot.size + Vector2(8, 8)
			fr.position = Vector2(-4, -4)
			slot.add_child(fr)
			var vt := UIKit.label(tr("PREMIUM VARIANT"), 13, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER)
			vt.position = Vector2(0, -20)
			vt.size = Vector2(slot.size.x, 18)
			slot.add_child(vt)
		if bool(it["variant"]) or MVEconomy.RARITIES.find(rar) == MVEconomy.RARITIES.size() - 1:
			UIKit.sfx("legend", 1.0)
		elif high:
			UIKit.sfx("rare", 1.0)
		else:
			UIKit.sfx("draw", 0.9))
	tw.tween_property(slot, "scale:x", 1.0, 0.14)
	if high:
		tw.tween_property(slot, "scale", Vector2(1.08, 1.08), 0.12)
		tw.tween_property(slot, "scale", Vector2.ONE, 0.18)
