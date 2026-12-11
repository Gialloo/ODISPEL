class_name MVCardView
extends Control
## A Multiverse card drawn in code: archetype frame, procedural art, cost gem, ATK/DEF, BLOCK, text.
## Three uses: a card in hand/collection (setup_card), a Character on the Field with its current
## stats (setup_unit) and a Leader with ATK and Seals (setup_leader). Base size 200x280.

signal clicked(view)
signal long_pressed(view)

const BASE := Vector2(200, 280)
const ARCH_COLORS := {"AS": Color(0.95, 0.32, 0.22), "DO": Color(1.0, 0.78, 0.25), "DE": Color(0.62, 0.42, 1.0)}
const RARITY_COLORS := {"C": Color(0.72, 0.74, 0.8), "UC": Color(0.45, 0.85, 0.6), "R": Color(0.35, 0.65, 1.0),
	"SR": Color(0.75, 0.45, 1.0), "SSR": Color(1.0, 0.55, 0.3), "UR": Color(1.0, 0.82, 0.3), "MR": Color(1.0, 0.4, 0.75)}

var card: Dictionary = {}
var game: MVGame = null
var unit = null                 # MVGame.Unit or MVGame.Leader
var inst = null                 # MVGame.CardInst (hand)
var face_up := true
var selected := false
var highlight := Color(0, 0, 0, 0)
var dim := false
var interactive := true
var _art: ColorRect
var _hover := false
var _press_ms := 0


func setup_card(c: Dictionary, size_px: Vector2 = BASE) -> MVCardView:
	card = c
	custom_minimum_size = size_px
	size = size_px
	return self


func setup_unit(g: MVGame, u, size_px: Vector2 = BASE) -> MVCardView:
	game = g
	unit = u
	card = u.card()
	custom_minimum_size = size_px
	size = size_px
	return self


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	resized.connect(_layout)
	_build()


func _gui_input(e: InputEvent) -> void:
	if not interactive:
		return
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch:
		if e.pressed:
			_press_ms = Time.get_ticks_msec()
		else:
			if Time.get_ticks_msec() - _press_ms > 450:
				long_pressed.emit(self)
			else:
				clicked.emit(self)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		long_pressed.emit(self)
		accept_event()


func arch_color() -> Color:
	return ARCH_COLORS.get(String(card.get("arch", "")), Color(0.6, 0.6, 0.7))


func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	var bg := Panel.new()
	bg.name = "Bg"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.show_behind_parent = true
	bg.add_theme_stylebox_override("panel", UIKit.box(Color(0.06, 0.06, 0.12), Color(0, 0, 0, 0), 12, 0))
	add_child(bg)
	_art = ColorRect.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = UIKit.shader("card_art")
	m.set_shader_parameter("noise_tex", UIKit.noise_texture())
	var col := arch_color()
	m.set_shader_parameter("seed", float(String(card.get("id", "x")).hash() % 1000) / 10.0)
	m.set_shader_parameter("color_a", col)
	m.set_shader_parameter("color_b", col.darkened(0.85).lerp(Color(0.05, 0.05, 0.15), 0.5))
	m.set_shader_parameter("style", 1.0 if is_leader() else 0.0)
	m.set_shader_parameter("silhouette", 0.0)
	_art.material = m
	add_child(_art)
	_layout()


func is_leader() -> bool:
	return unit != null and unit.is_leader


func _layout() -> void:
	if _art == null:
		return
	var k := size.x / BASE.x
	var bg := get_node_or_null("Bg")
	if bg != null:
		bg.position = Vector2.ZERO
		bg.size = size
	_art.visible = face_up
	if is_leader():
		_art.position = Vector2(4, 4) * k
		_art.size = size - Vector2(8, 8) * k
	else:
		_art.position = Vector2(8, 38) * k
		_art.size = Vector2(184, 92) * k
	queue_redraw()


func _fs(base: float, k: float, minimum: int = 10) -> int:
	return maxi(minimum, int(round(base * k)))


