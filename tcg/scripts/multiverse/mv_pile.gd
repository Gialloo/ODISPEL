class_name MVPile
extends Control
## Pila di carte coperte sul tavolo, alla OPTCGSim: Mazzo, Scarti e Sigilli (come le Vite).
## kind "deck" / "discard": una pila con lo spessore che cresce col numero di carte e il numero grande sopra.
## kind "seals": i Sigilli rimasti come carte coperte messe di traverso, una sotto l'altra.

var kind := "deck"
var count := 0
var total := 0
var arch := Color(0.6, 0.6, 0.8)
var label := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(k: String, n: int, tot: int, col: Color, text: String) -> void:
	kind = k
	count = n
	total = tot
	arch = col
	label = text
	queue_redraw()


func _back(r: Rect2, faded := false) -> void:
	var base := Color("1E202B") if not faded else Color(0.08, 0.08, 0.1, 0.5)   # H11: metallo scuro
	draw_style_box(MVTheme.metal_box(base, Color(MVTheme.COLD_SILVER, 0.8) if not faded else Color(1, 1, 1, 0.12), 1, 6), r)
	if not faded:
		var c := r.get_center()
		var s := minf(r.size.x, r.size.y) * 0.28
		var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.7, 0), c + Vector2(0, s), c + Vector2(-s * 0.7, 0)])
		draw_colored_polygon(pts, Color(arch, 0.35))


func _draw() -> void:
	var b := UIKit.font("bold")
	var f := UIKit.font("text")
	if kind == "seals":
		var step := (size.y - 26) / maxf(1, total)
		var cw := size.x
		var chh := minf(step - 3, 24)
		for i in total:
			var on := i < count
			var r := Rect2(Vector2(0, 22 + i * step), Vector2(cw, chh))
			_back(r, not on)
			if on:
				draw_rect(Rect2(r.position + Vector2(4, 3), Vector2(r.size.x - 8, 3)), Color(MVTheme.GOLD_LIGHT, 0.85))
		draw_string(b, Vector2(0, 16), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, UIKit.GOLD)
		return
	# pila: fino a 6 strati di spessore
	var layers := clampi(int(ceil(count / 8.0)), 0 if count == 0 else 1, 6)
	var card := Rect2(Vector2(0, 20 + 6), Vector2(size.x - 6, size.y - 26 - 6))
	if count == 0:
		draw_style_box(UIKit.box(Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.18), 6, 2), card)
	for i in layers:
		var off := Vector2(layers - 1 - i, -(layers - 1 - i)) * 1.2
		if kind == "discard" and i == layers - 1:
			draw_style_box(UIKit.box(Color(0.18, 0.06, 0.06), Color(1.0, 0.5, 0.4, 0.8), 6, 2), Rect2(card.position + off, card.size))
		else:
			_back(Rect2(card.position + off, card.size))
	draw_string(b, Vector2(0, 16), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, UIKit.MUTED.lightened(0.3))
	# numero grande su pastiglia scura
	var c := card.get_center()
	draw_circle(c, 19, Color(0.01, 0.01, 0.05, 0.85))
	draw_arc(c, 19, 0, TAU, 28, Color(MVTheme.GOLD, 0.9), 2.0, true)
	draw_string(b, c + Vector2(-19, 8), str(count), HORIZONTAL_ALIGNMENT_CENTER, 38, 22, Color.WHITE)
