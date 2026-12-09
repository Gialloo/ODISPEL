class_name PackArt
extends Control
## La bustina del Booster disegnata (segnaposto science fantasy).

var title_text := "SET 01"
var glow := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = size * 0.5


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.box(Color(0.12, 0.08, 0.3), UIKit.GOLD, 18, 5), r)
	# bande diagonali animate
	for i in 6:
		var x := 12.0 + fmod(i * 44.0 + t * 30.0, size.x - 24.0)
		draw_line(Vector2(x, 30), Vector2(x, size.y - 30), Color(0.5, 0.4, 1.0, 0.16), 14)
	draw_rect(Rect2(Vector2(0, 0), Vector2(size.x, 26)), Color(0.8, 0.65, 0.25))
	draw_rect(Rect2(Vector2(0, size.y - 26), Vector2(size.x, 26)), Color(0.8, 0.65, 0.25))
	for i in int(size.x / 12):
		draw_line(Vector2(i * 12, 0), Vector2(i * 12 + 6, 26), Color(0.5, 0.4, 0.1), 2)
		draw_line(Vector2(i * 12, size.y - 26), Vector2(i * 12 + 6, size.y), Color(0.5, 0.4, 0.1), 2)
	var c := size * 0.5 + Vector2(0, -20)
	var rr := size.x * 0.28
	var pts := PackedVector2Array([c + Vector2(0, -rr), c + Vector2(rr * 0.65, 0), c + Vector2(0, rr), c + Vector2(-rr * 0.65, 0)])
	draw_colored_polygon(pts, Color(0.35, 0.8, 1.0, 0.35 + 0.15 * sin(t * 3.0)))
	pts.append(pts[0])
	draw_polyline(pts, Color(0.7, 0.95, 1.0), 4, true)
	draw_arc(c, rr * 1.1, 0, TAU, 48, Color(1, 0.85, 0.4, 0.7), 3, true)
	var f := get_theme_default_font()
	draw_string(f, Vector2(0, size.y - 70), "BOOSTER PACK", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color.WHITE)
	draw_string(f, Vector2(0, size.y - 42), title_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, UIKit.GOLD)
	if glow > 0.0:
		draw_rect(r, Color(1, 1, 1, glow))
