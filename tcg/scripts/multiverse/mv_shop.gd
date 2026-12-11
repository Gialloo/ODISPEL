extends Control
## Multiverse: negozio. Booster Standard (GOLD) e Premium (GEMS) da 8 carte con probabilità pubbliche,
## Structure Deck (Starter, Thematic, Competitive): prima copia in GOLD, seconda e terza in GEMS.
## Nessun acquisto in denaro reale in questa build: le GEMS si guadagnano solo giocando.

var rng := RandomNumberGenerator.new()
var body: Control
var wallet: Control
var overlay: Control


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
	var bar := HBoxContainer.new()
	bar.position = Vector2(16, 10)
	bar.size = Vector2(size.x - 32, 56)
	bar.add_child(UIKit.button(tr("Back"), func(): UIKit.go(get_tree(), "menu"), Vector2(150, 52)))
	var t := UIKit.label(tr("SHOP"), 32, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(t)
	bar.add_child(MVEconomy.wallet_bar())
	body.add_child(bar)
	# colonna sinistra: i due Booster
	var left := VBoxContainer.new()
	left.position = Vector2(24, 84)
	left.custom_minimum_size = Vector2(420, 0)
	left.add_theme_constant_override("separation", 12)
	body.add_child(left)
	left.add_child(_booster_panel("standard"))
	left.add_child(_booster_panel("premium"))
	var odds := UIKit.label(_odds_text(), 14, UIKit.MUTED)
	odds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	odds.custom_minimum_size = Vector2(420, 0)
	left.add_child(odds)
	# colonna destra: Structure Deck
	var right := VBoxContainer.new()
	right.position = Vector2(470, 84)
	right.add_theme_constant_override("separation", 6)
	body.add_child(right)
	right.add_child(UIKit.label(tr("STRUCTURE DECKS"), 22, MVEconomy.GOLD_COL))
	for line in ["Starter", "Thematic", "Competitive"]:
		right.add_child(UIKit.label(tr(line), 16, UIKit.ACCENT))
		for d in MVCards.decks:
			if MVEconomy.LINE.get(d["id"], "") == line:
				right.add_child(_structure_row(d))
	var note := UIKit.label(tr("First copy with GOLD, second and third with GEMS. Every card can also be obtained by playing and crafting. No real-money purchases in this build."), 14, UIKit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(780, 0)
	right.add_child(note)


func _booster_panel(kind: String) -> PanelContainer:
	var p := PanelContainer.new()
	var col: Color = MVEconomy.GOLD_COL if kind == "standard" else MVEconomy.GEMS_COL
	p.add_theme_stylebox_override("panel", UIKit.box(Color(Color("11151B"), 0.92), col, 12, 2))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	vb.add_child(UIKit.label(tr("STANDARD BOOSTER") if kind == "standard" else tr("PREMIUM BOOSTER"), 22, col))
	vb.add_child(UIKit.label(tr("Expansion 0 · 8 cards") + ("" if kind == "standard" else "\n" + tr("Same cards and odds, more premium variants")), 15, UIKit.TEXT))
	var price := "%d GOLD" % MVEconomy.BOOSTER_GOLD if kind == "standard" else "%d GEMS" % MVEconomy.BOOSTER_GEMS
	var can := MVEconomy.gold() >= MVEconomy.BOOSTER_GOLD if kind == "standard" else MVEconomy.gems() >= MVEconomy.BOOSTER_GEMS
	var b := UIKit.button(tr("Open") + " · " + price, func(): _open(kind), Vector2(300, 52), 20)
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


func _structure_row(d: Dictionary) -> HBoxContainer:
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
	var cs := Vector2(140, 196)
	var w := get_viewport_rect().size.x
	var x0 := w * 0.5 - (4 * cs.x + 3 * 18) * 0.5
	var backs: Array = []
	for i in 8:
		var it: Dictionary = res["cards"][i]
		var slot := Control.new()
		slot.position = Vector2(x0 + (i % 4) * (cs.x + 18), 70 + (i / 4) * (cs.y + 46))
		slot.size = cs
		slot.pivot_offset = cs * 0.5
		overlay.add_child(slot)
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
	var hb := HBoxContainer.new()
	hb.position = Vector2(w * 0.5 - 260, get_viewport_rect().size.y - 80)
	hb.add_theme_constant_override("separation", 20)
	hb.add_child(UIKit.button(tr("Reveal all"), func():
		for b in backs:
			_flip(b[0], b[1], b[2], res["new"].has(b[2]["id"])), Vector2(240, 56)))
	hb.add_child(UIKit.button(tr("Done"), func():
		overlay.queue_free()
		_build(), Vector2(240, 56)))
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
		if high or bool(it["variant"]):
			UIKit.sfx("win", 1.2))
	tw.tween_property(slot, "scale:x", 1.0, 0.14)
	if high:
		tw.tween_property(slot, "scale", Vector2(1.08, 1.08), 0.12)
		tw.tween_property(slot, "scale", Vector2.ONE, 0.18)
