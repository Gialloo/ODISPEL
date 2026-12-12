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
			# H11: carta coperta di traverso con lo stemma del Sigillo; spezzato = stemma spento e incrinato
			draw_style_box(MVTheme.metal_box(Color("1E202B") if on else Color("15161D", 0.7), Color(MVTheme.GOLD, 0.8) if on else Color(MVTheme.COLD_SILVER, 0.35), 1, 4), r)
			var sc := r.get_center()
			var hs := minf(r.size.y * 0.36, 9.0)
			var sh := PackedVector2Array([sc + Vector2(-hs, -hs), sc + Vector2(hs, -hs), sc + Vector2(hs, hs * 0.25), sc + Vector2(0, hs * 1.15), sc + Vector2(-hs, hs * 0.25)])
			draw_colored_polygon(sh, MVTheme.GOLD if on else Color(0.12, 0.12, 0.16))
			draw_polyline(sh + PackedVector2Array([sh[0]]), MVTheme.GOLD_LIGHT if on else Color(MVTheme.COLD_SILVER, 0.6), 1.2, true)
			if on:
				draw_line(r.position + Vector2(6, 3), Vector2(sc.x - hs - 4, r.position.y + 3), Color(MVTheme.GOLD_LIGHT, 0.5), 1.0)
				draw_line(Vector2(sc.x + hs + 4, r.position.y + 3), Vector2(r.end.x - 6, r.position.y + 3), Color(MVTheme.GOLD_LIGHT, 0.5), 1.0)
			else:
				draw_polyline(PackedVector2Array([sc + Vector2(-hs * 0.3, -hs), sc + Vector2(hs * 0.2, -hs * 0.2), sc + Vector2(-hs * 0.15, hs * 0.3), sc + Vector2(hs * 0.25, hs * 1.0)]), Color(0.9, 0.35, 0.3, 0.8), 1.4, true)
		draw_string(b, Vector2(0, 16), "%s %d/%d" % [label, count, total], HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, MVTheme.GOLD_LIGHT)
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
