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
}

static var _theme: Theme
static var _fonts := {}
static var _noise: NoiseTexture2D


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
	sfx("click")
	tree.change_scene_to_file(SCENES[key])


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
	return s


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
	t.set_stylebox("normal", "Button", box(Color(0.12, 0.15, 0.3, 0.95), Color(0.3, 0.55, 0.9, 0.8), 12))
	t.set_stylebox("hover", "Button", box(Color(0.16, 0.22, 0.42, 1.0), ACCENT, 12))
	t.set_stylebox("pressed", "Button", box(Color(0.1, 0.12, 0.25, 1.0), GOLD, 12))
	t.set_stylebox("disabled", "Button", box(Color(0.1, 0.1, 0.16, 0.8), Color(0.25, 0.25, 0.35, 0.6), 12))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), Color(ACCENT, 0.6), 12))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color(0.3, 0.45, 0.8, 0.5), 14))
	t.set_stylebox("panel", "Panel", box(PANEL, Color(0.3, 0.45, 0.8, 0.5), 14))
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_color", "OptionButton", TEXT)
	t.set_stylebox("normal", "OptionButton", box(Color(0.12, 0.15, 0.3, 0.95), Color(0.3, 0.55, 0.9, 0.8), 10))
	t.set_stylebox("hover", "OptionButton", box(Color(0.16, 0.22, 0.42, 1.0), ACCENT, 10))
	t.set_stylebox("pressed", "OptionButton", box(Color(0.1, 0.12, 0.25, 1.0), GOLD, 10))
	t.set_stylebox("normal", "LineEdit", box(Color(0.08, 0.09, 0.18), Color(0.3, 0.55, 0.9, 0.8), 8))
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
	return b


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


## Barra superiore comune: titolo, crediti, pulsante Indietro.
static func top_bar(parent: Control, title_text: String, back: Callable) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 16
	bar.offset_right = -16
	bar.offset_top = 10
	bar.custom_minimum_size.y = 60
	bar.add_child(button("Indietro", back, Vector2(170, 52)))
	var t := label(title_text, 32, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(t)
	var cr := label("", 24, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	cr.name = "Credits"
	cr.custom_minimum_size.x = 210
	cr.text = TranslationServer.translate("Crediti: %d") % profile().pd.credits()
	bar.add_child(cr)
	parent.add_child(bar)
	return bar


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
