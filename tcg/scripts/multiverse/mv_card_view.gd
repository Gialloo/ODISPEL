class_name MVCardView
extends Control
## A Multiverse card drawn in code: archetype frame, procedural art, cost gem, ATK/DEF, BLOCK, text.
## Three uses: a card in hand/collection (setup_card), a Character on the Field with its current
## stats (setup_unit) and a Leader with ATK and Seals (setup_leader). Base size 200x280.

signal clicked(view)
signal long_pressed(view)
signal pressed_at(view, pos)   # inizio di un possibile trascinamento (la battaglia decide con la soglia)

const BASE := Vector2(200, 280)
static var ARCH_COLORS := {"AS": Color(0.95, 0.32, 0.22), "DO": Color(1.0, 0.78, 0.25), "DE": Color(0.62, 0.42, 1.0)}


## Modalità daltonici: colori degli archetipi presi dalla palette Okabe-Ito (rosso e oro si confondono con protanopia).
static func apply_palette() -> void:
	var cb := bool(UIKit.profile().pd.data["settings"].get("colorblind", false))
	ARCH_COLORS = {"AS": Color("D55E00"), "DO": Color("F0E442"), "DE": Color("56B4E9")} if cb \
		else {"AS": Color(0.95, 0.32, 0.22), "DO": Color(1.0, 0.78, 0.25), "DE": Color(0.62, 0.42, 1.0)}
const RARITY_COLORS := {"C": Color(0.72, 0.74, 0.8), "UC": Color(0.45, 0.85, 0.6), "R": Color(0.35, 0.65, 1.0),
	"SR": Color(0.75, 0.45, 1.0), "SSR": Color(1.0, 0.55, 0.3), "UR": Color(1.0, 0.82, 0.3), "MR": Color(1.0, 0.4, 0.75)}

var card: Dictionary = {}
var game: MVGame = null
var unit = null                 # MVGame.Unit or MVGame.Leader
var inst = null                 # MVGame.CardInst (hand)
var face_up := true
var selected := false
var highlight := Color(0, 0, 0, 0)
var dim := false
var forecast := ""            # anteprima dell'attacco scritta sul bersaglio (QoL): «Distrugge», «−1 Sigillo»…
var forecast_good := true
var interactive := true
var _art: ColorRect
var _hover := false
var _hover_tween: Tween
var _press_ms := 0
var cancel_click := false       # messo dalla battaglia quando il tocco è diventato un trascinamento
var cost_blocked := false       # costo più alto dell'Energia: il rombo del costo si spegne
var variant := false            # variante premium (Full Art + foil): stesse regole, solo collezione (Art Bible §5)
var _foil: ColorRect
var _kw_rects: Array = []        # [Rect2, keyword]: chip delle parole chiave, per la spiegazione al passaggio del mouse
var _text_rect := Rect2()        # riquadro del testo: col mouse sopra spiega tutte le parole chiave della carta
var _has_art := false            # c'è un'illustrazione vera in assets/cards/art (altrimenti arte procedurale)
static var _art_cache := {}      # id -> Texture2D o null: si carica una volta sola


## Rarità come prestigio, non potenza (Art Bible §5): 0 C/UC pulita · 1 R metallo e foil leggero ·
## 2 SR luce e profondità · 3 SSR/UR foil avanzato e cornice animata · 4 MR showcase esclusivo.
func tier() -> int:
	if is_leader():
		return 0
	return {"C": 0, "UC": 0, "R": 1, "SR": 2, "SSR": 3, "UR": 3, "MR": 4}.get(String(card.get("rarity", "C")), 0)


func setup_card(c: Dictionary, size_px: Vector2 = BASE) -> MVCardView:
	card = c
	custom_minimum_size = size_px
	size = size_px
	return self


func setup_unit(g: MVGame, u, size_px: Vector2 = BASE) -> MVCardView:
	game = g
	unit = u
	card = u.card()
	custom_minimum_size = size_px
	size = size_px
	return self


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	tooltip_text = " "           # accende _get_tooltip: spiegazione delle parole chiave al passaggio del mouse
	mouse_entered.connect(func(): _set_hover(true))
	mouse_exited.connect(func(): _set_hover(false))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(_layout)
	_build()


func _gui_input(e: InputEvent) -> void:
	if not interactive:
		return
	if e.is_action_pressed("ui_accept"):     # tastiera e controller: come un tocco
		clicked.emit(self)
		accept_event()
		return
	# Al telefono Godot manda per ogni tocco sia l'evento touch sia un click del mouse emulato:
	# contarli entrambi faceva due click per tocco (selezione e subito deselezione o giocata), quindi si ignora il mouse emulato.
	if e is InputEventMouseButton and e.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		return
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch:
		if e.pressed:
			_press_ms = Time.get_ticks_msec()
			cancel_click = false
			pressed_at.emit(self, get_global_transform() * e.position)
		elif cancel_click:
			cancel_click = false
		else:
			if Time.get_ticks_msec() - _press_ms > 450:
				long_pressed.emit(self)
			else:
				clicked.emit(self)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		long_pressed.emit(self)
		accept_event()


func _set_hover(on: bool) -> void:
	_hover = on
	queue_redraw()
	if not interactive or size.x < 90:
		return
	if _hover_tween != null and _hover_tween.is_running():
		_hover_tween.kill()
	pivot_offset = size * 0.5
	_hover_tween = create_tween()
	_hover_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale", Vector2(1.035, 1.035) if on else Vector2.ONE, 0.12)


func arch_color() -> Color:
	return ARCH_COLORS.get(String(card.get("arch", "")), Color(0.6, 0.6, 0.7))


func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	var bg := Panel.new()
	bg.name = "Bg"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.show_behind_parent = true
	bg.add_theme_stylebox_override("panel", UIKit.box(Color(0.06, 0.06, 0.12), Color(0, 0, 0, 0), 12, 0))
	add_child(bg)
	_art = ColorRect.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	var tex := art_texture(String(card.get("id", "")))
	_has_art = tex != null
	var m := ShaderMaterial.new()
	if _has_art:
		# illustrazione vera: riempie il riquadro tagliando, soggetto nella parte alta (prompt E0)
		m.shader = UIKit.shader("card_art_tex")
		m.set_shader_parameter("art", tex)
		m.set_shader_parameter("tex_aspect", float(tex.get_width()) / float(tex.get_height()))
		_art.material = m
		add_child(_art)
		_build_foil()
		return
	m.shader = UIKit.shader("card_art")
	m.set_shader_parameter("noise_tex", UIKit.noise_texture())
	var col := arch_color()
	m.set_shader_parameter("seed", float(String(card.get("id", "x")).hash() % 1000) / 10.0)
	m.set_shader_parameter("color_a", col)
	m.set_shader_parameter("color_b", col.darkened(0.85).lerp(Color(0.05, 0.05, 0.15), 0.5))
	m.set_shader_parameter("style", 1.0 if is_leader() else 0.0)
	m.set_shader_parameter("silhouette", 0.0)
	_art.material = m
	add_child(_art)
	_build_foil()


## Illustrazione della carta, se c'è: res://assets/cards/art/<ID>.jpg (tagliata da tools/mv_slice_sheets.py).
static func art_texture(cid: String) -> Texture2D:
	if cid == "":
		return null
	if not _art_cache.has(cid):
		var path := "res://assets/cards/art/%s.jpg" % cid
		_art_cache[cid] = load(path) if ResourceLoader.exists(path) else null
	return _art_cache[cid]


func _build_foil() -> void:
	var fs: float = [0.0, 0.1, 0.16, 0.28, 0.36][tier()]
	if variant:
		fs = maxf(fs, 0.34)
	if _has_art:
		fs *= 0.58    # sull'illustrazione vera il foil resta un riflesso, ma ora è leggibile anche sulle carte fisiche
	if fs > 0.0:
		_foil = ColorRect.new()
		_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_foil.show_behind_parent = true
		var fm := ShaderMaterial.new()
		fm.shader = UIKit.shader("foil")
		fm.set_shader_parameter("strength", fs * MVFx.level())
		fm.set_shader_parameter("speed", 0.22 + 0.045 * tier())
		fm.set_shader_parameter("tier_level", float(tier()))
		fm.set_shader_parameter("premium", 1.0 if variant else 0.0)
		fm.set_shader_parameter("has_art", 1.0 if _has_art else 0.0)
		_foil.material = fm
		add_child(_foil)
	_layout()


func is_leader() -> bool:
	return unit != null and unit.is_leader


