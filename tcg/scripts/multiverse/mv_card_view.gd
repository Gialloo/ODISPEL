class_name MVCardView
extends Control
## A Multiverse card drawn in code: archetype frame, procedural art, cost gem, ATK/DEF, BLOCK, text.
## Three uses: a card in hand/collection (setup_card), a Character on the Field with its current
## stats (setup_unit) and a Leader with ATK and Seals (setup_leader). Base size 200x280.

signal clicked(view)
signal long_pressed(view)
signal pressed_at(view, pos)   # inizio di un possibile trascinamento (la battaglia decide con la soglia)

const BASE := Vector2(200, 280)
const ARCH_COLORS := {"AS": Color(0.95, 0.32, 0.22), "DO": Color(1.0, 0.78, 0.25), "DE": Color(0.62, 0.42, 1.0)}
const RARITY_COLORS := {"C": Color(0.72, 0.74, 0.8), "UC": Color(0.45, 0.85, 0.6), "R": Color(0.35, 0.65, 1.0),
	"SR": Color(0.75, 0.45, 1.0), "SSR": Color(1.0, 0.55, 0.3), "UR": Color(1.0, 0.82, 0.3), "MR": Color(1.0, 0.4, 0.75)}

## HANDOVER 11 (12/12/2026): cornice Dark Fantasy Futuristica (CardFrame, CardCost, CardRarity, CardType).
## false = cornice Fantasy-Tech dell'11/12, che resta nel codice (aggiungi, non togliere).
static var style_h11 := true
## Richiesta dell'autore (12/12/2026, con tre esempi): layout «full art». L'illustrazione occupa tutta la carta,
## il nome sta in una targa in alto, il testo in un riquadro semitrasparente in basso con ATK/DEF scritti.
## false = cornice H11 con la finestra dell'illustrazione (resta nel codice).
static var full_art := true
## Due proposte full art da confrontare (richiesta dell'autore, 12/12/2026): "A" targa in alto e testo in basso;
## "B" nome su una fascia a metà carta con ATK/DEF negli stemmi, costo nel medaglione in alto a sinistra.
static var full_art_layout := "C"  # C scelta dall'autore (12/12/2026); A e B restano per confronto
const RARITY_INDEX := {"C": 0, "UC": 1, "R": 2, "SR": 3, "SSR": 4, "UR": 5, "MR": 6}

var card: Dictionary = {}
var game: MVGame = null
var unit = null                 # MVGame.Unit or MVGame.Leader
var inst = null                 # MVGame.CardInst (hand)
var face_up := true
var selected := false
var highlight := Color(0, 0, 0, 0)
var dim := false
var interactive := true
var _art: ColorRect
var _hover := false
var _press_ms := 0
var cancel_click := false       # messo dalla battaglia quando il tocco è diventato un trascinamento
var cost_blocked := false       # costo più alto dell'Energia: il rombo del costo si spegne
var variant := false            # variante premium (Full Art + foil): stesse regole, solo collezione (Art Bible §5)
var _foil: ColorRect
var _kw_rects: Array = []        # [Rect2, keyword]: chip delle parole chiave, per la spiegazione al passaggio del mouse
var _text_rect := Rect2()        # riquadro del testo: col mouse sopra spiega tutte le parole chiave della carta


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
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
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


func arch_color() -> Color:
	return ARCH_COLORS.get(String(card.get("arch", "")), Color(0.6, 0.6, 0.7))


func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	var bg := Panel.new()
	bg.name = "Bg"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.show_behind_parent = true
	bg.add_theme_stylebox_override("panel", UIKit.box(Color("171922") if style_h11 else Color(0.06, 0.06, 0.12), Color(0, 0, 0, 0), 10 if style_h11 else 12, 0))   # H11: lastra di metallo scuro
	add_child(bg)
	_art = ColorRect.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = UIKit.shader("card_art")
	m.set_shader_parameter("noise_tex", UIKit.noise_texture())
	var col := arch_color()
	m.set_shader_parameter("seed", float(String(card.get("id", "x")).hash() % 1000) / 10.0)
	if style_h11:   # segnaposto più cupo e meno saturo (H11: Dark Fantasy); resta il colore della Fazione
		m.set_shader_parameter("color_a", col.darkened(0.3).lerp(MVTheme.ARCANE, 0.15))
		m.set_shader_parameter("color_b", MVTheme.OBSIDIAN.lerp(col, 0.06))
	else:
		m.set_shader_parameter("color_a", col)
		m.set_shader_parameter("color_b", col.darkened(0.85).lerp(Color(0.05, 0.05, 0.15), 0.5))
	m.set_shader_parameter("style", 1.0 if is_leader() else 0.0)
	m.set_shader_parameter("silhouette", 0.0)
	_art.material = m
	add_child(_art)
	var fs: float = [0.0, 0.1, 0.16, 0.28, 0.36][tier()]
	if variant:
		fs = maxf(fs, 0.34)
	if fs > 0.0:
		_foil = ColorRect.new()
		_foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_foil.show_behind_parent = true
		var fm := ShaderMaterial.new()
		fm.shader = UIKit.shader("foil_h11" if style_h11 else "foil")
		fm.set_shader_parameter("strength", fs * MVFx.level() if unit != null else fs)
		fm.set_shader_parameter("speed", 0.25 + 0.05 * tier())
		_foil.material = fm
		add_child(_foil)
	_layout()


func is_leader() -> bool:
	return unit != null and unit.is_leader


func _layout() -> void:
	if _art == null:
		return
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
	if style_h11 and full_art and not is_leader():
		_art.position = Vector2(4, 4) * k
		_art.size = size - Vector2(8, 8) * k
	if variant and not is_leader():
		# Full Art: l'illustrazione occupa tutta la carta, le informazioni restano negli stessi posti
		_art.position = Vector2(4, 4) * k
		_art.size = size - Vector2(8, 8) * k
	if _foil != null:
		_foil.visible = face_up
		var full := true if (style_h11 and full_art) else ((tier() >= 4 or variant) if style_h11 else (tier() >= 3 or variant))   # H11: il riflesso resta sull'illustrazione, tranne MR e varianti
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
	if has_focus():                            # cursore di tastiera e controller
		draw_rect(r.grow(5), Color("C6A15B"), false, 4.0)
	if not face_up:
		_draw_back(k)
		return
	if is_leader():
		_draw_leader(k)
		_overlays(k)
		return
	var ac := arch_color()
	var rc: Color = RARITY_COLORS.get(String(card.get("rarity", "C")), Color.GRAY)
	var bold := UIKit.font("bold")
	var f := UIKit.font("text")
	if style_h11 and full_art and full_art_layout == "C" and not _compact():
		_fc_draw(r, k, ac)
		_overlays(k)
		return
	if style_h11 and full_art and full_art_layout == "B" and not _compact():
		_fb_draw(r, k, ac)
		_overlays(k)
		return
	if style_h11 and full_art:
		_fa_draw(r, k, ac)
		_overlays(k)
		return
	if style_h11:
		_h11_card_top(r, k, ac)
	else:
		_draw_frame(r, rc, k)
		if face_up and _art != null:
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
	if style_h11:
		_type_glyph(Vector2(14, ty - 4) * k, 6.0 * k)
		draw_string(f, Vector2(24, ty) * k, tline, HORIZONTAL_ALIGNMENT_LEFT, 134 * k, _fs(11, k, 8), MVTheme.SILVER_TEXT)
		_rarity_gem(Vector2(176, ty - 4) * k, k)
	else:
		draw_string(f, Vector2(10, ty) * k, tline, HORIZONTAL_ALIGNMENT_LEFT, 150 * k, _fs(11, k, 8), ac.lightened(0.45))
		draw_string(bold, Vector2(150, ty) * k, String(card.get("rarity", "")), HORIZONTAL_ALIGNMENT_RIGHT, 42 * k, _fs(11, k, 8), rc)
	# keywords + text
	var kws: Array = card.get("keywords", [])
	var txt := MVCards.text(card)
	if not kws.is_empty():
		txt = " ".join(kws.map(func(x): return MVCards.term(String(x)))) + ("\n" + txt if txt != "" else "")
	var fs := _fs(14.0 if txt.length() < 90 else (12.5 if txt.length() < 140 else 11.5), k, 9)
	var room := (240.0 - ty - 6.0) * k
	if style_h11:   # vetro scuro con filetto d'argento freddo: il testo si legge su qualsiasi illustrazione
		draw_style_box(UIKit.box(Color(0.02, 0.02, 0.04, 0.82), Color(MVTheme.COLD_SILVER, 0.45), int(4 * k), 1), Rect2(Vector2(8, ty + 5) * k, Vector2(184 * k, room)))
	else:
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
		var sh_w: float = minf(r.size.y * 0.42 * sc * (0.9 + 0.3 * rnd.call(3)), r.size.x * 0.46)   # mai fuori dall'illustrazione
		var base_y := r.end.y
		var top_y := head.y + hr * 1.25
		# spalle: arco morbido dal collo ai bordi in basso
		var body := PackedVector2Array([Vector2(cx - sh_w, base_y), Vector2(cx - sh_w * 0.92, top_y + (base_y - top_y) * 0.35),
			Vector2(cx - sh_w * 0.55, top_y + 2), Vector2(cx - hr * 0.55, top_y - hr * 0.1), Vector2(cx + hr * 0.55, top_y - hr * 0.1),
			Vector2(cx + sh_w * 0.55, top_y + 2), Vector2(cx + sh_w * 0.92, top_y + (base_y - top_y) * 0.35), Vector2(cx + sh_w, base_y)])
		for bi in body.size():   # la sagoma resta dentro l'illustrazione
			body[bi].x = clampf(body[bi].x, r.position.x, r.end.x)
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
		if style_h11 and full_art:   # stessi simboli della carta C: ATK gemma azzurra, DEF scudo cremisi
			_atk_gem(Vector2(28, 250) * k, 22 * k * big, str(a), ac2)
			_def_shield(Vector2(172, 250) * k, 22 * k * big, str(d), dc2)
		else:
			_badge(Vector2(26, 256) * k, 18 * k * big, str(a), Color(0.85, 0.22, 0.2), ac2)
			_badge(Vector2(174, 256) * k, 18 * k * big, str(d), Color(0.2, 0.45, 0.9), dc2)
	if int(card.get("block", -1)) > 0:
		_shield(Vector2(100, 260) * k, 16 * k, MVCards.term("BLOCK") + " " + str(int(card["block"])), k)
	if unit != null and not unit.is_leader and unit.equip != null:
		var er := Rect2(Vector2(46, 244) * k, Vector2(108, 26) * k)
		draw_style_box(UIKit.box(Color(0.12, 0.1, 0.05, 0.95), UIKit.GOLD, int(6 * k), 2), er)
		draw_string(bold, er.position + Vector2(0, 18 * k), MVCards.name(unit.equip.card), HORIZONTAL_ALIGNMENT_CENTER, er.size.x, _fs(10, k, 9), UIKit.GOLD)