func _draw() -> void:
	var k := size.x / BASE.x
	var r := Rect2(Vector2.ZERO, size)
	if not face_up:
		_draw_back(k)
		return
	if is_leader():
		_draw_leader(k)
		_overlays(k)
		return
	var ac := arch_color()
	var rc: Color = RARITY_COLORS.get(String(card.get("rarity", "C")), Color.GRAY)
	var bold := UIKit.font("bold")
	var f := UIKit.font("text")
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), rc, int(12 * k), maxi(2, int(4 * k))), r)
	draw_rect(Rect2(Vector2(6, 6) * k, Vector2(188, 30) * k), ac.darkened(0.45))
	var nm := String(card.get("name", "?"))
	var nfs := _fs(15, k, 10)
	while nfs > 8 and bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 148 * k:
		nfs -= 1
	draw_string(bold, Vector2(40, 27) * k, nm, HORIZONTAL_ALIGNMENT_LEFT, 150 * k, nfs, Color.WHITE)
	# cost gem
	var gc := Vector2(20, 20) * k
	var cost_txt := str(int(card.get("cost", 0)))
	draw_circle(gc, 17 * k, Color(0.1, 0.25, 0.55))
	draw_arc(gc, 17 * k, 0, TAU, 32, Color(0.6, 0.85, 1.0), 2.5 * k, true)
	draw_string(bold, gc + Vector2(-17, 7.5) * k, cost_txt, HORIZONTAL_ALIGNMENT_CENTER, 34 * k, _fs(21, k, 12), Color.WHITE)
	# type line
	var ty := 146.0
	var tline := tr(String(MVCards.TYPE_NAME.get(String(card.get("type", "")), "")))
	if card.get("type") == "TC":
		tline += " · " + String(card.get("timing", "MAIN"))
	tline += " · " + String(MVCards.ARCH_NAME.get(String(card.get("arch", "")), ""))
	draw_string(f, Vector2(10, ty) * k, tline, HORIZONTAL_ALIGNMENT_LEFT, 150 * k, _fs(11, k, 8), ac.lightened(0.45))
	draw_string(bold, Vector2(150, ty) * k, String(card.get("rarity", "")), HORIZONTAL_ALIGNMENT_RIGHT, 42 * k, _fs(11, k, 8), rc)
	# keywords + text
	var kws: Array = card.get("keywords", [])
	var txt := MVCards.text(card)
	if not kws.is_empty():
		txt = " ".join(kws) + ("\n" + txt if txt != "" else "")
	var fs := _fs(11.5 if txt.length() < 120 else 10.5, k, 8)
	var room := (240.0 - ty - 6.0) * k
	draw_rect(Rect2(Vector2(6, ty + 5) * k, Vector2(188 * k, room)), Color(0, 0, 0, 0.3))
	if size.x >= 120:
		draw_multiline_string(f, Vector2(10 * k, (ty + 8) * k + fs), txt, HORIZONTAL_ALIGNMENT_LEFT, 180 * k, fs, maxi(1, int(room / (fs * 1.15))), Color(0.96, 0.97, 1.0))
	elif not kws.is_empty():
		draw_string(bold, Vector2(8, ty + 24) * k, " ".join(kws), HORIZONTAL_ALIGNMENT_LEFT, 184 * k, _fs(14, k, 9), Color(1, 0.9, 0.6))
	# stats
	if card.get("type") == "CH":
		var a := int(card["atk"])
		var d := int(card["def"])
		var ac2 := Color.WHITE
		var dc2 := Color.WHITE
		if game != null and unit != null:
			var ca := game.atk(unit)
			var cd := game.defense(unit)
			ac2 = Color(0.5, 1, 0.5) if ca > a else (Color(1, 0.5, 0.5) if ca < a else Color.WHITE)
			dc2 = Color(0.5, 1, 0.5) if cd > d else (Color(1, 0.5, 0.5) if cd < d else Color.WHITE)
			a = ca
			d = cd
		_badge(Vector2(26, 258) * k, 18 * k, str(a), Color(0.85, 0.22, 0.2), ac2)
		_badge(Vector2(174, 258) * k, 18 * k, str(d), Color(0.2, 0.45, 0.9), dc2)
	if int(card.get("block", -1)) > 0:
		_shield(Vector2(100, 260) * k, 16 * k, "BLOCK " + str(int(card["block"])), k)
	if unit != null and not unit.is_leader and unit.equip != null:
		var er := Rect2(Vector2(46, 244) * k, Vector2(108, 26) * k)
		draw_style_box(UIKit.box(Color(0.12, 0.1, 0.05, 0.95), UIKit.GOLD, int(6 * k), 2), er)
		draw_string(bold, er.position + Vector2(0, 18 * k), String(unit.equip.card["name"]), HORIZONTAL_ALIGNMENT_CENTER, er.size.x, _fs(10, k, 8), UIKit.GOLD)
	_overlays(k)