func _layout() -> void:
	if _art == null:
		return
	pivot_offset = size * 0.5
	var k := size.x / BASE.x
	var bg := get_node_or_null("Bg")
	if bg != null:
		bg.position = Vector2.ZERO
		bg.size = size
	_art.visible = face_up
	if is_leader():
		_art.position = Vector2(4, 4) * k
		_art.size = size - Vector2(8, 8) * k
	elif _compact():
		_art.position = Vector2(8, 38) * k
		_art.size = Vector2(184, 128) * k
	else:
		_art.position = Vector2(8, 38) * k
		_art.size = Vector2(184, 92) * k
	if variant and not is_leader():
		# Full Art: l'illustrazione occupa tutta la carta, le informazioni restano negli stessi posti
		_art.position = Vector2(4, 4) * k
		_art.size = size - Vector2(8, 8) * k
	if _has_art and _art.material is ShaderMaterial:
		var am := _art.material as ShaderMaterial
		am.set_shader_parameter("rect_aspect", _art.size.x / maxf(1.0, _art.size.y))
		am.set_shader_parameter("vignette", 0.15 if (is_leader() or variant) else 0.35)
	if _foil != null:
		_foil.visible = face_up
		var full := tier() >= 3 or variant
		_foil.position = Vector2(4, 4) * k if full else _art.position
		_foil.size = size - Vector2(8, 8) * k if full else _art.size
	queue_redraw()


## Sul campo la carta è piccola: niente testo minuscolo, solo nome, parole chiave grandi e statistiche.
func _compact() -> bool:
	return unit != null and not unit.is_leader and size.x < 170


func _fs(base: float, k: float, minimum: int = 10) -> int:
	return maxi(minimum, int(round(base * k * (1.0 + (UIKit.text_scale() - 1.0) * 0.5))))


func _draw() -> void:
	_kw_rects.clear()
	_text_rect = Rect2()
	var k := size.x / BASE.x
	var r := Rect2(Vector2.ZERO, size)
	if has_focus():                            # cursore di tastiera e controller: distinto dalla selezione oro
		draw_rect(r.grow(6), Color("56B4E9"), false, 4.0)
		draw_rect(r.grow(2), Color(1, 1, 1, 0.92), false, 1.5)
	if not face_up:
		_draw_back(k)
		return
	if is_leader():
		_draw_leader(k)
		_overlays(k)
		return
	if FANTASY_FRAME:
		_draw_card_fantasy(k)
		return
	var ac := arch_color()
	var rc: Color = RARITY_COLORS.get(String(card.get("rarity", "C")), Color.GRAY)
	var bold := UIKit.font("bold")
	var f := UIKit.font("text")
	_draw_frame(r, rc, k)
	if face_up and _art != null and not _has_art:
		_draw_emblem(Rect2(_art.position, _art.size))
	# testata a due toni con filo luminoso
	draw_rect(Rect2(Vector2(6, 6) * k, Vector2(188, 30) * k), ac.darkened(0.5))
	draw_rect(Rect2(Vector2(6, 6) * k, Vector2(188, 13) * k), Color(ac.lightened(0.2), 0.22))
	draw_line(Vector2(6, 36) * k, Vector2(194, 36) * k, Color(ac.lightened(0.4), 0.8), maxf(1.0, 1.5 * k))
	var nm := MVCards.name(card)
	var nfs := _fs(15, k, 11)
	while nfs > 8 and bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 154 * k:
		nfs -= 1
	draw_string(bold, Vector2(38, 27) * k, nm, HORIZONTAL_ALIGNMENT_LEFT, 156 * k, nfs, Color.WHITE)
	# cost gem
	var gc := Vector2(20, 20) * k
	var cost_txt := str(int(card.get("cost", 0)))
	# rombo del costo nel colore dell'Energia (ciano): stesso segno delle gemme; spento se non puoi pagarlo
	var dr := 19.0 * k
	var dia := PackedVector2Array([gc + Vector2(0, -dr), gc + Vector2(dr, 0), gc + Vector2(0, dr), gc + Vector2(-dr, 0)])
	var dia_out := PackedVector2Array([gc + Vector2(0, -dr - 3 * k), gc + Vector2(dr + 3 * k, 0), gc + Vector2(0, dr + 3 * k), gc + Vector2(-dr - 3 * k, 0)])
	draw_colored_polygon(dia_out, Color(0, 0, 0, 0.85))
	draw_colored_polygon(dia, Color(0.08, 0.32, 0.6) if not cost_blocked else Color(0.18, 0.18, 0.24))
	draw_polyline(dia + PackedVector2Array([dia[0]]), Color(0.6, 0.92, 1.0) if not cost_blocked else Color(0.5, 0.5, 0.6), 2.0 * k, true)
	draw_string(bold, gc + Vector2(-17, 7.5) * k, cost_txt, HORIZONTAL_ALIGNMENT_CENTER, 34 * k, _fs(21, k, 12), Color.WHITE if not cost_blocked else Color(1, 0.6, 0.55))
	if _compact():
		_draw_compact_body(k, ac)
		_draw_stats(k)
		_overlays(k)
		return
	# type line
	var ty := 146.0
	var tline := tr(String(MVCards.TYPE_NAME.get(String(card.get("type", "")), "")))
	if card.get("type") == "TC":
		tline += " · " + MVCards.term(String(card.get("timing", "MAIN")))
	tline += " · " + MVCards.term(String(MVCards.ARCH_NAME.get(String(card.get("arch", "")), "")))
	draw_string(f, Vector2(10, ty) * k, tline, HORIZONTAL_ALIGNMENT_LEFT, 150 * k, _fs(11, k, 8), ac.lightened(0.45))
	draw_string(bold, Vector2(150, ty) * k, String(card.get("rarity", "")), HORIZONTAL_ALIGNMENT_RIGHT, 42 * k, _fs(11, k, 8), rc)
	# keywords + text
	var kws: Array = card.get("keywords", [])
	var txt := MVCards.text(card)
	if not kws.is_empty():
		txt = " ".join(kws.map(func(x): return MVCards.term(String(x)))) + ("\n" + txt if txt != "" else "")
	var fs := _fs(14.0 if txt.length() < 90 else (12.5 if txt.length() < 140 else 11.5), k, 9)
	var room := (240.0 - ty - 6.0) * k
	draw_style_box(UIKit.box(Color(0.0, 0.0, 0.03, 0.72), Color(ac, 0.35), int(6 * k), 1), Rect2(Vector2(6, ty + 5) * k, Vector2(188 * k, room)))   # fondo scuro: effetto leggibile
	_text_rect = Rect2(Vector2(6, ty + 5) * k, Vector2(188 * k, room))
	if size.x >= 120:
		draw_multiline_string(f, Vector2(10 * k, (ty + 8) * k + fs), txt, HORIZONTAL_ALIGNMENT_LEFT, 180 * k, fs, maxi(1, int(room / (fs * 1.15))), Color(0.96, 0.97, 1.0))
	elif not kws.is_empty():
		draw_string(bold, Vector2(8, ty + 24) * k, " ".join(kws.map(func(x): return MVCards.term(String(x)))), HORIZONTAL_ALIGNMENT_LEFT, 184 * k, _fs(14, k, 9), Color(1, 0.9, 0.6))
	_draw_stats(k)
	_overlays(k)


