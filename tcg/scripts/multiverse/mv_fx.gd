class_name MVFx
extends RefCounted
## Effetti di battaglia di MULTIVERSE (Art Bible §6). Regola d'oro: lo spettacolo non tocca mai le regole;
## gli effetti partono dopo che il motore ha già deciso e si accorciano con il livello scelto nelle Impostazioni:
## «full» Completa · «balanced» Bilanciata · «competitive» Competitiva (breve, come in Ranked).
## Tutto in 2D e in codice (compatibile con il telefono). Le manifestazioni 3D arriveranno con gli asset.


static var _preset_cache := "full"
static var _preset_frame := -1


static func preset() -> String:
	# letto al massimo una volta per fotogramma: lo chiedono tutte le carte in _process
	var f := Engine.get_process_frames()
	if f != _preset_frame:
		_preset_frame = f
		var p = UIKit.profile()
		_preset_cache = String(p.pd.data["settings"].get("mv_anim", "full")) if p != null else "full"
	return _preset_cache


static func level() -> float:
	return {"full": 1.0, "balanced": 0.7, "competitive": 0.35}.get(preset(), 1.0)


static func arena_intensity() -> float:
	return {"full": 1.0, "balanced": 0.6, "competitive": 0.25}.get(preset(), 1.0)


static func speed() -> float:
	var p = UIKit.profile()
	return maxf(0.25, p.anim_speed()) if p != null else 1.0


static func dur(secs: float) -> float:
	return secs / speed()


## Nodo che disegna una forma in funzione di «k» (0..1) animato da un tween.
class Shape extends Control:
	var k := 0.0
	var painter: Callable
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if painter.is_valid():
			painter.call(self, k)


static func _shape(parent: Control, center: Vector2, half: float, painter: Callable, secs: float, delay: float) -> Shape:
	var s := Shape.new()
	s.painter = painter
	s.size = Vector2(half, half) * 2.0
	s.position = center - s.size * 0.5
	parent.add_child(s)
	var tw := s.create_tween()
	if delay > 0.0:
		s.visible = false
		tw.tween_interval(delay)
		tw.tween_callback(func(): s.visible = true)
	tw.tween_property(s, "k", 1.0, dur(secs))
	tw.tween_callback(s.queue_free)
	return s


static func particles(parent: Control, at: Vector2, col: Color, amount: int, delay: float, up := false, vel := 220.0) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = maxi(4, int(amount * level()))
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.6
	p.direction = Vector2(0, -1)
	p.spread = 35.0 if up else 180.0
	p.initial_velocity_min = vel * 0.4
	p.initial_velocity_max = vel
	p.gravity = Vector2(0, -60 if up else 260)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.5
	p.color = col.lightened(0.25)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = grad
	p.emitting = false
	parent.add_child(p)
	var tree := parent.get_tree()
	tree.create_timer(delay + 0.01).timeout.connect(func(): if is_instance_valid(p): p.emitting = true)
	tree.create_timer(delay + 1.4).timeout.connect(func(): if is_instance_valid(p): p.queue_free())


static func ring(parent: Control, c: Vector2, r0: float, r1: float, col: Color, width: float, secs: float, delay: float) -> void:
	_shape(parent, c, maxf(r0, r1) + width, func(s: Control, k: float):
		var r := lerpf(r0, r1, ease(k, 0.4))
		s.draw_arc(s.size * 0.5, r, 0, TAU, 56, Color(col, (1.0 - k) * col.a), width * (1.0 - k * 0.6), true), secs, delay)


# ------------------------------------------------------------------ pescata, rivelazione e traiettoria d'attacco

