class_name UIKit
extends RefCounted
## Stile comune dell'interfaccia: tema, pulsanti, pannelli, sfondo, navigazione.

const BG := Color(0.05, 0.06, 0.12)
const PANEL := Color(0.09, 0.1, 0.2, 0.92)
const ACCENT := Color(0.35, 0.8, 1.0)
const GOLD := Color(1.0, 0.78, 0.3)
const TEXT := Color(0.93, 0.95, 1.0)
const MUTED := Color(0.6, 0.65, 0.8)
const DANGER := Color(1.0, 0.35, 0.35)

const SCENES := {
	"menu": "res://scenes/main_menu/main_menu.tscn",
	"battle": "res://scenes/battle/battle.tscn",
	"mv_battle": "res://scenes/mv_battle/mv_battle.tscn",
	"mv_online": "res://scenes/mv_online/mv_online.tscn",   # Closed Alpha: lobby online (server ODISPEL V2)   # Multiverse TCG (11/12/2026): replaces the old battle
	"collection": "res://scenes/collection/collection.tscn",
	"deck_builder": "res://scenes/deck_builder/deck_builder.tscn",
	"shop": "res://scenes/shop/shop.tscn",
	"pack_opening": "res://scenes/pack_opening/pack_opening.tscn",
	"profile": "res://scenes/profile/profile.tscn",
	"tutorial": "res://scenes/tutorial/tutorial.tscn",
	"settings": "res://scenes/main_menu/settings.tscn",
	# Multiverse (11/12/2026): economia dell'Art Bible §10. Le schermate del Digital TCG 1.x restano qui sopra.
	"mv_shop": "res://scenes/mv_shop/mv_shop.tscn",
	"mv_collection": "res://scenes/mv_collection/mv_collection.tscn",
	"mv_deck_builder": "res://scenes/mv_deck_builder/mv_deck_builder.tscn",
	"mv_season": "res://scenes/mv_season/mv_season.tscn",
	"mv_leaders": "res://scenes/mv_leaders/mv_leaders.tscn",
	"mv_story": "res://scenes/mv_story/mv_story.tscn",
	"mv_modes": "res://scenes/mv_modes/mv_modes.tscn",
}

static var _theme: Theme
static var _fonts := {}
static var _noise: NoiseTexture2D
static var _scene_transition_busy := false


## Rumore condiviso da tutte le illustrazioni delle carte (generato una volta, in un thread).
static func noise_texture() -> Texture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 4
		n.frequency = 0.012
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.normalize = true
		_noise.noise = n
	return _noise


## Font del gioco (Inter, licenza OFL): "text" per i testi, "bold" per nomi e numeri, "display" per i titoli.
static func font(kind: String = "text") -> Font:
	if not _fonts.has(kind) and kind.begins_with("fantasy"):
		# Cinzel (OFL): lettere incise da epigrafe, per la cornice fantasy delle carte (stile E0, U10a)
		var ff: FontFile = load("res://assets/fonts/CinzelDecorative-Bold.ttf" if kind == "fantasy_deco" else "res://assets/fonts/Cinzel.ttf")
		ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		var fv := FontVariation.new()
		fv.base_font = ff
		if kind != "fantasy_deco":
			fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
		_fonts[kind] = fv
	if not _fonts.has(kind):
		var path: String = {"text": "res://assets/fonts/Inter-SemiBold.otf", "bold": "res://assets/fonts/Inter-Bold.otf", "display": "res://assets/fonts/InterDisplay-Black.otf"}[kind]
		var f: FontFile = load(path)
		f.hinting = TextServer.HINTING_LIGHT
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_fonts[kind] = f
	return _fonts[kind]
static var _shaders := {}