## Illustrazione segnaposto più leggibile (finché non ci sono le illustrazioni vere): sopra la nebulosa
## una sagoma di personaggio controluce, oppure il simbolo dell'archetipo (Tecniche) o una gemma (Equipaggiamenti).
## Ogni carta ha posa e scala sue (dal suo id), così due carte diverse non sembrano uguali.
func _draw_emblem(r: Rect2, leader := false) -> void:
	var ac := arch_color()
	var hsh := String(card.get("id", "x")).hash()
	var rnd := func(i: int) -> float: return float((hsh >> (i * 4)) & 15) / 15.0
	var t := String(card.get("type", "CH"))
	var rim := Color(ac.lightened(0.45), 0.85)
	var dark := Color(0.02, 0.02, 0.06, 0.78)
	if leader or t == "CH":
		var sc: float = (0.9 + 0.25 * rnd.call(1)) * (1.15 if leader else 1.0)
		var cx: float = r.position.x + r.size.x * (0.5 + (rnd.call(2) - 0.5) * 0.3)
		var hr: float = r.size.y * 0.16 * sc
		var head := Vector2(cx, r.position.y + r.size.y * (0.36 if not leader else 0.3))
		var sh_w: float = r.size.y * 0.42 * sc * (0.9 + 0.3 * rnd.call(3))
		var base_y := r.end.y
		var top_y := head.y + hr * 1.25
		# spalle: arco morbido dal collo ai bordi in basso
		var body := PackedVector2Array([Vector2(cx - sh_w, base_y), Vector2(cx - sh_w * 0.92, top_y + (base_y - top_y) * 0.35),
			Vector2(cx - sh_w * 0.55, top_y + 2), Vector2(cx - hr * 0.55, top_y - hr * 0.1), Vector2(cx + hr * 0.55, top_y - hr * 0.1),
			Vector2(cx + sh_w * 0.55, top_y + 2), Vector2(cx + sh_w * 0.92, top_y + (base_y - top_y) * 0.35), Vector2(cx + sh_w, base_y)])
		draw_colored_polygon(body, dark)
		draw_circle(head, hr, dark)
		var outline := body.duplicate()
		draw_polyline(outline, rim, maxf(1.2, r.size.y * 0.018), true)
		draw_arc(head, hr, PI * 0.9, PI * 2.1, 24, rim, maxf(1.2, r.size.y * 0.018), true)
		# occhi luminosi: due tagli nel colore dell'archetipo
		var ey := head.y + hr * 0.05
		var ew := hr * 0.32
		draw_line(Vector2(cx - hr * 0.42 - ew * 0.5, ey), Vector2(cx - hr * 0.42 + ew * 0.5, ey - 1), ac.lightened(0.5), maxf(1.5, hr * 0.14), true)
		draw_line(Vector2(cx + hr * 0.42 - ew * 0.5, ey - 1), Vector2(cx + hr * 0.42 + ew * 0.5, ey), ac.lightened(0.5), maxf(1.5, hr * 0.14), true)
		return
	var c := r.get_center()
	var s := r.size.y * 0.32
	var w := maxf(2.0, r.size.y * 0.05)
	if t == "EQ":
		var gem := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.8, -s * 0.25), c + Vector2(0, s), c + Vector2(-s * 0.8, -s * 0.25)])
		draw_colored_polygon(gem, dark)
		draw_colored_polygon(PackedVector2Array([gem[0], gem[1], c + Vector2(0, -s * 0.1), gem[3]]), Color(ac.lightened(0.3), 0.35))
		gem.append(gem[0])
		draw_polyline(gem, rim, w * 0.6, true)
		draw_line(gem[3], gem[1], rim, w * 0.4, true)
		return
	match String(card.get("arch", "")):
		"AS":   # lame incrociate
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), dark, w * 2.2, true)
			draw_line(c + Vector2(s, s), c + Vector2(-s, -s), dark, w * 2.2, true)
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), rim, w, true)
			draw_line(c + Vector2(s, s), c + Vector2(-s, -s), rim, w, true)
			draw_circle(c, w * 1.4, ac.lightened(0.5))
		"DO":   # scudo
			var sh := PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.8), c + Vector2(s * 0.8, -s * 0.8), c + Vector2(s * 0.75, s * 0.1), c + Vector2(0, s), c + Vector2(-s * 0.75, s * 0.1)])
			draw_colored_polygon(sh, dark)
			sh.append(sh[0])
			draw_polyline(sh, rim, w * 0.7, true)
			draw_line(c + Vector2(0, -s * 0.6), c + Vector2(0, s * 0.7), Color(rim, 0.6), w * 0.5, true)
		_:      # occhio (inganno)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(0, -s * 0.55), c + Vector2(s, 0), c + Vector2(0, s * 0.55)]), dark)
			draw_arc(c + Vector2(0, s * 0.9), s * 1.35, -PI * 0.78, -PI * 0.22, 24, rim, w * 0.6, true)
			draw_arc(c + Vector2(0, -s * 0.9), s * 1.35, PI * 0.22, PI * 0.78, 24, rim, w * 0.6, true)
			draw_circle(c, s * 0.28, ac.lightened(0.4))
			draw_circle(c, s * 0.12, Color(0.02, 0.02, 0.05))


