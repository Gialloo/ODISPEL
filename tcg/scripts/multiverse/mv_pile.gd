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
	var base := Color(0.12, 0.09, 0.24) if not faded else Color(0.08, 0.08, 0.1, 0.5)
	draw_style_box(UIKit.box(base, Color(arch, 0.95) if not faded else Color(1, 1, 1, 0.12), 6, 2), r)
	if not faded:
		var c := r.get_center()
		var s := minf(r.size.x, r.size.y) * 0.28
		var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.7, 0), c + Vector2(0, s), c + Vector2(-s * 0.7, 0)])
		draw_colored_polygon(pts, Color(arch, 0.35))


func _draw() -> void:
	var b := UIKit.font("bold")
	var f := UIKit.font("text")
	if kind == "seal_badge":
		_draw_seal_badge(b)
		return
	if kind == "seals":
		var step := (size.y - 26) / maxf(1, total)
		var cw := size.x
		var chh := minf(step - 3, 24)
		for i in total:
			var on := i < count
			var r := Rect2(Vector2(0, 22 + i * step), Vector2(cw, chh))
			_back(r, not on)
			if on:
				draw_rect(Rect2(r.position + Vector2(4, 3), Vector2(r.size.x - 8, 3)), Color(UIKit.GOLD, 0.8))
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
	draw_arc(c, 19, 0, TAU, 28, Color(arch, 0.9), 2.0, true)
	draw_string(b, c + Vector2(-19, 8), str(count), HORIZONTAL_ALIGNMENT_CENTER, 38, 22, Color.WHITE)


## Disposizione «arena» (14/12/2026): i Sigilli diventano lo scudo accanto al Champion, come i punti vita
## nei TCG digitali: numero grande su scudo di bronzo, sotto una pallina per Sigillo.
func _draw_seal_badge(b: Font) -> void:
	var w := size.x
	var sh := minf(w * 1.15, size.y - 26.0)
	var c := Vector2(w * 0.5, 8.0 + sh * 0.5)
	var hw := sh * 0.42
	var pts := PackedVector2Array([
		c + Vector2(-hw, -sh * 0.46), c + Vector2(hw, -sh * 0.46), c + Vector2(hw, sh * 0.08),
		c + Vector2(0, sh * 0.5), c + Vector2(-hw, sh * 0.08)])
	var low := count <= 1
	var fill := Color(0.42, 0.08, 0.1) if low else Color(0.2, 0.12, 0.07)
	draw_colored_polygon(pts, fill)
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c + Vector2(0, -sh * 0.05)]), Color(1, 1, 1, 0.07))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(UIKit.GOLD, 0.95), 3.0, true)
	var inner := PackedVector2Array()
	for q in outline:
		inner.append(c + (q - c) * 0.8)
	draw_polyline(inner, Color(arch, 0.55), 1.5, true)
	var fs := int(sh * 0.42)
	draw_string(UIKit.font("display"), c + Vector2(-w * 0.5, fs * 0.36), str(count), HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color.WHITE)
	# una pallina per Sigillo: accese quelle rimaste
	var n := maxi(total, count)
	var step := minf(12.0, (w - 4.0) / maxf(1, n))
	var x0 := w * 0.5 - step * (n - 1) * 0.5
	for i in n:
		var on := i < count
		var pc := Vector2(x0 + i * step, size.y - 10.0)
		draw_circle(pc, 4.0, UIKit.GOLD if on else Color(0.2, 0.2, 0.25))
		draw_arc(pc, 4.0, 0, TAU, 14, Color(1, 1, 1, 0.5 if on else 0.15), 1.0, true)
	if label != "":
		draw_string(b, Vector2(0, size.y - 18.0), label, HORIZONTAL_ALIGNMENT_CENTER, w, 11, Color(UIKit.GOLD, 0.8))