## Scia della pescata: collega visivamente il mazzo alla nuova carta senza ritardarne l'utilizzo.
static func card_draw(parent: Control, from: Vector2, to: Vector2, col: Color, delay: float) -> void:
	var intensity := level()
	var delta := to - from
	var half := maxf(42.0, delta.length() * 0.5 + 28.0)
	var center := (from + to) * 0.5
	_shape(parent, center, half, func(s: Control, k: float):
		var origin := s.size * 0.5
		var start := from - center + origin
		var finish := to - center + origin
		var head := start.lerp(finish, ease(k, 0.55))
		var tail := start.lerp(finish, maxf(0.0, k - 0.28))
		var direction := (finish - start).normalized()
		var normal := Vector2(-direction.y, direction.x)
		s.draw_line(tail, head, Color(col.lightened(0.65), 0.82 * intensity * (1.0 - k)), 2.4 * (1.0 - 0.35 * k), true)
		s.draw_line(tail + normal * 3.0, head + normal * 3.0, Color(1.0, 0.96, 0.82, 0.38 * intensity * (1.0 - k)), 1.0, true)
		s.draw_circle(head, 3.2 * (1.0 - k * 0.45), Color.WHITE), 0.28, delay)
	ring(parent, from, 5.0, 25.0, Color(col.lightened(0.25), 0.72 * intensity), 2.0 * intensity, 0.24, delay)
	particles(parent, to, col, 8, delay + dur(0.18), true, 85.0)


## Rivelazione: una scansione luminosa attraversa la carta appena mostrata.
static func reveal(parent: Control, card_rect: Rect2, col: Color, delay: float) -> void:
	var intensity := level()
	var center := card_rect.get_center()
	var half := maxf(card_rect.size.x, card_rect.size.y) * 0.72
	_shape(parent, center, half, func(s: Control, k: float):
		var rect := Rect2(card_rect.position - center + s.size * 0.5, card_rect.size)
		var x := lerpf(-rect.size.x * 0.25, rect.size.x * 1.25, ease(k, 0.65))
		var band := Rect2(rect.position.x + x - rect.size.x * 0.12, rect.position.y, rect.size.x * 0.24, rect.size.y)
		s.draw_rect(band, Color(col.lightened(0.55), 0.16 * intensity * (1.0 - k)))
		s.draw_line(Vector2(band.position.x, rect.position.y), Vector2(band.position.x, rect.end.y), Color(1.0, 0.97, 0.84, 0.82 * intensity * (1.0 - k)), 2.0, true)
		var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end])
		for i in 4:
			var corner: Vector2 = corners[i]
			var inward := (rect.get_center() - corner).normalized()
			s.draw_line(corner, corner + inward * 15.0 * (1.0 - k), Color(col.lightened(0.45), 0.7 * intensity * (1.0 - k)), 1.5, true)
	, 0.42, delay)
	ring(parent, center, card_rect.size.x * 0.34, card_rect.size.x * 0.62, Color(col, 0.5 * intensity), 2.0 * intensity, 0.3, delay + dur(0.08))


## Traiettoria d'attacco: un colpo direzionale leggibile prima del flash d'impatto.
static func attack_trail(parent: Control, from: Vector2, to: Vector2, col: Color, delay: float) -> void:
	var intensity := level()
	var delta := to - from
	var half := maxf(54.0, delta.length() * 0.5 + 34.0)
	var center := (from + to) * 0.5
	_shape(parent, center, half, func(s: Control, k: float):
		var origin := s.size * 0.5
		var start := from - center + origin
		var finish := to - center + origin
		var direction := (finish - start).normalized()
		var normal := Vector2(-direction.y, direction.x)
		var head := start.lerp(finish, ease(k, 0.45))
		var tail := start.lerp(finish, maxf(0.0, k - 0.22))
		var width := 1.0 - k * 0.45
		s.draw_line(tail + normal * 3.0, head + normal * 3.0, Color(col, 0.55 * intensity * (1.0 - k)), 1.4 * width, true)
		s.draw_line(tail, head, Color(col.lightened(0.55), 0.9 * intensity * (1.0 - k)), 3.2 * width, true)
		s.draw_circle(head, 3.5 * (1.0 - k * 0.5), Color.WHITE), 0.22, delay)


# ------------------------------------------------------------------ evocazione