func _draw_compact_body(k: float, ac: Color) -> void:
	var bold := UIKit.font("bold")
	var kws: Array = card.get("keywords", [])
	var y := 172.0 * k
	var x := 8.0 * k
	var fs := _fs(14, k, 11)
	for kw0 in kws:
		var kw := MVCards.term(String(kw0))
		var tw := bold.get_string_size(String(kw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10
		if x + tw > size.x - 6 * k:
			x = 8.0 * k
			y += fs + 8
		draw_style_box(UIKit.box(Color(ac.darkened(0.6), 0.95), Color(ac.lightened(0.3), 0.9), 5, 1), Rect2(Vector2(x, y), Vector2(tw, fs + 5)))
		_kw_rects.append([Rect2(Vector2(x, y), Vector2(tw, fs + 5)), String(kw0)])
		draw_string(bold, Vector2(x + 5, y + fs), String(kw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.93, 0.7))
		x += tw + 4
	# ha un'abilità scritta: segno «i» nell'angolo dell'illustrazione (testo intero col mouse o pressione lunga)
	if MVCards.text(card) != "":
		var c := Vector2(178, 52) * k
		var r := maxf(8.0, 11 * k)
		draw_circle(c, r, Color(0.05, 0.05, 0.12, 0.85))
		draw_arc(c, r, 0, TAU, 20, Color(1, 1, 1, 0.8), 1.5, true)
		draw_string(bold, c + Vector2(-r, r * 0.45), "i", HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.3), Color.WHITE)


func _draw_stats(k: float) -> void:
	var bold := UIKit.font("bold")
	var big := 1.3 if _compact() else 1.0
	if card.get("type") == "CH":
		var a := int(card["atk"])
		var d := int(card["def"])
		var ac2 := Color.WHITE
		var dc2 := Color.WHITE
		if game != null and unit != null:
			var ca := game.atk(unit)
			var cd := game.defense(unit)
			ac2 = Color(0.5, 1, 0.5) if ca > a else (Color(1, 0.5, 0.5) if ca < a else Color.WHITE)
			dc2 = Color(0.5, 1, 0.5) if cd > d else (Color(1, 0.5, 0.5) if cd < d else Color.WHITE)
			a = ca
			d = cd
		_badge(Vector2(26, 256) * k, 18 * k * big, str(a), Color(0.85, 0.22, 0.2), ac2)
		_badge(Vector2(174, 256) * k, 18 * k * big, str(d), Color(0.2, 0.45, 0.9), dc2)
	if int(card.get("block", -1)) > 0:
		_shield(Vector2(100, 260) * k, 16 * k, MVCards.term("BLOCK") + " " + str(int(card["block"])), k)
	if unit != null and not unit.is_leader and unit.equip != null:
		var er := Rect2(Vector2(46, 244) * k, Vector2(108, 26) * k)
		draw_style_box(UIKit.box(Color(0.12, 0.1, 0.05, 0.95), UIKit.GOLD, int(6 * k), 2), er)
		draw_string(bold, er.position + Vector2(0, 18 * k), MVCards.name(unit.equip.card), HORIZONTAL_ALIGNMENT_CENTER, er.size.x, _fs(10, k, 9), UIKit.GOLD)


const FANTASY_FRAME := true     # cornice fantasy (prima espansione); false = cornice classica


func _draw_leader(k: float) -> void:
	if FANTASY_FRAME:
		_draw_leader_fantasy(k)
		return
	var l: Dictionary = unit.card()
	var ac := arch_color()
	var bold := UIKit.font("bold")
	if not _has_art:
		_draw_emblem(Rect2(Vector2(4, 30) * k, Vector2(192, 156) * k), true)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), UIKit.GOLD, int(14 * k), maxi(3, int(5 * k))), Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(Vector2(6, 186) * k, Vector2(188, 88) * k), Color(0, 0, 0, 0.62))
	var nm := MVCards.name(l)
	var disp := UIKit.font("display")
	var nfs := _fs(18, k, 10)
	var minfs := maxi(10, int(13 * k))
	while nfs > minfs and disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 184 * k:
		nfs -= 1
	if disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x <= 184 * k:
		draw_string(disp, Vector2(0, 210) * k, nm, HORIZONTAL_ALIGNMENT_CENTER, size.x, nfs, Color.WHITE)
	else:
		# nome intero, mai troncato: due righe divise allo spazio più vicino al centro
		var words := nm.split(" ")
		var best := 1
		for i in range(1, words.size()):
			if absi(" ".join(words.slice(0, i)).length() - nm.length() / 2) < absi(" ".join(words.slice(0, best)).length() - nm.length() / 2):
				best = i
		var l1 := " ".join(words.slice(0, best))
		var l2 := " ".join(words.slice(best))
		var fs2 := _fs(15, k, 9)
		while fs2 > 8 and disp.get_string_size(l1 if l1.length() > l2.length() else l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > 186 * k:
			fs2 -= 1
		draw_string(disp, Vector2(0, 194) * k, l1, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs2, Color.WHITE)
		draw_string(disp, Vector2(0, 194) * k + Vector2(0, fs2 + 1), l2, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs2, Color.WHITE)
	draw_string(UIKit.font("text"), Vector2(0, 228) * k, tr("CHAMPION · ") + MVCards.term(String(MVCards.ARCH_NAME.get(String(l["arch"]), ""))), HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(11, k, 8), ac.lightened(0.4))
	_badge(Vector2(32, 254) * k, 18 * k, str(int(l["atk"])), Color(0.85, 0.22, 0.2), Color.WHITE)
	# seals
	var n := int(unit.seals)
	var tot := int(l["seals"])
	for i in tot:
		var c := Vector2(78 + i * 22, 256) * k
		var on := i < n
		draw_circle(c, 8 * k, UIKit.GOLD if on else Color(0.2, 0.2, 0.25))
		draw_arc(c, 8 * k, 0, TAU, 20, Color(1, 1, 1, 0.6 if on else 0.2), 1.5 * k, true)
	if not unit.ready:
		draw_string(bold, Vector2(0, 30) * k, tr("EXHAUSTED"), HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(14, k, 9), Color(1, 0.6, 0.5))


func _draw_back(k: float) -> void:
	if FANTASY_FRAME:
		_draw_back_fantasy(k)
		return
	draw_style_box(UIKit.box(Color(0.1, 0.08, 0.2), Color(0.55, 0.45, 0.95), int(12 * k), maxi(2, int(4 * k))), Rect2(Vector2.ZERO, size))
	var c := size / 2.0
	var rr := 38 * k
	var pts := PackedVector2Array([c + Vector2(0, -rr), c + Vector2(rr * 0.62, 0), c + Vector2(0, rr), c + Vector2(-rr * 0.62, 0)])
	draw_colored_polygon(pts, Color(0.55, 0.45, 1.0, 0.35))
	draw_arc(c, rr * 0.9, 0, TAU, 40, Color(0.6, 0.5, 1.0, 0.6), 2 * k, true)


func _badge(c: Vector2, r: float, value: String, col: Color, txt_col: Color) -> void:
	draw_circle(c, r + maxf(2.0, r * 0.16), Color(0, 0, 0, 0.9))      # anello scuro: si stacca da qualsiasi fondo
	draw_circle(c, r, col.darkened(0.35))
	draw_circle(c + Vector2(0, -r * 0.18), r * 0.78, col.darkened(0.05))   # rilievo
	draw_arc(c, r, 0, TAU, 32, col.lightened(0.45), maxf(1.5, r * 0.14), true)
	var f := UIKit.font("bold")
	var fs := int(r * 1.3)
	draw_string_outline(f, c + Vector2(-r, r * 0.45), value, HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, maxi(2, int(r * 0.22)), Color(0, 0, 0, 0.85))
	draw_string(f, c + Vector2(-r, r * 0.45), value, HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, txt_col)


func _shield(c: Vector2, r: float, value: String, k: float) -> void:
	var rr := Rect2(c - Vector2(34, 11) * k, Vector2(68, 22) * k)
	draw_style_box(UIKit.box(Color(0.45, 0.36, 0.1), UIKit.GOLD, int(6 * k), 2), rr)
	draw_string(UIKit.font("bold"), rr.position + Vector2(0, 16 * k), value, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, _fs(11, k, 8), Color.WHITE)


func _overlays(k: float) -> void:
	var r := Rect2(Vector2.ZERO, size)
	if unit != null and not unit.is_leader and not unit.ready:
		draw_style_box(UIKit.box(Color(0.02, 0.02, 0.06, 0.45), Color(0, 0, 0, 0), int(12 * k), 0), r)
		draw_string(UIKit.font("bold"), Vector2(0, size.y * 0.42), tr("EXHAUSTED"), HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(16, k, 9), Color(1, 0.75, 0.6, 0.9))
	if dim:
		draw_style_box(UIKit.box(Color(0.02, 0.02, 0.06, 0.5), Color(0, 0, 0, 0), int(12 * k), 0), r)
	if game != null and unit != null and game.charge_of(unit) > 0:
		# regole 1.3: Energie assegnate, gettone dorato in alto a sinistra; con EXALTED attivo si accende
		var nch := game.charge_of(unit)
		var cc := Vector2(30, 52) * k
		var lit := game.exalted_on(unit)
		draw_circle(cc, 17 * k, Color(0.05, 0.04, 0.02, 0.9))
		draw_circle(cc, 15 * k, Color("F5C542") if lit else Color("C9932E"))
		draw_string(UIKit.font("bold"), cc + Vector2(-15, 6) * k, "+%d" % nch, HORIZONTAL_ALIGNMENT_CENTER, 30 * k, _fs(16, k, 9), Color(0.12, 0.06, 0.0))
		if lit:
			draw_string(UIKit.font("bold"), Vector2(0, 74 * k), "EXALTED", HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(13, k, 8), Color("FFE08A"))
	if highlight.a > 0:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 180.0)
		_halo(r, highlight, highlight.a * pulse, k)   # alone morbido: la luce "esce" dalla carta, si vede da lontano
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(highlight, highlight.a * pulse), int(12 * k), maxi(3, int(5 * k))), r.grow(3 * k))
	if forecast != "":
		var ff := UIKit.font("bold")
		var fsz := _fs(13, k, 11)
		var lines := forecast.split("\n")
		var bh := (fsz + 6) * lines.size() + 6
		var br := Rect2(Vector2(6 * k, size.y * 0.36 - bh / 2), Vector2(size.x - 12 * k, bh))
		draw_style_box(UIKit.box(Color(0.03, 0.02, 0.02, 0.88), Color(0.4, 1.0, 0.5) if forecast_good else Color(1.0, 0.55, 0.35), int(6 * k), 2), br)
		for i in lines.size():
			draw_string(ff, br.position + Vector2(0, 4 + (fsz + 6) * i + fsz), lines[i], HORIZONTAL_ALIGNMENT_CENTER, br.size.x, fsz,
				Color(1, 0.55, 0.45) if lines[i].begins_with("✖") else Color(0.85, 1, 0.85) if forecast_good else Color(1, 0.85, 0.7))
	if selected:
		_halo(r, UIKit.GOLD, 0.9, k)
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), UIKit.GOLD, int(12 * k), maxi(3, int(6 * k))), r.grow(5 * k))
	if _hover and interactive and not selected:
		draw_style_box(UIKit.box(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.35), int(12 * k), 2), r)


## Cornice Fantasy-Tech secondo la rarità: più alta la rarità, più metallo, luce e movimento.
func _draw_frame(r: Rect2, rc: Color, k: float) -> void:
	var tr_ := tier()
	var bw := maxi(2, int(4 * k))
	if variant:
		rc = Color("C6A15B")
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), rc, int(12 * k), bw), r)
	if tr_ >= 1 or variant:   # metallo: filo argento interno
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color("AEB9C6", 0.55), int(9 * k), maxi(1, int(1.5 * k))), r.grow(-bw - 1.5 * k))
	if tr_ >= 2:              # luce e profondità: alone interno del colore della rarità
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(rc, 0.25), int(10 * k), maxi(2, int(6 * k))), r.grow(-2 * k))
	if tr_ >= 3 or variant:   # cornice animata: una luce corre lungo il bordo
		var per := 2.0 * (r.size.x + r.size.y)
		var pos := fmod(Time.get_ticks_msec() / 1000.0 * (220.0 * k), per)
		for i in 6:
			var p := _border_point(r.grow(-1), fmod(pos - i * 6.0 * k, per))
			draw_circle(p, (3.0 - i * 0.4) * k, Color(1, 1, 1, 0.9 - i * 0.14))
	if tr_ >= 4:              # MR: angoli oro e scintille
		var gold := Color("C6A15B")
		for c in [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]:
			draw_circle(c + (r.get_center() - c).normalized() * 9 * k, 4.0 * k, gold)
		var tt := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var sp := Vector2(fmod(37.0 * i + tt * 23.0, r.size.x), fmod(61.0 * i + tt * 17.0, r.size.y * 0.55))
			draw_circle(r.position + sp, (1.5 + sin(tt * 4.0 + i)) * k, Color(1, 0.95, 0.7, 0.7))