static func sfx(name: String, pitch: float = 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var n = tree.root.get_node_or_null("Sfx") if tree != null else null
	if n != null:
		n.play(name, pitch)


static func profile():
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Profile") if tree != null else null


static func go(tree: SceneTree, key: String) -> void:
	if not SCENES.has(key) or _scene_transition_busy:
		return
	sfx("click")
	# ogni schermata che non è una battaglia torna alla musica dei menu (la battaglia sceglie la sua da sola)
	if not key.contains("battle"):
		music("play", "menu")
	var settings_profile = profile()
	var anim_preset := String(settings_profile.settings().get("mv_anim", "full")) if settings_profile != null else "full"
	var fade_out_time := 0.08 if anim_preset == "competitive" else (0.12 if anim_preset == "balanced" else 0.16)
	var fade_in_time := 0.12 if anim_preset == "competitive" else (0.18 if anim_preset == "balanced" else 0.24)
	var overlay := CanvasLayer.new()
	overlay.layer = 128
	var veil := ColorRect.new()
	veil.color = Color(0.015, 0.02, 0.04, 0.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(veil)
	tree.root.add_child(overlay)
	_scene_transition_busy = true
	# SceneTree.scene_changed non passa argomenti: con un parametro obbligatorio la chiamata falliva,
	# il velo restava nero e ogni cambio di schermata si bloccava (13/12/2026).
	var on_scene_changed := func(_scene = null):
		if not is_instance_valid(veil):
			return
		var reveal := veil.create_tween()
		reveal.tween_property(veil, "color:a", 0.0, fade_in_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		reveal.tween_callback(func():
			overlay.queue_free()
			_scene_transition_busy = false)
	tree.scene_changed.connect(on_scene_changed, CONNECT_ONE_SHOT)
	# rete di sicurezza: se per qualsiasi motivo il segnale non arriva, il velo si toglie comunque
	var overlay_ref: WeakRef = weakref(overlay)
	tree.create_timer(fade_out_time + 1.5).timeout.connect(func():
		var o = overlay_ref.get_ref()
		if o != null:
			o.queue_free()
		_scene_transition_busy = false)
	var fade := veil.create_tween()
	fade.tween_property(veil, "color:a", 1.0, fade_out_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	fade.tween_callback(func():
		var err := tree.change_scene_to_file(SCENES[key])
		if err != OK:
			if tree.scene_changed.is_connected(on_scene_changed):
				tree.scene_changed.disconnect(on_scene_changed)
			_scene_transition_busy = false
			overlay.queue_free())


static func shader(name: String) -> Shader:
	if not _shaders.has(name):
		_shaders[name] = load("res://assets/effects/%s.gdshader" % name)
	return _shaders[name]


static func box(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 10, bw: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw if border.a > 0 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.anti_aliasing = true
	# bordo luminoso (Shadowverse / Master Duel): alone dello stesso colore del bordo, solo su fondi pieni
	if border.a > 0 and bw >= 2 and bg.a >= 0.05:
		s.shadow_color = Color(border.r, border.g, border.b, minf(border.a, 1.0) * 0.30)
		s.shadow_size = 7
	return s


## Superfici premium: metallo satinato, profondità controllata e accento cromatico leggibile.
static func premium_surface(bg: Color, accent: Color = GOLD, radius: int = 16, emphasis: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(accent, 0.68 if emphasis else 0.38)
	s.set_border_width_all(2 if emphasis else 1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	s.shadow_color = Color(accent, 0.18 if emphasis else 0.09)
	s.shadow_size = 13 if emphasis else 8
	s.shadow_offset = Vector2(0, 4)
	return s


## Pulsante premium riutilizzabile: contrasto alto, oro riservato all'azione primaria.
static func premium_button(text: String, cb: Callable, min_size: Vector2 = Vector2(220, 56), font_size: int = 22, accent: Color = GOLD, primary: bool = false) -> Button:
	var b := button(text, cb, min_size, font_size)
	b.add_theme_font_override("font", font("bold"))
	var normal := premium_surface(Color("111923", 0.98), accent, 12, primary)
	var hover := premium_surface(Color("1B2938", 1.0), accent.lightened(0.24), 12, true)
	var pressed := premium_surface(Color("0A111A", 1.0), accent, 12, true)
	pressed.content_margin_top += 2
	pressed.content_margin_bottom -= 2
	var disabled := premium_surface(Color("10151D", 0.82), Color("596474", 0.55), 12, false)
	disabled.shadow_size = 0
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_color_override("font_color", TEXT if not primary else Color("FFF7E5"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", accent.lightened(0.35))
	return b


## Pulsante a strati: fondo, bordo, ombra che lo solleva. Hover = alone azzurro, premuto = si abbassa e diventa oro.
static func btn_box(state: String, radius: int = 12) -> StyleBoxFlat:
	var s: StyleBoxFlat
	match state:
		"hover":
			s = box(Color(0.20, 0.27, 0.52), Color(0.55, 0.85, 1.0), radius, 3)
			s.shadow_color = Color(ACCENT, 0.55)
			s.shadow_size = 10
		"pressed":
			s = box(Color(0.09, 0.1, 0.22), GOLD, radius, 3)
			s.shadow_color = Color(GOLD, 0.45)
			s.shadow_size = 6
			s.content_margin_top += 3
			s.content_margin_bottom -= 3
		"disabled":
			s = box(Color(0.09, 0.1, 0.16, 0.85), Color(0.25, 0.27, 0.36, 0.7), radius, 2)
			s.shadow_size = 0
		_:
			s = box(Color(0.13, 0.17, 0.35, 0.97), Color(0.34, 0.55, 0.92, 0.95), radius, 2)
			s.shadow_color = Color(0, 0, 0, 0.55)
			s.shadow_size = 5
			s.shadow_offset = Vector2(0, 3)
	return s


## Stato «scelto» di un pulsante/chip (filtro attivo, tab corrente, mazzo selezionato): oro pieno con alone.
static func select_style(b: Control, col: Color = GOLD, radius: int = 10) -> void:
	var n := box(Color(col.r * 0.32, col.g * 0.26, col.b * 0.12, 0.98), col, radius, 3)
	n.shadow_color = Color(col, 0.45)
	n.shadow_size = 9
	var h := box(Color(col.r * 0.42, col.g * 0.34, col.b * 0.16, 1.0), col.lightened(0.3), radius, 3)
	h.shadow_color = Color(col, 0.6)
	h.shadow_size = 11
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_color_override("font_color", col.lightened(0.35))
	b.add_theme_color_override("font_hover_color", Color.WHITE)


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font("text")
	t.default_font_size = 21
	# ombra leggera sotto le scritte: si leggono anche sopra lo sfondo stellato
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_font("font", "Button", font("bold"))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.52, 0.6))
	for st in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(st, "Button", btn_box(st, 12))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), Color(ACCENT, 0.6), 12))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color(0.36, 0.52, 0.9, 0.6), 14))
	t.set_stylebox("panel", "Panel", box(PANEL, Color(0.36, 0.52, 0.9, 0.6), 14))
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_color", "OptionButton", TEXT)
	for st2 in ["normal", "hover", "pressed"]:
		t.set_stylebox(st2, "OptionButton", btn_box(st2, 10))
	var le := box(Color(0.06, 0.07, 0.15), Color(0.34, 0.55, 0.92, 0.85), 10, 2)
	le.shadow_size = 0
	t.set_stylebox("normal", "LineEdit", le)
	var lef := box(Color(0.07, 0.09, 0.19), ACCENT, 10, 3)
	t.set_stylebox("focus", "LineEdit", lef)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_stylebox("slider", "HSlider", box(Color(0.15, 0.18, 0.32), Color(0, 0, 0, 0), 6))
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT * Color(1, 1, 1, 0.8), Color(0, 0, 0, 0), 6))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, Color(0, 0, 0, 0), 6))
	t.set_stylebox("panel", "PopupMenu", box(Color(0.08, 0.09, 0.18), ACCENT, 8))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_font_size("font_size", "PopupMenu", 20)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	_theme = t
	return t


