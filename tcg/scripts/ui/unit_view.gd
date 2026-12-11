class_name UnitView
extends Control
## Un combattente in campo (Personaggio o Leader): illustrazione, ATK e DEF attuali,
## stato esausto/pronto, equipaggiamento, Sigilli del Leader, evidenziazione dei bersagli.

signal clicked(view: UnitView)
signal hovered(view: UnitView)
signal pressed_at(view: UnitView, at: Vector2)   # con drag_enabled: chi la usa decide se è un tocco o un trascinamento

var drag_enabled := false

var uid := -1
var unit: GameState.Unit
var seals := -1            # solo per il Leader
var max_seals := 2
var highlight := Color(0, 0, 0, 0)
var selected := false
var label_text := ""       # etichetta sopra (es. INTERCETTA)

var _art: ColorRect
var _foil: ColorRect
var _hover := false


func setup(u: GameState.Unit, size_px: Vector2) -> UnitView:
	unit = u
	uid = u.uid
	custom_minimum_size = size_px
	size = size_px
	pivot_offset = size_px / 2.0
	var bg := Panel.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.show_behind_parent = true
	bg.size = size_px
	bg.add_theme_stylebox_override("panel", UIKit.box(Color(0.06, 0.07, 0.13), Color(0, 0, 0, 0), 12, 0))
	add_child(bg)
	_art = ColorRect.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = UIKit.shader("card_art")
	m.set_shader_parameter("noise_tex", UIKit.noise_texture())
	var ident: String = CardDB.leader(u.card_id).get("identity", "neutrale") if u.is_leader else CardDB.card(u.card_id).get("identity", "neutrale")
	var col: Color = CardDB.IDENTITY_COLORS[ident]
	m.set_shader_parameter("seed", float(u.card_id.hash() % 1000) / 10.0)
	m.set_shader_parameter("color_a", col)
	m.set_shader_parameter("color_b", col.darkened(0.85).lerp(Color(0.05, 0.05, 0.15), 0.5))
	var variant: String = CardDB.printing(u.printing).get("variant", "standard")
	m.set_shader_parameter("style", 1.0 if variant == "alt_art" else 0.0)
	_art.material = m
	_art.position = Vector2(6, 6)
	_art.size = size_px - Vector2(12, 12)
	add_child(_art)
	if variant != "standard":
		_foil = ColorRect.new()
		_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_foil.show_behind_parent = true
		var fm := ShaderMaterial.new()
		fm.shader = UIKit.shader("foil")
		fm.set_shader_parameter("strength", 0.2)
		_foil.material = fm
		_foil.position = _art.position
		_foil.size = _art.size
		add_child(_foil)
	return self


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func():
		_hover = true
		hovered.emit(self)
		queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		queue_redraw())


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if drag_enabled:
			pressed_at.emit(self, get_global_mouse_position())
		else:
			clicked.emit(self)
		accept_event()


func _process(_d: float) -> void:
	if highlight.a > 0 or selected:
		queue_redraw()