## Scia luminosa continua per SSR/UR/MR e Full Art; le MR aggiungono scintille discrete sull'illustrazione.
func _draw_premium_sheen(r: Rect2, k: float, rc: Color) -> void:
	var border := r.grow(-2.0 * k)
	var per := 2.0 * (border.size.x + border.size.y)
	var phase := fposmod(Time.get_ticks_msec() / 1000.0 * (185.0 * k), per)
	for i in 10:
		var p := _border_point(border, fposmod(phase - i * 5.0 * k, per))
		var fade := 1.0 - float(i) / 10.0
		draw_circle(p, (3.2 - i * 0.22) * k, Color(1.0, 0.96, 0.82, 0.82 * fade))
		if i < 5:
			draw_circle(p, (5.0 - i * 0.45) * k, Color(rc.lightened(0.45), 0.12 * fade))
	if tier() >= 4:
		var tt := Time.get_ticks_msec() / 1000.0
		var spark_h := r.size.y * (0.56 if not variant else 0.82)
		for i in 5:
			var x := fposmod(23.0 + i * 37.0 + tt * (8.0 + i * 1.7) + sin(tt * 1.4 + i * 2.2) * 13.0, maxf(1.0, r.size.x - 18.0 * k))
			var y := fposmod(17.0 + i * 29.0 + tt * (5.0 + i * 1.3), maxf(1.0, spark_h - 12.0 * k))
			var p := r.position + Vector2(x + 9.0 * k, y + 6.0 * k)
			var twinkle := 0.45 + 0.55 * sin(tt * (3.0 + i * 0.25) + i * 1.7)
			var ray := (2.0 + twinkle * 2.0) * k
			draw_line(p - Vector2(ray, 0), p + Vector2(ray, 0), Color(1.0, 0.94, 0.72, 0.72 * twinkle), maxf(1.0, k), true)
			draw_line(p - Vector2(0, ray), p + Vector2(0, ray), Color(1.0, 0.98, 0.86, 0.62 * twinkle), maxf(1.0, k), true)
			draw_circle(p, 1.4 * k * twinkle, Color.WHITE)

## Cornice showcase dedicata alle MR e alle Full Art: doppio binario, sigilli angolari e gemma mobile.
## I dettagli restano nella fascia esterna per non coprire nome, illustrazione o testo delle regole.
func _draw_mythic_frame(r: Rect2, k: float, rc: Color) -> void:
	var gold := Color("D8B66B")
	var inner := r.grow(-11.0 * k)
	var line_alpha := 0.48 + 0.18 * sin(Time.get_ticks_msec() / 520.0)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(gold, 0.62), int(8 * k), maxi(1, int(1.2 * k))), inner)
	var inset := r.grow(-16.0 * k)
	var corners := [
		[inset.position + Vector2(7, 7) * k, 1.0, 1.0],
		[inset.position + Vector2(inset.size.x - 7 * k, 7 * k), -1.0, 1.0],
		[inset.position + Vector2(7 * k, inset.size.y - 7 * k), 1.0, -1.0],
		[inset.end - Vector2(7, 7) * k, -1.0, -1.0]
	]
	for item in corners:
		var c: Vector2 = item[0]
		var sx: float = item[1]
		var sy: float = item[2]
		var arm := 9.0 * k
		draw_line(c, c + Vector2(sx * arm, 0), Color(gold, 0.9), maxf(1.0, 1.4 * k), true)
		draw_line(c, c + Vector2(0, sy * arm), Color(gold, 0.9), maxf(1.0, 1.4 * k), true)
		draw_colored_polygon(_diamond(c + Vector2(sx * 4, sy * 4) * k, 3.2 * k), rc.lightened(0.35))
	var top := Vector2(r.get_center().x, r.position.y + 9.0 * k)
	var bottom := Vector2(r.get_center().x, r.end.y - 9.0 * k)
	for c in [top, bottom]:
		draw_colored_polygon(_diamond(c, 5.2 * k), gold.darkened(0.25))
		draw_colored_polygon(_diamond(c, 3.2 * k), rc.lightened(0.35))
		draw_polyline(_close(_diamond(c, 5.2 * k)), Color(1.0, 0.94, 0.76, 0.9), maxf(1.0, k), true)
	var tt := Time.get_ticks_msec() / 1000.0
	var orbit := Vector2(r.position.x + r.size.x * (0.5 + 0.39 * sin(tt * 0.42)), r.position.y + 9.0 * k)
	draw_circle(orbit, 2.0 * k, Color(1.0, 0.98, 0.84, line_alpha))
	if tier() >= 4:
		# MR: quattro piccoli punti di luce ruotano intorno alla gemma superiore.
		for i in 4:
			var a := tt * 0.8 + TAU * i / 4.0
			var p := top + Vector2.from_angle(a) * 9.0 * k
			draw_circle(p, 1.25 * k, Color(1.0, 0.94, 0.72, 0.72 * line_alpha))


func _border_point(r: Rect2, d: float) -> Vector2:
	if d < r.size.x:
		return r.position + Vector2(d, 0)
	d -= r.size.x
	if d < r.size.y:
		return r.position + Vector2(r.size.x, d)
	d -= r.size.y
	if d < r.size.x:
		return r.end - Vector2(d, 0)
	d -= r.size.x
	return r.position + Vector2(0, r.size.y - d)


## Alone a strati sottili fuori dal bordo (4 cornici sempre più larghe e trasparenti): costa poco anche sul telefono.
func _halo(r: Rect2, col: Color, a: float, k: float) -> void:
	for i in 4:
		var gr := (6.0 + i * 5.0) * k
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(col, a * (0.22 - i * 0.05)), int((12 + i * 5) * k), maxi(2, int(5 * k))), r.grow(gr))


var _anim_acc := 0.0


func _process(d: float) -> void:
	if highlight.a > 0 or selected:
		queue_redraw()
		return
	if not (is_leader() or (face_up and (tier() >= 3 or variant))):
		return
	# Prestazioni sul telefono (13/12/2026): le luci decorative di Champion e carte rare non si ridisegnano
	# a ogni fotogramma. Completa 30 al secondo, Bilanciata 15, Competitiva ferme.
	var hz: float = {"full": 30.0, "balanced": 15.0, "competitive": 0.0}.get(MVFx.preset(), 30.0)
	if hz <= 0.0:
		return
	_anim_acc += d
	if _anim_acc >= 1.0 / hz:
		_anim_acc = 0.0
		queue_redraw()


# ------------------------------------------------------------------ spiegazione delle parole chiave
## Col mouse sopra una parola chiave (o sul testo della carta) compare un bannerino che spiega cosa fa
## (richiesta dell'autore, 11/12/2026). Al telefono la stessa spiegazione è nell'ispettore (tocco lungo).
const KW_HELP := ["INTERCEPT", "RUSH", "BREACH", "FORTIFY", "SPIKES", "COUNTER", "MOMENTUM", "DISRUPT", "BLOCK", "REDIRECT", "REACTION", "QUICK", "BURST", "EXALTED"]

func card_keywords() -> Array:
	var out: Array = []
	for k in card.get("keywords", []):
		out.append(String(k))
	if int(card.get("block", -1)) > 0 and not "BLOCK" in out:
		out.append("BLOCK")
	var txt := (str(card.get("text", "")) + " " + MVCards.text(card)).to_upper()
	for k in KW_HELP:
		if not k in out and (k in txt or MVCards.term(k).to_upper() in txt):
			out.append(k)
	if str(card.get("timing", "")) == "REACTION" and not "REACTION" in out:
		out.append("REACTION")
	return out


func _get_tooltip(at: Vector2) -> String:
	if not face_up or card.is_empty():
		return ""
	for kr in _kw_rects:
		if (kr[0] as Rect2).has_point(at):
			return _kw_line(String(kr[1]))
	if (_text_rect.has_area() and _text_rect.has_point(at)) or size.x < 120:
		var lines: Array = []
		for k in card_keywords():
			lines.append(_kw_line(k))
		return "\n".join(lines)
	return ""


func _kw_line(k: String) -> String:
	return "%s: %s" % [MVCards.term(k), tr("KW_" + k)]


