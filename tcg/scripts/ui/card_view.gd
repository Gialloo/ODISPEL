class_name CardView
extends Control
## Una carta disegnata: cornice per rarità, colore d'identità, illustrazione procedurale,
## costo, ATK, DEF, Block, testo generato dagli effetti. Variant = foil; Alternative Art =
## illustrazione a tutta carta. Dimensione base 200x280, scala con la dimensione del nodo.

signal clicked(view: CardView)
signal hovered(view: CardView)
signal pressed_at(view: CardView, at: Vector2)   # con drag_enabled: chi la usa decide se è un tocco o un trascinamento

var drag_enabled := false

const BASE := Vector2(200, 280)

var printing_id := ""
var card_id := ""
var leader_id := ""        # se valorizzato disegna il Leader invece di una carta
var face_up := true
var silhouette := false
var badge := ""            # NEW, x3, ecc.
var selected := false
var highlight := Color(0, 0, 0, 0)
var dim := false
var block_mark := false
var interactive := true

var _bg: Panel
var _art: ColorRect
var _foil: ColorRect
var _hover := false


func setup(pid: String, size_px: Vector2 = BASE) -> CardView:
	printing_id = pid
	card_id = CardDB.card_of_printing(pid) if pid != "" else ""
	custom_minimum_size = size_px
	size = size_px
	_build()
	return self


func setup_leader(lid: String, size_px: Vector2 = BASE) -> CardView:
	leader_id = lid
	custom_minimum_size = size_px
	size = size_px
	_build()
	return self


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(func():
		_hover = true
		hovered.emit(self)
		queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		queue_redraw())
	resized.connect(_layout)


func _gui_input(ev: InputEvent) -> void:
	if not interactive:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if drag_enabled:
			pressed_at.emit(self, get_global_mouse_position())
		else:
			clicked.emit(self)
		accept_event()


func variant() -> String:
	var pr := CardDB.printing(printing_id)
	return String(pr.get("variant", "standard"))


func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	_bg = Panel.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.show_behind_parent = true
	add_child(_bg)
	_art = ColorRect.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = UIKit.shader("card_art")
	m.set_shader_parameter("noise_tex", UIKit.noise_texture())
	var ident := "neutrale"
	var seed_v := 1.0
	if leader_id != "":
		ident = CardDB.leader(leader_id).get("identity", "neutrale")
		seed_v = float(leader_id.hash() % 1000) / 10.0
	elif card_id != "":
		ident = CardDB.card(card_id).get("identity", "neutrale")
		seed_v = float(card_id.hash() % 1000) / 10.0
	var col: Color = CardDB.IDENTITY_COLORS.get(ident, Color.GRAY)
	m.set_shader_parameter("seed", seed_v)
	m.set_shader_parameter("color_a", col)
	m.set_shader_parameter("color_b", col.darkened(0.85).lerp(Color(0.05, 0.05, 0.15), 0.5))
	m.set_shader_parameter("style", 1.0 if variant() == "alt_art" else 0.0)
	m.set_shader_parameter("silhouette", 1.0 if silhouette else 0.0)
	_art.material = m
	add_child(_art)
	if variant() != "standard" and face_up and not silhouette:
		_foil = ColorRect.new()
		_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_foil.show_behind_parent = true
		var fm := ShaderMaterial.new()
		fm.shader = UIKit.shader("foil")
		fm.set_shader_parameter("strength", 0.22 if variant() == "variant" else 0.3)
		_foil.material = fm
		add_child(_foil)
	_layout()


func refresh() -> void:
	_build()
	queue_redraw()


func _layout() -> void:
	if _art == null:
		return
	var k := size.x / BASE.x
	_bg.position = Vector2.ZERO
	_bg.size = size
	var bgc := Color(0.1, 0.08, 0.22) if not face_up else Color(0.07, 0.08, 0.14)
	_bg.add_theme_stylebox_override("panel", UIKit.box(bgc, Color(0, 0, 0, 0), int(12 * k), 0))
	_art.visible = face_up
	if variant() == "alt_art" or leader_id != "":
		_art.position = Vector2(4, 4) * k
		_art.size = size - Vector2(8, 8) * k
	else:
		_art.position = Vector2(10, 38) * k
		_art.size = Vector2(180, 98) * k   # illustrazione più bassa: più spazio al testo
	if _foil != null:
		_foil.position = Vector2(3, 3) * k
		_foil.size = size - Vector2(6, 6) * k
		_foil.visible = face_up
	queue_redraw()


func _font() -> Font:
	return UIKit.font("text")


func _bold() -> Font:
	return UIKit.font("bold")


## Corpo del testo: proporzionale alla carta ma mai sotto i 10 px, così si legge anche in mano.
func _fs(base: float, k: float, minimum: int = 10) -> int:
	return maxi(minimum, int(round(base * k)))


