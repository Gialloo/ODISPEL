class_name MVBattlefield
extends Control
## BattlefieldBackground (HANDOVER 11 §4 e §9): il campo 2.5D Dark Fantasy Futuristico dietro alla battaglia.
## Solo presentazione: non conosce le regole, non intercetta input, non copre zone, carte o numeri.
## Lo shader `battlefield_25d` fa cielo, architettura, luce e pavimento in prospettiva; qui si aggiunge
## solo qualche scintilla arcana che sale (poche, lente, spente con gli effetti «Competitiva»).
## Sostituisce MVArenaBG solo in battaglia: il menu continua a usare MVArenaBG (aggiungi, non togliere).

var top_faction := ""
var bottom_faction := ""
var intensity := 1.0
var _bg: ColorRect
var _mat: ShaderMaterial
var _motes: Array = []
var _t := 0.0
var champions: Array = []   # [Rect2, è il turno di quel giocatore] per i piedistalli (LeaderDisplay, H11 §5)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intensity = MVFx.arena_intensity()
	_bg = ColorRect.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = UIKit.shader("battlefield_25d")
	_bg.material = _mat
	add_child(_bg)
	_mat.set_shader_parameter("col_top", MVTheme.faction(top_faction))
	_mat.set_shader_parameter("col_bottom", MVTheme.faction(bottom_faction))
	_mat.set_shader_parameter("intensity", intensity)
	_mat.set_shader_parameter("obsidian", MVTheme.OBSIDIAN)
	_mat.set_shader_parameter("graphite", MVTheme.GRAPHITE)
	_mat.set_shader_parameter("arcane", MVTheme.ARCANE)
	_mat.set_shader_parameter("gold", MVTheme.GOLD)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in int(18 * intensity):
		_motes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.4, 1.0)))
	resized.connect(_sync)
	_sync()


## Il campo dice dove stanno l'orizzonte (bordo lontano), la linea centrale e il centro, in pixel.
func frame(board: Rect2, mid_y: float) -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("horizon", board.position.y + 4.0)
	_mat.set_shader_parameter("mid", mid_y)
	_mat.set_shader_parameter("cx", board.get_center().x)


func _sync() -> void:
	if _mat != null:
		_mat.set_shader_parameter("px", size)


func _process(d: float) -> void:
	if _motes.is_empty():
		return
	_t += d
	queue_redraw()


func _draw() -> void:
	# piedistallo dei Champion: alone d'oro antico sotto la carta, anello inciso, colonna di luce leggera.
	# Più acceso quando è il turno di quel giocatore (c'è anche la scritta del turno: mai solo la luce).
	for ch in champions:
		var r: Rect2 = ch[0]
		var on: bool = ch[1]
		var k := 1.4 if on else 0.8
		# alone dietro la carta: cornici morbide d'oro antico, sempre più larghe e più tenui
		for i in 6:
			var g := 4.0 + i * 4.0
			draw_style_box(UIKit.box(Color(MVTheme.GOLD, 0.035 * k * (6 - i) / 6.0), Color(0, 0, 0, 0), int(10 + g), 0), r.grow(g))
		# arco inciso sopra la carta (corona del Champion) e filetto ai lati
		var c := Vector2(r.get_center().x, r.position.y + r.size.x * 0.5)
		draw_arc(c, r.size.x * 0.62, PI * 1.1, PI * 1.9, 32, Color(MVTheme.GOLD_LIGHT, 0.55 * k), 1.5, true)
		draw_arc(c, r.size.x * 0.7, PI * 1.18, PI * 1.82, 32, Color(MVTheme.GOLD, 0.3 * k), 1.0, true)
	# scintille arcane che salgono lente dal pavimento (decorative, poche: l'H11 vieta particelle continue invadenti)
	for m in _motes:
		var y := fposmod(m.y - _t * 0.02 * m.z, 1.0)
		var x: float = m.x + sin(_t * 0.4 + m.x * 20.0) * 0.004
		var a := sin(y * PI) * 0.5 * intensity
		var c := Color(MVTheme.ARCANE_LIGHT, a)
		var pos := Vector2(x * size.x, y * size.y)
		draw_circle(pos, 1.6 * m.z, c)
		draw_circle(pos, 4.0 * m.z, Color(c, a * 0.18))


func _ellipse(c: Vector2, rx: float, k: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * rx * k))
	if filled:
		draw_colored_polygon(pts, col)
	else:
		draw_polyline(pts, col, 1.5, true)
