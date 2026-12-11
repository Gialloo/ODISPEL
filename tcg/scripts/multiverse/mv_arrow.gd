class_name MVArrow
extends Control
## Freccia di mira, come in Hearthstone e Shadowverse: parte dalla carta scelta e segue il dito o il mouse.
## Sopra un bersaglio valido si aggancia al suo centro e diventa del colore del bersaglio.
## Usata anche per un attimo quando attacca la CPU, così si vede chi colpisce chi prima dell'impatto.

var src := Vector2.ZERO
var dst = null              # Vector2 fisso (freccia della CPU) oppure null: segue il puntatore
var snap = null             # centro del bersaglio sotto il puntatore
var col := Color(1.0, 0.85, 0.3)
var active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_d: float) -> void:
	if active:
		queue_redraw()


func _draw() -> void:
	if not active:
		return
	var to: Vector2 = dst if dst != null else (snap if snap != null else get_local_mouse_position())
	if to.distance_to(src) < 30:
		return
	var mid := (src + to) * 0.5 + Vector2(0, -minf(120.0, src.distance_to(to) * 0.25))
	var pts := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var t := float(i) / n
		pts.append(src.lerp(mid, t).lerp(mid.lerp(to, t), t))
	var phase := fmod(Time.get_ticks_msec() / 1000.0 * 3.0, 1.0)
	# alone, poi segmenti che scorrono verso il bersaglio
	draw_polyline(pts, Color(0, 0, 0, 0.45), 14.0, true)
	draw_polyline(pts, Color(col, 0.35), 10.0, true)
	for i in n:
		if (i + int(phase * 2)) % 2 == 0:
			draw_line(pts[i], pts[i + 1], col.lightened(0.25), 6.0, true)
	var dir := (pts[n] - pts[n - 2]).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var tip := to
	var head := PackedVector2Array([tip + dir * 6, tip - dir * 22 + nrm * 15, tip - dir * 22 - nrm * 15])
	draw_colored_polygon(head, Color(0, 0, 0, 0.6))
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 18 + nrm * 11, tip - dir * 18 - nrm * 11]), col.lightened(0.2))
	if snap != null and dst == null:
		draw_arc(to, 26.0 + 4.0 * sin(Time.get_ticks_msec() / 120.0), 0, TAU, 32, col, 4.0, true)