func _draw() -> void:
	var k := size.x / BASE.x
	var r := Rect2(Vector2.ZERO, size)
	if not face_up:
		_draw_back(k)
		_draw_overlays(k)
		return
	if leader_id != "":
		_draw_leader(k)
		_draw_overlays(k)
		return
	var c := CardDB.card(card_id)
	if c.is_empty():
		return
	var rar: String = c["rarity"]
	var rc: Color = CardDB.RARITY_COLORS[rar]
	var ic: Color = CardDB.IDENTITY_COLORS[c["identity"]]
	var alt := variant() == "alt_art"
	if silhouette:
		rc = Color(0.3, 0.3, 0.35)
		ic = Color(0.25, 0.25, 0.3)
	# corpo e cornice
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), rc, int(12 * k), maxi(2, int(4 * k))), r)
	if not alt:
		draw_rect(Rect2(Vector2(6, 6) * k, Vector2(188, 30) * k), ic.darkened(0.35))
	var f := _font()
	var name_bg := Color(0, 0, 0, 0.55) if alt else Color(0, 0, 0, 0)
	if alt:
		draw_rect(Rect2(Vector2(6, 6) * k, Vector2(188, 30) * k), name_bg)
	# nome
	var name_text: String = "???" if silhouette else c["name"]
	var nfs := _fs(16, k, 11)
	while nfs > 9 and _bold().get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 150 * k:
		nfs -= 1
	draw_string_outline(_bold(), Vector2(40, 27) * k, name_text, HORIZONTAL_ALIGNMENT_LEFT, 150 * k, nfs, maxi(2, int(3 * k)), Color(0, 0, 0, 0.6))
	draw_string(_bold(), Vector2(40, 27) * k, name_text, HORIZONTAL_ALIGNMENT_LEFT, 150 * k, nfs, Color.WHITE)
	# gemma del costo
	var gc := Vector2(20, 20) * k
	draw_circle(gc, 17 * k, Color(0.1, 0.25, 0.55))
	draw_arc(gc, 17 * k, 0, TAU, 32, Color(0.6, 0.85, 1.0), 2.5 * k, true)
	draw_string(_bold(), gc + Vector2(-17, 7.5) * k, str(int(c["cost"])), HORIZONTAL_ALIGNMENT_CENTER, 34 * k, _fs(21, k, 13), Color.WHITE)
	# riga del tipo
	var ty_y := 152.0 if not alt else 160.0
	if alt:
		draw_rect(Rect2(Vector2(6, 150) * k, Vector2(188, 124) * k), Color(0, 0, 0, 0.62))
	var tline: String = CardDB.TYPE_NAMES[c["type"]]
	if c["type"] == "tactic":
		tline = "Tattica · Reazione" if c.get("speed", "") == "reaction" else "Tattica · Main"
	tline += " · " + CardDB.IDENTITY_NAMES[c["identity"]]
	draw_string(f, Vector2(10, ty_y) * k, tline, HORIZONTAL_ALIGNMENT_LEFT, 168 * k, _fs(11.5, k, 9), ic.lightened(0.5))
	_draw_rarity_symbol(Vector2(184, ty_y - 4) * k, 7 * k, rar, rc)
	# testo
	if not silhouette:
		var txt := CardDB.describe(c)
		var fs := _fs(12.5 if txt.length() < 110 else 11.5, k, 10)
		var room := (238.0 - ty_y - 8.0) * k
		var lines := maxi(1, int(room / (fs * 1.18)))
		draw_rect(Rect2(Vector2(6, ty_y + 5) * k, Vector2(188 * k, room + 4 * k)), Color(0, 0, 0, 0.25))
		draw_multiline_string(f, Vector2(10 * k, (ty_y + 8) * k + fs), txt, HORIZONTAL_ALIGNMENT_LEFT, 180 * k, fs, lines, Color(0.96, 0.97, 1.0))
	# statistiche
	if c["type"] == "character":
		_badge(Vector2(24, 258) * k, 16 * k, str(int(c["atk"])), Color(0.8, 0.2, 0.2), "ATK", k)
		_badge(Vector2(176, 258) * k, 16 * k, str(int(c["def"])), Color(0.2, 0.45, 0.85), "DEF", k)
	_shield(Vector2(100, 260) * k, 14 * k, str(int(c.get("block", 0))), k)
	_draw_overlays(k)