## Sfondo animato a schermo intero.
static func background(parent: Control, glow: Color = ACCENT, grid: bool = true) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = shader("background")
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("grid", 1.0 if grid else 0.0)
	r.material = m
	parent.add_child(r)
	parent.move_child(r, 0)
	return r


static func button(text: String, cb: Callable, min_size: Vector2 = Vector2(220, 56), font_size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		sfx("click")
		cb.call())
	_juice(b)
	return b


## Riflesso lucido sulla metà alta + piccolo «rimbalzo» in hover e alla pressione (Master Duel: ogni tocco risponde subito).
static func _juice(b: Button) -> void:
	var sh := TextureRect.new()
	sh.texture = _grad([[0.0, Color(1, 1, 1, 0.16)], [1.0, Color(1, 1, 1, 0.0)]], false)
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.stretch_mode = TextureRect.STRETCH_SCALE
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.anchor_right = 1.0
	sh.offset_bottom = 24
	sh.offset_left = 7
	sh.offset_right = -7
	sh.offset_top = 4
	b.add_child(sh)
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	var pop := func(sc: float, t: float):
		if b.has_meta("pulse") or not b.is_inside_tree():
			return
		b.create_tween().tween_property(b, "scale", Vector2(sc, sc), t).set_trans(Tween.TRANS_QUAD)
	b.mouse_entered.connect(func(): if not b.disabled: pop.call(1.035, 0.08))
	b.mouse_exited.connect(func(): pop.call(1.0, 0.1))
	b.button_down.connect(func(): pop.call(0.96, 0.05))
	b.button_up.connect(func(): pop.call(1.035 if b.is_hovered() else 1.0, 0.08))


