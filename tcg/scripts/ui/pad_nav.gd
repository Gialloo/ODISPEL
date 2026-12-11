extends Node
## Autoload "PadNav" (Closed Alpha, Addendum multipiattaforma §4): tastiera e controller in tutto il gioco.
## Finché si usano mouse e dita non cambia nulla (nessun riquadro di focus). Al primo tasto di navigazione
## (frecce, Tab, Invio, croce o levetta del controller) attiva il focus su pulsanti, campi e carte, e lo dà
## al primo pulsante visibile. Le azioni sono quelle standard di Godot: ui_accept (Invio, Spazio, A),
## ui_cancel (Esc, B: torna indietro), ui_up/down/left/right (frecce, croce, levetta).
## Steam Deck e console usano lo stesso schema.

var active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


func _is_nav(e: InputEvent) -> bool:
	if e is InputEventJoypadButton and e.pressed:
		return true
	if e is InputEventJoypadMotion and absf(e.axis_value) > 0.6:
		return true
	if e is InputEventKey and e.pressed and e.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB]:
		return true
	return false


func _input(e: InputEvent) -> void:
	if not active and _is_nav(e):
		active = true
		_enable(get_tree().root)
	if not active:
		return
	var vp := get_viewport()
	if vp.gui_get_focus_owner() == null and (_is_nav(e) or e.is_action_pressed("ui_accept")):
		var first := _first_focusable(get_tree().current_scene)
		if first != null:
			first.grab_focus()
			vp.set_input_as_handled()


## Esc / B fuori dalla battaglia: preme «Indietro» (o «Menu») se la schermata ce l'ha.
func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("ui_cancel"):
		return
	var sc := get_tree().current_scene
	if sc == null or sc.scene_file_path.contains("mv_battle"):
		return
	for name in [tr("Back"), "Back", "Indietro", "Menu"]:
		var b := _find_button(sc, name)
		if b != null:
			b.pressed.emit()
			get_viewport().set_input_as_handled()
			return


func _on_node_added(n: Node) -> void:
	if active:
		_make_focusable(n)


func _enable(n: Node) -> void:
	_make_focusable(n)
	for c in n.get_children():
		_enable(c)


func _make_focusable(n: Node) -> void:
	if n is BaseButton or n is LineEdit or n is MVCardView:
		var c := n as Control
		if c is MVCardView and not (c as MVCardView).interactive:
			return
		c.focus_mode = Control.FOCUS_ALL


func _first_focusable(n: Node) -> Control:
	if n == null:
		return null
	if n is BaseButton and (n as Control).is_visible_in_tree() and not (n as BaseButton).disabled:
		return n
	for c in n.get_children():
		var r := _first_focusable(c)
		if r != null:
			return r
	return null


func _find_button(n: Node, text: String) -> BaseButton:
	if n is Button and ((n as Button).text == text or (n as Button).text == "<  " + text) and (n as Control).is_visible_in_tree():
		return n
	for c in n.get_children():
		var r := _find_button(c, text)
		if r != null:
			return r
	return null