func _draw_leader(k: float) -> void:
	if style_h11 and full_art:
		_fc_leader(k)
		return
	var l: Dictionary = unit.card()
	var ac := arch_color()
	var bold := UIKit.font("bold")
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
	if style_h11:
		_h11_back(k)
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
	if highlight.a > 0:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 180.0)
		_halo(r, highlight, highlight.a * pulse, k)   # alone morbido: la luce "esce" dalla carta, si vede da lontano
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(highlight, highlight.a * pulse), int(12 * k), maxi(3, int(5 * k))), r.grow(3 * k))
	if selected:
		var sg := MVTheme.GOLD_LIGHT if style_h11 else UIKit.GOLD
		_halo(r, sg, 0.9, k)
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), sg, int(12 * k), maxi(3, int(6 * k))), r.grow(5 * k))
		if style_h11:   # H11: quattro angoli d'oro, la selezione si legge anche senza colore
			for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				var dx := 1.0 if c.x < r.get_center().x else -1.0
				var dy := 1.0 if c.y < r.get_center().y else -1.0
				var o: Vector2 = c + Vector2(-dx, -dy) * 6 * k
				draw_polyline(PackedVector2Array([o + Vector2(0, dy * 16 * k), o, o + Vector2(dx * 16 * k, 0)]), Color.WHITE, maxf(2.0, 3 * k), true)
	if _hover and interactive and not selected:
		var hc := Color(MVTheme.SILVER_TEXT, 0.55) if style_h11 else Color(1, 1, 1, 0.35)
		draw_style_box(UIKit.box(Color(1, 1, 1, 0.05), hc, int(12 * k), 2), r)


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


func _process(_d: float) -> void:
	if highlight.a > 0 or selected or (face_up and (tier() >= 3 or variant)):
		queue_redraw()


# ------------------------------------------------------------------ spiegazione delle parole chiave
## Col mouse sopra una parola chiave (o sul testo della carta) compare un bannerino che spiega cosa fa
## (richiesta dell'autore, 11/12/2026). Al telefono la stessa spiegazione è nell'ispettore (tocco lungo).
const KW_HELP := ["INTERCEPT", "RUSH", "BREACH", "FORTIFY", "SPIKES", "COUNTER", "MOMENTUM", "DISRUPT", "BLOCK", "REDIRECT", "REACTION"]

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



# ------------------------------------------------------------------ HANDOVER 11: carta Dark Fantasy Futuristica

## Metallo della cornice per tipo di carta (distinzione anche senza colore: icona e nome del tipo sotto l'illustrazione).
func _type_metal() -> Color:
	match String(card.get("type", "CH")):
		"TC": return Color("7E66B8")      # Tecnica: argento arcano
		"EQ": return Color("9A774C")      # Equipaggiamento: bronzo
	return Color("8E8CA3")                # Personaggio: argento freddo


func _rar() -> int:
	return 6 if variant else int(RARITY_INDEX.get(String(card.get("rarity", "C")), 0))


