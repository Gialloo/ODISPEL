class_name MVHud
extends Control
## Pannello di un giocatore (richiesta dell'autore, 11/12/2026: «manca l'energia spendibile ogni turno,
## serve un indicatore tipo il mana»). L'Energia è una fila di gemme: accese quelle che puoi spendere,
## in oro pulsante quelle che costa la carta scelta, in rosso quelle che mancano.
## Sotto: mano, mazzo, scarti e Sigilli. Due forme: verticale (tu, in basso a sinistra) e in riga (CPU, in alto).

const GEM_ON := Color(0.3, 0.72, 1.0)   # Azure: Energy
const GEM_BONUS := Color(1.0, 0.6, 0.25)
const GEM_OFF := Color("172638")   # Midnight: cella vuota
const MAX_GEMS := 10

var player: MVGame.Player = null
var title := ""
var arch := Color(0.6, 0.6, 0.8)
var compact := false        # in riga (CPU)
var mode := ""              # "energy": indicatore di Energia nell'angolo (come i PP di Shadowverse); "counters": mano/mazzo/scarti
var active := false         # è il suo turno: bordo acceso
var preview_cost := -1      # costo della carta scelta in mano (-1: nessuna)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(p: MVGame.Player, t: String, a: Color, is_active: bool, cost: int) -> void:
	player = p
	title = t
	arch = a
	active = is_active
	preview_cost = cost
	queue_redraw()


func _process(_d: float) -> void:
	if preview_cost > 0 or active:
		queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var r := Rect2(Vector2.ZERO, size)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
	draw_style_box(UIKit.premium_surface(Color("0A1019", 0.98), arch, 14, active), r)
	# doppio filo superiore: identità della Fazione, senza rubare attenzione alle carte
	draw_rect(Rect2(14, 2, maxf(0.0, size.x - 28), 2), Color(arch.lightened(0.25), 0.95 if active else 0.58))
	draw_rect(Rect2(14, size.y - 3, maxf(0.0, size.x - 28), 1), Color(UIKit.GOLD, 0.30 if active else 0.12))
	if mode == "energy":
		_draw_energy(pulse)
	elif mode == "counters":
		_draw_counters()
	elif compact:
		_draw_row(pulse)
	else:
		_draw_column(pulse)


## Gemma a rombo; filled = accesa.
func _gem(c: Vector2, s: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.72, 0), c + Vector2(0, s), c + Vector2(-s * 0.72, 0)])
	if filled:
		draw_colored_polygon(pts, col)
		draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c, pts[3]]), Color(1, 1, 1, 0.28))
	else:
		draw_colored_polygon(pts, Color(col, 0.25))
	pts.append(pts[0])
	draw_polyline(pts, col.lightened(0.35) if filled else Color(col, 0.9), maxf(1.5, s * 0.16), true)


## La fila di gemme: e = Energia totale, bonus = di cui temporanea, cost = anteprima.
func _gem_row(origin: Vector2, s: float, step: float, per_row: int, pulse: float) -> Vector2:
	var e := player.energy()
	var bonus := player.bonus_energy
	var cost := preview_cost
	var shown := clampi(maxi(e, cost), 0, MAX_GEMS)
	var slots := maxi(shown, mini(MAX_GEMS, maxi(5, shown)))
	var last := origin
	for i in slots:
		var c := origin + Vector2((i % per_row) * step, (i / per_row) * step * 1.25)
		last = c
		var lit := i < e
		var col := GEM_OFF
		if lit:
			col = GEM_BONUS if i < bonus else GEM_ON
		if cost > 0:
			if cost <= e and i >= e - cost and i < e:
				col = UIKit.GOLD.lerp(Color.WHITE, 0.35 * pulse)   # queste si spendono
			elif cost > e and i >= e and i < cost:
				_gem(c, s, Color(1.0, 0.3, 0.3, 0.6 + 0.4 * pulse), false)   # queste mancano
				continue
		_gem(c, s, col, lit)
	if e > MAX_GEMS:
		draw_string(UIKit.font("bold"), last + Vector2(s + 4, s * 0.45), "+%d" % (e - MAX_GEMS), HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 1.3), GEM_ON)
	return last


func _big_number(c: Vector2, s: float, value: int) -> void:
	_gem(c, s, GEM_ON if value > 0 else GEM_OFF, true)
	draw_string(UIKit.font("display"), c + Vector2(-s, s * 0.38), str(value), HORIZONTAL_ALIGNMENT_CENTER, s * 2, int(s * 0.95), Color.WHITE)


func _stat(pos: Vector2, label: String, value: String, w: float, fs: int) -> void:
	var f := UIKit.font("text")
	var b := UIKit.font("bold")
	draw_string(f, pos, label, HORIZONTAL_ALIGNMENT_LEFT, w, fs, UIKit.MUTED)
	draw_string(b, pos + Vector2(0, fs + 4), value, HORIZONTAL_ALIGNMENT_LEFT, w, fs + 4, Color.WHITE)


func _seals(pos: Vector2, s: float, step: float) -> void:
	var tot := int(player.leader.card().get("seals", 5))
	for i in tot:
		var c := pos + Vector2(i * step, 0)
		var on := i < player.leader.seals
		draw_circle(c, s, Color("C6A15B") if on else Color(0.2, 0.2, 0.25))
		draw_arc(c, s, 0, TAU, 20, Color(1, 1, 1, 0.6 if on else 0.2), 1.5, true)