func _make_custom_tooltip(for_text: String) -> Object:
	if for_text == "":
		return null
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UIKit.box(Color(0.04, 0.05, 0.1, 0.96), Color(UIKit.GOLD, 0.8), 8, 2))
	var l := UIKit.label(for_text, 16, Color(1, 0.96, 0.85))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(340, 0)
	pc.add_child(l)
	return pc


# --- Cornice fantasy (prova sul Champion, 13/12/2026) ---------------------------------------------
const F_GOLD := Color(0.86, 0.69, 0.36)
const F_GOLD_HI := Color(1.0, 0.9, 0.62)
const F_GOLD_DK := Color(0.42, 0.29, 0.12)


## Testo con ombra scura sotto: resta leggibile sopra qualsiasi illustrazione.
func _shadow_text(font: Font, pos: Vector2, text: String, fs: int, col: Color, k: float) -> void:
	for o in [Vector2(0, 2), Vector2(1, 1), Vector2(-1, 1)]:
		draw_string(font, pos + o * maxf(1.0, k), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(0, 0, 0, 0.85))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)


func _vgrad(y0: float, y1: float, c0: Color, c1: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]),
		PackedColorArray([c0, c0, c1, c1]))


func _diamond(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, 0), c + Vector2(0, r), c + Vector2(-r * 0.8, 0)])


func _corner(c: Vector2, sx: float, sy: float, k0: float) -> void:
	# filigrana d'angolo: due volute e una gemma (più piccola in basso, dove stanno ATK e Sigilli)
	var k := k0 * (1.0 if sy > 0 else 0.6)
	var w := maxf(1.5, 2.2 * k0)
	draw_arc(c + Vector2(sx * 15, sy * 6) * k, 9 * k, 0, TAU, 24, F_GOLD, w, true)
	draw_arc(c + Vector2(sx * 6, sy * 15) * k, 9 * k, 0, TAU, 24, F_GOLD, w, true)
	draw_colored_polygon(_diamond(c + Vector2(sx, sy) * 7 * k, 7 * k), F_GOLD_DK)
	draw_polyline(_close(_diamond(c + Vector2(sx, sy) * 7 * k, 7 * k)), F_GOLD_HI, w, true)


func _close(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q


func _draw_leader_fantasy(k: float) -> void:
	var sub_skip := false
	var l: Dictionary = unit.card()
	var ac := arch_color()
	if not _has_art:
		_draw_emblem(Rect2(Vector2(4, 30) * k, Vector2(192, 156) * k), true)
	# luce: cielo un po' più scuro in alto, base scura per il testo
	_vgrad(4 * k, 60 * k, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0))
	_vgrad(150 * k, 276 * k, Color(0, 0, 0, 0), Color(0.02, 0.01, 0.02, 0.92))
	# anelli di risonanza del Champion: il battito segue la firma della sua Fazione
	var beat := float(MVFx.LEADER_SIGNATURE.get(String(l.get("id", "")), {"beat": 2.0})["beat"])
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU / beat)
	var ring_center := Vector2(100, 112) * k
	for ri in 2:
		var rr := (66.0 + ri * 9.0) * k
		draw_arc(ring_center, rr, -PI * 0.82 + ri * 0.7, PI * 0.72 + ri * 0.7, 48, Color(ac.lightened(0.3), (0.12 + pulse * 0.12) * (1.0 if ri == 0 else 0.55)), maxf(1.0, 1.5 * k), true)
	# Sigilli di risonanza individuali: quattro glifi orbitano intorno al ritratto del Champion.
	var signature_phase := Time.get_ticks_msec() / 1000.0 * TAU / beat
	for i in 4:
		var ang := signature_phase * (1.0 if String(l.get("id", "")) != "E0-L03" else 1.3) + TAU * i / 4.0
		var p := ring_center + Vector2.from_angle(ang) * 79.0 * k
		var glyph := _diamond(p, (3.0 + pulse * 1.0) * k)
		draw_colored_polygon(glyph, ac.lightened(0.25))
		draw_polyline(_close(glyph), Color(F_GOLD_HI, 0.78), maxf(1.0, k), true)
		draw_circle(p, 6.0 * k, Color(ac, 0.08 + pulse * 0.06))
	# cornice: bronzo scuro, filo d'oro, filo interno
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), F_GOLD_DK, int(14 * k), maxi(4, int(7 * k))), r)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), F_GOLD, int(12 * k), maxi(2, int(2.5 * k))), r.grow(-4 * k))
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(F_GOLD_HI, 0.55), int(10 * k), 1), r.grow(-8 * k))
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(ac, 0.7), int(9 * k), 1), r.grow(-10 * k))
	for cn in [[Vector2(6, 6), 1, 1], [Vector2(194, 6), -1, 1], [Vector2(6, 274), 1, -1], [Vector2(194, 274), -1, -1]]:
		_corner(cn[0] * k, cn[1], cn[2], k)
	# stemma in alto: gemma dell'archetipo incastonata, con ali
	var top := Vector2(100, 12) * k
	for sx in [-1.0, 1.0]:
		draw_line(top + Vector2(sx * 14, 2) * k, top + Vector2(sx * 52, 2) * k, F_GOLD, maxf(1.5, 2 * k), true)
		draw_line(top + Vector2(sx * 14, 6) * k, top + Vector2(sx * 36, 6) * k, Color(F_GOLD, 0.6), maxf(1.0, 1.2 * k), true)
	draw_colored_polygon(_diamond(top + Vector2(0, 3) * k, 13 * k), F_GOLD_DK)
	draw_colored_polygon(_diamond(top + Vector2(0, 3) * k, 10 * k), ac)
	draw_colored_polygon(_diamond(top + Vector2(-2, 0) * k, 4 * k), Color(1, 1, 1, 0.55))
	draw_polyline(_close(_diamond(top + Vector2(0, 3) * k, 13 * k)), F_GOLD_HI, maxf(1.5, 2 * k), true)
	# nastro col nome
	var by := 196.0
	var bh := 26.0
	var band := ac.darkened(0.55)
	for sx in [-1.0, 1.0]:
		var ex: float = 100.0 + sx * 96.0
		var ix: float = 100.0 + sx * 82.0
		draw_colored_polygon(Transform2D.IDENTITY.scaled(Vector2(k, k)) * PackedVector2Array([Vector2(ix, by + 5), Vector2(ex, by + 5), Vector2(ex - sx * 7, by + bh / 2 + 5), Vector2(ex, by + bh + 5), Vector2(ix, by + bh + 5)]), band.darkened(0.45))
	draw_rect(Rect2(Vector2(14, by) * k, Vector2(172, bh) * k), band)
	draw_rect(Rect2(Vector2(14, by) * k, Vector2(172, bh * 0.45) * k), Color(1, 1, 1, 0.07))
	draw_line(Vector2(14, by) * k, Vector2(186, by) * k, F_GOLD, maxf(1.5, 2 * k), true)
	draw_line(Vector2(14, by + bh) * k, Vector2(186, by + bh) * k, F_GOLD, maxf(1.5, 2 * k), true)
	var nm := MVCards.name(l)
	var nf := UIKit.font("fantasy")
	var nfs := _fs(15, k, 9)
	while nfs > 5 and nf.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 168 * k:
		nfs -= 1
	_shadow_text(nf, Vector2(0, (by + bh / 2) * k + nfs * 0.36), nm, nfs, Color(1, 0.96, 0.88), k)
	# sottotitolo inciso tra due filetti
	if size.x < 120:        # Champion piccolo nell'HUD: solo nome, ATK e Sigilli, niente sottotitolo
		sub_skip = true
	var sub := (tr("CHAMPION · ") + MVCards.term(String(MVCards.ARCH_NAME.get(String(l["arch"]), "")))).to_upper()
	var sfs := _fs(9, k, 8)
	var sw := nf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
	if not sub_skip:
		_shadow_text(nf, Vector2(0, 237 * k), sub, sfs, F_GOLD_HI, k)
	for sx in ([-1.0, 1.0] if sw + 70 * k < size.x - 24 * k and not sub_skip else []):
		var a: Vector2 = Vector2(size.x / 2 + sx * (sw / 2 + 6 * k), 234 * k)
		draw_line(a, a + Vector2(sx * 22 * k, 0), F_GOLD, maxf(1.0, 1.2 * k), true)
		draw_colored_polygon(_diamond(a + Vector2(sx * 25 * k, 0), 2.5 * k), F_GOLD)
	# ATK in uno scudo araldico
	var sc := Vector2(38, 257) * k
	var shield := PackedVector2Array([sc + Vector2(-16, -16) * k, sc + Vector2(16, -16) * k, sc + Vector2(16, 2) * k, sc + Vector2(0, 18) * k, sc + Vector2(-16, 2) * k])
	draw_colored_polygon(shield, Color(0.55, 0.08, 0.06))
	draw_colored_polygon(PackedVector2Array([shield[0], shield[1], sc + Vector2(16, -6) * k, sc + Vector2(-16, -6) * k]), Color(1, 1, 1, 0.12))
	draw_polyline(_close(shield), F_GOLD_HI, maxf(2.0, 2.5 * k), true)
	var df := UIKit.font("fantasy_deco")
	var afs := _fs(18, k, 10)
	var at := str(int(l["atk"]))
	var aw := df.get_string_size(at, HORIZONTAL_ALIGNMENT_LEFT, -1, afs).x
	for o in [Vector2(0, 2), Vector2(1, 1)]:
		draw_string(df, sc + Vector2(-aw / 2, afs * 0.3) + o * k, at, HORIZONTAL_ALIGNMENT_LEFT, -1, afs, Color(0, 0, 0, 0.8))
	draw_string(df, sc + Vector2(-aw / 2, afs * 0.3), at, HORIZONTAL_ALIGNMENT_LEFT, -1, afs, Color.WHITE)
	# Sigilli: gemme incastonate (accese = colore dell'archetipo, spente = vetro scuro)
	var n := int(unit.seals)
	var tot := int(l["seals"])
	var x0 := 114.0 - (tot - 1) * 9.5
	for i in tot:
		var c := Vector2(x0 + i * 19, 257) * k
		var on := i < n
		if on:
			draw_circle(c, 11 * k, Color(ac.lightened(0.3), 0.22))
		draw_colored_polygon(_diamond(c, 9 * k), F_GOLD_DK)
		draw_colored_polygon(_diamond(c, 7 * k), ac.lightened(0.15) if on else Color(0.12, 0.1, 0.14))
		if on:
			draw_colored_polygon(_diamond(c + Vector2(-1.5, -2.5) * k, 2.5 * k), Color(1, 1, 1, 0.7))
		draw_polyline(_close(_diamond(c, 9 * k)), F_GOLD if on else Color(F_GOLD, 0.45), maxf(1.0, 1.5 * k), true)
	if not unit.ready:
		_shadow_text(nf, Vector2(0, 44) * k, tr("EXHAUSTED"), _fs(13, k, 9), Color(1, 0.6, 0.5), k)