## Lastra, finestra dell'illustrazione, cornice per rarità, targa del nome e gemma del costo.
## Gerarchia dell'H11 §6: tipo, nome, costo, illustrazione, statistiche, keyword, testo.
func _h11_card_top(r: Rect2, k: float, ac: Color) -> void:
	var rr := int(10 * k)
	# lastra di metallo scuro (il pannello «Bg», dietro all'illustrazione) con una lieve luce dall'alto
	draw_style_box(UIKit.box(Color(1, 1, 1, 0.035), Color(0, 0, 0, 0), rr, 0), Rect2(r.position, Vector2(r.size.x, r.size.y * 0.45)))
	if _rar() >= 6:   # MR: lastra d'ossidiana con riflesso dorato
		draw_style_box(UIKit.box(Color(MVTheme.GOLD, 0.06), Color(0, 0, 0, 0), rr, 0), r)
	# illustrazione: incastonata, filetto scuro + filetto di metallo
	if face_up and _art != null:
		_draw_emblem(Rect2(_art.position, _art.size))
		var ar := Rect2(_art.position, _art.size)
		draw_rect(ar.grow(1.0 * k), Color(0, 0, 0, 0.9), false, maxf(1.0, 2.0 * k))
		draw_rect(ar.grow(2.5 * k), Color(_type_metal(), 0.55), false, maxf(1.0, 1.0 * k))
	_h11_frame(r, k)
	# targa del nome: metallo brunito, incisione d'oro sotto, striscia della Fazione a destra con il suo simbolo
	var plate := Rect2(Vector2(6, 6) * k, Vector2(188, 30) * k)
	draw_rect(plate, Color("1F212D"))
	draw_rect(Rect2(plate.position, Vector2(plate.size.x, plate.size.y * 0.42)), Color(1, 1, 1, 0.05))
	draw_line(Vector2(6, 36) * k, Vector2(194, 36) * k, Color(MVTheme.GOLD, 0.85), maxf(1.0, 1.5 * k))
	draw_rect(Rect2(Vector2(184, 6) * k, Vector2(10, 30) * k), Color(ac.darkened(0.25), 0.9))
	_arch_glyph(Vector2(189, 21) * k, 3.8 * k)
	var bold := UIKit.font("bold")
	var nm := MVCards.name(card)
	var room := 140.0 * k
	var nfs := _fs(15, k, 11)
	while nfs > 9 and bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room:
		nfs -= 1
	if bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x <= room or not nm.contains(" "):
		draw_string(bold, Vector2(42, 27) * k, nm, HORIZONTAL_ALIGNMENT_LEFT, room, nfs, Color("F1EFF8"))
	else:
		# nome lungo: due righe, mai tagliato (H11 §6: il nome viene subito dopo il tipo)
		var words := nm.split(" ")
		var best := 1
		for i in range(1, words.size()):
			if absi(" ".join(words.slice(0, i)).length() - nm.length() / 2) < absi(" ".join(words.slice(0, best)).length() - nm.length() / 2):
				best = i
		var l1 := " ".join(words.slice(0, best))
		var l2 := " ".join(words.slice(best))
		var fs2 := mini(nfs + 1, int(13 * k))
		while fs2 > 7 and bold.get_string_size(l1 if l1.length() > l2.length() else l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > room:
			fs2 -= 1
		draw_string(bold, Vector2(42 * k, 6 * k + 15 * k - 1), l1, HORIZONTAL_ALIGNMENT_LEFT, room, fs2, Color("F1EFF8"))
		draw_string(bold, Vector2(42 * k, 6 * k + 15 * k + fs2), l2, HORIZONTAL_ALIGNMENT_LEFT, room, fs2, Color("F1EFF8"))
	# gemma del costo: castone d'oro antico, cuore nel colore dell'Energy (stesso segno delle gemme); spenta se non la puoi pagare
	var gc := Vector2(21, 21) * k
	var dr := 18.0 * k
	var dia := PackedVector2Array([gc + Vector2(0, -dr), gc + Vector2(dr, 0), gc + Vector2(0, dr), gc + Vector2(-dr, 0)])
	var o := 4.0 * k
	var dia_out := PackedVector2Array([gc + Vector2(0, -dr - o), gc + Vector2(dr + o, 0), gc + Vector2(0, dr + o), gc + Vector2(-dr - o, 0)])
	draw_colored_polygon(dia_out, Color(0, 0, 0, 0.9))
	draw_colored_polygon(dia_out, Color(MVTheme.GOLD.darkened(0.35), 1.0))
	draw_polyline(dia_out + PackedVector2Array([dia_out[0]]), MVTheme.GOLD_LIGHT, maxf(1.0, 1.2 * k), true)
	draw_colored_polygon(dia, Color(0.07, 0.27, 0.52) if not cost_blocked else Color(0.16, 0.16, 0.2))
	draw_colored_polygon(PackedVector2Array([dia[0], dia[1], gc, dia[3]]), Color(1, 1, 1, 0.12))
	draw_string_outline(bold, gc + Vector2(-17, 7.5) * k, str(int(card.get("cost", 0))), HORIZONTAL_ALIGNMENT_CENTER, 34 * k, _fs(21, k, 12), maxi(2, int(3 * k)), Color(0, 0, 0, 0.8))
	draw_string(bold, gc + Vector2(-17, 7.5) * k, str(int(card.get("cost", 0))), HORIZONTAL_ALIGNMENT_CENTER, 34 * k, _fs(21, k, 12), Color.WHITE if not cost_blocked else Color(1, 0.6, 0.55))


## CardRarity: la cornice cresce con la rarità e resta riconoscibile anche ferma (H11 §7).
## C pulita · UC filetto inciso · R borchie d'oro agli angoli · SR vetro arcano interno · SSR filigrana d'oro ·
## UR doppia cornice oro + arcano e luce che corre · MR ossidiana e oro pieno, stemmi e scintille.
func _h11_frame(r: Rect2, k: float) -> void:
	var n := _rar()
	var rr := int(10 * k)
	var metal := _type_metal()
	var gold := MVTheme.GOLD
	var main := metal if n < 4 else gold
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0.9), rr + 1, maxi(1, int(2 * k))), r.grow(1))
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), main, rr, maxi(2, int((3.0 if n < 5 else 4.0) * k))), r)
	if n >= 1:   # UC: filetto inciso
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(gold if n >= 2 else metal.lightened(0.3), 0.45), int(7 * k), 1), r.grow(-5 * k))
	if n >= 2:   # R: borchie agli angoli
		for c in [r.position + Vector2(9, 9) * k, Vector2(r.end.x - 9 * k, r.position.y + 9 * k), r.end - Vector2(9, 9) * k, Vector2(r.position.x + 9 * k, r.end.y - 9 * k)]:
			var d := 3.2 * k
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), MVTheme.GOLD_LIGHT)
	if n >= 3:   # SR: vetro arcano lungo il bordo interno
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(MVTheme.ARCANE_LIGHT, 0.32), int(8 * k), maxi(2, int(4 * k))), r.grow(-3 * k))
	if n >= 4:   # SSR: filigrana d'oro agli angoli (doppia L con ricciolo)
		for i in 4:
			var cc: Vector2 = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][i]
			var dv: Vector2 = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][i]
			var p0 := cc + dv * 4 * k
			draw_line(p0, p0 + Vector2(dv.x * 30 * k, 0), MVTheme.GOLD_LIGHT, maxf(1.0, 1.6 * k), true)
			draw_line(p0, p0 + Vector2(0, dv.y * 30 * k), MVTheme.GOLD_LIGHT, maxf(1.0, 1.6 * k), true)
			draw_arc(p0 + dv * 12 * k, 6 * k, 0, TAU, 16, Color(MVTheme.GOLD_LIGHT, 0.8), maxf(1.0, 1.2 * k), true)
	if n >= 5:   # UR: seconda cornice arcana + luce che corre lungo il bordo
		draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(MVTheme.ARCANE_LIGHT, 0.85), int(8 * k), maxi(1, int(1.5 * k))), r.grow(-7 * k))
		var per := 2.0 * (r.size.x + r.size.y)
		var pos := fmod(Time.get_ticks_msec() / 1000.0 * (200.0 * k), per)
		for i in 6:
			var p := _border_point(r.grow(-1), fmod(pos - i * 6.0 * k, per))
			draw_circle(p, (2.8 - i * 0.4) * k, Color(1, 0.95, 0.85, 0.9 - i * 0.14))
	if n >= 6:   # MR: stemmi agli angoli e poche scintille
		for c in [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]:
			var cp: Vector2 = c + (r.get_center() - c).normalized() * 11 * k
			draw_circle(cp, 5.0 * k, gold.darkened(0.2))
			draw_circle(cp, 2.4 * k, MVTheme.GOLD_LIGHT)
		var tt := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var sp := Vector2(fmod(37.0 * i + tt * 23.0, r.size.x), fmod(61.0 * i + tt * 17.0, r.size.y * 0.5))
			draw_circle(r.position + sp, (1.4 + sin(tt * 4.0 + i)) * k, Color(1, 0.93, 0.75, 0.65))


## CardRarity, gemma: esagono con le lettere della rarità. Il metallo sale con la rarità; le lettere ci sono sempre.
func _rarity_gem(c: Vector2, k: float) -> void:
	var n := _rar()
	var txt := String(card.get("rarity", "C")) if not variant else String(card.get("rarity", "C"))
	var cols := [Color("5E5C70"), Color("6F7088"), Color("8C7650"), Color("5B4794"), Color("9C7843"), Color("A2804A"), Color("1A1610")]
	var edge := [Color("A9A7BC"), Color("C9C7D6"), MVTheme.GOLD_LIGHT, MVTheme.ARCANE_LIGHT, MVTheme.GOLD_LIGHT, MVTheme.GOLD_LIGHT, MVTheme.GOLD_LIGHT]
	var w := (10.0 + 3.0 * txt.length()) * k
	var h := 8.0 * k
	var pts := PackedVector2Array([c + Vector2(-w, 0), c + Vector2(-w + h, -h), c + Vector2(w - h, -h), c + Vector2(w, 0), c + Vector2(w - h, h), c + Vector2(-w + h, h)])
	draw_colored_polygon(pts, cols[n])
	pts.append(pts[0])
	draw_polyline(pts, edge[n], maxf(1.0, 1.2 * k), true)
	draw_string(UIKit.font("bold"), c + Vector2(-w, 4 * k), txt, HORIZONTAL_ALIGNMENT_CENTER, w * 2, _fs(10, k, 8), Color.WHITE)


## CardType: icona del tipo davanti al nome del tipo (spada · fulmine · gemma).
func _type_glyph(c: Vector2, s: float) -> void:
	var col := _type_metal().lightened(0.35)
	match String(card.get("type", "CH")):
		"TC":
			draw_polyline(PackedVector2Array([c + Vector2(s * 0.3, -s), c + Vector2(-s * 0.4, s * 0.1), c + Vector2(s * 0.3, s * 0.1), c + Vector2(-s * 0.3, s)]), col, maxf(1.2, s * 0.3), true)
		"EQ":
			var g := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.8, -s * 0.2), c + Vector2(0, s), c + Vector2(-s * 0.8, -s * 0.2), c + Vector2(0, -s)])
			draw_polyline(g, col, maxf(1.2, s * 0.25), true)
		_:
			draw_line(c + Vector2(-s * 0.8, s * 0.8), c + Vector2(s * 0.8, -s * 0.8), col, maxf(1.2, s * 0.3), true)
			draw_line(c + Vector2(-s * 0.6, s * 0.1), c + Vector2(-s * 0.1, s * 0.6), col, maxf(1.2, s * 0.3), true)


## Simbolo della Fazione nella striscia della targa: la Fazione si riconosce anche senza colore (H03 §3.2).
func _arch_glyph(c: Vector2, s: float) -> void:
	var col := Color(1, 1, 1, 0.92)
	var w := maxf(1.0, s * 0.3)
	match String(card.get("arch", "")):
		"AS":
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, w, true)
			draw_line(c + Vector2(s, s), c + Vector2(-s, -s), col, w, true)
		"DO":
			var sh := PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.8), c + Vector2(s * 0.8, -s * 0.8), c + Vector2(s * 0.75, s * 0.1), c + Vector2(0, s), c + Vector2(-s * 0.75, s * 0.1), c + Vector2(-s * 0.8, -s * 0.8)])
			draw_polyline(sh, col, w, true)
		"DE":
			draw_arc(c + Vector2(0, s * 0.7), s * 1.1, -PI * 0.8, -PI * 0.2, 12, col, w, true)
			draw_arc(c + Vector2(0, -s * 0.7), s * 1.1, PI * 0.2, PI * 0.8, 12, col, w, true)
			draw_circle(c, s * 0.3, col)



# ------------------------------------------------------------------ layout «full art» (richiesta dell'autore, 12/12/2026)