func _draw_leader(k: float) -> void:
	var l := CardDB.leader(leader_id)
	var ic: Color = CardDB.IDENTITY_COLORS[l["identity"]]
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), UIKit.GOLD, int(12 * k), maxi(2, int(5 * k))), Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(Vector2(6, 196) * k, Vector2(188, 78) * k), Color(0, 0, 0, 0.6))
	var f := _font()
	draw_string(UIKit.font("display"), Vector2(0, 218) * k, String(l["name"]).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(25, k, 14), Color.WHITE)
	draw_string(f, Vector2(0, 236) * k, l.get("title", ""), HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(12.5, k, 9), ic.lightened(0.5))
	_badge(Vector2(30, 258) * k, 15 * k, str(int(l["atk"])), Color(0.8, 0.2, 0.2), "ATK", k)
	_badge(Vector2(170, 258) * k, 15 * k, str(int(l["def"])), Color(0.2, 0.45, 0.85), "DEF", k)
	_draw_emblem(Vector2(100, 100) * k, 46 * k, ic)


func _draw_back(k: float) -> void:
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(0.5, 0.4, 0.9), int(12 * k), maxi(2, int(4 * k))), Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(Vector2(12, 12) * k, size - Vector2(24, 24) * k), Color(0.16, 0.12, 0.34), false, 2.0 * k)
	_draw_emblem(size / 2.0, 40 * k, Color(0.55, 0.45, 1.0))


func _draw_emblem(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.62, 0), c + Vector2(0, r), c + Vector2(-r * 0.62, 0)])
	draw_colored_polygon(pts, Color(col, 0.35))
	pts.append(pts[0])
	draw_polyline(pts, col.lightened(0.3), maxf(2.0, r * 0.06), true)
	draw_arc(c, r * 0.9, 0, TAU, 48, Color(col, 0.6), maxf(1.5, r * 0.04), true)
	draw_circle(c, r * 0.18, col.lightened(0.5))


func _draw_rarity_symbol(c: Vector2, r: float, rar: String, col: Color) -> void:
	match rar:
		"C":
			draw_circle(c, r * 0.7, col)
		"U":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
		_:
			var n := 5 if rar == "R" else (6 if rar == "E" else 8)
			var pts := PackedVector2Array()
			for i in n * 2:
				var a := -PI / 2 + i * PI / n
				var rr := r if i % 2 == 0 else r * 0.45
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, col)


func _badge(c: Vector2, r: float, value: String, col: Color, label: String, k: float) -> void:
	draw_circle(c, r, col.darkened(0.2))
	draw_arc(c, r, 0, TAU, 32, col.lightened(0.4), 2.0 * k, true)
	var f := _bold()
	draw_string(f, c + Vector2(-r, r * 0.42), value, HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.2), Color.WHITE)
	if k >= 0.85:
		draw_string(f, c + Vector2(-r, -r - 2 * k), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2, _fs(9, k, 8), col.lightened(0.5))


func _shield(c: Vector2, r: float, value: String, k: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r * 0.2), c + Vector2(0, r * 1.15), c + Vector2(-r, r * 0.2)])
	draw_colored_polygon(pts, Color(0.55, 0.45, 0.15))
	pts.append(pts[0])
	draw_polyline(pts, UIKit.GOLD, 2.0 * k, true)
	draw_string(_bold(), c + Vector2(-r, r * 0.38), value, HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.25), Color.WHITE)


func _draw_overlays(k: float) -> void:
	var r := Rect2(Vector2.ZERO, size)
	if dim:
		draw_style_box(UIKit.box(Color(0.02, 0.02, 0.06, 0.4), Color(0, 0, 0, 0), int(12 * k), 0), r)
	if highlight.a > 0:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 180.0)
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(highlight, highlight.a * pulse), int(12 * k), maxi(3, int(5 * k))), r.grow(3 * k))
	if selected:
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), UIKit.GOLD, int(12 * k), maxi(3, int(6 * k))), r.grow(5 * k))
	if block_mark:
		draw_style_box(UIKit.box(Color(0.6, 0.5, 0.1, 0.35), UIKit.GOLD, int(12 * k), maxi(3, int(5 * k))), r)
		draw_string(_bold(), Vector2(0, size.y * 0.5), "BLOCK", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(26 * k), UIKit.GOLD)
	if _hover and interactive and not selected:
		draw_style_box(UIKit.box(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.35), int(12 * k), 2), r)
	if badge != "":
		var bw := 30.0 + badge.length() * 9.0
		var br := Rect2(Vector2(size.x - bw * k * 0.9 - 4 * k, -8 * k), Vector2(bw, 24) * k * 0.9)
		draw_style_box(UIKit.box(UIKit.DANGER if badge == "NEW" else Color(0.15, 0.2, 0.4), Color.WHITE, int(8 * k), 2), br)
		draw_string(_bold(), br.position + Vector2(0, br.size.y * 0.75), badge, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, int(14 * k), Color.WHITE)


func _process(_d: float) -> void:
	if highlight.a > 0:
		queue_redraw()