func _draw_column(pulse: float) -> void:
	var w := size.x
	var b := UIKit.font("bold")
	var f := UIKit.font("text")
	var nm := title
	var nfs := 15
	while nfs > 10 and b.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > w - 20:
		nfs -= 1
	draw_string(b, Vector2(10, 22), nm, HORIZONTAL_ALIGNMENT_LEFT, w - 20, nfs, arch.lightened(0.35))
	# Energia: numero grande + gemme
	draw_string(f, Vector2(10, 44), tr("ENERGY"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GEM_ON)
	_big_number(Vector2(30, 74), 22, player.energy())
	_gem_row(Vector2(66, 62), 8.5, 17.0, 5, pulse)
	if player.bonus_energy > 0:
		draw_string(f, Vector2(62, 102), tr("+%d temporary") % player.bonus_energy, HORIZONTAL_ALIGNMENT_LEFT, w - 66, 12, GEM_BONUS)
	# mano / mazzo / scarti
	var cw := (w - 20) / 3.0
	_stat(Vector2(10, 124), tr("Hand"), str(player.hand.size()), cw, 13)
	_stat(Vector2(10 + cw, 124), tr("Deck"), str(player.deck.size()), cw, 13)
	_stat(Vector2(10 + cw * 2, 124), tr("Discard"), str(player.discard.size()), cw, 13)
	# Sigilli
	if size.y > 170:
		draw_string(f, Vector2(10, 176), tr("Seals %d/%d") % [player.leader.seals, int(player.leader.card().get("seals", 5))], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIKit.GOLD)
		_seals(Vector2(18, 192), 7, 19)


func _draw_row(pulse: float) -> void:
	var h := size.y
	var b := UIKit.font("bold")
	var f := UIKit.font("text")
	var x := 12.0
	var nm := title
	draw_string(b, Vector2(x, h * 0.5 + 6), nm, HORIZONTAL_ALIGNMENT_LEFT, 230, 16, arch.lightened(0.35))
	x += minf(230, b.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 18
	_big_number(Vector2(x + 14, h * 0.5), 16, player.energy())
	x += 36
	var last := _gem_row(Vector2(x + 6, h * 0.5), 7.5, 15.0, MAX_GEMS, pulse)
	x = last.x + 26
	for it in [[tr("Hand"), player.hand.size()], [tr("Deck"), player.deck.size()], [tr("Discard"), player.discard.size()]]:
		var s := "%s %d" % [it[0], it[1]]
		draw_string(f, Vector2(x, h * 0.5 + 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		x += f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18
	draw_string(f, Vector2(x, h * 0.5 + 6), tr("Seals"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UIKit.GOLD)
	x += f.get_string_size(tr("Seals"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14
	_seals(Vector2(x, h * 0.5), 6.5, 17)


## Angolo destro (in basso il tuo, in alto quello della CPU): «ENERGIA 3», numero grande e gemme.
func _draw_energy(pulse: float) -> void:
	var f := UIKit.font("text")
	var b := UIKit.font("bold")
	var e := player.energy()
	# Nome del giocatore su una riga dedicata: non collide con l'Energia temporanea.
	if title != "":
		draw_string(f, Vector2(0, 13), title, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10, 11, Color(arch.lightened(0.4), 0.9))
	draw_string(b, Vector2(12, 32), tr("ENERGY"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(GEM_ON, 0.95))
	var cost_s := ""
	if preview_cost > 0:
		cost_s = "  -%d" % preview_cost
	draw_string(b, Vector2(12 + b.get_string_size(tr("ENERGY"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 8, 32), cost_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UIKit.GOLD if preview_cost <= e else UIKit.DANGER)
	if player.max_energy > 0:   # author, 11/12/2026: base Energy ramps 1..10
		draw_string(f, Vector2(0, 32), tr("max %d/%d") % [player.max_energy, MVGame.MAX_ENERGY], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10, 12, Color(GEM_ON, 0.75))
	var small := size.y < 85   # quella della CPU è più piccola: in primo piano c'è la tua
	_big_number(Vector2(34 if small else 40, size.y * 0.5 + (10 if small else 12)), 22 if small else 28, e)
	_gem_row(Vector2(74 if small else 88, size.y * 0.5 + (4 if small else -2)), 8.0 if small else 9.5, 16.0 if small else 19.0, 5, pulse)
	if player.bonus_energy > 0:
		draw_string(f, Vector2(80, size.y - 8), tr("+%d temporary") % player.bonus_energy, HORIZONTAL_ALIGNMENT_LEFT, size.x - 84, 13, GEM_BONUS)


## Contatori accanto al Leader: mano, mazzo, scarti, con una piccola carta disegnata.
func _draw_counters() -> void:
	var f := UIKit.font("text")
	var b := UIKit.font("bold")
	var items := [[tr("Hand"), player.hand.size()], [tr("Deck"), player.deck.size()], [tr("Discard"), player.discard.size()]]
	var cw := size.x / 3.0
	for i in 3:
		var x := i * cw + 8
		var cr := Rect2(Vector2(x, size.y * 0.5 - 15), Vector2(21, 30))
		draw_style_box(UIKit.box(Color(0.12, 0.1, 0.25), Color(arch, 0.9), 4, 2), cr)
		draw_string(b, Vector2(x + 28, size.y * 0.5 - 2), str(items[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
		# la scritta si rimpicciolisce fino a starci intera (colonna stretta della disposizione arena)
		var lfs := 13
		while lfs > 9 and f.get_string_size(items[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x > cw - 32:
			lfs -= 1
		draw_string(f, Vector2(x + 28, size.y * 0.5 + 16), items[i][0], HORIZONTAL_ALIGNMENT_LEFT, cw - 30, lfs, UIKit.MUTED)