## Carta a illustrazione piena. Dall'alto: targa del nome con il tipo sotto · pendente a destra con il simbolo
## della Fazione e la gemma del costo · illustrazione libera al centro · riquadro di vetro scuro in basso con
## keyword, testo, una riga incisa e «ATK n / DEF n» · sotto, codice e espansione. Cornice per tipo e rarità (H11).
## Sul campo (carta piccola) il riquadro lascia posto alle keyword grandi e ai cerchi di ATK/DEF.
func _fa_draw(r: Rect2, k: float, ac: Color) -> void:
	var bold := UIKit.font("bold")
	var f := UIKit.font("text")
	var disp := UIKit.font("display")
	var compact := _compact()
	if face_up and _art != null:
		_draw_emblem(Rect2(Vector2(4, 44) * k, Vector2(192, 128 if not compact else 140) * k))
	# ombra in alto e in basso: il testo si legge su qualsiasi illustrazione
	for i in 6:
		draw_rect(Rect2(Vector2(4, 4) * k, Vector2(192, (52 - i * 7) * k)), Color(0, 0, 0, 0.07))
	_h11_frame(r, k)
	# --- targa del nome (tutta la larghezza meno il pendente) ---
	var plate := Rect2(Vector2(8, 8) * k, Vector2(150, 34) * k)
	draw_style_box(UIKit.box(Color(0.05, 0.05, 0.08, 0.82), Color(MVTheme.GOLD, 0.9), int(3 * k), maxi(1, int(1.5 * k))), plate)
	draw_rect(Rect2(plate.position + Vector2(2, 2) * k, Vector2(plate.size.x - 4 * k, plate.size.y * 0.4)), Color(1, 1, 1, 0.05))
	var nm := MVCards.name(card)
	var room := plate.size.x - 10 * k
	var nfs := _fs(15, k, 10)
	while nfs > 8 and disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room:
		nfs -= 1
	var two := disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room and nm.contains(" ")
	var tfs := _fs(9.5, k, 7)
	var tline := tr(String(MVCards.TYPE_NAME.get(String(card.get("type", "")), "")))
	if card.get("type") == "TC":
		tline += " · " + MVCards.term(String(card.get("timing", "MAIN")))
	tline += " · " + MVCards.term(String(MVCards.ARCH_NAME.get(String(card.get("arch", "")), "")))
	if not two:
		draw_string(disp, plate.position + Vector2(5 * k, 4 * k + nfs), nm, HORIZONTAL_ALIGNMENT_LEFT, room, nfs, Color("F4F1FA"))
		_type_glyph(plate.position + Vector2(9, 28) * k, 4.0 * k)
		draw_string(f, plate.position + Vector2(16 * k, 31 * k), tline, HORIZONTAL_ALIGNMENT_LEFT, room - 12 * k, tfs, MVTheme.SILVER_TEXT)
	else:
		# nome lungo: due righe nella targa, il tipo passa sotto la targa
		var words := nm.split(" ")
		var best := 1
		for i in range(1, words.size()):
			if absi(" ".join(words.slice(0, i)).length() - nm.length() / 2) < absi(" ".join(words.slice(0, best)).length() - nm.length() / 2):
				best = i
		var l1 := " ".join(words.slice(0, best))
		var l2 := " ".join(words.slice(best))
		var fs2 := mini(nfs + 1, int(13 * k))
		while fs2 > 7 and disp.get_string_size(l1 if l1.length() > l2.length() else l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > room:
			fs2 -= 1
		draw_string(disp, plate.position + Vector2(5 * k, 3 * k + fs2), l1, HORIZONTAL_ALIGNMENT_LEFT, room, fs2, Color("F4F1FA"))
		draw_string(disp, plate.position + Vector2(5 * k, 4 * k + fs2 * 2), l2, HORIZONTAL_ALIGNMENT_LEFT, room, fs2, Color("F4F1FA"))
		var tr2 := Rect2(Vector2(8, 43) * k, Vector2(112, 13) * k)
		draw_style_box(UIKit.box(Color(0.05, 0.05, 0.08, 0.75), Color(0, 0, 0, 0), int(2 * k), 0), tr2)
		_type_glyph(tr2.position + Vector2(7, 6.5) * k, 3.6 * k)
		draw_string(f, tr2.position + Vector2(14 * k, 10 * k), tline, HORIZONTAL_ALIGNMENT_LEFT, tr2.size.x - 15 * k, tfs, MVTheme.SILVER_TEXT)
	# --- pendente a destra: simbolo della Fazione e gemma del costo ---
	var px := 176.0 * k
	draw_line(Vector2(px, 6 * k), Vector2(px, 64 * k), Color(MVTheme.GOLD, 0.9), maxf(1.5, 3 * k))
	var fc := Vector2(px, 20 * k)
	draw_circle(fc, 12 * k, Color(0, 0, 0, 0.9))
	draw_circle(fc, 10.5 * k, ac.darkened(0.35))
	draw_arc(fc, 10.5 * k, 0, TAU, 28, MVTheme.GOLD_LIGHT, maxf(1.0, 1.5 * k), true)
	_arch_glyph(fc, 5.0 * k)
	var gc := Vector2(px, 50 * k)
	var dr := 15.0 * k
	var o := 3.5 * k
	var dia := PackedVector2Array([gc + Vector2(0, -dr), gc + Vector2(dr, 0), gc + Vector2(0, dr), gc + Vector2(-dr, 0)])
	var dia_out := PackedVector2Array([gc + Vector2(0, -dr - o), gc + Vector2(dr + o, 0), gc + Vector2(0, dr + o), gc + Vector2(-dr - o, 0)])
	draw_colored_polygon(dia_out, Color(MVTheme.GOLD.darkened(0.35), 1.0))
	draw_polyline(dia_out + PackedVector2Array([dia_out[0]]), MVTheme.GOLD_LIGHT, maxf(1.0, 1.2 * k), true)
	draw_colored_polygon(dia, Color(0.07, 0.27, 0.52) if not cost_blocked else Color(0.16, 0.16, 0.2))
	draw_colored_polygon(PackedVector2Array([dia[0], dia[1], gc, dia[3]]), Color(1, 1, 1, 0.12))
	var cs := str(int(card.get("cost", 0)))
	draw_string_outline(bold, gc + Vector2(-15, 6.5) * k, cs, HORIZONTAL_ALIGNMENT_CENTER, 30 * k, _fs(18, k, 11), maxi(2, int(3 * k)), Color(0, 0, 0, 0.8))
	draw_string(bold, gc + Vector2(-15, 6.5) * k, cs, HORIZONTAL_ALIGNMENT_CENTER, 30 * k, _fs(18, k, 11), Color.WHITE if not cost_blocked else Color(1, 0.6, 0.55))
	if compact:
		_draw_compact_body(k, ac)
		_draw_stats(k)
		return
	# --- riquadro del testo: vetro scuro con cornice d'oro antico ---
	var box := Rect2(Vector2(9, 182) * k, Vector2(182, 82) * k)
	draw_style_box(UIKit.box(Color(0.03, 0.03, 0.06, 0.8), Color(MVTheme.GOLD, 0.9), int(3 * k), maxi(1, int(1.5 * k))), box)
	_text_rect = box
	var kws: Array = card.get("keywords", [])
	var txt := MVCards.text(card)
	var y := box.position.y + 4 * k
	var is_ch := String(card.get("type", "")) == "CH"
	var stat_h := 17.0 * k if is_ch else 0.0
	if not kws.is_empty():
		var kfs := _fs(11.5, k, 8)
		var kt := "  ".join(kws.map(func(x): return MVCards.term(String(x))))
		y += kfs
		draw_string(bold, Vector2(box.position.x + 5 * k, y), kt, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 10 * k, kfs, MVTheme.GOLD_LIGHT)
		_kw_rects.append([Rect2(Vector2(box.position.x, y - kfs), Vector2(box.size.x, kfs + 3)), String(kws[0])])
		y += 2 * k
	var room_h := box.end.y - stat_h - 3 * k - y
	if txt != "" and size.x >= 120:
		var fs := _fs(11.5 if txt.length() < 90 else (10.5 if txt.length() < 140 else 9.5), k, 7)
		draw_multiline_string(f, Vector2(box.position.x + 5 * k, y + fs), txt, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 10 * k, fs, maxi(1, int(room_h / (fs * 1.12))), Color(0.95, 0.94, 0.98))
	if is_ch:
		var ly := box.end.y - stat_h
		draw_line(Vector2(box.position.x + 6 * k, ly), Vector2(box.end.x - 6 * k, ly), Color(MVTheme.GOLD, 0.7), maxf(1.0, 1.0 * k))
		var a := int(card["atk"])
		var d := int(card["def"])
		if game != null and unit != null:
			a = game.atk(unit)
			d = game.defense(unit)
		var sfs := _fs(13, k, 9)
		var by := ly + 13.5 * k
		var right := box.end.x - 6 * k
		var dv := str(d)
		var dw := bold.get_string_size(dv, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		draw_string(bold, Vector2(right - dw, by), dv, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(0.55, 0.78, 1.0))
		var dl := "DEF "
		var dlw := f.get_string_size(dl, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs - 2).x
		draw_string(f, Vector2(right - dw - dlw, by), dl, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs - 2, MVTheme.SILVER_TEXT)
		var mid := right - dw - dlw - 8 * k
		draw_string(f, Vector2(mid - 4 * k, by), "/", HORIZONTAL_ALIGNMENT_LEFT, -1, sfs - 2, MVTheme.COLD_SILVER)
		var av := str(a)
		var aw := bold.get_string_size(av, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		draw_string(bold, Vector2(mid - 10 * k - aw, by), av, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(1.0, 0.5, 0.45))
		var alw := f.get_string_size("ATK ", HORIZONTAL_ALIGNMENT_LEFT, -1, sfs - 2).x
		draw_string(f, Vector2(mid - 10 * k - aw - alw, by), "ATK ", HORIZONTAL_ALIGNMENT_LEFT, -1, sfs - 2, MVTheme.SILVER_TEXT)
		_rarity_gem(Vector2(box.position.x + 18 * k, ly + 9 * k), k)
	else:
		_rarity_gem(Vector2(box.end.x - 18 * k, box.end.y - 9 * k), k)
		if int(card.get("block", -1)) > 0:
			draw_string(bold, Vector2(box.position.x + 6 * k, box.end.y - 5 * k), MVCards.term("BLOCK") + " " + str(int(card["block"])), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(11, k, 8), MVTheme.GOLD_LIGHT)
	# --- codice ed espansione, sotto il riquadro ---
	if size.x >= 120:
		draw_string(f, Vector2(10, 274) * k, "%s · EXPANSION 0" % String(card.get("id", "")), HORIZONTAL_ALIGNMENT_LEFT, 180 * k, _fs(7.5, k, 6), Color(MVTheme.SILVER_TEXT, 0.8))
	if unit != null and not unit.is_leader and unit.equip != null:
		var er := Rect2(Vector2(46, 166) * k, Vector2(108, 14) * k)
		draw_style_box(UIKit.box(Color(0.12, 0.1, 0.05, 0.95), MVTheme.GOLD, int(4 * k), 1), er)
		draw_string(bold, er.position + Vector2(0, 11 * k), MVCards.name(unit.equip.card), HORIZONTAL_ALIGNMENT_CENTER, er.size.x, _fs(9, k, 7), MVTheme.GOLD_LIGHT)



## Proposta B: illustrazione piena nei due terzi alti; il costo in un medaglione d'oro in alto a sinistra,
## il simbolo della Fazione in alto a destra; il nome su una fascia di metallo a metà carta, con ATK (lama) e
## DEF (scudo) incastonati a destra; sotto, il riquadro del testo con il tipo e la rarità.
func _fb_draw(r: Rect2, k: float, ac: Color) -> void:
	var bold := UIKit.font("bold")
	var f := UIKit.font("text")
	var disp := UIKit.font("display")
	if face_up and _art != null:
		_draw_emblem(Rect2(Vector2(4, 20) * k, Vector2(192, 140) * k))
	_h11_frame(r, k)
	# medaglione del costo (cerchio d'oro inciso, cuore Energy)
	var mc := Vector2(26, 26) * k
	draw_circle(mc, 21 * k, Color(0, 0, 0, 0.85))
	draw_circle(mc, 19 * k, MVTheme.GOLD.darkened(0.3))
	for i in 8:
		var a := TAU * i / 8.0
		draw_line(mc + Vector2.from_angle(a) * 15 * k, mc + Vector2.from_angle(a) * 19 * k, MVTheme.GOLD_LIGHT, maxf(1.0, 1.2 * k), true)
	draw_circle(mc, 14 * k, Color(0.07, 0.27, 0.52) if not cost_blocked else Color(0.16, 0.16, 0.2))
	draw_arc(mc, 14 * k, 0, TAU, 32, MVTheme.GOLD_LIGHT, maxf(1.0, 1.5 * k), true)
	var cs := str(int(card.get("cost", 0)))
	draw_string_outline(bold, mc + Vector2(-14, 7) * k, cs, HORIZONTAL_ALIGNMENT_CENTER, 28 * k, _fs(19, k, 11), maxi(2, int(3 * k)), Color(0, 0, 0, 0.8))
	draw_string(bold, mc + Vector2(-14, 7) * k, cs, HORIZONTAL_ALIGNMENT_CENTER, 28 * k, _fs(19, k, 11), Color.WHITE if not cost_blocked else Color(1, 0.6, 0.55))
	# simbolo della Fazione in alto a destra
	var fc := Vector2(176, 22) * k
	draw_circle(fc, 13 * k, Color(0, 0, 0, 0.85))
	draw_circle(fc, 11.5 * k, ac.darkened(0.35))
	draw_arc(fc, 11.5 * k, 0, TAU, 28, MVTheme.GOLD_LIGHT, maxf(1.0, 1.5 * k), true)
	_arch_glyph(fc, 5.5 * k)
	# fascia del nome a metà carta
	var band := Rect2(Vector2(4, 150) * k, Vector2(192, 36) * k)
	draw_rect(band, Color(0.06, 0.06, 0.09, 0.9))
	draw_rect(Rect2(band.position, Vector2(band.size.x, band.size.y * 0.4)), Color(1, 1, 1, 0.05))
	draw_line(band.position, band.position + Vector2(band.size.x, 0), MVTheme.GOLD, maxf(1.0, 2 * k))
	draw_line(band.position + Vector2(0, band.size.y), band.end, MVTheme.GOLD, maxf(1.0, 2 * k))
	var is_ch := String(card.get("type", "")) == "CH"
	var room := (118.0 if is_ch else 180.0) * k
	var nm := MVCards.name(card)
	var nfs := _fs(16, k, 10)
	while nfs > 8 and disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room:
		nfs -= 1
	if disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x <= room or not nm.contains(" "):
		draw_string(disp, band.position + Vector2(7 * k, band.size.y * 0.5 + nfs * 0.38), nm, HORIZONTAL_ALIGNMENT_LEFT, room, nfs, Color("F4F1FA"))
	else:
		var words := nm.split(" ")
		var best := 1
		for i in range(1, words.size()):
			if absi(" ".join(words.slice(0, i)).length() - nm.length() / 2) < absi(" ".join(words.slice(0, best)).length() - nm.length() / 2):
				best = i
		var l1 := " ".join(words.slice(0, best))
		var l2 := " ".join(words.slice(best))
		var fs2 := mini(nfs + 1, int(14 * k))
		while fs2 > 7 and disp.get_string_size(l1 if l1.length() > l2.length() else l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > room:
			fs2 -= 1
		draw_string(disp, band.position + Vector2(7 * k, band.size.y * 0.5 - 2 * k), l1, HORIZONTAL_ALIGNMENT_LEFT, room, fs2, Color("F4F1FA"))
		draw_string(disp, band.position + Vector2(7 * k, band.size.y * 0.5 + fs2), l2, HORIZONTAL_ALIGNMENT_LEFT, room, fs2, Color("F4F1FA"))
	if is_ch:
		var a := int(card["atk"])
		var d := int(card["def"])
		if game != null and unit != null:
			a = game.atk(unit)
			d = game.defense(unit)
		# ATK: lama (rombo crimson) · DEF: scudo azzurro. Forma diversa + numero: mai solo colore.
		var ac2 := Vector2(146, 168) * k
		var rr := 15.0 * k
		var blade := PackedVector2Array([ac2 + Vector2(0, -rr), ac2 + Vector2(rr * 0.85, 0), ac2 + Vector2(0, rr), ac2 + Vector2(-rr * 0.85, 0)])
		draw_colored_polygon(blade, Color(0.62, 0.14, 0.13))
		draw_polyline(blade + PackedVector2Array([blade[0]]), MVTheme.GOLD_LIGHT, maxf(1.0, 1.5 * k), true)
		draw_string_outline(bold, ac2 + Vector2(-14, 6) * k, str(a), HORIZONTAL_ALIGNMENT_CENTER, 28 * k, _fs(16, k, 10), maxi(2, int(3 * k)), Color(0, 0, 0, 0.8))
		draw_string(bold, ac2 + Vector2(-14, 6) * k, str(a), HORIZONTAL_ALIGNMENT_CENTER, 28 * k, _fs(16, k, 10), Color.WHITE)
		var dc := Vector2(178, 168) * k
		var sh := PackedVector2Array([dc + Vector2(-rr * 0.8, -rr * 0.85), dc + Vector2(rr * 0.8, -rr * 0.85), dc + Vector2(rr * 0.75, rr * 0.15), dc + Vector2(0, rr), dc + Vector2(-rr * 0.75, rr * 0.15)])
		draw_colored_polygon(sh, Color(0.13, 0.3, 0.6))
		draw_polyline(sh + PackedVector2Array([sh[0]]), MVTheme.GOLD_LIGHT, maxf(1.0, 1.5 * k), true)
		draw_string_outline(bold, dc + Vector2(-14, 5) * k, str(d), HORIZONTAL_ALIGNMENT_CENTER, 28 * k, _fs(16, k, 10), maxi(2, int(3 * k)), Color(0, 0, 0, 0.8))
		draw_string(bold, dc + Vector2(-14, 5) * k, str(d), HORIZONTAL_ALIGNMENT_CENTER, 28 * k, _fs(16, k, 10), Color.WHITE)
	# riquadro del testo
	var box := Rect2(Vector2(4, 186) * k, Vector2(192, 90) * k)
	draw_rect(box, Color(0.035, 0.035, 0.055, 0.96))
	_text_rect = box
	var tfs := _fs(10, k, 7)
	var tline := tr(String(MVCards.TYPE_NAME.get(String(card.get("type", "")), "")))
	if card.get("type") == "TC":
		tline += " · " + MVCards.term(String(card.get("timing", "MAIN")))
	tline += " · " + MVCards.term(String(MVCards.ARCH_NAME.get(String(card.get("arch", "")), "")))
	_type_glyph(box.position + Vector2(10, 9) * k, 4.0 * k)
	draw_string(f, box.position + Vector2(18, 13) * k, tline, HORIZONTAL_ALIGNMENT_LEFT, 140 * k, tfs, MVTheme.SILVER_TEXT)
	_rarity_gem(box.position + Vector2(174, 9) * k, k)
	draw_line(box.position + Vector2(8, 18) * k, box.position + Vector2(184, 18) * k, Color(MVTheme.GOLD, 0.5), maxf(1.0, 1.0 * k))
	var y := box.position.y + 21 * k
	var kws: Array = card.get("keywords", [])
	if not kws.is_empty():
		var kfs := _fs(11.5, k, 8)
		y += kfs
		var kt := "  ".join(kws.map(func(x): return MVCards.term(String(x))))
		var kw_w := bold.get_string_size(kt, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs).x + 8 * k
		draw_style_box(UIKit.box(Color(MVTheme.GOLD.darkened(0.55), 0.95), Color(MVTheme.GOLD, 0.8), int(2 * k), 1), Rect2(Vector2(box.position.x + 7 * k, y - kfs - 1 * k), Vector2(minf(kw_w, 178 * k), kfs + 4 * k)))
		draw_string(bold, Vector2(box.position.x + 11 * k, y), kt, HORIZONTAL_ALIGNMENT_LEFT, 172 * k, kfs, MVTheme.GOLD_LIGHT)
		_kw_rects.append([Rect2(Vector2(box.position.x, y - kfs), Vector2(box.size.x, kfs + 3)), String(kws[0])])
		y += 4 * k
	var txt := MVCards.text(card)
	if txt != "" and size.x >= 120:
		var fs := _fs(11.5 if txt.length() < 90 else (10.5 if txt.length() < 140 else 9.5), k, 7)
		var room_h := box.end.y - 12 * k - y
		draw_multiline_string(f, Vector2(box.position.x + 8 * k, y + fs), txt, HORIZONTAL_ALIGNMENT_LEFT, 176 * k, fs, maxi(1, int(room_h / (fs * 1.12))), Color(0.95, 0.94, 0.98))
	if not is_ch and int(card.get("block", -1)) > 0:
		draw_string(bold, Vector2(box.position.x + 8 * k, box.end.y - 13 * k), MVCards.term("BLOCK") + " " + str(int(card["block"])), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(11, k, 8), MVTheme.GOLD_LIGHT)
	if size.x >= 120:
		draw_string(f, Vector2(10, 274) * k, "%s · EXPANSION 0" % String(card.get("id", "")), HORIZONTAL_ALIGNMENT_LEFT, 180 * k, _fs(7.5, k, 6), Color(MVTheme.SILVER_TEXT, 0.75))


## Proposta C (scelta dall'autore il 12/12/2026 su riferimenti full art): illustrazione piena,
## costo nello stemma in alto a sinistra, testo velato sopra la fascia del nome,
## ATK (gemma azzurra) e DEF (scudo cremisi) ai lati del nome, tipo e rarità sotto.
func _fc_draw(r: Rect2, k: float, ac: Color) -> void:
	var bold := UIKit.font("bold")
	var f := UIKit.font("text")
	var disp := UIKit.font("display")
	if face_up and _art != null:
		_draw_emblem(Rect2(Vector2(4, 14) * k, Vector2(192, 150) * k))
	_h11_frame(r, k)
	var lw := maxf(1.0, 1.5 * k)
	# stemma del costo: scudetto a punta con cuore Energy
	var mc := Vector2(25, 25) * k
	var s := 19.0 * k
	var crest := PackedVector2Array([mc + Vector2(-s, -s), mc + Vector2(s, -s), mc + Vector2(s, s * 0.35), mc + Vector2(0, s * 1.15), mc + Vector2(-s, s * 0.35)])
	draw_colored_polygon(crest, Color(0, 0, 0, 0.85))
	var inner := PackedVector2Array()
	for p in crest:
		inner.append(mc + (p - mc) * 0.86)
	draw_colored_polygon(inner, Color(0.07, 0.27, 0.52) if not cost_blocked else Color(0.16, 0.16, 0.2))
	draw_polyline(crest + PackedVector2Array([crest[0]]), MVTheme.GOLD, maxf(1.0, 2.0 * k), true)
	draw_polyline(inner + PackedVector2Array([inner[0]]), MVTheme.GOLD_LIGHT, maxf(1.0, 1.0 * k), true)
	var cs := str(int(card.get("cost", 0)))
	draw_string_outline(bold, mc + Vector2(-16, 8) * k, cs, HORIZONTAL_ALIGNMENT_CENTER, 32 * k, _fs(22, k, 12), maxi(2, int(3 * k)), Color(0, 0, 0, 0.85))
	draw_string(bold, mc + Vector2(-16, 8) * k, cs, HORIZONTAL_ALIGNMENT_CENTER, 32 * k, _fs(22, k, 12), Color.WHITE if not cost_blocked else Color(1, 0.6, 0.55))
	# fascia del nome, tinta della Fazione
	var is_ch := String(card.get("type", "")) == "CH"
	var band := Rect2(Vector2(4, 212) * k, Vector2(192, 30) * k)
	draw_rect(band, Color(ac.darkened(0.62), 0.94))
	draw_rect(Rect2(band.position, Vector2(band.size.x, band.size.y * 0.45)), Color(1, 1, 1, 0.07))
	draw_line(band.position, band.position + Vector2(band.size.x, 0), MVTheme.GOLD, maxf(1.0, 2 * k))
	draw_line(band.position + Vector2(0, band.size.y), band.end, Color(MVTheme.GOLD, 0.7), lw)
	# riga del tipo sotto la fascia
	var row := Rect2(Vector2(4, 242) * k, Vector2(192, 20) * k)
	draw_rect(row, Color(0.035, 0.035, 0.055, 0.94))
	var tname := tr(String(MVCards.TYPE_NAME.get(String(card.get("type", "")), "")))
	if card.get("type") == "TC":
		tname += " · " + MVCards.term(String(card.get("timing", "MAIN")))
	var pfs := _fs(9, k, 7)
	var pw := bold.get_string_size(tname, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x + 20 * k
	var pill := Rect2(row.position + Vector2(6, 3) * k, Vector2(pw, 14 * k))
	draw_style_box(UIKit.box(Color(0.12, 0.12, 0.16, 0.95), Color(MVTheme.GOLD, 0.85), int(7 * k), 1), pill)
	_type_glyph(pill.position + Vector2(8, 7) * k, 3.5 * k)
	draw_string(bold, pill.position + Vector2(14 * k, 10.5 * k), tname, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, MVTheme.SILVER_TEXT)
	var aname := MVCards.term(String(MVCards.ARCH_NAME.get(String(card.get("arch", "")), "")))
	_arch_glyph(Vector2(pill.end.x + 9 * k, row.position.y + 10 * k), 3.5 * k)
	draw_string(f, Vector2(pill.end.x + 16 * k, row.position.y + 14 * k), aname, HORIZONTAL_ALIGNMENT_LEFT, maxf(4.0, 156 * k - pill.end.x - 16 * k), pfs, MVTheme.SILVER_TEXT)
	_rarity_gem(Vector2(176, 252) * k, k)
	# nome al centro della fascia
	var room := (124.0 if is_ch else 180.0) * k
	var cx0 := band.position.x + (band.size.x - room) * 0.5
	var nm := MVCards.name(card)
	var nfs := _fs(16, k, 10)
	while nfs > 9 and disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room:
		nfs -= 1
	if disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x <= room or not nm.contains(" "):
		draw_string_outline(disp, Vector2(cx0, band.position.y + band.size.y * 0.5 + nfs * 0.38), nm, HORIZONTAL_ALIGNMENT_CENTER, room, nfs, maxi(2, int(3 * k)), Color(0, 0, 0, 0.6))
		draw_string(disp, Vector2(cx0, band.position.y + band.size.y * 0.5 + nfs * 0.38), nm, HORIZONTAL_ALIGNMENT_CENTER, room, nfs, Color("F4F1FA"))
	else:
		var words := nm.split(" ")
		var best := 1
		for i in range(1, words.size()):
			if absi(" ".join(words.slice(0, i)).length() - nm.length() / 2) < absi(" ".join(words.slice(0, best)).length() - nm.length() / 2):
				best = i
		var l1 := " ".join(words.slice(0, best))
		var l2 := " ".join(words.slice(best))
		var fs2 := mini(nfs + 1, int(13 * k))
		while fs2 > 7 and disp.get_string_size(l1 if l1.length() > l2.length() else l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > room:
			fs2 -= 1
		draw_string(disp, Vector2(cx0, band.position.y + band.size.y * 0.5 - 1.5 * k), l1, HORIZONTAL_ALIGNMENT_CENTER, room, fs2, Color("F4F1FA"))
		draw_string(disp, Vector2(cx0, band.position.y + band.size.y * 0.5 + fs2 - 0.5 * k), l2, HORIZONTAL_ALIGNMENT_CENTER, room, fs2, Color("F4F1FA"))
	if is_ch:
		var a := int(card["atk"])
		var d := int(card["def"])
		if game != null and unit != null:
			a = game.atk(unit)
			d = game.defense(unit)
		# ATK: gemma azzurra a goccia · DEF: scudo cremisi. Forma diversa + numero: mai solo colore.
		var rr := 17.0 * k
		var gc := Vector2(22, 224) * k
		var gem := PackedVector2Array([gc + Vector2(0, -rr * 1.05), gc + Vector2(rr * 0.8, -rr * 0.1), gc + Vector2(rr * 0.55, rr * 0.7), gc + Vector2(0, rr * 0.95), gc + Vector2(-rr * 0.55, rr * 0.7), gc + Vector2(-rr * 0.8, -rr * 0.1)])
		draw_colored_polygon(gem, Color(0, 0, 0, 0.6))
		var gi := PackedVector2Array()
		for p in gem:
			gi.append(gc + (p - gc) * 0.88)
		draw_colored_polygon(gi, Color(0.12, 0.42, 0.78))
		draw_colored_polygon(PackedVector2Array([gi[0], gi[1], gc, gi[5]]), Color(1, 1, 1, 0.16))
		draw_polyline(gem + PackedVector2Array([gem[0]]), MVTheme.GOLD_LIGHT, lw, true)
		draw_string_outline(bold, gc + Vector2(-16, 7) * k, str(a), HORIZONTAL_ALIGNMENT_CENTER, 32 * k, _fs(18, k, 10), maxi(2, int(3 * k)), Color(0, 0, 0, 0.85))
		draw_string(bold, gc + Vector2(-16, 7) * k, str(a), HORIZONTAL_ALIGNMENT_CENTER, 32 * k, _fs(18, k, 10), Color.WHITE)
		var dc := Vector2(178, 224) * k
		var sh := PackedVector2Array([dc + Vector2(-rr * 0.85, -rr * 0.95), dc + Vector2(0, -rr * 1.1), dc + Vector2(rr * 0.85, -rr * 0.95), dc + Vector2(rr * 0.8, rr * 0.2), dc + Vector2(0, rr * 1.0), dc + Vector2(-rr * 0.8, rr * 0.2)])
		draw_colored_polygon(sh, Color(0, 0, 0, 0.6))
		var si := PackedVector2Array()
		for p in sh:
			si.append(dc + (p - dc) * 0.88)
		draw_colored_polygon(si, Color(0.62, 0.13, 0.14))
		draw_polyline(sh + PackedVector2Array([sh[0]]), MVTheme.GOLD_LIGHT, lw, true)
		draw_string_outline(bold, dc + Vector2(-16, 6) * k, str(d), HORIZONTAL_ALIGNMENT_CENTER, 32 * k, _fs(18, k, 10), maxi(2, int(3 * k)), Color(0, 0, 0, 0.85))
		draw_string(bold, dc + Vector2(-16, 6) * k, str(d), HORIZONTAL_ALIGNMENT_CENTER, 32 * k, _fs(18, k, 10), Color.WHITE)
	# testo velato sopra la fascia: altezza secondo il contenuto, ancorato in basso
	var kws: Array = card.get("keywords", [])
	var txt := MVCards.text(card)
	var tfs := _fs(11 if txt.length() < 90 else (10 if txt.length() < 140 else 9), k, 7)
	var kfs := _fs(11, k, 8)
	var blk := not is_ch and int(card.get("block", -1)) > 0
	var lines := 0
	if txt != "":
		lines = mini(5, f.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, 172 * k, tfs).y / (tfs * 1.12) + 0.99)
	var h := 10 * k + lines * tfs * 1.12 + (kfs + 6 * k if not kws.is_empty() else 0.0) + (14 * k if blk else 0.0)
	if txt == "" and kws.is_empty() and not blk:
		h = 0
	if h > 0 and size.x >= 120:
		var box := Rect2(Vector2(10 * k, band.position.y - 4 * k - h), Vector2(180 * k, h))
		draw_style_box(UIKit.box(Color(0.02, 0.02, 0.04, 0.66), Color(MVTheme.COLD_SILVER, 0.5), int(5 * k), 1), box)
		_text_rect = box
		var y := box.position.y + 5 * k
		if not kws.is_empty():
			y += kfs
			var kt := "  ".join(kws.map(func(x): return MVCards.term(String(x))))
			var kw_w := bold.get_string_size(kt, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs).x + 8 * k
			draw_style_box(UIKit.box(Color(MVTheme.GOLD.darkened(0.55), 0.95), Color(MVTheme.GOLD, 0.8), int(2 * k), 1), Rect2(Vector2(box.position.x + 5 * k, y - kfs - 1 * k), Vector2(minf(kw_w, 170 * k), kfs + 4 * k)))
			draw_string(bold, Vector2(box.position.x + 9 * k, y), kt, HORIZONTAL_ALIGNMENT_LEFT, 164 * k, kfs, MVTheme.GOLD_LIGHT)
			_kw_rects.append([Rect2(Vector2(box.position.x, y - kfs), Vector2(box.size.x, kfs + 3)), String(kws[0])])
			y += 5 * k
		if txt != "":
			draw_multiline_string(f, Vector2(box.position.x + 6 * k, y + tfs), txt, HORIZONTAL_ALIGNMENT_LEFT, 172 * k, tfs, lines, Color(0.96, 0.95, 0.99))
			y += lines * tfs * 1.12
		if blk:
			draw_string(bold, Vector2(box.position.x + 6 * k, y + 12 * k), MVCards.term("BLOCK") + " " + str(int(card["block"])), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(11, k, 8), MVTheme.GOLD_LIGHT)
	if size.x >= 120:
		draw_string(f, Vector2(18, 273) * k, "%s · EXPANSION 0" % String(card.get("id", "")), HORIZONTAL_ALIGNMENT_LEFT, 180 * k, _fs(7.5, k, 6), Color(MVTheme.SILVER_TEXT, 0.75))



## Champion nello stile C: oro pieno, fascia del nome, ATK nella gemma, Sigilli come stemmi.
func _fc_leader(k: float) -> void:
	var l: Dictionary = unit.card()
	var ac := arch_color()
	var bold := UIKit.font("bold")
	var disp := UIKit.font("display")
	var r := Rect2(Vector2.ZERO, size)
	_draw_emblem(Rect2(Vector2(4, 14) * k, Vector2(192, 170) * k), true)
	# doppia cornice d'oro: il Champion è sempre la carta più preziosa del campo
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), MVTheme.GOLD, int(12 * k), maxi(3, int(5 * k))), r)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(MVTheme.GOLD_LIGHT, 0.6), int(9 * k), maxi(1, int(1.5 * k))), r.grow(-7 * k))
	# corona in alto al centro
	var cc := Vector2(100, 14) * k
	var crown := PackedVector2Array([cc + Vector2(-22, 6) * k, cc + Vector2(-22, -6) * k, cc + Vector2(-11, 1) * k, cc + Vector2(0, -10) * k, cc + Vector2(11, 1) * k, cc + Vector2(22, -6) * k, cc + Vector2(22, 6) * k])
	draw_colored_polygon(crown, Color(0, 0, 0, 0.8))
	draw_polyline(crown + PackedVector2Array([crown[0]]), MVTheme.GOLD_LIGHT, maxf(1.0, 1.5 * k), true)
	draw_string(bold, cc + Vector2(-40, 20) * k, tr("CHAMPION"), HORIZONTAL_ALIGNMENT_CENTER, 80 * k, _fs(10, k, 7), MVTheme.GOLD_LIGHT)
	# fascia del nome
	var band := Rect2(Vector2(4, 196) * k, Vector2(192, 34) * k)
	draw_rect(band, Color(ac.darkened(0.62), 0.94))
	draw_rect(Rect2(band.position, Vector2(band.size.x, band.size.y * 0.45)), Color(1, 1, 1, 0.07))
	draw_line(band.position, band.position + Vector2(band.size.x, 0), MVTheme.GOLD, maxf(1.0, 2 * k))
	draw_line(band.position + Vector2(0, band.size.y), band.end, MVTheme.GOLD, maxf(1.0, 2 * k))
	var room := 138.0 * k
	var cx0 := band.position.x + 46 * k
	var nm := MVCards.name(l)
	var nfs := _fs(17, k, 10)
	while nfs > 9 and disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > room:
		nfs -= 1
	if disp.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x <= room or not nm.contains(" "):
		draw_string_outline(disp, Vector2(cx0, band.position.y + band.size.y * 0.5 + nfs * 0.38), nm, HORIZONTAL_ALIGNMENT_CENTER, room, nfs, maxi(2, int(3 * k)), Color(0, 0, 0, 0.6))
		draw_string(disp, Vector2(cx0, band.position.y + band.size.y * 0.5 + nfs * 0.38), nm, HORIZONTAL_ALIGNMENT_CENTER, room, nfs, Color("F4F1FA"))
	else:
		var words := nm.split(" ")
		var best := 1
		for i in range(1, words.size()):
			if absi(" ".join(words.slice(0, i)).length() - nm.length() / 2) < absi(" ".join(words.slice(0, best)).length() - nm.length() / 2):
				best = i
		var l1 := " ".join(words.slice(0, best))
		var l2 := " ".join(words.slice(best))
		var fs2 := mini(nfs + 1, int(14 * k))
		while fs2 > 7 and disp.get_string_size(l1 if l1.length() > l2.length() else l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > room:
			fs2 -= 1
		draw_string(disp, Vector2(cx0, band.position.y + band.size.y * 0.5 - 1.5 * k), l1, HORIZONTAL_ALIGNMENT_CENTER, room, fs2, Color("F4F1FA"))
		draw_string(disp, Vector2(cx0, band.position.y + band.size.y * 0.5 + fs2 - 0.5 * k), l2, HORIZONTAL_ALIGNMENT_CENTER, room, fs2, Color("F4F1FA"))
	# ATK nella gemma azzurra, come le altre carte
	var a := int(l["atk"])
	if game != null:
		a = game.atk(unit)
	var rr := 19.0 * k
	var gc := Vector2(26, 212) * k
	var gem := PackedVector2Array([gc + Vector2(0, -rr * 1.05), gc + Vector2(rr * 0.8, -rr * 0.1), gc + Vector2(rr * 0.55, rr * 0.7), gc + Vector2(0, rr * 0.95), gc + Vector2(-rr * 0.55, rr * 0.7), gc + Vector2(-rr * 0.8, -rr * 0.1)])
	draw_colored_polygon(gem, Color(0, 0, 0, 0.6))
	var gi := PackedVector2Array()
	for p in gem:
		gi.append(gc + (p - gc) * 0.88)
	draw_colored_polygon(gi, Color(0.12, 0.42, 0.78))
	draw_colored_polygon(PackedVector2Array([gi[0], gi[1], gc, gi[5]]), Color(1, 1, 1, 0.16))
	draw_polyline(gem + PackedVector2Array([gem[0]]), MVTheme.GOLD_LIGHT, maxf(1.0, 1.5 * k), true)
	draw_string_outline(bold, gc + Vector2(-16, 7) * k, str(a), HORIZONTAL_ALIGNMENT_CENTER, 32 * k, _fs(20, k, 11), maxi(2, int(3 * k)), Color(0, 0, 0, 0.85))
	draw_string(bold, gc + Vector2(-16, 7) * k, str(a), HORIZONTAL_ALIGNMENT_CENTER, 32 * k, _fs(20, k, 11), Color.WHITE)
	# riga sotto: Fazione e Sigilli (stemmi pieni = rimasti, vuoti = persi)
	var row := Rect2(Vector2(4, 230) * k, Vector2(192, 44) * k)
	draw_rect(row, Color(0.035, 0.035, 0.055, 0.94))
	_arch_glyph(row.position + Vector2(12, 12) * k, 4.0 * k)
	draw_string(UIKit.font("text"), row.position + Vector2(20, 16) * k, MVCards.term(String(MVCards.ARCH_NAME.get(String(l["arch"]), ""))), HORIZONTAL_ALIGNMENT_LEFT, 90 * k, _fs(10, k, 7), MVTheme.SILVER_TEXT)
	var n := int(unit.seals)
	var tot := int(l["seals"])
	draw_string(UIKit.font("text"), row.position + Vector2(100, 16) * k, tr("Seals %d/%d") % [n, tot], HORIZONTAL_ALIGNMENT_RIGHT, 84 * k, _fs(10, k, 7), MVTheme.GOLD_LIGHT)
	var sx := 100.0 - (tot - 1) * 11.0
	for i in tot:
		var c := Vector2(sx + i * 22, 258) * k
		var on := i < n
		var sp := PackedVector2Array([c + Vector2(-7, -7) * k, c + Vector2(7, -7) * k, c + Vector2(7, 2) * k, c + Vector2(0, 9) * k, c + Vector2(-7, 2) * k])
		draw_colored_polygon(sp, MVTheme.GOLD if on else Color(0.13, 0.13, 0.17))
		draw_polyline(sp + PackedVector2Array([sp[0]]), MVTheme.GOLD_LIGHT if on else MVTheme.COLD_SILVER, maxf(1.0, 1.2 * k), true)
	if not unit.ready:
		draw_style_box(UIKit.box(Color(0.02, 0.02, 0.06, 0.4), Color(0, 0, 0, 0), int(12 * k), 0), r)
		draw_string(bold, Vector2(0, size.y * 0.45), tr("EXHAUSTED"), HORIZONTAL_ALIGNMENT_CENTER, size.x, _fs(15, k, 9), Color(1, 0.75, 0.6))


## Dorso H11: ossidiana, Portale arcano inciso e filetto d'oro. Uguale per tutti: non rivela nulla.
func _h11_back(k: float) -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.box(MVTheme.OBSIDIAN, MVTheme.GOLD.darkened(0.15), int(12 * k), maxi(2, int(4 * k))), r)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0), Color(MVTheme.COLD_SILVER, 0.6), int(9 * k), maxi(1, int(1.2 * k))), r.grow(-7 * k))
	var c := size / 2.0
	# raggi sottili dal centro
	for i in 16:
		var a := TAU * i / 16.0
		draw_line(c + Vector2.from_angle(a) * 30 * k, c + Vector2.from_angle(a) * minf(size.x, size.y) * 0.46, Color(MVTheme.ARCANE, 0.22), maxf(1.0, 1.0 * k), true)
	var rr := minf(size.x, size.y) * 0.3
	draw_circle(c, rr, Color(MVTheme.ARCANE, 0.18))
	draw_arc(c, rr, 0, TAU, 48, Color(MVTheme.ARCANE_LIGHT, 0.75), maxf(1.0, 2.0 * k), true)
	draw_arc(c, rr * 0.78, 0, TAU, 48, Color(MVTheme.GOLD, 0.7), maxf(1.0, 1.2 * k), true)
	for i in 8:
		var a := TAU * i / 8.0 + TAU / 16.0
		draw_circle(c + Vector2.from_angle(a) * rr, 2.2 * k, MVTheme.GOLD_LIGHT)
	# stella a quattro punte al centro (il simbolo del Multiverso)
	var s := rr * 0.6
	var star := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0 - PI / 2
		star.append(c + Vector2.from_angle(a) * (s if i % 2 == 0 else s * 0.28))
	draw_colored_polygon(star, Color(MVTheme.GOLD, 0.9))
	draw_polyline(star + PackedVector2Array([star[0]]), MVTheme.GOLD_LIGHT, maxf(1.0, 1.0 * k), true)
	# angoli incisi
	for p in [Vector2(14, 14), Vector2(size.x / k - 14, 14), Vector2(size.x / k - 14, size.y / k - 14), Vector2(14, size.y / k - 14)]:
		var q: Vector2 = p * k
		draw_rect(Rect2(q - Vector2(3, 3) * k, Vector2(6, 6) * k), Color(MVTheme.GOLD, 0.8))


