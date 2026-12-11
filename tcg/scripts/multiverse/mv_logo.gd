class_name MVLogo
extends Control
## Marchio MULTIVERSE (Art Bible §9): emblema originale Portale + Cristallo + Stella, argento e graphite
## con dettagli oro; scritta MULTIVERSE dominante e geometrica, TCG piccolo sotto (si può togliere).
## Disegnato in codice: niente immagini, nitido a ogni dimensione. Il logo dipinto arriverà con il «genera».

const SILVER := Color("AEB9C6")
const GRAPHITE := Color("11151B")
const MIDNIGHT := Color("172638")
const GOLD := Color("C6A15B")

var show_text := true
var show_tcg := true
var emblem_only := false
var t := 0.0            # tempo, per la luce che gira
var reveal := 1.0       # 0..1: anello, cristallo, stella, scritta
var glow := 0.0         # bagliore del reveal


func _process(d: float) -> void:
	t += d
	queue_redraw()


func _draw() -> void:
	var em_r := minf(size.y * (0.36 if show_text and not emblem_only else 0.48), size.x * 0.3)
	var c := Vector2(size.x * 0.5, em_r + 4) if show_text and not emblem_only else size * 0.5
	_emblem(c, em_r)
	if show_text and not emblem_only:
		_lettering(Vector2(size.x * 0.5, c.y + em_r + 10), em_r)


func _phase(a: float, b: float) -> float:
	return clampf((reveal - a) / (b - a), 0.0, 1.0)


func _emblem(c: Vector2, r: float) -> void:
	var p_ring := _phase(0.0, 0.35)
	var p_cry := _phase(0.25, 0.6)
	var p_star := _phase(0.5, 0.8)
	# Portale: disco graphite, anello argento che si apre, segmenti tecnici
	if p_ring > 0.0:
		draw_circle(c, r * p_ring, Color(GRAPHITE, 0.95))
		draw_arc(c, r * p_ring, 0, TAU * p_ring, 72, SILVER, maxf(2.0, r * 0.07), true)
		draw_arc(c, r * 0.8 * p_ring, -PI * 0.5, -PI * 0.5 + TAU * p_ring, 64, Color(MIDNIGHT.lightened(0.25), 0.9), maxf(1.0, r * 0.03), true)
		for i in 8:
			var a := TAU * i / 8.0 + t * 0.15
			var dir := Vector2.from_angle(a)
			draw_line(c + dir * r * 0.86 * p_ring, c + dir * r * 0.97 * p_ring, Color(SILVER, 0.8), maxf(1.0, r * 0.025), true)
		# luce che percorre l'anello
		var la := t * 1.4
		draw_arc(c, r * p_ring, la, la + 0.6, 16, Color(1, 1, 1, 0.55 * p_ring), maxf(2.0, r * 0.07), true)
	# Cristallo: rombo allungato, facce argento e midnight
	if p_cry > 0.0:
		var h := r * 0.62 * p_cry
		var w := r * 0.3 * p_cry
		var top := c + Vector2(0, -h)
		var bot := c + Vector2(0, h)
		var lft := c + Vector2(-w, 0)
		var rgt := c + Vector2(w, 0)
		draw_colored_polygon(PackedVector2Array([top, rgt, c]), SILVER.lightened(0.15))
		draw_colored_polygon(PackedVector2Array([top, c, lft]), SILVER.darkened(0.15))
		draw_colored_polygon(PackedVector2Array([c, rgt, bot]), MIDNIGHT.lightened(0.35))
		draw_colored_polygon(PackedVector2Array([lft, c, bot]), MIDNIGHT.lightened(0.15))
		draw_polyline(PackedVector2Array([top, rgt, bot, lft, top]), GOLD, maxf(1.0, r * 0.025), true)
	# Stella: quattro punte oro dietro il cristallo, che respira
	if p_star > 0.0:
		var s := r * (0.95 + 0.03 * sin(t * 2.0)) * p_star
		var k := r * 0.09 * p_star
		var pts := PackedVector2Array()
		for i in 8:
			var a := -PI * 0.5 + TAU * i / 8.0
			pts.append(c + Vector2.from_angle(a) * (s if i % 2 == 0 else k))
		draw_colored_polygon(pts, Color(GOLD, 0.35))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(GOLD, 0.9), maxf(1.0, r * 0.02), true)
	if glow > 0.0:
		draw_circle(c, r * (1.0 + glow * 0.6), Color(1, 1, 1, 0.18 * glow))


func _lettering(top: Vector2, r: float) -> void:
	var p := _phase(0.7, 1.0)
	if p <= 0.0:
		return
	var f := UIKit.font("display")
	var fs := int(r * 0.62)
	var word := "MULTIVERSE"
	# spaziatura larga e geometrica: le lettere si aprono dal centro durante il reveal
	var gap := fs * (0.12 + 0.18 * (1.0 - p))
	var widths: Array = []
	var total := 0.0
	for ch in word:
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		widths.append(w)
		total += w + gap
	total -= gap
	var x := top.x - total * 0.5
	var y := top.y + fs * 0.85
	for i in word.length():
		draw_string(f, Vector2(x + 2, y + 3), word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.5 * p))
		draw_string(f, Vector2(x, y), word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(SILVER.lightened(0.3), p))
		x += widths[i] + gap
	# filo oro sotto la scritta
	var lw := total * p
	draw_line(Vector2(top.x - lw * 0.5, y + fs * 0.18), Vector2(top.x + lw * 0.5, y + fs * 0.18), Color(GOLD, p), maxf(1.0, fs * 0.05))
	if show_tcg:
		var fs2 := int(fs * 0.34)
		var tw := f.get_string_size("T C G", HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		draw_string(f, Vector2(top.x - tw * 0.5, y + fs * 0.18 + fs2 * 1.3), "T C G", HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(GOLD, p))


## Reveal: breve all'avvio normale (≈1,2 s), cinematografico alla prima apertura (≈3 s). Un tocco lo salta.
static func splash(parent: Control, cinematic: bool) -> Control:
	var ov := ColorRect.new()
	ov.color = GRAPHITE
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(ov)
	var lg := MVLogo.new()
	var vs := parent.get_viewport_rect().size
	lg.size = Vector2(minf(vs.x * 0.8, 820), minf(vs.y * 0.62, 440))
	lg.position = (vs - lg.size) * 0.5
	lg.reveal = 0.0
	lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(lg)
	var dur := 2.6 if cinematic else 1.0
	var tw := ov.create_tween()
	tw.tween_property(lg, "reveal", 1.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lg, "glow", 1.0, 0.15)
	tw.tween_property(lg, "glow", 0.0, 0.35)
	tw.tween_interval(0.6 if cinematic else 0.25)
	tw.tween_property(ov, "modulate:a", 0.0, 0.35)
	tw.tween_callback(ov.queue_free)
	if cinematic:
		UIKit.sfx("win", 0.8)
	ov.gui_input.connect(func(e):
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and is_instance_valid(ov):
			tw.kill()
			ov.queue_free())
	return ov