## Cornice fantasy per Personaggi, Tecniche ed Equipaggiamenti: stesso linguaggio del Champion
## (bronzo e oro, nastro col nome in Cinzel, scudi araldici), testo delle regole in Inter per leggibilità.
func _draw_card_fantasy(k: float) -> void:
	var ac := arch_color()
	var rc: Color = RARITY_COLORS.get(String(card.get("rarity", "C")), Color.GRAY)
	var r := Rect2(Vector2.ZERO, size)
	var nf := UIKit.font("fantasy")
	var f := UIKit.font("text")
	var bold := UIKit.font("bold")
	if _art != null and not _has_art:
		_draw_emblem(Rect2(_art.position, _art.size))
	if variant:
		_vgrad(150 * k, 276 * k, Color(0, 0, 0, 0), Color(0.02, 0.01, 0.02, 0.85))
	elif _art != null:
		# sotto l'illustrazione: cuoio scuro caldo invece del blu della cornice classica
		var y0 := _art.position.y + _art.size.y
		draw_polygon(PackedVector2Array([Vector2(4 * k, y0), Vector2(size.x - 4 * k, y0), Vector2(size.x - 4 * k, size.y - 4 * k), Vector2(4 * k, size.y - 4 * k)]),
			PackedColorArray([Color(0.13, 0.08, 0.06), Color(0.13, 0.08, 0.06), Color(0.05, 0.035, 0.03), Color(0.05, 0.035, 0.03)]))
		draw_rect(Rect2(Vector2(4, 4) * k, Vector2(192, 34) * k), Color(0.07, 0.05, 0.04))
	# cornice: bronzo, oro, filo della rarità
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), F_GOLD_DK, int(12 * k), maxi(3, int(6 * k))), r)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), F_GOLD, int(10 * k), maxi(1, int(2 * k))), r.grow(-3.5 * k))
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(rc, 0.9), int(8 * k), maxi(1, int(1.5 * k))), r.grow(-6.5 * k))
	# firma della Fazione: una lamina verticale sottile sul lato, leggibile anche nelle miniature
	draw_rect(Rect2(Vector2(7, 42) * k, Vector2(2.5, 88) * k), Color(ac.lightened(0.35), 0.9))
	draw_rect(Rect2(Vector2(7, 42) * k, Vector2(2.5, 18) * k), Color.WHITE)
	# gemma della rarità nell'angolo alto destro: colore distinto, nessun valore di gioco aggiunto
	var rarity_pos := Vector2(184, 43) * k
	draw_circle(rarity_pos, 7.5 * k, Color(0, 0, 0, 0.72))
	draw_colored_polygon(_diamond(rarity_pos, 5.5 * k), rc)
	draw_polyline(_close(_diamond(rarity_pos, 7.5 * k)), Color(F_GOLD_HI, 0.85), maxf(1.0, 1.2 * k), true)
	if tier() >= 3 or variant:
		_draw_premium_sheen(r, k, rc)
	if size.x >= 120 and (tier() >= 4 or variant):
		_draw_mythic_frame(r, k, rc)
	for cn in [[Vector2(6, 274), 1, -1], [Vector2(194, 274), -1, -1]]:
		_corner(cn[0] * k, cn[1], cn[2], k * 0.8)
	# riquadro dell'illustrazione: filo d'oro
	if _art != null and not variant:
		draw_rect(Rect2(_art.position, _art.size).grow(1.0 * k), F_GOLD, false, maxf(1.0, 1.5 * k))
	# nastro del nome
	var by := 8.0
	var bh := 26.0
	var band := ac.darkened(0.55)
	draw_colored_polygon(Transform2D.IDENTITY.scaled(Vector2(k, k)) * PackedVector2Array([Vector2(180, by + 4), Vector2(196, by + 4), Vector2(190, by + bh / 2 + 4), Vector2(196, by + bh + 4), Vector2(180, by + bh + 4)]), band.darkened(0.45))
	draw_rect(Rect2(Vector2(22, by) * k, Vector2(164, bh) * k), band)
	draw_rect(Rect2(Vector2(22, by) * k, Vector2(164, bh * 0.45) * k), Color(1, 1, 1, 0.07))
	draw_line(Vector2(22, by) * k, Vector2(186, by) * k, F_GOLD, maxf(1.5, 2 * k), true)
	draw_line(Vector2(22, by + bh) * k, Vector2(186, by + bh) * k, F_GOLD, maxf(1.5, 2 * k), true)
	var nm := MVCards.name(card)
	var nfs := _fs(13, k, 10)      # sul campo (carta piccola) il nome resta ad almeno 10 px finché ci sta
	while nfs > 7 and nf.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 146 * k:
		nfs -= 1
	var nx := 38.0 * k + (148.0 * k - nf.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x) / 2.0
	for o in [Vector2(0, 2), Vector2(1, 1)]:
		draw_string(nf, Vector2(nx, (by + bh / 2) * k + nfs * 0.36) + o * maxf(1.0, k), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(0, 0, 0, 0.85))
	draw_string(nf, Vector2(nx, (by + bh / 2) * k + nfs * 0.36), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(1, 0.96, 0.88))
	# costo: gemma dell'Energia incastonata nell'oro
	var gc := Vector2(20, 21) * k
	var dr := 17.0 * k
	draw_colored_polygon(_diamond(gc, dr + 4 * k), F_GOLD_DK)
	draw_colored_polygon(_diamond(gc, dr), Color(0.08, 0.32, 0.6) if not cost_blocked else Color(0.18, 0.18, 0.24))
	draw_colored_polygon(_diamond(gc + Vector2(-3, -6) * k, 4 * k), Color(1, 1, 1, 0.35))
	draw_polyline(_close(_diamond(gc, dr + 4 * k)), F_GOLD_HI, maxf(1.5, 2 * k), true)
	var df := UIKit.font("fantasy_deco")
	var cfs := _fs(19, k, 11)
	var ct := str(int(card.get("cost", 0)))
	var cw := df.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	draw_string(df, gc + Vector2(-cw / 2 + 1, cfs * 0.36 + 1.5 * k), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(0, 0, 0, 0.8))
	draw_string(df, gc + Vector2(-cw / 2, cfs * 0.36), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color.WHITE if not cost_blocked else Color(1, 0.6, 0.55))
	if _compact():
		_draw_compact_body(k, ac)
		_draw_stats_fantasy(k)
		_overlays(k)
		return
	if size.x < 100:        # carta minuscola (scarti, anteprime): nome, arte e statistiche, niente testo illeggibile
		_draw_stats_fantasy(k)
		_overlays(k)
		return
	# riga del tipo, incisa
	var ty := 146.0
	var tline := tr(String(MVCards.TYPE_NAME.get(String(card.get("type", "")), "")))
	if card.get("type") == "TC":
		tline += " · " + MVCards.term(String(card.get("timing", "MAIN")))
	tline += " · " + MVCards.term(String(MVCards.ARCH_NAME.get(String(card.get("arch", "")), "")))
	var tfs := _fs(9, k, 8)
	for o in [Vector2(0, 1.5)]:
		draw_string(nf, Vector2(12, ty) * k + o * k, tline.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 150 * k, tfs, Color(0, 0, 0, 0.8))
	draw_string(nf, Vector2(12, ty) * k, tline.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 150 * k, tfs, F_GOLD_HI)
	# rarità: piccola gemma del suo colore con la sigla
	var rg := Vector2(182, ty - 4) * k
	draw_colored_polygon(_diamond(rg, 7 * k), rc.darkened(0.3))
	draw_polyline(_close(_diamond(rg, 7 * k)), F_GOLD, maxf(1.0, 1.2 * k), true)
	draw_string(bold, Vector2(140, ty) * k, String(card.get("rarity", "")), HORIZONTAL_ALIGNMENT_RIGHT, 32 * k, _fs(10, k, 8), rc.lightened(0.2))
	# testo delle regole su pergamena scura con filo d'oro
	var kws: Array = card.get("keywords", [])
	var txt := MVCards.text(card)
	if not kws.is_empty():
		txt = " ".join(kws.map(func(x): return MVCards.term(String(x)))) + ("\n" + txt if txt != "" else "")
	var fs := _fs(14.0 if txt.length() < 90 else (12.5 if txt.length() < 140 else 11.5), k, 9)
	var room := (240.0 - ty - 6.0) * k
	var tb := Rect2(Vector2(9, ty + 5) * k, Vector2(182 * k, room))
	draw_style_box(UIKit.box(Color(0.05, 0.035, 0.03, 0.86), Color(F_GOLD, 0.75), int(4 * k), 1), tb)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(F_GOLD, 0.25), int(3 * k), 1), tb.grow(-3 * k))
	_text_rect = tb
	if size.x >= 120:
		draw_multiline_string(f, Vector2(14 * k, (ty + 9) * k + fs), txt, HORIZONTAL_ALIGNMENT_LEFT, 172 * k, fs, maxi(1, int(room / (fs * 1.15))), Color(0.97, 0.94, 0.88))
	elif not kws.is_empty():
		draw_string(bold, Vector2(12, ty + 24) * k, " ".join(kws.map(func(x): return MVCards.term(String(x)))), HORIZONTAL_ALIGNMENT_LEFT, 176 * k, _fs(14, k, 9), Color(1, 0.9, 0.6))
	_draw_stats_fantasy(k)
	_overlays(k)