func _atk_gem(gc: Vector2, rr: float, val: String, tc: Color) -> void:
	var gem := PackedVector2Array([gc + Vector2(0, -rr * 1.05), gc + Vector2(rr * 0.8, -rr * 0.1), gc + Vector2(rr * 0.55, rr * 0.7), gc + Vector2(0, rr * 0.95), gc + Vector2(-rr * 0.55, rr * 0.7), gc + Vector2(-rr * 0.8, -rr * 0.1)])
	draw_colored_polygon(gem, Color(0, 0, 0, 0.75))
	var gi := PackedVector2Array()
	for p in gem:
		gi.append(gc + (p - gc) * 0.86)
	draw_colored_polygon(gi, Color(0.12, 0.42, 0.78))
	draw_colored_polygon(PackedVector2Array([gi[0], gi[1], gc, gi[5]]), Color(1, 1, 1, 0.16))
	draw_polyline(gem + PackedVector2Array([gem[0]]), MVTheme.GOLD_LIGHT, maxf(1.5, rr * 0.09), true)
	var fs := int(rr * 1.05)
	draw_string_outline(UIKit.font("bold"), gc + Vector2(-rr, rr * 0.38), val, HORIZONTAL_ALIGNMENT_CENTER, rr * 2, fs, maxi(2, int(rr * 0.18)), Color(0, 0, 0, 0.85))
	draw_string(UIKit.font("bold"), gc + Vector2(-rr, rr * 0.38), val, HORIZONTAL_ALIGNMENT_CENTER, rr * 2, fs, tc)