func _draw_leader(k: float) -> void:
	var l: Dictionary = unit.card()
	var ac := arch_color()
	var bold := UIKit.font("bold")
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), UIKit.GOLD, int(14 * k), maxi(3, int(5 * k))), Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(Vector2(6, 186) * k, Vector2(188, 88) * k), Color(0, 0, 0, 0.62))
	var nm := String(l["name"])
	var nfs := _fs(18, k, 10)
	while nfs > 8 and bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 184 * k:
		nfs -= 1
	draw_string(UIKit.font("display"), Vector2(0, 210) * k, nm, HORIZONTAL_ALIGNMENT_CENTER, size.x, nfs, Color.WHITE)
	draw_string(UIKit.font("text"), Vector2(0, 228) * k, tr("LEADER · ") + String(MVCards.ARCH_NAME.get(String(l["arch"]), "")), HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(11, k, 8), ac.lightened(0.4))
	_badge(Vector2(32, 254) * k, 18 * k, str(int(l["atk"])), Color(0.85, 0.22, 0.2), Color.WHITE)
	# seals
	var n := int(unit.seals)
	var tot := int(l["seals"])
	for i in tot:
		var c := Vector2(78 + i * 22, 256) * k
		var on := i < n
		draw_circle(c, 8 * k, UIKit.GOLD if on else Color(0.2, 0.2, 0.25))
		draw_arc(c, 8 * k, 0, TAU, 20, Color(1, 1, 1, 0.6 if on else 0.2), 1.5 * k, true)
	if not unit.ready:
		draw_string(bold, Vector2(0, 30) * k, tr("EXHAUSTED"), HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(14, k, 9), Color(1, 0.6, 0.5))


func _draw_back(k: float) -> void:
	draw_style_box(UIKit.box(Color(0.1, 0.08, 0.2), Color(0.55, 0.45, 0.95), int(12 * k), maxi(2, int(4 * k))), Rect2(Vector2.ZERO, size))
	var c := size / 2.0
	var rr := 38 * k
	var pts := PackedVector2Array([c + Vector2(0, -rr), c + Vector2(rr * 0.62, 0), c + Vector2(0, rr), c + Vector2(-rr * 0.62, 0)])
	draw_colored_polygon(pts, Color(0.55, 0.45, 1.0, 0.35))
	draw_arc(c, rr * 0.9, 0, TAU, 40, Color(0.6, 0.5, 1.0, 0.6), 2 * k, true)


func _badge(c: Vector2, r: float, value: String, col: Color, txt_col: Color) -> void:
	draw_circle(c, r, col.darkened(0.25))
	draw_arc(c, r, 0, TAU, 32, col.lightened(0.4), maxf(1.5, r * 0.12), true)
	draw_string(UIKit.font("bold"), c + Vector2(-r, r * 0.42), value, HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.25), txt_col)


func _shield(c: Vector2, r: float, value: String, k: float) -> void:
	var rr := Rect2(c - Vector2(34, 11) * k, Vector2(68, 22) * k)
	draw_style_box(UIKit.box(Color(0.45, 0.36, 0.1), UIKit.GOLD, int(6 * k), 2), rr)
	draw_string(UIKit.font("bold"), rr.position + Vector2(0, 16 * k), value, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, _fs(11, k, 8), Color.WHITE)


func _overlays(k: float) -> void:
	var r := Rect2(Vector2.ZERO, size)
	if unit != null and not unit.is_leader and not unit.ready:
		draw_style_box(UIKit.box(Color(0.02, 0.02, 0.06, 0.45), Color(0, 0, 0, 0), int(12 * k), 0), r)
		draw_string(UIKit.font("bold"), Vector2(0, size.y * 0.42), tr("EXHAUSTED"), HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(16, k, 9), Color(1, 0.75, 0.6, 0.9))
	if dim:
		draw_style_box(UIKit.box(Color(0.02, 0.02, 0.06, 0.5), Color(0, 0, 0, 0), int(12 * k), 0), r)
	if highlight.a > 0:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 180.0)
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(highlight, highlight.a * pulse), int(12 * k), maxi(3, int(5 * k))), r.grow(3 * k))
	if selected:
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), UIKit.GOLD, int(12 * k), maxi(3, int(6 * k))), r.grow(5 * k))
	if _hover and interactive and not selected:
		draw_style_box(UIKit.box(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.35), int(12 * k), 2), r)


func _process(_d: float) -> void:
	if highlight.a > 0:
		queue_redraw()