func _draw() -> void:
	if unit == null:
		return
	var f := UIKit.font("bold")
	var r := Rect2(Vector2.ZERO, size)
	var ident: String
	var base_atk := unit.base_atk
	var base_def := unit.base_def
	if unit.is_leader:
		ident = CardDB.leader(unit.card_id)["identity"]
	else:
		ident = CardDB.card(unit.card_id)["identity"]
	var col: Color = CardDB.IDENTITY_COLORS[ident]
	var border := UIKit.GOLD if unit.is_leader else col.lightened(0.2)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), border, 12, 4), r)
	if unit.exhausted:
		# esausto: carta scurita e fascia diagonale, si capisce a colpo d'occhio che non può agire
		draw_rect(Rect2(Vector2(6, 6), size - Vector2(12, 12)), Color(0.02, 0.02, 0.06, 0.68))
		draw_rect(Rect2(Vector2(6, size.y * 0.42 - 14), Vector2(size.x - 12, 26)), Color(0.12, 0.12, 0.2, 0.9))
		draw_string(f, Vector2(0, size.y * 0.42 + 5), "ESAUSTO", HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color(0.7, 0.74, 0.88))
	# nome
	draw_rect(Rect2(Vector2(6, 6), Vector2(size.x - 12, 26)), Color(0, 0, 0, 0.7))
	var fs := 15 if not unit.is_leader else 19
	while fs > 9 and f.get_string_size(unit.name(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 14:
		fs -= 1
	draw_string(f, Vector2(7, 25), unit.name(), HORIZONTAL_ALIGNMENT_CENTER, size.x - 14, fs, Color.WHITE)
	# abilità in breve (parole chiave e attivazioni), così si vede cosa fa senza aprire la carta
	if not unit.is_leader:
		var tags := _tags()
		var x := 8.0
		for t in tags:
			var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12
			if x + tw > size.x - 8:
				break
			draw_style_box(UIKit.box(Color(col.darkened(0.6), 0.95), col.lightened(0.3), 6, 1), Rect2(Vector2(x, 36), Vector2(tw, 20)))
			draw_string(f, Vector2(x + 6, 51), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
			x += tw + 4
	# equipaggiamento
	if not unit.equip.is_empty():
		var en: String = CardDB.card(unit.equip["id"])["name"]
		draw_rect(Rect2(Vector2(6, size.y - 52), Vector2(size.x - 12, 18)), Color(0.35, 0.28, 0.05, 0.85))
		draw_string(f, Vector2(8, size.y - 38), "+ " + en, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16, 12, UIKit.GOLD)
	# ATK e DEF attuali
	var atk := unit.atk()
	var def := unit.def()
	_stat(Vector2(22, size.y - 18), str(atk), Color(0.8, 0.2, 0.2), atk - base_atk)
	_stat(Vector2(size.x - 22, size.y - 18), str(def), Color(0.2, 0.45, 0.85), def - base_def)
	# Sigilli
	if seals >= 0:
		for i in max_seals:
			var c := Vector2(size.x / 2.0 - (max_seals - 1) * 14 + i * 28, size.y - 18)
			var on := i < seals
			draw_circle(c, 10, Color(0.85, 0.65, 0.15) if on else Color(0.15, 0.12, 0.1))
			draw_arc(c, 10, 0, TAU, 24, UIKit.GOLD if on else Color(0.4, 0.3, 0.2), 2.0, true)
			if not on:
				draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), Color(0.6, 0.2, 0.2), 2.0)
	if highlight.a > 0:
		var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 160.0)
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(highlight, 0.25 * pulse), 18, 6), r.grow(10))
		draw_style_box(UIKit.box(Color(highlight, 0.12 * pulse), Color(highlight, 0.6 + 0.4 * pulse), 14, 5), r.grow(4))
	if selected:
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), UIKit.GOLD, 14, 6), r.grow(6))
	if _hover:
		draw_style_box(UIKit.box(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.3), 12, 2), r)
	if label_text != "":
		var lc := highlight if highlight.a > 0 else UIKit.ACCENT
		var ly := size.y * 0.58 - 13   # dentro la carta: non copre le file vicine
		draw_style_box(UIKit.box(Color(0.04, 0.05, 0.12, 0.95), lc, 8, 2), Rect2(Vector2(4, ly), Vector2(size.x - 8, 26)))
		var lfs := 15
		while lfs > 10 and f.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x > size.x - 14:
			lfs -= 1
		draw_string(f, Vector2(4, ly + 19), label_text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, lfs, lc.lightened(0.35))


func _tags() -> PackedStringArray:
	var out: PackedStringArray = []
	var c := CardDB.card(unit.card_id)
	for k in c.get("keywords", []):
		if k == "scatto":
			out.append("Scatto")
	var names := {"on_attack": "In attacco", "on_intercept": "Intercetta", "on_eliminated": "Alla caduta", "on_eliminate_enemy": "Se elimina"}
	for t in c.get("triggers", {}).keys():
		if names.has(t):
			out.append(names[t])
	return out


func _stat(c: Vector2, v: String, col: Color, delta: int) -> void:
	draw_circle(c, 16, col.darkened(0.25))
	var ring := col.lightened(0.4)
	if delta > 0:
		ring = Color(0.4, 1.0, 0.5)
	elif delta < 0:
		ring = Color(1.0, 0.4, 0.4)
	draw_arc(c, 16, 0, TAU, 32, ring, 3.0, true)
	draw_string(UIKit.font("bold"), c + Vector2(-16, 8), v, HORIZONTAL_ALIGNMENT_CENTER, 32, 22, Color.WHITE)
	if delta != 0:
		var dc := Color(0.4, 1.0, 0.5) if delta > 0 else Color(1.0, 0.45, 0.45)
		draw_string_outline(UIKit.font("bold"), c + Vector2(-20, -20), "%+d" % delta, HORIZONTAL_ALIGNMENT_CENTER, 40, 16, 4, Color.BLACK)
		draw_string(UIKit.font("bold"), c + Vector2(-20, -20), "%+d" % delta, HORIZONTAL_ALIGNMENT_CENTER, 40, 16, dc)