func _def_shield(dc: Vector2, rr: float, val: String, tc: Color) -> void:
	var sh := PackedVector2Array([dc + Vector2(-rr * 0.85, -rr * 0.95), dc + Vector2(0, -rr * 1.1), dc + Vector2(rr * 0.85, -rr * 0.95), dc + Vector2(rr * 0.8, rr * 0.2), dc + Vector2(0, rr * 1.0), dc + Vector2(-rr * 0.8, rr * 0.2)])
	draw_colored_polygon(sh, Color(0, 0, 0, 0.75))
	var si := PackedVector2Array()
	for p in sh:
		si.append(dc + (p - dc) * 0.86)
	draw_colored_polygon(si, Color(0.62, 0.13, 0.14))
	draw_polyline(sh + PackedVector2Array([sh[0]]), MVTheme.GOLD_LIGHT, maxf(1.5, rr * 0.09), true)
	var fs := int(rr * 1.05)
	draw_string_outline(UIKit.font("bold"), dc + Vector2(-rr, rr * 0.33), val, HORIZONTAL_ALIGNMENT_CENTER, rr * 2, fs, maxi(2, int(rr * 0.18)), Color(0, 0, 0, 0.85))
	draw_string(UIKit.font("bold"), dc + Vector2(-rr, rr * 0.33), val, HORIZONTAL_ALIGNMENT_CENTER, rr * 2, fs, tc)