## Evocazione in 6 fasi (§6): attivazione → apertura dimensionale → materializzazione → ingresso → posa →
## integrazione nel Board. La carta 2D resta l'oggetto di gioco: qui si anima solo la sua comparsa.
static func summon(parent: Control, v: Control, pos: Vector2, col: Color, side_dir: int, delay: float) -> void:
	var c := pos + v.size * 0.5
	var L := level()
	var R := v.size.x * 0.75
	# 1 attivazione: scintilla al centro · 2 apertura: portale che si allarga e ruota
	particles(parent, c, col, 10, delay, true, 120.0)
	_shape(parent, c, R * 1.3, func(s: Control, k: float):
		var cc := s.size * 0.5
		var open := ease(minf(k * 2.0, 1.0), 0.3)
		var close := 1.0 - ease(maxf(0.0, k - 0.6) / 0.4, 2.0)
		var r := R * open * close
		s.draw_circle(cc, r, Color(col, 0.18))
		s.draw_arc(cc, r, k * 5.0, k * 5.0 + 4.6, 40, Color(col.lightened(0.4), 0.9), 3.0, true)
		s.draw_arc(cc, r * 0.7, -k * 7.0, -k * 7.0 + 3.0, 32, Color(1, 1, 1, 0.6), 2.0, true)
		# Tacche runiche orbitanti: aggiungono profondità al portale senza geometria pesante.
		for i in 8:
			var ang := TAU * i / 8.0 - k * 3.2
			var direction := Vector2.from_angle(ang)
			s.draw_line(cc + direction * r * 0.78, cc + direction * r * 1.04, Color(col.lightened(0.55), 0.72 * close * MVFx.level()), 1.6, true)
		# colonna di luce della materializzazione
		var bh := s.size.y * open * close
		s.draw_rect(Rect2(cc.x - r * 0.35, cc.y - bh * 0.5, r * 0.7, bh), Color(col.lightened(0.5), 0.12)), 0.75 * maxf(0.5, L), delay)
	# 3 materializzazione: la carta compare bianca e si «raffredda» · 4 ingresso · 5 posa (piccolo rimbalzo)
	v.scale = Vector2(0.55, 0.55)
	v.modulate = Color(3, 3, 3, 0)
	v.position = pos + Vector2(0, 26 * side_dir)
	var tw := v.create_tween()
	tw.tween_interval(delay + dur(0.22 * L))
	tw.tween_property(v, "modulate", Color(2.2, 2.2, 2.2, 1), dur(0.12))
	tw.parallel().tween_property(v, "scale", Vector2(1.12, 1.12), dur(0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(v, "position", pos, dur(0.2)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(v, "modulate", Color.WHITE, dur(0.25))
	tw.parallel().tween_property(v, "scale", Vector2.ONE, dur(0.22)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 6 integrazione: onda a terra del colore della Fazione
	ring(parent, c, v.size.x * 0.3, v.size.x * 0.95, col, 4.0, 0.45, delay + dur(0.5 * L))
	# manifestazione 3D (segnaposto) sopra la carta
	var cost := 3
	if "card" in v and v.card is Dictionary:
		cost = int(v.card.get("cost", 3))
	manifest(parent, Rect2(pos, v.size), col, cost, delay + dur(0.35 * L))


# ------------------------------------------------------------------ impatti

## Tipo di impatto dal tipo di attaccante: ogni Fazione colpisce in modo riconoscibile (§6).
## ASSAULT fisico/tagliente · DOMINION energetico · DECEPTION dimensionale/oscuro · Leader magico.
static func impact_kind(card: Dictionary, is_leader: bool) -> String:
	if is_leader:
		return "magic"
	match String(card.get("arch", "")):
		"AS":
			return "slash" if int(card.get("atk", 0)) >= 4 else "physical"
		"DO":
			return "energy"
		"DE":
			return "dimensional" if String(card.get("type", "")) == "CH" and int(card.get("cost", 0)) >= 4 else "dark"
	return "physical"


## Flash di contatto comune: breve stella radiale che rende leggibile il punto d'impatto.
static func _impact_flash(parent: Control, at: Vector2, col: Color, delay: float) -> void:
	var intensity := level()
	_shape(parent, at, 66.0, func(s: Control, k: float):
		var cc := s.size * 0.5
		var reach := lerpf(9.0, 54.0 * intensity, ease(k, 0.45))
		for i in 8:
			var ang := TAU * i / 8.0 + 0.18
			var dir := Vector2.from_angle(ang)
			var inner := reach * (0.28 + 0.08 * sin(k * PI))
			var outer := reach * (0.78 + 0.12 * sin(k * PI + i))
			s.draw_line(cc + dir * inner, cc + dir * outer, Color(col.lightened(0.55), 0.72 * intensity * (1.0 - k)), 2.2 * (1.0 - k * 0.45), true)
		s.draw_circle(cc, 8.0 * (1.0 - k), Color(1.0, 0.96, 0.82, 0.58 * intensity * (1.0 - k))), 0.22, delay)


static func impact(parent: Control, at: Vector2, kind: String, col: Color, delay: float) -> void:
	var L := level()
	_impact_flash(parent, at, col, delay)
	match kind:
		"slash":
			_shape(parent, at, 90, func(s: Control, k: float):
				var cc := s.size * 0.5
				for i in 3:
					var off := Vector2(-20 + i * 20, 0)
					var a := Vector2(-60, -50) + off
					var b := Vector2(60, 50) + off
					var e := a.lerp(b, minf(1.0, k * 2.5))
					s.draw_line(cc + a, cc + e, Color(1, 1, 1, 1.0 - k), 5.0 - i, true)
					s.draw_line(cc + a, cc + e, Color(col, 0.7 * (1.0 - k)), 9.0 - i * 2, true), 0.32, delay)
			particles(parent, at, col, 26, delay, false, 300.0)
		"physical":
			ring(parent, at, 10, 70, Color(1, 0.9, 0.7, 1), 8.0, 0.3, delay)
			particles(parent, at, Color(1.0, 0.75, 0.4), 22, delay)
		"energy":
			ring(parent, at, 8, 85, Color(col.lightened(0.3), 1), 10.0, 0.4, delay)
			ring(parent, at, 4, 55, Color(1, 1, 1, 0.9), 4.0, 0.3, delay + dur(0.05))
			_shape(parent, at, 60, func(s: Control, k: float):
				var cc := s.size * 0.5
				s.draw_circle(cc, 50 * (1.0 - k), Color(col.lightened(0.6), 0.5 * (1.0 - k)))
				for i in 6:
					var a := TAU * i / 6.0 - k * 2.2
					var p := cc + Vector2.from_angle(a) * 38.0 * (1.0 - k * 0.55)
					s.draw_circle(p, 2.5 * (1.0 - k), Color(1.0, 0.98, 0.86, 0.82 * (1.0 - k))), 0.3, delay)
			particles(parent, at, col, 18, delay, false, 180.0)
		"dimensional":
			# squarcio: anello che implode, poi esplode
			ring(parent, at, 80, 6, Color(col, 1), 6.0, 0.28, delay)
			ring(parent, at, 6, 95, Color(col.lightened(0.4), 1), 5.0, 0.38, delay + dur(0.25))
			_shape(parent, at, 70, func(s: Control, k: float):
				var cc := s.size * 0.5
				var h := 60.0 * sin(k * PI)
				var a := cc + Vector2(-h * 0.3, -h)
				var b := cc + Vector2(h * 0.3, h)
				s.draw_line(a, b, Color(0, 0, 0, 0.9), 10.0 * sin(k * PI), true)
				s.draw_line(a, b, Color(col.lightened(0.5), 0.9), 3.0, true)
				# Diramazioni laterali: lo squarcio appare come una fenditura dimensionale.
				for i in 2:
					var branch := a.lerp(b, 0.38 + i * 0.24)
					var side := Vector2(-1.0 if i == 0 else 1.0, 0.0)
					s.draw_line(branch, branch + side * h * 0.34 + Vector2(0, -h * 0.18), Color(col.lightened(0.35), 0.72 * sin(k * PI)), 2.0, true), 0.5 * maxf(0.6, L), delay)
			particles(parent, at, col, 20, delay + dur(0.25))
		"dark":
			_shape(parent, at, 70, func(s: Control, k: float):
				s.draw_circle(s.size * 0.5, 55 * sin(k * PI), Color(0.05, 0.0, 0.1, 0.7 * (1.0 - k)))
				s.draw_arc(s.size * 0.5, 55 * sin(k * PI), 0, TAU, 32, Color(col, 0.8 * (1.0 - k)), 3.0, true), 0.36, delay)
			particles(parent, at, col.darkened(0.2), 16, delay)
		_:   # magic: Leader
			ring(parent, at, 12, 100, Color("C6A15B"), 6.0, 0.45, delay)
			_shape(parent, at, 80, func(s: Control, k: float):
				var cc := s.size * 0.5
				for i in 6:
					var a := TAU * i / 6.0 + k * 2.0
					s.draw_line(cc, cc + Vector2.from_angle(a) * 70 * ease(k, 0.3), Color(1, 0.9, 0.6, 1.0 - k), 3.0, true), 0.4, delay)
			particles(parent, at, Color("C6A15B"), 24, delay)


# ------------------------------------------------------------------ distruzione

## Stile di distruzione per personaggio (§6): sempre lo stesso per la stessa carta.
static func destroy_style(card: Dictionary) -> String:
	var styles := ["dissolve", "shatter", "implode", "fall", "vanish"]
	return styles[absi(String(card.get("id", "")).hash()) % styles.size()]


static func destroy(parent: Control, card: Dictionary, pos: Vector2, sz: Vector2, col: Color, delay: float) -> void:
	var ghost := MVCardView.new().setup_card(card, sz)
	ghost.interactive = false
	ghost.position = pos
	ghost.pivot_offset = sz * 0.5
	parent.add_child(ghost)
	var c := pos + sz * 0.5
	var style := destroy_style(card)
	# Segnale comune di rottura; il modo di uscita resta specifico e deterministico per ogni carta.
	_impact_flash(parent, c, col, delay + dur(0.08))
	particles(parent, c, col, 12, delay + dur(0.14), true, 120.0)
	var tw := ghost.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(ghost, "modulate", Color(1.6, 0.6, 0.55, 1.0), dur(0.1))
	match style:
		"dissolve":
			tw.tween_callback(func(): particles(parent, c, col, 40, 0.0, true, 160.0))
			tw.tween_property(ghost, "modulate", Color(col.lightened(0.5), 0.0), dur(0.5))
			tw.parallel().tween_property(ghost, "position:y", pos.y - 20, dur(0.5))
		"shatter":
			tw.tween_callback(func():
				ghost.visible = false
				_fragments(parent, c, sz, col))
			tw.tween_interval(dur(0.05))
		"implode":
			tw.tween_property(ghost, "scale", Vector2(1.1, 1.1), dur(0.08))
			tw.tween_property(ghost, "scale", Vector2(0.05, 0.05), dur(0.25)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(ghost, "rotation", 1.2, dur(0.25))
			tw.tween_callback(func():
				ring(parent, c, 6, sz.x * 0.9, Color(col, 1), 6.0, 0.35, 0.0)
				particles(parent, c, col, 30, 0.0))
		"fall":
			tw.tween_property(ghost, "rotation", deg_to_rad(randf_range(-25, 25)), dur(0.1))
			tw.tween_property(ghost, "position:y", pos.y + 90, dur(0.38)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(ghost, "modulate:a", 0.0, dur(0.38))
			tw.tween_callback(func(): particles(parent, c + Vector2(0, 80), Color(0.8, 0.8, 0.8), 14, 0.0))
		"vanish":
			tw.tween_property(ghost, "scale", Vector2(0.02, 1.15), dur(0.22)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			tw.tween_callback(func():
				ring(parent, c, sz.x * 0.6, 4, Color(col.lightened(0.4), 1), 4.0, 0.25, 0.0)
				particles(parent, c, col, 18, 0.0))
	tw.tween_callback(ghost.queue_free)


static func _fragments(parent: Control, c: Vector2, sz: Vector2, col: Color) -> void:
	var n := maxi(5, int(10 * level()))
	for i in n:
		var f := Polygon2D.new()
		var r := sz.x * randf_range(0.12, 0.22)
		var pts := PackedVector2Array()
		for j in 3 + (i % 2):
			pts.append(Vector2.from_angle(TAU * j / (3 + (i % 2)) + randf()) * r)
		f.polygon = pts
		f.color = col.lerp(Color("172638"), randf() * 0.5)
		f.position = c + Vector2(randf_range(-0.3, 0.3) * sz.x, randf_range(-0.3, 0.3) * sz.y)
		parent.add_child(f)
		var dir := (f.position - c).normalized() if f.position != c else Vector2.UP
		var tw := f.create_tween()
		tw.tween_property(f, "position", f.position + dir * randf_range(60, 140) + Vector2(0, 40), dur(0.5)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(f, "rotation", randf_range(-4, 4), dur(0.5))
		tw.parallel().tween_property(f, "modulate:a", 0.0, dur(0.5))
		tw.tween_callback(f.queue_free)
	particles(parent, c, col, 24, 0.0)


# ------------------------------------------------------------------ Sigillo

## Perdita di un Sigillo (§6): impatto → crepe → frantumazione → esplosione di energia → collasso
## dimensionale → conferma HUD (la fa la battaglia). In «Competitiva» resta solo impatto ed esplosione.
static func seal_break(parent: Control, c: Vector2, radius: float, delay: float) -> void:
	var gold := Color("C6A15B")
	var L := level()
	var full := preset() != "competitive"
	var total := 0.9 if full else 0.4
	_shape(parent, c, radius * 2.2, func(s: Control, k: float):
		var cc := s.size * 0.5
		var crack := minf(1.0, k / 0.35)                  # crepe
		var shatter := clampf((k - 0.35) / 0.2, 0.0, 1.0)  # frantumazione
		var collapse := clampf((k - 0.7) / 0.3, 0.0, 1.0)  # collasso
		if shatter < 1.0:
			# sigillo: esagono dorato
			var pts := PackedVector2Array()
			for i in 7:
				pts.append(cc + Vector2.from_angle(TAU * i / 6.0 - PI * 0.5) * radius * (1.0 + shatter * 0.4))
			s.draw_polyline(pts, Color(gold, 1.0 - shatter), 4.0, true)
			s.draw_colored_polygon(pts.slice(0, 6), Color(gold, 0.25 * (1.0 - shatter)))
			for i in 5:
				var a := TAU * i / 5.0 + 0.4
				var p1 := cc + Vector2.from_angle(a) * radius * 0.15
				var p2 := cc + Vector2.from_angle(a + 0.25) * radius * 0.6 * crack
				var p3 := cc + Vector2.from_angle(a - 0.15) * radius * crack
				s.draw_polyline(PackedVector2Array([p1, p2, p3]), Color(1, 1, 1, 0.9 * (1.0 - shatter)), 2.0, true)
		if collapse > 0.0:
			var r := radius * 1.8 * (1.0 - ease(collapse, 2.0))
			s.draw_arc(cc, r, 0, TAU, 48, Color(gold.lightened(0.3), 1.0 - collapse * 0.5), 3.0, true)
			s.draw_circle(cc, r * 0.5, Color(0, 0, 0, 0.35 * (1.0 - collapse))), total, delay)
	var boom := delay + dur(total * 0.4)
	particles(parent, c, gold, 46, boom)
	ring(parent, c, radius * 0.4, radius * 2.0, Color(gold.lightened(0.2), 1), 8.0, 0.45, boom)
	if full and L >= 0.7:
		ring(parent, c, radius * 0.2, radius * 2.6, Color(1, 1, 1, 0.8), 3.0, 0.6, boom + dur(0.05))


# ------------------------------------------------------------------ Leader

## Presenza dinamica del Leader (§7): alone discreto sempre, completo nelle azioni importanti.
## Firma visiva individuale: colore e ritmo propri di ogni Leader.
const LEADER_SIGNATURE := {
	"E0-L01": {"col": Color(0.95, 0.32, 0.22), "beat": 1.6},   # ritmo serrato: aggressione
	"E0-L02": {"col": Color(1.0, 0.78, 0.25), "beat": 3.0},    # respiro lento: controllo
	"E0-L03": {"col": Color(0.62, 0.42, 1.0), "beat": 2.2},    # irregolare: inganno
	"SD01-LDR": {"col": Color(0.45, 0.25, 0.85), "beat": 2.6},  # DARK MOLA: lama di oscurità viva
	"SD02-LDR": {"col": Color(0.55, 0.6, 0.72), "beat": 2.4},   # ossidiana e scacchi
	"SD03-LDR": {"col": Color(1.0, 0.45, 0.15), "beat": 1.9},   # brace della pira
	"SD04-LDR": {"col": Color(0.35, 0.75, 0.55), "beat": 2.2},  # fumo verde del contraente
}


class LeaderAura extends Control:
	var leader_id := ""
	var t := 0.0
	var boost := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_behind_parent = true
	func _process(d: float) -> void:
		t += d
		boost = maxf(0.0, boost - d * 1.2)
		queue_redraw()
	func _draw() -> void:
		var sig: Dictionary = MVFx.LEADER_SIGNATURE.get(leader_id, {"col": Color.WHITE, "beat": 2.0})
		var b: float = sig["beat"]
		var ph := sin(t * TAU / b)
		if leader_id == "E0-L03":
			ph = sin(t * TAU / b + sin(t * 1.7) * 1.2)   # l'inganno non ha un ritmo regolare
		var a := (0.14 + 0.08 * ph) * MVFx.level() + boost * 0.4
		var grow := 6.0 + 4.0 * ph + boost * 18.0
		var r := Rect2(Vector2(-grow, -grow), size + Vector2(grow, grow) * 2.0)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0, 0, 0, 0)
		st.set_corner_radius_all(16)
		st.shadow_color = Color(sig["col"], a)
		st.shadow_size = int(10 + 8 * ph + boost * 24)
		draw_style_box(st, r)
		# Aura a tre livelli: alone, archi di risonanza e scintille orbitanti.
		# Resta dietro alla carta e non altera mai le aree cliccabili.
		var c := size * 0.5
		var rr := minf(size.x, size.y) * (0.39 + 0.012 * ph)
		var rot := t * TAU / b
		draw_arc(c, rr, rot, rot + PI * 0.72, 40, Color(sig["col"].lightened(0.35), 0.28 * MVFx.level()), 1.5, true)
		draw_arc(c, rr * 1.12, -rot * 0.65, -rot * 0.65 + PI * 0.38, 28, Color(UIKit.GOLD, 0.24 * MVFx.level()), 1.0, true)
		for i in 4:
			var ang := rot * (1.0 if leader_id != "E0-L03" else 1.35) + TAU * i / 4.0
			var orbit := rr * (1.0 + i * 0.035)
			var p := c + Vector2.from_angle(ang) * orbit
			draw_circle(p, 1.8 + boost * 1.8, Color.WHITE if i == 0 else Color(sig["col"].lightened(0.4), 0.72 * MVFx.level()))
			draw_circle(p, 4.0 + boost * 2.0, Color(sig["col"], 0.12 * MVFx.level()))


static func attach_aura(v: Control, leader_id: String) -> LeaderAura:
	var au := LeaderAura.new()
	au.leader_id = leader_id
	au.size = v.size
	v.add_child(au)
	return au


# ------------------------------------------------------------------ manifestazione 3D (segnaposto)

## Manifestazione 3D SEGNAPOSTO (§6): un ologramma in wireframe 3D proiettato (cristallo che ruota) sopra la
## carta, scala in base al costo (scala dinamica) e larghezza limitata alla carta: non copre mai gli altri
## Character e non è un secondo oggetto di gioco. Sarà sostituita dai modelli 3D dei personaggi.
static func manifest(parent: Control, card_rect: Rect2, col: Color, cost: int, delay: float) -> void:
	if level() < 0.5:
		return
	var h := card_rect.size.x * (0.55 + 0.08 * clampi(cost, 1, 7))
	var c := card_rect.get_center() - Vector2(0, card_rect.size.y * 0.15)
	_shape(parent, c, maxf(h, card_rect.size.x) * 0.7, func(s: Control, k: float):
		var a := sin(k * PI)                     # sale, resta, si dissolve
		var cc := s.size * 0.5 - Vector2(0, h * 0.25 * ease(k, 0.4))
		var r := card_rect.size.x * 0.32
		var ang := k * TAU * 0.8
		var verts := [Vector3(0, -h * 0.5, 0), Vector3(0, h * 0.3, 0)]
		for i in 6:
			var t := TAU * i / 6.0 + ang
			verts.append(Vector3(cos(t) * r, -h * 0.05, sin(t) * r))
		var proj := func(v: Vector3) -> Vector2:
			var z := 1.0 / (1.0 + v.z / (r * 6.0))
			return cc + Vector2(v.x * z, v.y * z)
		var cl := Color(col.lightened(0.4), 0.8 * a)
		for i in 6:
			var p0: Vector2 = proj.call(verts[2 + i])
			var p1: Vector2 = proj.call(verts[2 + (i + 1) % 6])
			s.draw_line(p0, p1, cl, 1.5, true)
			s.draw_line(p0, proj.call(verts[0]), Color(cl, cl.a * 0.8), 1.2, true)
			s.draw_line(p0, proj.call(verts[1]), Color(cl, cl.a * 0.6), 1.2, true)
		s.draw_circle(proj.call(verts[0]), 3.0, Color(1, 1, 1, a))
		# scanline dell'ologramma
		var sy := cc.y - h * 0.5 + fmod(k * 3.0, 1.0) * h * 0.8
		s.draw_line(Vector2(cc.x - r, sy), Vector2(cc.x + r, sy), Color(col.lightened(0.6), 0.35 * a), 1.0), 1.1, delay)
