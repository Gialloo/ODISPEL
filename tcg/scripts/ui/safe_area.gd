extends Node
## Safe area (notch, angoli arrotondati, barra dei gesti) sui telefoni.
## Restringe la scena attiva all'area sicura dello schermo, così pulsanti e
## testi non finiscono sotto il notch. Su PC non fa nulla (area = schermo).

var _last_scene: Node = null
var _last_size := Vector2i.ZERO


func _process(_d: float) -> void:
	var sc := get_tree().current_scene
	var ws := DisplayServer.window_get_size()
	if sc == _last_scene and ws == _last_size:
		return
	_last_scene = sc
	_last_size = ws
	apply(sc)


## margini sicuri in pixel della viewport: sinistra, alto, destra, basso
func margins() -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var ws := Vector2(DisplayServer.window_get_size())
	var sa := DisplayServer.get_display_safe_area()
	if ws.x <= 0 or ws.y <= 0 or sa.size.x <= 0:
		return Vector4.ZERO
	var k := get_viewport().get_visible_rect().size / ws  # "expand": la viewport non è sempre 1280x720
	return Vector4(sa.position.x * k.x, sa.position.y * k.y,
		(ws.x - sa.end.x) * k.x, (ws.y - sa.end.y) * k.y).max(Vector4.ZERO)


func apply(sc: Node) -> void:
	if not (sc is Control):
		return
	var m := margins()
	var c := sc as Control
	if c.anchor_right < 1.0 or c.anchor_bottom < 1.0:
		return  # solo scene a tutto schermo
	c.offset_left = m.x
	c.offset_top = m.y
	c.offset_right = -m.z
	c.offset_bottom = -m.w
