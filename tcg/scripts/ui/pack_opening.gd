extends Control
## Apertura del pacchetto: bustina, apertura animata, rivelazione progressiva, effetti per
## le rarità alte e le versioni speciali, riepilogo. Le carte sono già nella collezione.

var P
var cards: Array = []
var pack: PackArt
var views: Array = []
var revealed := 0
var stage := "pack"   # pack, reveal, summary
var skip_btn: Button
var bottom: HBoxContainer
var auto_t := 0.0


func _ready() -> void:
	P = UIKit.profile()
	theme = UIKit.theme()
	UIKit.background(self, Color(0.6, 0.4, 1.0))
	cards = P.last_pack
	var vs := get_viewport_rect().size
	pack = PackArt.new()
	pack.size = Vector2(240, 340)
	pack.position = vs * 0.5 - pack.size * 0.5
	add_child(pack)
	pack.pivot_offset = pack.size * 0.5
	pack.scale = Vector2(0.6, 0.6)
	pack.create_tween().tween_property(pack, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var hint := UIKit.label("Tocca la bustina per aprirla", 24, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	hint.name = "Hint"
	hint.size = Vector2(vs.x, 40)
	hint.position = Vector2(0, vs.y * 0.5 + 190)
	add_child(hint)
	skip_btn = UIKit.button("Skip", _skip, Vector2(140, 52))
	skip_btn.position = Vector2(vs.x - 160, 16)
	add_child(skip_btn)
	if cards.is_empty():
		UIKit.go(get_tree(), "shop")


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if stage == "pack":
			_open()
		elif stage == "reveal":
			_reveal_next()


func _open() -> void:
	stage = "opening"
	get_node("Hint").queue_free()
	UIKit.sfx("pack")
	var tw := pack.create_tween()
	for i in 6:
		tw.tween_property(pack, "rotation", 0.08 * (1 if i % 2 == 0 else -1), 0.05)
	tw.tween_property(pack, "rotation", 0.0, 0.05)
	tw.tween_property(pack, "glow", 1.0, 0.18)
	tw.parallel().tween_property(pack, "scale", Vector2(1.3, 1.3), 0.18)
	tw.tween_callback(_deal)
	tw.tween_property(pack, "modulate:a", 0.0, 0.2)


func _deal() -> void:
	var vs := get_viewport_rect().size
	var cw := minf(200.0, (vs.x - 120) / 5.0 - 16)
	var sz := Vector2(cw, cw * 1.4)
	var x0 := vs.x * 0.5 - (5 * (cw + 16) - 16) * 0.5
	for i in cards.size():
		var cv := CardView.new()
		cv.face_up = false
		cv.interactive = false
		cv.setup(cards[i]["printing_id"], sz)
		cv.position = vs * 0.5 - sz * 0.5
		cv.pivot_offset = sz * 0.5
		add_child(cv)
		views.append(cv)
		var dest := Vector2(x0 + i * (cw + 16), vs.y * 0.5 - sz.y * 0.5 - 20)
		cv.create_tween().tween_property(cv, "position", dest, 0.3 + i * 0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	stage = "reveal"
	auto_t = -0.4


func _process(delta: float) -> void:
	if stage == "reveal":
		auto_t += delta
		if auto_t >= 0.55:
			auto_t = 0.0
			_reveal_next()


func _reveal_next() -> void:
	if revealed >= views.size():
		return
	var i := revealed
	revealed += 1
	var cv: CardView = views[i]
	var c: Dictionary = cards[i]
	var tw := cv.create_tween()
	tw.tween_property(cv, "scale:x", 0.0, 0.1)
	tw.tween_callback(func():
		cv.face_up = true
		cv.badge = "NEW" if c.get("new", false) else ""
		cv.refresh())
	tw.tween_property(cv, "scale:x", 1.0, 0.12)
	var r: String = c["rarity"]
	if c["variant"] != "standard":
		UIKit.sfx("legend")
		_special(cv, CardDB.printing(c["printing_id"])["label"])
		auto_t = -0.9
	elif r == "L":
		UIKit.sfx("legend")
		_flash(CardDB.RARITY_COLORS["L"], 0.6)
		auto_t = -0.7
	elif r in ["R", "E"]:
		UIKit.sfx("rare", 1.0 if r == "R" else 1.2)
		_flash(CardDB.RARITY_COLORS[r], 0.3)
	else:
		UIKit.sfx("draw")
	if revealed >= views.size():
		_summary()


func _flash(col: Color, a: float) -> void:
	var f := ColorRect.new()
	f.color = Color(col, a)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	var tw := f.create_tween()
	tw.tween_property(f, "color:a", 0.0, 0.5)
	tw.tween_callback(f.queue_free)


func _special(cv: CardView, label: String) -> void:
	_flash(Color(1, 1, 1), 0.7)
	var l := UIKit.label("VERSIONE SPECIALE\n" + label.to_upper(), 30, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.3))
	l.add_theme_constant_override("outline_size", 10)
	l.size = Vector2(get_viewport_rect().size.x, 90)
	l.position = Vector2(0, 40)
	add_child(l)
	cv.create_tween().tween_property(cv, "scale", Vector2(1.12, 1.12), 0.25).set_trans(Tween.TRANS_BACK)
	var tw := l.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


func _skip() -> void:
	if stage == "pack":
		pack.modulate.a = 0.0
		if has_node("Hint"):
			get_node("Hint").queue_free()
		_deal()
	for cv in views:
		cv.position = cv.position
	while revealed < views.size():
		var i := revealed
		revealed += 1
		views[i].face_up = true
		views[i].badge = "NEW" if cards[i].get("new", false) else ""
		views[i].scale = Vector2.ONE
		views[i].refresh()
	_summary()


func _summary() -> void:
	if stage == "summary":
		return
	stage = "summary"
	skip_btn.visible = false
	var vs := get_viewport_rect().size
	var lines: PackedStringArray = []
	for c in cards:
		var pr := CardDB.printing(c["printing_id"])
		lines.append("%s · %s%s%s" % [CardDB.card(c["card_id"])["name"], CardDB.RARITY_NAMES[c["rarity"]], "" if pr["variant"] == "standard" else " · " + pr["label"], "  NEW" if c.get("new", false) else ""])
	var sl := UIKit.label("\n".join(lines), 17, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	sl.size = Vector2(vs.x, 120)
	sl.position = Vector2(0, vs.y - 210)
	add_child(sl)
	UIKit.fade_in(sl, 0.4)
	bottom = HBoxContainer.new()
	bottom.position = Vector2(vs.x * 0.5 - 330, vs.y - 78)
	var again := UIKit.button(tr("Apri un altro (%d)") % BoosterGenerator.price(), func():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var nc: Array = P.pd.buy_pack(rng)
		if nc.is_empty():
			UIKit.sfx("error")
			return
		P.last_pack = nc
		get_tree().reload_current_scene(), Vector2(240, 60))
	again.disabled = P.pd.credits() < BoosterGenerator.price()
	bottom.add_child(again)
	bottom.add_child(UIKit.button("Collection", func(): UIKit.go(get_tree(), "collection"), Vector2(200, 60)))
	bottom.add_child(UIKit.button("Shop", func(): UIKit.go(get_tree(), "shop"), Vector2(200, 60)))
	add_child(bottom)
	var cr := UIKit.label(tr("Crediti: %d") % P.pd.credits(), 22, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	cr.position = Vector2(vs.x - 300, 20)
	cr.size = Vector2(280, 30)
	add_child(cr)
