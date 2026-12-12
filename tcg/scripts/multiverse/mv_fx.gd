class_name MVFx
extends RefCounted
## Effetti di battaglia di MULTIVERSE (Art Bible §6). Regola d'oro: lo spettacolo non tocca mai le regole;
## gli effetti partono dopo che il motore ha già deciso e si accorciano con il livello scelto nelle Impostazioni:
## «full» Completa · «balanced» Bilanciata · «competitive» Competitiva (breve, come in Ranked).
## Tutto in 2D e in codice (compatibile con il telefono). Le manifestazioni 3D arriveranno con gli asset.


static func preset() -> String:
	var p = UIKit.profile()
	return String(p.pd.data["settings"].get("mv_anim", "full")) if p != null else "full"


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


static func impact(parent: Control, at: Vector2, kind: String, col: Color, delay: float) -> void:
	var L := level()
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
				s.draw_circle(s.size * 0.5, 50 * (1.0 - k), Color(col.lightened(0.6), 0.5 * (1.0 - k))), 0.3, delay)
			particles(parent, at, col, 18, delay, false, 180.0)
		"dimensional":
			# squarcio: anello che implode, poi esplode
			ring(parent, at, 80, 6, Color(col, 1), 6.0, 0.28, delay)
			ring(parent, at, 6, 95, Color(col.lightened(0.4), 1), 5.0, 0.38, delay + dur(0.25))
			_shape(parent, at, 70, func(s: Control, k: float):
				var cc := s.size * 0.5
				var h := 60.0 * sin(k * PI)
				s.draw_line(cc + Vector2(-h * 0.3, -h), cc + Vector2(h * 0.3, h), Color(0, 0, 0, 0.9), 10.0 * sin(k * PI), true)
				s.draw_line(cc + Vector2(-h * 0.3, -h), cc + Vector2(h * 0.3, h), Color(col.lightened(0.5), 0.9), 3.0, true), 0.5 * maxf(0.6, L), delay)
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


# ------------------------------------------------------------------ HANDOVER 11 fase D: combattimento

## TargetIndicator: mirino che si chiude sul bersaglio quando l'attacco è dichiarato (prima dello scatto).
## Quattro angoli d'oro antico che stringono + rombo centrale; breve, non copre i numeri a lungo.
static func target_lock(parent: Control, r: Rect2, delay: float) -> void:
	var half := maxf(r.size.x, r.size.y) * 0.5 + 24.0
	_shape(parent, r.get_center(), half, func(s: Control, k: float):
		var c := s.size * 0.5
		var g := lerpf(22.0, 2.0, ease(minf(1.0, k * 1.8), 0.3))
		var rr := Rect2(c - r.size * 0.5, r.size).grow(g)
		var a := 1.0 - maxf(0.0, (k - 0.7) / 0.3)
		var col := Color(MVTheme.GOLD_LIGHT, a)
		var L := 16.0
		for i in 4:
			var p: Vector2 = [rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)][i]
			var dv: Vector2 = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][i]
			s.draw_line(p, p + Vector2(dv.x * L, 0), Color(0, 0, 0, a * 0.8), 6.0, true)
			s.draw_line(p, p + Vector2(0, dv.y * L), Color(0, 0, 0, a * 0.8), 6.0, true)
			s.draw_line(p, p + Vector2(dv.x * L, 0), col, 3.0, true)
			s.draw_line(p, p + Vector2(0, dv.y * L), col, 3.0, true)
		var d := 9.0 * (1.0 - k * 0.3)
		s.draw_polyline(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0), c + Vector2(0, -d)]), Color(MVTheme.GOLD_LIGHT, a * 0.9), 2.0, true), 0.42, delay)


## Contrattacco COUNTER (usa ATK) o SPIKES (usa DEF), H03 §8.1-8.2 e H10 §6.
## 1. sul difensore compare il sigillo della keyword con il valore usato (testo + forma, mai solo colore);
## 2. dal difensore parte il colpo di ritorno verso l'attaccante (lama per COUNTER, aculei per SPIKES);
## 3. impatto sull'attaccante. Mostra solo l'esito già deciso dal motore (evento «strike_back»).
static func strike_back(parent: Control, from_r: Rect2, to_r: Rect2, kw: String, value: int, delay: float) -> void:
	var spikes := kw == "SPIKES"
	var col := Color(0.35, 0.68, 1.0) if spikes else Color(0.92, 0.28, 0.26)
	var label := ("SPIKES · DEF %d" if spikes else "COUNTER · ATK %d") % value
	var a := from_r.get_center()
	var b := to_r.get_center()
	# 1. sigillo sul difensore
	_shape(parent, a, 110, func(s: Control, k: float):
		var c := s.size * 0.5
		var ap := minf(1.0, k * 4.0) * (1.0 - maxf(0.0, (k - 0.75) / 0.25))
		var rad := 34.0 + 6.0 * sin(k * PI)
		var n := 8 if spikes else 4
		var pts := PackedVector2Array()
		for i in n * 2 + 1:
			var ang := TAU * i / float(n * 2) - PI * 0.5
			pts.append(c + Vector2.from_angle(ang) * (rad if i % 2 == 0 else rad * (0.55 if spikes else 0.78)))
		s.draw_colored_polygon(pts, Color(0.05, 0.05, 0.08, 0.6 * ap))
		s.draw_polyline(pts, Color(col.lightened(0.3), ap), 3.0, true)
		var f := UIKit.font("bold")
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 20
		# targhetta sopra la carta del difensore: non copre mai ATK e DEF
		var lr := Rect2(c + Vector2(-w * 0.5, -from_r.size.y * 0.5 - 34), Vector2(w, 28))
		s.draw_style_box(MVTheme.metal_box(Color(0.06, 0.06, 0.09, 0.92 * ap), Color(col, ap), 2, 6), lr)
		s.draw_string(f, lr.position + Vector2(0, 20), label, HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color(1, 1, 1, ap)), 0.9, delay)
	# 2. colpo di ritorno
	_shape(parent, (a + b) * 0.5, a.distance_to(b) * 0.5 + 40, func(s: Control, k: float):
		var o := s.size * 0.5 - (a + b) * 0.5
		var t := clampf((k - 0.25) / 0.4, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0:
			return
		var p := a.lerp(b, ease(t, 0.5)) + o
		var dir := (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		if spikes:
			for i in 3:
				var off := nrm * (i - 1) * 12.0
				s.draw_colored_polygon(PackedVector2Array([p + off + dir * 20, p + off - dir * 14 + nrm * 6, p + off - dir * 14 - nrm * 6]), Color(col.lightened(0.4), 1.0 - t * 0.3))
		else:
			s.draw_line(p - dir * 40, p + dir * 12, Color(col, 0.9), 9.0, true)
			s.draw_line(p - dir * 40, p + dir * 12, Color(1, 1, 1, 0.95), 3.0, true), 0.9, delay)
	# 3. impatto sull'attaccante
	ring(parent, b, 8, 70, Color(col.lightened(0.3), 1), 7.0, 0.3, delay + dur(0.55))
	particles(parent, b, col, 18, delay + dur(0.55))
