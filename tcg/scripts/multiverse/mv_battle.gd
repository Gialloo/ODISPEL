extends Control
## Multiverse TCG battle screen (you vs CPU). The engine (MVGame) runs as a coroutine; every
## decision of the human player arrives as a request from MVHuman and is answered here.
## Layout 1280x720 landscape, phone first: big cards, one tap per action, long press to zoom.

const HUMAN := 0
const CPU := 1

var g: MVGame
var human: MVHuman
var ai: MVAI
var my_deck: Dictionary
var cpu_deck: Dictionary
var difficulty := "normal"
var req: Dictionary = {}
var sel_card = null            # CardInst selected in hand (equipment/technique waiting for targets)
var sel_attacker = null        # Unit/Leader selected to attack
var picked: Array = []         # targets picked for a "targets" request or a technique
var results_shown := false
var start_msec := 0
var _dirty := false
var _seen_events := 0

var board: Control
var hand_box: Control
var side: VBoxContainer
var info: Label
var banner: Label
var log_box: Label
var zoom: Control
var table: TableView
var hud_me: MVHud
var hud_op: MVHud
var cnt_me: MVHud
var cnt_op: MVHud
var name_me: Label
var name_op: Label
var big_ov: Control             # zoom grande della carta (mouse / tocco)
var log_bg: Panel
var info_bg: Panel
var name_bgs: Array = []
var hint_lbl: Label
var _detail_unit = null
var _detail_card = null
var turn_lbl: Label
var fx: Control                 # effetti sopra il tavolo (scintille, carte che si spezzano): sopravvivono al refresh
var preview: Control            # carta ingrandita al passaggio del mouse
var _views := {}                # unità/Leader -> vista corrente
var _view_pos := {}             # unità/Leader o "h<iid>" -> posizione dell'ultimo refresh (per le animazioni)
var _hover_inst = null          # carta in mano sotto il mouse: anteprima del costo sulle gemme
var _hover_view: MVCardView = null
var _anim_delay := 0.0
var _prev_pos := {}             # posizioni del refresh precedente: servono per le carte appena distrutte


func _ready() -> void:
	theme = UIKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	UIKit.background(self, Color(0.45, 0.35, 1.0), false)
	MVCards.load_all()
	var cfg: Dictionary = UIKit.profile().match_config if UIKit.profile().match_config != null else {}
	difficulty = cfg.get("difficulty", "normal")
	my_deck = MVCards.deck(cfg.get("mv_deck", "A1"))
	if my_deck.is_empty():
		my_deck = MVCards.decks[0]
	var others := MVCards.decks.filter(func(d): return d["id"] != my_deck["id"])
	cpu_deck = MVCards.deck(cfg.get("mv_cpu_deck", "")) if cfg.has("mv_cpu_deck") else others[randi() % others.size()]
	human = MVHuman.new()
	ai = MVAI.new({"easy": "BALANCED", "normal": "ADAPTIVE", "hard": "ADAPTIVE"}.get(difficulty, "ADAPTIVE"))
	ai.reserve_block = difficulty != "easy"
	ai.think_delay = 0.9 / maxf(0.25, UIKit.profile().anim_speed())
	g = MVGame.new([my_deck["cards"], cpu_deck["cards"]], [my_deck["leader"], cpu_deck["leader"]], [human, ai])
	human.request.connect(_on_request)
	g.changed.connect(func(): _dirty = true)
	g.game_over.connect(_on_over)
	UIKit.profile().pd.begin_match()
	start_msec = Time.get_ticks_msec()
	_build_ui()
	resized.connect(func(): _dirty = true)
	g.play()


func W() -> float:
	return size.x


func H() -> float:
	return size.y


# ------------------------------------------------------------------ layout