func _heraldic(c: Vector2, r: float, value: String, col: Color, txt_col: Color) -> void:
	var sh := PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r * 0.15), c + Vector2(0, r * 1.15), c + Vector2(-r, r * 0.15)])
	var out := PackedVector2Array()
	for p in sh:
		out.append(c + (p - c) * 1.18)
	draw_colored_polygon(out, Color(0, 0, 0, 0.85))
	draw_colored_polygon(sh, col.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([sh[0], sh[1], c + Vector2(r, -r * 0.35), c + Vector2(-r, -r * 0.35)]), Color(1, 1, 1, 0.13))
	draw_polyline(_close(sh), F_GOLD_HI, maxf(1.5, r * 0.13), true)
	var df := UIKit.font("fantasy_deco")
	var fs := int(r * 1.15)
	var w := df.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(df, c + Vector2(-w / 2, fs * 0.38), value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(r * 0.2)), Color(0, 0, 0, 0.85))
	draw_string(df, c + Vector2(-w / 2, fs * 0.38), value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, txt_col)


func _draw_stats_fantasy(k: float) -> void:
	var bold := UIKit.font("bold")
	var big := 1.3 if _compact() else 1.0
	if card.get("type") == "CH":
		var a := int(card["atk"])
		var d := int(card["def"])
		var ac2 := Color.WHITE
		var dc2 := Color.WHITE
		if game != null and unit != null:
			var ca := game.atk(unit)
			var cd := game.defense(unit)
			ac2 = Color(0.5, 1, 0.5) if ca > a else (Color(1, 0.5, 0.5) if ca < a else Color.WHITE)
			dc2 = Color(0.5, 1, 0.5) if cd > d else (Color(1, 0.5, 0.5) if cd < d else Color.WHITE)
			a = ca
			d = cd
		_heraldic(Vector2(28, 250) * k, 15 * k * big, str(a), Color(0.85, 0.2, 0.16), ac2)
		_heraldic(Vector2(172, 250) * k, 15 * k * big, str(d), Color(0.2, 0.42, 0.85), dc2)
	if int(card.get("block", -1)) > 0:
		_shield(Vector2(100, 260) * k, 16 * k, MVCards.term("BLOCK") + " " + str(int(card["block"])), k)
	if unit != null and not unit.is_leader and unit.equip != null:
		var er := Rect2(Vector2(50, 244) * k, Vector2(100, 26) * k)
		draw_style_box(UIKit.box(Color(0.12, 0.1, 0.05, 0.95), F_GOLD, int(6 * k), 2), er)
		draw_string(bold, er.position + Vector2(0, 18 * k), MVCards.name(unit.equip.card), HORIZONTAL_ALIGNMENT_CENTER, er.size.x, _fs(10, k, 9), F_GOLD_HI)


## Retro fantasy: cuoio scuro, cornice d'oro, rosone al centro con la gemma del Multiverso.
func _draw_back_fantasy(k: float) -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.box(Color(0.09, 0.05, 0.05), F_GOLD_DK, int(12 * k), maxi(3, int(6 * k))), r)
	_vgrad(6 * k, size.y / 2, Color(0.2, 0.08, 0.07, 0.0), Color(0.25, 0.1, 0.08, 0.5))
	_vgrad(size.y / 2, size.y - 6 * k, Color(0.25, 0.1, 0.08, 0.5), Color(0.2, 0.08, 0.07, 0.0))
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), F_GOLD, int(10 * k), maxi(1, int(2 * k))), r.grow(-3.5 * k))
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(F_GOLD, 0.45), int(8 * k), 1), r.grow(-12 * k))
	for cn in [[Vector2(6, 6), 1, 1], [Vector2(194, 6), -1, 1], [Vector2(6, 274), 1, 1 * -1], [Vector2(194, 274), -1, -1]]:
		_corner(cn[0] * k, cn[1], cn[2], k)
	var c := size / 2.0
	var w := maxf(1.0, 1.6 * k)
	# rosone: due anelli, otto raggi, gemma viola al centro
	draw_arc(c, 46 * k, 0, TAU, 48, F_GOLD, w * 1.4, true)
	draw_arc(c, 38 * k, 0, TAU, 48, Color(F_GOLD, 0.6), w, true)
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector2(cos(a), sin(a))
		draw_line(c + d * 24 * k, c + d * 58 * k, Color(F_GOLD, 0.75 if i % 2 == 0 else 0.4), w, true)
		if i % 2 == 0:
			draw_colored_polygon(_diamond(c + d * 62 * k, 4 * k), F_GOLD)
	draw_colored_polygon(_diamond(c, 26 * k), F_GOLD_DK)
	draw_colored_polygon(_diamond(c, 21 * k), Color(0.45, 0.3, 0.85))
	draw_colored_polygon(_diamond(c + Vector2(-4, -8) * k, 6 * k), Color(1, 1, 1, 0.45))
	draw_polyline(_close(_diamond(c, 26 * k)), F_GOLD_HI, w * 1.3, true)
	if size.x >= 120:
		var nf := UIKit.font("fantasy")
		_shadow_text(nf, Vector2(0, size.y - 34 * k), "MULTIVERSE", _fs(11, k, 8), F_GOLD_HI, k)