## Voce di menu principale: pulsante largo con barretta colorata a sinistra e testo allineato a sinistra.
static func menu_button(text: String, cb: Callable, accent: Color, min_size: Vector2 = Vector2(250, 58), font_size: int = 22) -> Button:
	var b := premium_button(text, cb, min_size, font_size, accent, false)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for st in ["normal", "hover", "pressed"]:
		var sb := premium_surface(Color("111923", 0.98) if st != "pressed" else Color("0A111A"), accent.lightened(0.18) if st == "hover" else accent, 12, st != "normal")
		sb.content_margin_left = 30
		b.add_theme_stylebox_override(st, sb)
	var bar := ColorRect.new()
	bar.color = accent
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_bottom = 1.0
	bar.offset_left = 11
	bar.offset_right = 17
	bar.offset_top = 11
	bar.offset_bottom = -11
	b.add_child(bar)
	return b


static var _grads := {}


## Sfumatura a 2 o più colori, in cache. stops = [[posizione 0..1, colore], ...]
static func _grad(stops: Array, horizontal: bool = true) -> GradientTexture2D:
	var key := str(stops) + str(horizontal)
	if _grads.has(key):
		return _grads[key]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(x): return float(x[0])))
	g.colors = PackedColorArray(stops.map(func(x): return x[1]))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128 if horizontal else 4
	t.height = 4 if horizontal else 64
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 1)
	_grads[key] = t
	return t


## Fascia sfumata a tutta larghezza dietro l'intestazione di una pagina, con filo luminoso sotto.
static func header_band(parent: Control, accent: Color = GOLD, height: float = 68.0) -> Control:
	var band := Control.new()
	band.name = "HeaderBand"
	band.set_anchors_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = height
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := TextureRect.new()
	bg.texture = _grad([[0.0, Color(0.22, 0.15, 0.44, 0.97)], [0.45, Color(0.08, 0.1, 0.22, 0.96)], [1.0, Color(0.05, 0.06, 0.14, 0.9)]])
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(bg)
	# taglio diagonale luminoso sulla sinistra
	var dg := Polygon2D.new()
	dg.polygon = PackedVector2Array([Vector2(190, 0), Vector2(250, 0), Vector2(226, height), Vector2(166, height)])
	dg.color = Color(accent, 0.07)
	band.add_child(dg)
	var line := TextureRect.new()
	line.texture = _grad([[0.0, Color(accent, 1.0)], [0.6, Color(accent, 0.55)], [1.0, Color(accent, 0.05)]])
	line.anchor_right = 1.0
	line.anchor_top = 1.0
	line.anchor_bottom = 1.0
	line.offset_top = -3
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(line)
	var glow := TextureRect.new()
	glow.texture = _grad([[0.0, Color(accent, 0.22)], [1.0, Color(accent, 0.0)]], false)
	glow.anchor_right = 1.0
	glow.anchor_top = 1.0
	glow.anchor_bottom = 1.0
	glow.offset_bottom = 12
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(glow)
	parent.add_child(band)
	return band


## Intestazione di pagina: fascia sfumata, Indietro a sinistra, titolo al centro, a destra le valute o un altro controllo.
static func page_header(parent: Control, title_text: String, back: Callable, right: Control = null, accent: Color = GOLD) -> HBoxContainer:
	header_band(parent, accent)
	var bar := HBoxContainer.new()
	bar.name = "HeaderBar"
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 16
	bar.offset_right = -16
	bar.offset_top = 8
	bar.offset_bottom = 62
	bar.add_theme_constant_override("separation", 12)
	var bk := premium_button("<  " + TranslationServer.translate("Back"), back, Vector2(150, 52), 20, accent, false)
	bar.add_child(bk)
	var t := label(title_text, 30, accent.lightened(0.1), HORIZONTAL_ALIGNMENT_CENTER)
	t.add_theme_font_override("font", font("display"))
	t.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.12))
	t.add_theme_constant_override("outline_size", 6)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.clip_text = true
	bar.add_child(t)
	if right != null:
		bar.add_child(right)
	parent.add_child(bar)
	return bar


## Intestazione di sezione: fascia sfumata col colore della sezione e barretta a sinistra.
static func section_title(text: String, col: Color = ACCENT, size: int = 20) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(200, 38)
	var bg := TextureRect.new()
	bg.texture = _grad([[0.0, Color(col.r * 0.5, col.g * 0.5, col.b * 0.5, 0.75)], [1.0, Color(col, 0.0)]])
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var st := ColorRect.new()
	st.color = col
	st.anchor_bottom = 1.0
	st.offset_right = 5
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(st)
	var l := label(text, size, col.lightened(0.25))
	l.add_theme_font_override("font", font("bold"))
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 18
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(l)
	return c