func _build_ui() -> void:
	board = Control.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(board)
	table = TableView.new()
	table.side_names = false
	board.add_child(table)
	hand_box = Control.new()
	hand_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_box)
	hud_op = MVHud.new()
	hud_op.mode = "energy"
	add_child(hud_op)
	hud_me = MVHud.new()
	hud_me.mode = "energy"
	add_child(hud_me)
	cnt_op = MVHud.new()
	cnt_op.mode = "counters"
	add_child(cnt_op)
	cnt_me = MVHud.new()
	cnt_me.mode = "counters"
	add_child(cnt_me)
	name_op = UIKit.label("", 15, UIKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	name_op.add_theme_font_override("font", UIKit.font("bold"))
	add_child(name_op)
	name_me = UIKit.label("", 15, UIKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	name_me.add_theme_font_override("font", UIKit.font("bold"))
	add_child(name_me)
	big_ov = Control.new()
	big_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_ov.visible = false
	add_child(big_ov)
	turn_lbl = UIKit.label("", 20, UIKit.GOLD)
	turn_lbl.add_theme_font_override("font", UIKit.font("display"))
	add_child(turn_lbl)
	banner = UIKit.label("", 19, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	banner.add_theme_font_override("font", UIKit.font("bold"))
	add_child(banner)
	info = UIKit.label("", 16, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(info)
	# fondi scuri dietro ai testi (richiesta dell'autore: testi leggibili sopra qualsiasi sfondo)
	log_bg = Panel.new()
	log_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_bg.add_theme_stylebox_override("panel", UIKit.box(Color(0.01, 0.01, 0.05, 0.8), Color(1, 1, 1, 0.08), 12, 1))
	add_child(log_bg)
	info_bg = Panel.new()
	info_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_bg.add_theme_stylebox_override("panel", UIKit.box(Color(0.01, 0.01, 0.05, 0.85), Color(UIKit.GOLD, 0.35), 12, 2))
	add_child(info_bg)
	for i in 2:
		var nb := Panel.new()
		nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nb.add_theme_stylebox_override("panel", UIKit.box(Color(0.01, 0.01, 0.05, 0.78), Color(1, 1, 1, 0.1), 10, 1))
		add_child(nb)
		name_bgs.append(nb)
	move_child(info_bg, mini(turn_lbl.get_index(), banner.get_index()))   # dietro a turno e istruzioni, non sopra
	for nb2 in name_bgs:
		move_child(nb2, name_op.get_index())
	hint_lbl = UIKit.label("", 14, UIKit.ACCENT)
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint_lbl)
	log_box = UIKit.label("", 14, UIKit.MUTED)
	log_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_box.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(log_box)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	add_child(side)
	var menu_b := UIKit.button("Menu", func(): _confirm_quit(), Vector2(80, 40), 16)
	menu_b.position = Vector2(8, 8)
	add_child(menu_b)
	fx = Control.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx)
	preview = Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.visible = false
	add_child(preview)
	zoom = Control.new()
	zoom.set_anchors_preset(Control.PRESET_FULL_RECT)
	zoom.visible = false
	add_child(zoom)
	_dirty = true


func _process(_d: float) -> void:
	if _dirty:
		_dirty = false
		refresh()


func refresh() -> void:
	if g == null or g.players.is_empty():
		return
	var old_pos := _view_pos.duplicate()
	_prev_pos = old_pos
	_view_pos.clear()
	_views.clear()
	for ch in board.get_children():
		if ch != table:
			ch.queue_free()
	for ch in hand_box.get_children():
		ch.queue_free()
	# Disposizione alla Shadowverse (richiesta dell'autore, 11/12/2026): Leader al centro, in alto la CPU e in basso tu;
	# a sinistra il dettaglio della carta e il registro; a destra turno, istruzioni, pulsanti (Fine turno a metà lato)
	# e l'Energia negli angoli; la tua mano in basso a destra del Leader, quella della CPU (dorsi) in alto.
	var w := W()
	var h := H()
	var left_w := 214.0
	var right_w := 206.0
	var fx0 := left_w + 8
	var fx1 := w - right_w - 8
	var fw := fx1 - fx0
	var lw := 92.0
	var lh := lw * 1.4
	var y_op_l := 4.0
	var top := y_op_l + lh + 6
	var bottom := h - lh - 10
	var band := 34.0
	var ch_ := clampf((bottom - top - band - 8) / 2.0, 120, 186)
	var cw := minf(ch_ / 1.4, (fw - 6 * 10) / 5.0)
	ch_ = cw * 1.4
	var y_op := top
	var y_me := y_op + ch_ + band
	_band_y = y_op + ch_
	var y_me_l := y_me + ch_ + 8
	var cx := fx0 + fw * 0.5
	var me: MVGame.Player = g.players[HUMAN]
	var op: MVGame.Player = g.players[CPU]
	var my_col: Color = MVCardView.ARCH_COLORS.get(String(me.leader.card()["arch"]), UIKit.ACCENT)
	var op_col: Color = MVCardView.ARCH_COLORS.get(String(op.leader.card()["arch"]), UIKit.ACCENT)
	# Energia negli angoli destri
	var cost := -1
	if sel_card != null:
		cost = int(sel_card.card["cost"])
	elif _hover_inst != null and req.get("kind") == "main":
		cost = int(_hover_inst.card["cost"])
	hud_op.position = Vector2(w - right_w, 6)
	hud_op.size = Vector2(right_w - 8, 78)
	hud_op.set_state(op, "CPU", op_col, g.active == CPU and g.result.is_empty(), -1)
	hud_me.position = Vector2(w - right_w, h - 108)
	hud_me.size = Vector2(right_w - 8, 100)
	hud_me.set_state(me, tr("You"), my_col, g.active == HUMAN and g.result.is_empty(), cost)
	# contatori accanto ai Leader (a sinistra del ritratto)
	cnt_op.position = Vector2(cx - lw * 0.5 - 276, y_op_l + lh * 0.5 - 26)
	cnt_op.size = Vector2(262, 52)
	cnt_op.set_state(op, "", op_col, false, -1)
	cnt_me.position = Vector2(cx - lw * 0.5 - 276, y_me_l + lh * 0.5 - 26)
	cnt_me.size = Vector2(262, 52)
	cnt_me.set_state(me, "", my_col, false, -1)
	name_op.text = "CPU · " + MVCards.localize(String(cpu_deck["name"]))
	name_op.position = Vector2(cx - lw * 0.5 - 400, y_op_l + 4)
	name_op.size = Vector2(386, 22)
	name_me.text = tr("You") + " · " + MVCards.localize(String(my_deck["name"]))
	name_me.position = Vector2(cx - lw * 0.5 - 400, y_me_l + lh - 26)
	name_me.size = Vector2(386, 22)
	turn_lbl.text = tr("TURN %d") % g.turn if g.turn > 0 else ""
	turn_lbl.position = Vector2(w - right_w, 102)
	turn_lbl.size = Vector2(right_w - 8, 28)
	# tavolo
	var trect := Rect2(fx0 - 6, y_op - 8, fw + 12, y_me + ch_ + 8 - (y_op - 8))
	table.configure(trect, _band_y + band * 0.5, op_col, my_col)
	table.slots_top = []
	table.slots_bottom = []
	table.used_top = op.field.size()
	table.used_bottom = me.field.size()
	table.glow_bottom = sel_card != null and String(sel_card.card["type"]) == "CH" and me.field.size() < MVGame.FIELD_SLOTS
	table.leaders = []
	# Leader al centro, fuori dal tappeto (sopra e sotto)
	_place(_unit_view(op.leader, Vector2(lw, lh)), op.leader, Vector2(cx - lw * 0.5, y_op_l), old_pos, -1)
	_place(_unit_view(me.leader, Vector2(lw, lh)), me.leader, Vector2(cx - lw * 0.5, y_me_l), old_pos, 1)
	# campi: 5 slot per lato
	var gap := (fw - 5 * cw) / 6.0
	for i in MVGame.FIELD_SLOTS:
		var x := fx0 + gap + i * (cw + gap)
		table.slots_top.append(Rect2(Vector2(x, y_op) - trect.position, Vector2(cw, ch_)))
		table.slots_bottom.append(Rect2(Vector2(x, y_me) - trect.position, Vector2(cw, ch_)))
		if i < op.field.size():
			_place(_unit_view(op.field[i], Vector2(cw, ch_)), op.field[i], Vector2(x, y_op), old_pos, -1)
		if i < me.field.size():
			_place(_unit_view(me.field[i], Vector2(cw, ch_)), me.field[i], Vector2(x, y_me), old_pos, 1)
	table.queue_redraw()
	# mano della CPU: dorsi a ventaglio in alto a destra del suo Leader
	var bw := 46.0
	var nb := op.hand.size()
	for i in nb:
		var back := MVCardView.new().setup_card({"id": "back", "arch": op.leader.card()["arch"]}, Vector2(bw, bw * 1.4))
		back.face_up = false
		back.interactive = false
		back.position = Vector2(cx + lw * 0.5 + 20 + i * 24, y_op_l + 18 + absf(i - (nb - 1) * 0.5) * 2)
		back.pivot_offset = back.size * 0.5
		back.rotation = deg_to_rad((i - (nb - 1) * 0.5) * 5.0)
		board.add_child(back)
	# la tua mano: in basso a destra del Leader, a ventaglio; la carta scelta sale e si ingrandisce
	var hand_top := y_me_l + 4
	var hh := clampf((h - hand_top) / 0.82, 120, 190)
	var hw := hh / 1.4
	var n := me.hand.size()
	var hx0 := cx + lw * 0.5 + 14
	var hspan := (w - right_w - 4) - hx0
	var step := minf(hw + 6, (hspan - hw) / maxf(1, n - 1)) if n > 1 else 0.0
	var hx := hx0 + maxf(0.0, (hspan - (step * (n - 1) + hw)) * 0.5)
	var sel_view: MVCardView = null
	for i in n:
		var inst = me.hand[i]
		var is_sel: bool = inst == sel_card
		var sz := Vector2(hw, hh) * (1.5 if is_sel else 1.0)
		var cv := MVCardView.new().setup_card(inst.card, sz)
		cv.inst = inst
		var target := Vector2(hx + i * step, hand_top)
		var mid := (n - 1) * 0.5
		if is_sel:
			target = Vector2(clampf(target.x - (sz.x - hw) * 0.5, fx0, w - right_w - 8 - sz.x), h - sz.y - 6)
			sel_view = cv
		else:
			target.y += absf(i - mid) * absf(i - mid) * 2.0
		cv.selected = is_sel
		cv.pivot_offset = sz * 0.5
		if not is_sel:
			cv.rotation = deg_to_rad((i - mid) * 2.5)
		if req.get("kind") == "main" and g.can_play(HUMAN, inst):
			cv.highlight = Color(0.4, 1.0, 0.6, 0.9)
		elif req.get("kind") == "main":
			cv.dim = true
		cv.clicked.connect(_on_hand_click)
		cv.long_pressed.connect(func(vv): _set_detail(vv.unit, vv.card if vv.unit == null else null))
		cv.mouse_entered.connect(_on_hover.bind(cv, true))
		cv.mouse_exited.connect(_on_hover.bind(cv, false))
		hand_box.add_child(cv)
		var key := "h%d" % inst.iid
		_view_pos[key] = target
		if old_pos.has(key) and not is_sel and old_pos[key] != target:
			cv.position = old_pos[key]
			cv.create_tween().tween_property(cv, "position", target, _t(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		elif not old_pos.has(key) and _seen_events > 0:
			cv.position = Vector2(w - right_w, h)   # carta pescata: sale dall'angolo del mazzo
			cv.modulate.a = 0.0
			var tw := cv.create_tween()
			tw.tween_property(cv, "position", target, _t(0.3)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(cv, "modulate:a", 1.0, _t(0.2))
		else:
			cv.position = target
	if sel_view != null:
		hand_box.move_child(sel_view, -1)
	# colonna sinistra: dettaglio della carta (scelta, sotto il mouse o toccata) e registro
	_layout_detail(left_w, h)
	hint_lbl.text = tr("Point at or long-press a card to zoom it.")
	hint_lbl.position = Vector2(14, 58)
	hint_lbl.size = Vector2(left_w - 24, 40)
	log_bg.position = Vector2(6, 104)
	log_bg.size = Vector2(left_w - 8, h - 112)
	log_box.position = Vector2(14, 112)
	log_box.size = Vector2(left_w - 24, h - 128)
	log_box.clip_text = true
	var lines: Array = g.log_lines.slice(maxi(0, g.log_lines.size() - 14))
	log_box.text = MVCards.localize("\n".join(lines)).replace("P0 ", tr("You: ")).replace("P1 ", tr("CPU: ")).replace("P0:", tr("You:")).replace("P1:", tr("CPU:")).replace("P0", tr("You")).replace("P1", "CPU")
	# colonna destra: istruzioni e pulsanti, con Fine turno a metà del lato
	banner.position = Vector2(w - right_w, 136)
	banner.size = Vector2(right_w - 8, 28)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.position = Vector2(w - right_w, 166)
	info.size = Vector2(right_w - 8, 150)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_bg.position = Vector2(w - right_w - 6, 100)
	info_bg.size = Vector2(right_w, maxf(320.0, h * 0.5 - 30) - 108)
	banner.position.x += 6
	info.position.x += 6
	banner.size.x -= 12
	info.size.x -= 12
	var nbs := [[name_op, name_bgs[0]], [name_me, name_bgs[1]]]
	for pair in nbs:
		var lbl: Label = pair[0]
		var nbp: Panel = pair[1]
		var tw_ := lbl.get_theme_font("font").get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 20
		nbp.position = Vector2(lbl.position.x + lbl.size.x - tw_ + 8, lbl.position.y - 2)
		nbp.size = Vector2(tw_, 26)
	side.position = Vector2(w - right_w, maxf(320.0, h * 0.5 - 30))
	side.size = Vector2(right_w - 8, h - 120 - maxf(320.0, h * 0.5 - 30))
	_build_side()
	banner.text = MVCards.localize(banner.text)
	info.text = MVCards.localize(info.text)
	_show_events()


## Zoom della carta alla Shadowverse: al passaggio del mouse o al tocco la carta appare grande a sinistra,
## con accanto un pannello scuro che riporta nome, tipo, statistiche attuali, parole chiave spiegate ed effetto
## in caratteri grandi. Non blocca il gioco: sparisce quando il mouse esce o tocchi altrove.
func _layout_detail(_left_w: float, _h: float) -> void:
	if _detail_unit != null and not _views.has(_detail_unit):
		_detail_unit = null
	if _detail_unit == null and _detail_card == null:
		big_ov.visible = false
		return
	_show_big()


func _show_big() -> void:
	for ch in big_ov.get_children():
		ch.queue_free()
	var u = _detail_unit
	var c: Dictionary = u.card() if u != null else _detail_card
	if c.is_empty():
		big_ov.visible = false
		return
	var h := H()
	var ch_ := minf(h - 70, 470.0)
	var cw := ch_ / 1.4
	var pw := 330.0
	var pad := 14.0
	var bg := Panel.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", UIKit.box(Color(0.01, 0.01, 0.04, 0.93), Color(MVCardView.ARCH_COLORS.get(String(c.get("arch", "")), UIKit.ACCENT), 0.9), 18, 3))
	bg.size = Vector2(cw + pw + pad * 3, ch_ + pad * 2)
	big_ov.add_child(bg)
	var big: MVCardView = MVCardView.new().setup_unit(g, u, Vector2(cw, ch_)) if u != null else MVCardView.new().setup_card(c, Vector2(cw, ch_))
	big.interactive = false
	big.position = Vector2(pad, pad)
	big_ov.add_child(big)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.position = Vector2(cw + pad * 2, pad + 4)
	vb.size = Vector2(pw, ch_ - 8)
	big_ov.add_child(vb)
	var ac: Color = MVCardView.ARCH_COLORS.get(String(c.get("arch", "")), UIKit.ACCENT)
	var nm := UIKit.label(MVCards.name(c), 25, Color.WHITE)
	nm.add_theme_font_override("font", UIKit.font("display"))
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(pw, 0)
	vb.add_child(nm)
	var tline := ""
	if u != null and u.is_leader:
		tline = "LEADER · " + MVCards.term(String(MVCards.ARCH_NAME.get(String(c["arch"]), "")))
	else:
		tline = tr(String(MVCards.TYPE_NAME.get(String(c.get("type", "")), "")))
		if c.get("type") == "TC":
			tline += " · " + MVCards.term(String(c.get("timing", "MAIN")))
		tline += " · " + MVCards.term(String(MVCards.ARCH_NAME.get(String(c.get("arch", "")), ""))) + " · " + tr("Cost %d") % int(c.get("cost", 0))
	vb.add_child(UIKit.label(tline, 17, ac.lightened(0.45)))
	# statistiche attuali (in campo contano i potenziamenti)
	var stats := ""
	if u != null and u.is_leader:
		stats = tr("ATK %d · Seals %d/%d") % [u.base_atk(), u.seals, int(c.get("seals", 5))]
	elif c.get("type") == "CH":
		var a := g.atk(u) if u != null else int(c["atk"])
		var d := g.defense(u) if u != null else int(c["def"])
		stats = "ATK %d · DEF %d" % [a, d]
		if u != null and (a != int(c["atk"]) or d != int(c["def"])):
			stats += "   " + tr("(printed %d/%d)") % [int(c["atk"]), int(c["def"])]
	if stats != "":
		var sl := UIKit.label(stats, 21, UIKit.GOLD)
		sl.add_theme_font_override("font", UIKit.font("bold"))
		vb.add_child(sl)
	# parole chiave con spiegazione
	var kws: Array = c.get("keywords", []).duplicate()
	if int(c.get("block", -1)) > 0:
		kws.append("BLOCK")
	for kw in kws:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UIKit.box(Color(ac.darkened(0.75), 0.95), Color(ac, 0.7), 8, 1))
		var kl := UIKit.label("%s — %s" % [MVCards.term(String(kw)), tr("KW_" + String(kw))], 17, Color(1, 0.95, 0.8))
		kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		kl.custom_minimum_size = Vector2(pw - 16, 0)
		box.add_child(kl)
		vb.add_child(box)
	# effetto
	var txt := MVCards.text(c)
	if txt != "":
		var eb := PanelContainer.new()
		eb.add_theme_stylebox_override("panel", UIKit.box(Color(0.0, 0.0, 0.0, 0.6), Color(1, 1, 1, 0.12), 8, 1))
		var el := UIKit.label(txt, 20, Color.WHITE)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.custom_minimum_size = Vector2(pw - 16, 0)
		eb.add_child(el)
		vb.add_child(eb)
	if u != null and not u.is_leader and u.equip != null:
		vb.add_child(UIKit.label(tr("Equipped: %s") % MVCards.name(u.equip.card), 17, UIKit.GOLD))
	if u != null and not u.ready:
		vb.add_child(UIKit.label(tr("EXHAUSTED"), 17, Color(1, 0.65, 0.55)))
	big_ov.position = Vector2(10, (h - bg.size.y) * 0.5)
	if not big_ov.visible:
		big_ov.visible = true
		big_ov.modulate.a = 0.0
		big_ov.create_tween().tween_property(big_ov, "modulate:a", 1.0, 0.1)
	move_child(big_ov, -1)


func _hide_big() -> void:
	_detail_unit = null
	_detail_card = null
	big_ov.visible = false


## Durata di un'animazione secondo la velocità scelta nelle Impostazioni.
func _t(secs: float) -> float:
	return secs / maxf(0.25, UIKit.profile().anim_speed())


## Mette una carta sul tavolo: se c'era già scivola dalla posizione di prima, se è nuova entra con un piccolo salto.
func _place(v: MVCardView, u, pos: Vector2, old_pos: Dictionary, side_dir: int) -> void:
	board.add_child(v)
	_views[u] = v
	_view_pos[u] = pos
	v.pivot_offset = v.size * 0.5
	v.mouse_entered.connect(_on_hover.bind(v, true))
	v.mouse_exited.connect(_on_hover.bind(v, false))
	if old_pos.has(u):
		v.position = old_pos[u]
		if old_pos[u] != pos:
			v.create_tween().tween_property(v, "position", pos, _t(0.22)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		v.position = pos
		if _seen_events > 0 and not u.is_leader:
			v.scale = Vector2(1.35, 1.35)
			v.modulate.a = 0.0
			v.position = pos + Vector2(0, 40 * side_dir)
			var tw := v.create_tween()
			tw.tween_property(v, "position", pos, _t(0.28)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(v, "scale", Vector2.ONE, _t(0.28)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(v, "modulate:a", 1.0, _t(0.15))
			_burst(pos + v.size * 0.5, MVCardView.ARCH_COLORS.get(String(u.card()["arch"]), UIKit.ACCENT), 18, 0.12)


func _unit_view(u, sz: Vector2) -> MVCardView:
	var v := MVCardView.new().setup_unit(g, u, sz)
	var k := String(req.get("kind", ""))
	if u == sel_attacker:
		v.selected = true
	if k == "main" and u.controller == HUMAN and sel_card == null and sel_attacker == null and not g.attack_targets(HUMAN, u).is_empty():
		v.highlight = Color(1.0, 0.85, 0.3, 0.9)
	if sel_attacker != null and u in g.attack_targets(HUMAN, sel_attacker):
		var need: int = u.base_atk() if u.is_leader else g.defense(u)
		# red: the attack succeeds; orange: it can be declared but would fail
		v.highlight = Color(1.0, 0.3, 0.3, 1.0) if g.atk(sel_attacker) >= need else Color(1.0, 0.65, 0.2, 0.7)
	if sel_card != null and _card_targets(sel_card).has(u):
		v.highlight = Color(0.4, 0.9, 1.0, 1.0)
		v.selected = u in picked
	if k in ["targets", "redirect"] and u in req.get("options", []):
		v.highlight = Color(0.4, 0.9, 1.0, 1.0)
		v.selected = u in picked
	v.clicked.connect(_on_unit_click)
	v.long_pressed.connect(func(vv): _set_detail(vv.unit, vv.card if vv.unit == null else null))
	return v


func _card_targets(inst) -> Array:
	if inst.card["type"] == "EQ":
		return g.players[HUMAN].field
	if inst.card["type"] == "TC":
		return g.technique_options(HUMAN, inst.card)
	return []


# ------------------------------------------------------------------ side panel (buttons for the current decision)

func _btn(text: String, cb: Callable, gold := false) -> Button:
	text = MVCards.localize(text)
	var b := UIKit.button(text, cb, Vector2(196, 50), 14 if text.length() > 20 else 17)
	b.clip_text = true
	b.custom_minimum_size = Vector2(196, 58 if gold else 48)
	if gold:
		b.add_theme_stylebox_override("normal", UIKit.box(Color(0.35, 0.22, 0.05), UIKit.GOLD, 12, 3))
		b.add_theme_stylebox_override("hover", UIKit.box(Color(0.5, 0.32, 0.08), UIKit.GOLD.lightened(0.3), 12, 3))
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(st, Color(1, 0.97, 0.88))   # pulsante principale: testo pieno, non attenuato
	side.add_child(b)
	return b


func _build_side() -> void:
	for ch in side.get_children():
		ch.queue_free()
	var k := String(req.get("kind", ""))
	banner.text = ""
	info.text = ""
	if g.result.size() > 0:
		return
	if k == "":
		banner.text = tr("CPU turn") if g.active == CPU else ""
		if g.combat != null:
			info.text = _combat_text(g.combat)
		return
	match k:
		"mulligan":
			banner.text = tr("Opening hand")
			info.text = tr("Keep these 5 cards, or shuffle them all back and draw 5 new ones (once, no penalty).")
			_btn(tr("Keep hand"), func(): _answer(false), true)
			_btn(tr("Mulligan"), func(): _answer(true))
		"dp":
			banner.text = tr("DEVELOP · turn %d") % g.turn
			info.text = tr("Convert your 2 Development Points. Unused Energy stays for the next turns.")
			_btn(tr("2 Energy"), func(): _answer("2E"), true)
			_btn(tr("1 Energy + 1 Draw"), func(): _answer("1E1D"))
			_btn(tr("2 Draw"), func(): _answer("2D"))
		"main":
			banner.text = tr("YOUR MAIN PHASE")
			if sel_card != null:
				var t := String(sel_card.card["type"])
				var direct := t == "CH" or (t == "TC" and g.technique_max_targets(sel_card.card) == 0)
				if direct:
					info.text = tr("%s costs %d Energy. Tap it again or press Play.") % [sel_card.card["name"], int(sel_card.card["cost"])]
					_btn(tr("Play"), _play_selected, true)
				else:
					info.text = (tr("Tap one of your Characters to equip %s.") if t == "EQ" else tr("Choose the targets for %s.")) % sel_card.card["name"]
				if t == "TC" and not direct:
					var nmax := g.technique_max_targets(sel_card.card)
					_btn(tr("Use (%d/%d)") % [picked.size(), nmax], _confirm_technique, true).disabled = picked.is_empty()
				_btn(tr("Cancel"), _clear_sel)
			elif sel_attacker != null:
				info.text = tr("Tap a target to attack with %s. Red: it hits. Orange: too strong.") % sel_attacker.name()
				_btn(tr("Cancel"), _clear_sel)
			else:
				info.text = tr("Tap a green card to look at it, tap again to play it. Gold outline: it can attack.") if g.turn > MVGame.NO_ATTACK_GLOBAL_TURNS else tr("Tap a green card to play it. No attacks in the first two turns.")
				var eb := _btn(tr("End turn"), func(): _answer({"type": "end"}), true)
				eb.custom_minimum_size = Vector2(196, 76)
				eb.add_theme_font_size_override("font_size", 23)
				eb.pivot_offset = Vector2(98, 38)
				var nothing_left := true
				for inst in g.players[HUMAN].hand:
					if g.can_play(HUMAN, inst):
						nothing_left = false
				for uu in g.players[HUMAN].field + [g.players[HUMAN].leader]:
					if not g.attack_targets(HUMAN, uu).is_empty():
						nothing_left = false
				if nothing_left:
					# niente altro da fare: il pulsante pulsa per invitarti a passare il turno
					var tw := eb.create_tween().set_loops()
					tw.tween_property(eb, "scale", Vector2(1.05, 1.05), 0.5).set_trans(Tween.TRANS_SINE)
					tw.tween_property(eb, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
		"targets":
			banner.text = _key_title(String(req.get("key", "")))
			info.text = tr("Choose up to %d (tap to select).") % int(req["n"])
			_btn(tr("Confirm (%d)") % picked.size(), func(): _answer(picked.duplicate()), true)
			_btn(tr("Skip"), func(): _answer([]))
		"redirect":
			banner.text = MVCards.term(String(req.get("source", "REDIRECT")))
			info.text = tr("Redirect the attack on %s? Tap a new target.") % req["target"].name() if g.combat != null else tr("Change the target from %s? Tap a new target.") % req["target"].name()
			if not req.get("forced", false):
				_btn(tr("Don't change"), func(): _answer(null))
		"defend":
			var c = req["combat"]
			banner.text = tr("YOU ARE ATTACKED")
			info.text = _combat_text(c)
			var seen := {}
			for o in req["options"]:
				var oo = o
				if seen.has(o[1].cid()):
					continue
				seen[o[1].cid()] = true
				var label := "%s %s (%d E)" % [(tr("BLOCK %d ·") % int(o[1].card["block"])) if o[0] == "BLOCK" else tr("REACTION ·"), o[1].card["name"], int(o[1].card["cost"])]
				_btn(label, func(): _answer(oo))
			_btn(tr("Pass"), func(): _answer(null), true)
		"order_top":
			banner.text = "ECHO THIEF"
			info.text = tr("Choose the card to keep on top; the other goes to the bottom.")
			for cdx in req["cards"]:
				var cc = cdx
				_btn(tr("Top: ") + String(cc.card["name"]), func(): _answer(cc))
		"bottom_top":
			banner.text = tr("Top card of your deck")
			info.text = tr("%s: keep it on top or put it on the bottom?") % req["card"].card["name"]
			_btn(tr("Keep on top"), func(): _answer(false), true)
			_btn(tr("To the bottom"), func(): _answer(true))
		"yes_no":
			banner.text = "VEIL OF THE UNSEEN"
			info.text = tr("%s would be destroyed. Return it to your hand instead?") % req["unit"].name()
			_btn(tr("Yes, to hand"), func(): _answer(true), true)
			_btn("No", func(): _answer(false))


func _key_title(key: String) -> String:
	return {"buff_atk": tr("+1 ATK to another Character"), "warpath": tr("WARPATH CAPTAIN: +1 ATK until end of turn"),
		"exhaust": tr("Exhaust an opposing Character"), "bounce": tr("Return a Character to hand"),
		"debuff_atk": tr("DISRUPT: -1 ATK to an opposing Character")}.get(key, tr("Choose"))


func _combat_text(c) -> String:
	var a = c.attacker
	var t = c.target
	var s := tr("%s (ATK %d) attacks %s") % [a.name(), g.atk(a, c), t.name()]
	if t.is_leader:
		s += tr(" (Leader ATK %d)") % t.base_atk()
	else:
		s += tr(" (DEF %d)") % g.defense(t, c)
	return s


# ------------------------------------------------------------------ input

func _on_request(r: Dictionary) -> void:
	req = r
	picked = []
	sel_card = null
	sel_attacker = null
	_dirty = true
	if r["kind"] in ["main", "dp"]:
		UIKit.sfx("click")


func _answer(v) -> void:
	req = {}
	sel_card = null
	sel_attacker = null
	picked = []
	_dirty = true
	human.answer(v)


func _clear_sel() -> void:
	sel_card = null
	sel_attacker = null
	picked = []
	_dirty = true


func _on_hand_click(v: MVCardView) -> void:
	if req.get("kind") != "main":
		_set_detail(null, v.card)
		return
	var inst = v.inst
	if not g.can_play(HUMAN, inst):
		_set_detail(null, v.card)
		return
	# primo tocco: la carta sale e si ingrandisce (testo leggibile, costo acceso sulle gemme);
	# secondo tocco o «Gioca»: la carta si gioca. Equipaggiamenti e Tecniche con bersagli: si sceglie il bersaglio.
	if inst == sel_card:
		_play_selected()
		return
	sel_card = inst
	sel_attacker = null
	picked = []
	_hide_preview()
	if String(inst.card["type"]) == "CH" or (String(inst.card["type"]) == "TC" and g.technique_max_targets(inst.card) == 0):
		_set_detail(null, inst.card)
	else:
		_hide_big()
	UIKit.sfx("click")
	_dirty = true


func _play_selected() -> void:
	if sel_card == null:
		return
	var inst = sel_card
	match String(inst.card["type"]):
		"CH":
			_answer({"type": "play", "card": inst})
		"TC":
			if g.technique_max_targets(inst.card) == 0:
				_answer({"type": "technique", "card": inst, "targets": []})


func _confirm_technique() -> void:
	if sel_card != null and not picked.is_empty():
		_answer({"type": "technique", "card": sel_card, "targets": picked.duplicate()})


func _on_unit_click(v: MVCardView) -> void:
	var u = v.unit
	var k := String(req.get("kind", ""))
	if k == "targets" and u in req.get("options", []):
		if u in picked:
			picked.erase(u)
		elif picked.size() < int(req["n"]):
			picked.append(u)
		_dirty = true
		return
	if k == "redirect" and u in req.get("options", []):
		_answer(u)
		return
	if k != "main":
		_set_detail(v.unit, null)
		return
	if sel_card != null:
		if sel_card.card["type"] == "EQ" and u in g.players[HUMAN].field:
			_answer({"type": "equip", "card": sel_card, "unit": u})
		elif sel_card.card["type"] == "TC" and u in _card_targets(sel_card):
			if u in picked:
				picked.erase(u)
			elif picked.size() < g.technique_max_targets(sel_card.card):
				picked.append(u)
			if picked.size() == g.technique_max_targets(sel_card.card) and g.technique_max_targets(sel_card.card) == 1:
				_confirm_technique()
			else:
				_dirty = true
		return
	if sel_attacker != null:
		if u in g.attack_targets(HUMAN, sel_attacker):
			_answer({"type": "attack", "attacker": sel_attacker, "target": u})
			return
		if u == sel_attacker:
			_clear_sel()
			return
	if u.controller == HUMAN and not g.attack_targets(HUMAN, u).is_empty():
		sel_attacker = u
		_dirty = true
		return
	_set_detail(v.unit, null)


func _unhandled_input(e: InputEvent) -> void:
	if big_ov.visible and ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)):
		_hide_big()
	if zoom.visible and ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)):
		zoom.visible = false


func _show_zoom(v: MVCardView) -> void:
	for ch in zoom.get_children():
		ch.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.7)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.gui_input.connect(func(e): if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed: zoom.visible = false)
	zoom.add_child(bg)
	var hz := minf(H() - 60, 560)
	var big: MVCardView
	if v.unit != null:
		big = MVCardView.new().setup_unit(g, v.unit, Vector2(hz / 1.4, hz))
	else:
		big = MVCardView.new().setup_card(v.card, Vector2(hz / 1.4, hz))
	big.interactive = false
	big.position = Vector2(W() * 0.5 - hz / 2.8, 30)
	zoom.add_child(big)
	if v.unit != null and v.unit.is_leader:
		var t := UIKit.label(MVCards.text(v.unit.card()), 18, UIKit.TEXT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.position = Vector2(W() * 0.5 + hz / 2.8 + 20, 60)
		t.size = Vector2(minf(420, W() * 0.5 - hz / 2.8 - 40), 300)
		zoom.add_child(t)
	zoom.visible = true


# ------------------------------------------------------------------ feedback

func _show_events() -> void:
	_anim_delay = 0.0
	while _seen_events < g.events.size():
		var e: Dictionary = g.events[_seen_events]
		_seen_events += 1
		match String(e["t"]):
			"attack":
				_anim_attack(e["attacker"], e["target"])
			"turn":
				if e["p"] == HUMAN:
					_splash(tr("YOUR TURN"), UIKit.GOLD)
			"technique", "equip":
				if e["p"] == CPU:
					_show_played(e["card"].card)
			"exhaust", "bounce", "mod":
				_pulse(e["unit"], Color(0.6, 0.85, 1.0))
			"seal":
				_anim_seal(e["p"])
				_toast((tr("Seal broken! CPU has %d left") if e["p"] == CPU else tr("Seal broken! You have %d left")) % e["left"], UIKit.GOLD)
				UIKit.sfx("hit")
			"destroy":
				_anim_destroy(e["unit"])
				_toast(tr("%s destroyed") % e["unit"].name(), UIKit.DANGER)
			"counter":
				_anim_attack(g.players[e["p"]].leader, e["unit"])
				_toast(tr("Leader counterattack!"), UIKit.DANGER)
			"strike_back":
				_toast(tr("%s strikes back") % e["unit"].name(), Color(1, 0.6, 0.4))
			"redirect":
				_toast(tr("%s: attack redirected") % e["source"], UIKit.ACCENT)
			"reaction":
				if e["p"] == CPU:
					_show_played(e["card"].card)
				_toast("%s: %s" % ["CPU" if e["p"] == CPU else tr("You"), e["card"].card["name"]], UIKit.ACCENT)
			"negate":
				_toast(tr("MIRROR WRAITH negates the effect"), UIKit.ACCENT)
			"prevent":
				_toast(tr("SOVEREIGN BULWARK prevents the destruction"), UIKit.ACCENT)
			"deckout":
				_toast(tr("%s cannot draw: Deck-Out") % ("CPU" if e["p"] == CPU else tr("You")), UIKit.DANGER)
			"develop":
				if e["p"] == CPU:
					_toast(tr("CPU develops: ") + {"2E": tr("2 Energy"), "1E1D": tr("1 Energy + 1 Draw"), "2D": tr("2 Draw")}[e["choice"]], UIKit.MUTED)


var _toast_y := 0.0
var _toasts: Array = []
var _band_y := 260.0


func _toast(text: String, col: Color) -> void:
	text = MVCards.localize(text)
	# messaggio su una pastiglia scura al centro della fascia tra i due campi: si legge anche sopra le carte
	var l := UIKit.label(text, 21, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", UIKit.font("bold"))
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UIKit.box(Color(0.02, 0.02, 0.06, 0.88), Color(col, 0.8), 16, 2))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(l)
	# i messaggi ancora visibili salgono di una riga: non si sovrappongono mai
	_toasts = _toasts.filter(func(t): return is_instance_valid(t))
	for old in _toasts:
		old.create_tween().tween_property(old, "position:y", old.position.y - 38, _t(0.15))
	fx.add_child(pill)
	_toasts.append(pill)
	var tw_ := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 36
	pill.size = Vector2(tw_, 34)
	pill.position = Vector2(214 + (W() - 214 - 206) * 0.5 - tw_ * 0.5, _band_y)
	pill.modulate.a = 0.0
	var tw := pill.create_tween()
	tw.tween_property(pill, "modulate:a", 1.0, _t(0.12))
	tw.tween_interval(_t(1.6))
	tw.tween_property(pill, "modulate:a", 0.0, _t(0.35))
	tw.tween_callback(pill.queue_free)


# ------------------------------------------------------------------ animazioni

func _pos_of(u):
	return _view_pos.get(u, _prev_pos.get(u))


## L'attaccante scatta verso il bersaglio e torna; il bersaglio lampeggia e trema.
func _anim_attack(a, t) -> void:
	var va: MVCardView = _views.get(a)
	var pa = _pos_of(a)
	var pt = _pos_of(t)
	if pa == null or pt == null:
		return
	var d := _anim_delay
	_anim_delay += _t(0.32)
	var sz: Vector2 = va.size if va != null else Vector2(100, 140)
	var vt: MVCardView = _views.get(t)
	var tsz: Vector2 = vt.size if vt != null else sz
	if va != null and is_instance_valid(va):
		var hit: Vector2 = (pa as Vector2).lerp(pt as Vector2 + (tsz - sz) * 0.5, 0.72)
		va.z_index = 5
		var tw := va.create_tween()
		tw.tween_interval(d)
		tw.tween_property(va, "position", (pa as Vector2) + ((pa as Vector2) - hit).normalized() * 10.0, _t(0.08))
		tw.tween_property(va, "position", hit, _t(0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): UIKit.sfx("hit"))
		tw.tween_property(va, "position", pa, _t(0.22)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): if is_instance_valid(va): va.z_index = 0)
	var impact: Vector2 = (pt as Vector2) + tsz * 0.5
	get_tree().create_timer(d + _t(0.2)).timeout.connect(func():
		_flash(Rect2(pt, tsz), Color(1, 1, 1, 0.75))
		_burst(impact, Color(1.0, 0.75, 0.4), 22, 0.0)
		if vt != null and is_instance_valid(vt):
			var sh := vt.create_tween()
			for i in 4:
				sh.tween_property(vt, "position", (pt as Vector2) + Vector2(6 if i % 2 == 0 else -6, 0), 0.03)
			sh.tween_property(vt, "position", pt, 0.03))


## La carta distrutta si spezza: un fantasma nella vecchia posizione diventa rosso, si gira e svanisce.
func _anim_destroy(u) -> void:
	var p = _pos_of(u)
	if p == null:
		return
	var sz := Vector2(clampf((W() - 274) / 5.8, 90, 128), 0)
	sz.y = sz.x * 1.4
	var ghost := MVCardView.new().setup_card(u.card(), sz)
	ghost.interactive = false
	ghost.position = p
	ghost.pivot_offset = sz * 0.5
	fx.add_child(ghost)
	var d := _anim_delay + _t(0.18)
	var col: Color = MVCardView.ARCH_COLORS.get(String(u.card()["arch"]), UIKit.DANGER)
	var tw := ghost.create_tween()
	tw.tween_interval(d)
	tw.tween_property(ghost, "modulate", Color(1.0, 0.35, 0.3, 1.0), _t(0.1))
	tw.tween_callback(func(): _burst((p as Vector2) + sz * 0.5, col, 40, 0.0))
	tw.tween_property(ghost, "scale", Vector2(1.12, 1.12), _t(0.08))
	tw.tween_property(ghost, "scale", Vector2(0.2, 0.2), _t(0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ghost, "rotation", deg_to_rad(randf_range(-40, 40)), _t(0.3))
	tw.parallel().tween_property(ghost, "modulate:a", 0.0, _t(0.3))
	tw.tween_callback(ghost.queue_free)


## Scritta grande al centro (inizio del tuo turno), come in Hearthstone e Shadowverse.
func _splash(text: String, col: Color) -> void:
	var l := UIKit.label(text, 64, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", UIKit.font("display"))
	l.add_theme_constant_override("outline_size", 12)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.95))
	var band := ColorRect.new()
	band.color = Color(0, 0, 0, 0.55)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size = Vector2(W(), 110)
	band.position = Vector2(0, H() * 0.5 - 55)
	fx.add_child(band)
	l.size = Vector2(W(), 90)
	l.position = Vector2(0, H() * 0.5 - 45)
	l.pivot_offset = l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.add_child(l)
	l.scale = Vector2(1.4, 1.4)
	l.modulate.a = 0.0
	band.modulate.a = 0.0
	var tw := l.create_tween()
	tw.tween_interval(_anim_delay)
	tw.tween_property(l, "scale", Vector2.ONE, _t(0.25)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 1.0, _t(0.15))
	tw.parallel().tween_property(band, "modulate:a", 1.0, _t(0.15))
	tw.tween_interval(_t(0.7))
	tw.tween_property(l, "modulate:a", 0.0, _t(0.3))
	tw.parallel().tween_property(band, "modulate:a", 0.0, _t(0.3))
	tw.tween_callback(l.queue_free)
	tw.tween_callback(band.queue_free)


## Sigillo spezzato: lampo dorato e scintille sul Leader.
func _anim_seal(p: int) -> void:
	var l = g.players[p].leader
	var pos = _pos_of(l)
	var v: MVCardView = _views.get(l)
	if pos == null or v == null:
		return
	var d := _anim_delay + _t(0.2)
	var sz := v.size   # la vista può sparire al prossimo refresh: si tiene solo la misura
	get_tree().create_timer(d).timeout.connect(func():
		_flash(Rect2(pos, sz), Color(1.0, 0.85, 0.3, 0.8))
		_burst((pos as Vector2) + sz * 0.5, UIKit.GOLD, 46, 0.0))


## Breve alone su una carta (effetto applicato, Esausto, rimbalzo).
func _pulse(u, col: Color) -> void:
	var pos = _pos_of(u)
	var v: MVCardView = _views.get(u)
	if pos == null or v == null:
		return
	var sz := v.size
	get_tree().create_timer(_anim_delay + 0.05).timeout.connect(func(): _flash(Rect2(pos, sz), Color(col, 0.45)))


func _flash(r: Rect2, col: Color) -> void:
	var f := Panel.new()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_stylebox_override("panel", UIKit.box(col, Color(col, 1.0), 12, 3))
	f.position = r.position
	f.size = r.size
	fx.add_child(f)
	var tw := f.create_tween()
	tw.tween_property(f, "modulate:a", 0.0, _t(0.35))
	tw.tween_callback(f.queue_free)


## Scintille (CPUParticles2D: funzionano anche con il renderer di compatibilità del telefono).
func _burst(at: Vector2, col: Color, amount: int, delay: float) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.55
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 260.0
	p.gravity = Vector2(0, 260)
	p.scale_amount_min = 2.5
	p.scale_amount_max = 5.0
	p.color = col.lightened(0.25)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = grad
	p.emitting = false
	fx.add_child(p)
	get_tree().create_timer(delay + 0.01).timeout.connect(func(): if is_instance_valid(p): p.emitting = true)
	get_tree().create_timer(delay + 1.2).timeout.connect(func(): if is_instance_valid(p): p.queue_free())


## Carta giocata dalla CPU (Tecnica, Equipaggiamento, REACTION): appare grande al centro per un attimo,
## così si capisce cosa è successo senza leggere il registro.
func _show_played(c: Dictionary) -> void:
	var hz := minf(H() * 0.5, 330.0)
	var big := MVCardView.new().setup_card(c, Vector2(hz / 1.4, hz))
	big.interactive = false
	big.pivot_offset = big.size * 0.5
	big.position = Vector2((W() - 274) * 0.5 - hz / 2.8, H() * 0.5 - hz * 0.5 - 30)
	big.scale = Vector2(0.6, 0.6)
	big.modulate.a = 0.0
	fx.add_child(big)
	var tw := big.create_tween()
	tw.tween_interval(_anim_delay)
	tw.tween_property(big, "scale", Vector2.ONE, _t(0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(big, "modulate:a", 1.0, _t(0.15))
	tw.tween_interval(_t(1.1))
	tw.tween_property(big, "modulate:a", 0.0, _t(0.25))
	tw.tween_callback(big.queue_free)
	_anim_delay += _t(0.4)


# ------------------------------------------------------------------ anteprima al passaggio del mouse

func _set_detail(u, c) -> void:
	_detail_unit = u
	_detail_card = c
	_show_big()


func _on_hover(v: MVCardView, entered: bool) -> void:
	if entered:
		_hover_view = v
		if v.inst != null:
			_hover_inst = v.inst
			hud_me.preview_cost = int(v.inst.card["cost"]) if sel_card == null and req.get("kind") == "main" else hud_me.preview_cost
			hud_me.queue_redraw()
		if DisplayServer.is_touchscreen_available():
			return   # sul telefono c'è la pressione lunga
		_set_detail(v.unit, v.card if v.unit == null else null)   # col mouse: dettaglio a sinistra, come in Shadowverse
	elif _hover_view == v:
		_hover_view = null
		if _hover_inst == v.inst:
			_hover_inst = null
			if sel_card == null:
				hud_me.preview_cost = -1
		_hide_preview()
		if not DisplayServer.is_touchscreen_available():
			_hide_big()


func _show_preview(v: MVCardView) -> void:
	if v.inst != null and v.inst == sel_card:
		return   # è già grande
	for ch in preview.get_children():
		ch.queue_free()
	var hz := minf(H() * 0.62, 400.0)
	var big: MVCardView
	if v.unit != null:
		big = MVCardView.new().setup_unit(g, v.unit, Vector2(hz / 1.4, hz))
	else:
		big = MVCardView.new().setup_card(v.card, Vector2(hz / 1.4, hz))
	big.interactive = false
	preview.add_child(big)
	var r := v.get_global_rect()
	var x := r.end.x + 12
	if x + hz / 1.4 > W() - 262:
		x = r.position.x - hz / 1.4 - 12
	var y := clampf(r.get_center().y - hz * 0.5, 8, H() - hz - 8)
	preview.position = Vector2(maxf(4, x), y)
	preview.visible = true
	preview.modulate.a = 0.0
	preview.create_tween().tween_property(preview, "modulate:a", 1.0, 0.12)
	if v.unit != null and v.unit.is_leader:
		var t := UIKit.label(MVCards.text(v.unit.card()), 17, UIKit.TEXT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_theme_constant_override("outline_size", 5)
		t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		t.position = Vector2(0, hz + 6)
		t.size = Vector2(hz / 1.4, 120)
		preview.add_child(t)


func _hide_preview() -> void:
	preview.visible = false


# ------------------------------------------------------------------ end

func _confirm_quit() -> void:
	if results_shown:
		UIKit.go(get_tree(), "menu")
		return
	UIKit.profile().pd.abandon_match(String(my_deck["leader"]))
	UIKit.go(get_tree(), "menu")


func _on_over(result: Dictionary) -> void:
	_dirty = true
	if results_shown:
		return
	results_shown = true
	var res := "draw"
	if result.has("win"):
		res = "win" if int(result["win"]) == HUMAN else "loss"
	var rew = UIKit.profile().pd.finish_match(res, difficulty, String(my_deck["leader"]))
	UIKit.sfx("win" if res == "win" else "lose")
	var ov := ColorRect.new()
	ov.color = Color(0.01, 0.01, 0.05, 0.0)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	ov.create_tween().tween_property(ov, "color:a", 0.85, 0.4)
	var vb := VBoxContainer.new()
	vb.position = Vector2(W() * 0.5 - 260, 60)
	vb.custom_minimum_size = Vector2(520, 0)
	ov.add_child(vb)
	var tl := UIKit.title({"win": tr("VICTORY"), "loss": tr("DEFEAT"), "draw": tr("DRAW")}[res], 72)
	tl.add_theme_color_override("font_color", UIKit.GOLD if res == "win" else (Color(1, 0.45, 0.4) if res == "loss" else UIKit.ACCENT))
	vb.add_child(tl)
	vb.add_child(UIKit.label(tr("Credits: +%d%s") % [rew["credits"], (tr("   First win bonus: +%d") % rew["bonus"]) if rew["bonus"] > 0 else ""], 26, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var secs := (Time.get_ticks_msec() - start_msec) / 1000
	var st := tr("Time %d:%02d · Turns %d\nSeals broken %d · Characters destroyed %d · Blocks %d · Redirects %d") % [secs / 60, secs % 60, g.turn,
		g.stats["seals_broken"], g.stats["destroyed"], g.stats["blocks"], g.stats["redirects"]]
	vb.add_child(UIKit.label(st, 17, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(UIKit.button(tr("Play again"), func(): get_tree().reload_current_scene(), Vector2(180, 60)))
	hb.add_child(UIKit.button("Menu", func(): UIKit.go(get_tree(), "menu"), Vector2(180, 60)))
	vb.add_child(hb)
