class_name MVArenaBG
extends Control
## Arena viva (Art Bible §3): Grand Arena (pavimento in prospettiva, luci da stadio, pubblico come puntini
## luminosi) + ambiente dimensionale delle Fazioni a intensità controllata. Solo sfondo: non copre mai le zone
## di gioco e si può ridurre (intensità «Competitiva» nelle impostazioni).
## Disegnata in codice e leggera per il telefono (gl_compatibility). Le arene 3D arriveranno con gli asset.

const FACTION := {"AS": Color(0.95, 0.32, 0.22), "DO": Color(1.0, 0.78, 0.25), "DE": Color(0.62, 0.42, 1.0)}

var top_faction := ""        # Fazione della metà alta (avversario in battaglia)
var bottom_faction := ""     # Fazione della metà bassa (tu)
var cycle := false           # menu: le tre Fazioni si alternano
var intensity := 1.0         # 1 completa, 0.6 bilanciata, 0.25 competitiva
var t := 0.0
var _dots: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 90:
		_dots.append(Vector3(rng.randf(), rng.randf() * 0.22, rng.randf() * TAU))
	intensity = MVFx.arena_intensity()


func _process(d: float) -> void:
	t += d
	queue_redraw()


func _faction_now() -> Color:
	var keys := ["AS", "DO", "DE"]
	var f := fmod(t / 6.0, 3.0)
	var i := int(f)
	var k := smoothstep(0.75, 1.0, f - i)
	return FACTION[keys[i]].lerp(FACTION[keys[(i + 1) % 3]], k)


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color("0B0E13"))
	var horizon := h * 0.42
	var top_col: Color = FACTION.get(top_faction, Color("172638"))
	var bot_col: Color = FACTION.get(bottom_faction, Color("172638"))
	if cycle:
		top_col = _faction_now()
		bot_col = top_col
	var a := intensity
	# cielo dimensionale: due bande di colore della Fazione (in alto avversario, in basso tu)
	for i in 12:
		var y := horizon * i / 12.0
		draw_rect(Rect2(0, y, w, horizon / 12.0 + 1), Color(top_col, 0.12 * a * (1.0 - i / 12.0)))
	# luci da stadio: coni che oscillano piano
	for i in 4:
		var x := w * (0.12 + 0.25 * i)
		var sw := sin(t * 0.4 + i * 1.7) * w * 0.05
		var pts := PackedVector2Array([Vector2(x - 6, 0), Vector2(x + 6, 0), Vector2(x + sw + w * 0.09, horizon), Vector2(x + sw - w * 0.09, horizon)])
		draw_colored_polygon(pts, Color(1, 1, 1, 0.05 * a))
	# pubblico: puntini che brillano sulla linea dell'orizzonte
	for dt in _dots:
		var tw := 0.5 + 0.5 * sin(t * 2.0 + dt.z)
		draw_circle(Vector2(dt.x * w, horizon - dt.y * h * 0.5), 1.2, Color(top_col.lightened(0.4), 0.5 * tw * a))
	# pavimento in prospettiva (Battle Board): linee che convergono, con un respiro di luce
	var floor_col := Color("AEB9C6")
	for i in range(-10, 11):
		var xb := w * 0.5 + i * w * 0.12
		draw_line(Vector2(w * 0.5 + i * w * 0.015, horizon), Vector2(xb, h), Color(floor_col, 0.1 * a), 1.0)
	for j in 10:
		var z := fmod(j / 10.0 + t * 0.03, 1.0)
		var y := horizon + (h - horizon) * z * z
		draw_line(Vector2(0, y), Vector2(w, y), Color(floor_col, 0.1 * a * z), 1.0)
	# alone della tua Fazione dal basso
	for i in 8:
		var r := h * (0.3 + 0.08 * i)
		draw_circle(Vector2(w * 0.5, h + h * 0.15), r, Color(bot_col, 0.035 * a))
	# portale lontano: anello che pulsa all'orizzonte (il Multiverso)
	var pr := h * 0.08 * (1.0 + 0.05 * sin(t * 1.3))
	draw_arc(Vector2(w * 0.5, horizon), pr, 0, TAU, 48, Color(top_col.lightened(0.3), 0.35 * a), 2.0, true)
	draw_arc(Vector2(w * 0.5, horizon), pr * 1.4, t * 0.5, t * 0.5 + 2.0, 32, Color(Color("C6A15B"), 0.3 * a), 1.5, true)
