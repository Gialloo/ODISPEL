class_name TableView
extends Control
## Il tavolo di gioco: tappeto con i colori dei due Leader (shader arena_mat), cornice,
## slot incisi per i tre Personaggi di ogni lato e piedistallo luminoso dei Leader.
## Gli slot liberi si accendono quando la carta scelta si può schierare.

var mat: ColorRect
var col_top := Color(0.6, 0.3, 1.0)
var col_bottom := Color(1.0, 0.35, 0.3)
var slots_top: Array = []      # Rect2 in coordinate locali
var slots_bottom: Array = []
var used_top := 0
var used_bottom := 0
var leaders: Array = []        # [Rect2, Color]
var quiet_slots := false      # Multiverse: slot vuoti appena accennati, compaiono solo quando servono
var glow_bottom := false       # slot liberi accesi (stai per schierare un Personaggio)
var mid_y := 0.0
var side_names := true      # scritte AVVERSARIO / TU (la battaglia Multiverse non le usa: disposizione alla Shadowverse)
## Disposizione «arena» (autore, 14/12/2026): il tavolo diventa il palco a tutto schermo (shader arena_stage),
## senza cornice; le file di Personaggi galleggiano sugli anelli incisi come nei TCG digitali moderni.
var stage := false
var stage_center := Vector2.ZERO
var stage_rows: Array = []     # [Rect2] le due file, in coordinate locali: binario dorato sotto le carte


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ColorRect.new()
	mat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = UIKit.shader("arena_mat")
	mat.material = m
	add_child(mat)


func configure(rect: Rect2, mid: float, top: Color, bottom: Color) -> void:
	position = rect.position
	size = rect.size
	mid_y = mid - rect.position.y
	col_top = top
	col_bottom = bottom
	if mat != null:
		mat.position = Vector2.ZERO
		mat.size = rect.size
		var m: ShaderMaterial = mat.material
		m.set_shader_parameter("col_top", top)
		m.set_shader_parameter("col_bottom", bottom)
		m.set_shader_parameter("mid", mid_y / rect.size.y)
		m.set_shader_parameter("px", rect.size)
		var want := "arena_stage" if stage else "arena_mat"
		if String(m.get_meta("kind", "arena_mat")) != want:
			m.shader = UIKit.shader(want)
			m.set_meta("kind", want)
			m.set_shader_parameter("col_top", top)
			m.set_shader_parameter("col_bottom", bottom)
			m.set_shader_parameter("mid", mid_y / rect.size.y)
			m.set_shader_parameter("px", rect.size)
		if stage:
			m.set_shader_parameter("center", stage_center - rect.position)
			m.set_shader_parameter("scale", maxf(0.5, rect.size.y / 720.0))
	queue_redraw()


func _process(_d: float) -> void:
	if glow_bottom:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if stage:
		_draw_stage_rows()
		_draw_slots()
		return
	# cornice doppia: bordo scuro, filo luminoso, angoli dorati
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(0.02, 0.03, 0.05, 0.92), 26, 5), r.grow(3))
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(UIKit.GOLD, 0.26), 26, 1), r)
	_corners(r.grow(-6), Color("C6A15B", 0.88), 26.0)
	# sottile linea di divisione tra le due metà del campo
	draw_line(Vector2(12, mid_y), Vector2(size.x - 12, mid_y), Color(1, 1, 1, 0.10), 1.0, true)
	# nomi delle metà, incisi
	var f := UIKit.font("bold")
	if side_names:
		draw_string(f, Vector2(18, mid_y - 10), tr("AVVERSARIO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col_top, 0.45))
		draw_string(f, Vector2(18, mid_y + 22), tr("TU"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col_bottom, 0.55))
	# piedistalli dei Leader
	for l in leaders:
		var lr: Rect2 = l[0]
		var lc: Color = l[1]
		var c := Vector2(lr.get_center().x, lr.end.y - 4)
		for i in 4:
			draw_circle(c, lr.size.x * (0.62 - i * 0.1), Color(lc, 0.05 + i * 0.03))
		draw_arc(c, lr.size.x * 0.62, PI, TAU, 40, Color(lc, 0.5), 2.0, true)
	_draw_slots()


## Sotto ogni fila: un'ombra morbida e un binario d'oro con un rombo al centro (disposizione arena).
func _draw_stage_rows() -> void:
	for i in stage_rows.size():
		var rr: Rect2 = stage_rows[i]
		var col := col_top if i == 0 else col_bottom
		draw_style_box(UIKit.box(Color(0.0, 0.0, 0.0, 0.22), Color(col, 0.10), 18, 1), rr.grow(10))
		var y := rr.end.y + 9.0 if i == 1 else rr.position.y - 9.0
		var x0 := rr.position.x + 10.0
		var x1 := rr.end.x - 10.0
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(UIKit.GOLD, 0.35), 1.5, true)
		var cx := (x0 + x1) * 0.5
		var k := 5.0
		draw_colored_polygon(PackedVector2Array([Vector2(cx, y - k), Vector2(cx + k, y), Vector2(cx, y + k), Vector2(cx - k, y)]), Color(UIKit.GOLD, 0.7))
		for sx in [x0, x1]:
			draw_circle(Vector2(sx, y), 2.5, Color(UIKit.GOLD, 0.6))


func _draw_slots() -> void:
	var f := UIKit.font("bold")
	# slot dei Personaggi
	var t := Time.get_ticks_msec() / 1000.0
	for side in 2:
		var arr: Array = slots_top if side == 0 else slots_bottom
		var used: int = used_top if side == 0 else used_bottom
		var col: Color = col_top if side == 0 else col_bottom
		for i in arr.size():
			var sr: Rect2 = arr[i]
			var free := i >= used
			var lit := side == 1 and glow_bottom and i == used   # il Personaggio entra nel primo slot libero
			var a := 0.55 + 0.45 * sin(t * 4.0 + i) if lit else 1.0
			if quiet_slots and not lit:
				if free:
					draw_style_box(UIKit.box(Color(col.darkened(0.7), 0.16), Color(col, 0.12), 12, 1), sr)
				continue
			draw_style_box(UIKit.box(Color(col.darkened(0.7), 0.35 if not lit else 0.25 + 0.2 * a), Color(col, 0.28 if not lit else 0.9 * a), 12, 2 if not lit else 3), sr)
			_corners(sr.grow(4), Color(col.lightened(0.3), 0.7 if not lit else a), 14.0)
			if free:
				# simbolo inciso al centro dello slot vuoto
				var c2 := sr.get_center()
				var k := 18.0
				var pts := PackedVector2Array([c2 + Vector2(0, -k), c2 + Vector2(k * 0.62, 0), c2 + Vector2(0, k), c2 + Vector2(-k * 0.62, 0), c2 + Vector2(0, -k)])
				draw_polyline(pts, Color(col, 0.3 if not lit else 0.9 * a), 2.0, true)
				if lit:
					draw_string(f, Vector2(sr.position.x, sr.end.y - 16), tr("SCHIERA QUI"), HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 14, Color(1, 1, 1, a))


func _corners(r: Rect2, col: Color, len: float) -> void:
	var w := 3.0
	var ps := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var dirs := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i in 4:
		var p: Vector2 = ps[i]
		var dv: Vector2 = dirs[i]
		draw_line(p, p + Vector2(dv.x * len, 0), col, w, true)
		draw_line(p, p + Vector2(0, dv.y * len), col, w, true)