## Chip di valuta: pastiglia scura col bordo del colore della valuta e un'icona disegnata (moneta, gemma, scheggia).
static func currency_chip(kind: String, amount: int, col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := box(Color(0.03, 0.04, 0.1, 0.9), Color(col, 0.75), 18, 2)
	sb.content_margin_left = 10
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(22, 22)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	match kind:
		"GEMS":
			pts = PackedVector2Array([Vector2(11, 1), Vector2(21, 9), Vector2(11, 21), Vector2(1, 9)])
		"SHARDS":
			pts = PackedVector2Array([Vector2(4, 1), Vector2(17, 4), Vector2(21, 14), Vector2(9, 21), Vector2(2, 11)])
		_:
			for i in 16:
				pts.append(Vector2(11, 11) + Vector2(10, 0).rotated(TAU * i / 16.0))
	poly.polygon = pts
	poly.color = col
	ic.add_child(poly)
	var inner := Polygon2D.new()
	var c2 := PackedVector2Array()
	var cen := Vector2(11, 11)
	for v in pts:
		c2.append(cen + (v - cen) * 0.5)
	inner.polygon = c2
	inner.color = col.lightened(0.55)
	ic.add_child(inner)
	hb.add_child(ic)
	var l := label(str(amount), 20, col.lightened(0.2))
	l.add_theme_font_override("font", font("bold"))
	l.name = "Amount"
	hb.add_child(l)
	pc.add_child(hb)
	pc.tooltip_text = kind
	return pc


## Testo regolabile (Impostazioni, accessibilità §4): 1.0 normale, 1.15 grande, 1.3 molto grande.
static func text_scale() -> float:
	var p = profile()
	return float(p.pd.data["settings"].get("text_scale", 1.0)) if p != null else 1.0


static func label(text: String, size: int = 20, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	# corpo minimo 15 e un po' più grande ovunque: richiesta dell'autore (9/12/2026) di testi più leggibili
	l.add_theme_font_size_override("font_size", maxi(15, int(round(size * 1.08 * text_scale()))))
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


static func title(text: String, size: int = 44) -> Label:
	var l := label(text, size, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", font("display"))
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.2))
	l.add_theme_constant_override("outline_size", 8)
	return l


## Barra superiore comune: titolo, crediti, pulsante Indietro (stessa fascia delle pagine Multiverse).
static func top_bar(parent: Control, title_text: String, back: Callable) -> HBoxContainer:
	var cr := label("", 24, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	cr.name = "Credits"
	cr.custom_minimum_size.x = 210
	cr.text = TranslationServer.translate("Crediti: %d") % profile().pd.credits()
	return page_header(parent, title_text, back, cr)


static func fade_in(node: CanvasItem, t: float = 0.25) -> void:
	node.modulate.a = 0.0
	node.create_tween().tween_property(node, "modulate:a", 1.0, t)


## Anteprima grande di una carta quando ci passi sopra (o la tocchi): si legge tutto il testo.
## Compare dal lato opposto rispetto alla carta, così non la copre.
static func attach_preview(root: Control, cv: CardView) -> void:
	cv.mouse_entered.connect(func():
		hide_preview(root)
		if cv.printing_id == "" or cv.silhouette:
			return
		var big := CardView.new()
		big.name = "Preview"
		big.interactive = false
		big.setup(cv.printing_id, Vector2(240, 336))
		big.z_index = 50
		var rs := root.get_viewport_rect().size
		var cx := cv.get_global_rect().get_center().x
		var x := rs.x - 260.0 if cx < rs.x * 0.5 else 20.0
		big.position = Vector2(x, clampf(rs.y * 0.5 - 168, 70, rs.y - 346))
		big.modulate.a = 0.0
		root.add_child(big)
		big.create_tween().tween_property(big, "modulate:a", 1.0, 0.1))
	cv.mouse_exited.connect(func(): hide_preview(root))
	cv.tree_exiting.connect(func(): hide_preview(root))


static func hide_preview(root: Control) -> void:
	if not is_instance_valid(root):
		return
	var old := root.get_node_or_null("Preview")
	if old != null:
		old.name = "PreviewOld"
		old.queue_free()


## Musica e voci segnaposto (autoload "Music"): come sfx(), passa dal nodo così funziona anche negli strumenti.
static func music(fn: String, a = null, b = null) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var n = tree.root.get_node_or_null("Music") if tree != null else null
	if n == null:
		return
	if b != null:
		n.call(fn, a, b)
	elif a != null:
		n.call(fn, a)
	else:
		n.call(fn)
