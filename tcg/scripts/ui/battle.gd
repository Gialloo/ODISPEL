extends Control
## Arena di combattimento. Mostra lo stato del motore, anima gli eventi in sequenza e
## traduce tocchi e clic in azioni del motore. La CPU usa la stessa API del giocatore.

const HUMAN := 0
const CPU := 1
const UNIT_SIZE := Vector2(128, 168)
const LEADER_SIZE := Vector2(150, 140)
const HAND_SIZE := Vector2(140, 196)   # più grandi: il testo in mano si legge (richiesta dell'autore, 9/12/2026)
const ZOOM_SIZE := Vector2(214, 300)
const HAND_PEEK := 200.0               # la carta in mano si vede tutta, statistiche comprese

var eng: RulesEngine
var ai: AIPlayer
var difficulty := "normal"
var my_deck := {}
var opp_deck := {}

var board: Control
var table: TableView
var hand_layer: Control
var fx: Control
var ui: Control
var zoom: CardView
var zoom_holder: Control
var prompt_label: Label
var prompt_title: Label
var zoom_hint: Label
var hover_hand := -1
var prompt_buttons: HBoxContainer
var end_btn: Button
var tech_btn: Button
var energy_me: Label
var energy_opp: Label
var info_me: Label
var info_opp: Label
var log_box: VBoxContainer
var opp_hand_box: Control
var overlay: Control

var unit_views := {}       # uid -> UnitView
var hand_views: Array = []
var known_hand := {}       # uid -> true, per animare le carte nuove

var animating := false
var ai_wait := 0.0
var sel_hand := -1
var sel_attacker := -1
var target_mode := ""      # play, technique, attack
var target_list: Array = []
var block_sel: Array = []
var discard_sel: Array = []
var mull_sel: Array = []
var block_fx: Array = []
var last_prompt_key := ""
var last_banner_key := ""
var hand_order: Array = []   # ordine della mano scelto dal giocatore (solo visivo, le regole non cambiano)
var drag := {}               # trascinamento in corso: carta dalla mano o combattente che attacca
var drag_line: Line2D
var drag_tip: Label
var results_shown := false
var pending_tech_mode := 0
var start_msec := 0


func _ready() -> void:
	theme = UIKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	UIKit.background(self, Color(0.45, 0.35, 1.0), false)
	var cfg: Dictionary = UIKit.profile().match_config if UIKit.profile().match_config != null else {}
	difficulty = cfg.get("difficulty", UIKit.profile().settings().get("default_difficulty", "normal"))
	my_deck = cfg.get("deck", DeckValidator.starter_deck("starter_razor"))
	opp_deck = cfg.get("opponent", _random_opponent())
	eng = RulesEngine.new()
	eng.setup(my_deck["leader"], DeckValidator.to_list(my_deck), opp_deck["leader"], DeckValidator.to_list(opp_deck))
	ai = AIPlayer.new(CPU, difficulty)
	UIKit.profile().pd.begin_match()
	start_msec = Time.get_ticks_msec()
	_build_ui()
	eng.state.events.clear()
	refresh()
	resized.connect(_on_resized)


func _random_opponent() -> Dictionary:
	var ids: Array = []
	for st in CardDB.starters:
		if st["leader"] != my_deck.get("leader", ""):
			ids.append(st["id"])
	if ids.is_empty():
		ids = ["starter_razor"]
	return DeckValidator.starter_deck(ids[randi() % ids.size()])


func _on_resized() -> void:
	if eng != null:
		refresh()


func W() -> float:
	return size.x


func H() -> float:
	return size.y


func d(t: float) -> float:
	return t / maxf(0.25, UIKit.profile().anim_speed())


# ------------------------------------------------------------------ costruzione

func _build_ui() -> void:
	board = Control.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(board)
	# tavolo di gioco (tappeto, slot, piedistalli): sotto a tutte le carte
	table = TableView.new()
	board.add_child(table)
	# linea centrale dell'arena (ora la disegna il tappeto; resta come riferimento invisibile)
	var mid := ColorRect.new()
	mid.name = "Mid"
	mid.visible = false
	mid.color = Color(0.5, 0.6, 1.0, 0.25)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(mid)
	hand_layer = Control.new()
	hand_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	hand_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	fx = Control.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx)
	# anteprima ingrandita
	zoom_holder = Control.new()
	zoom_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(zoom_holder)
	zoom_hint = UIKit.label("", 15, Color(0.82, 0.86, 0.98))
	zoom_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	zoom_hint.custom_minimum_size = Vector2(ZOOM_SIZE.x, 0)
	zoom_hint.size = Vector2(ZOOM_SIZE.x, 0)
	ui.add_child(zoom_hint)
	_zoom_placeholder()
	# menu
	var menu := UIKit.button("Menu", _open_pause, Vector2(110, 46), 18)
	menu.position = Vector2(12, 10)
	ui.add_child(menu)
	energy_opp = UIKit.label("", 20, UIKit.ACCENT)
	energy_opp.add_theme_font_override("font", UIKit.font("bold"))
	ui.add_child(energy_opp)
	info_opp = UIKit.label("", 15, UIKit.MUTED)
	ui.add_child(info_opp)
	energy_me = UIKit.label("", 22, UIKit.ACCENT)
	energy_me.add_theme_font_override("font", UIKit.font("bold"))
	ui.add_child(energy_me)
	info_me = UIKit.label("", 15, UIKit.MUTED)
	ui.add_child(info_me)
	tech_btn = UIKit.button("Tecnica", _on_technique, Vector2(240, 54), 17)
	ui.add_child(tech_btn)
	end_btn = UIKit.button("FINE TURNO", _on_end_turn, Vector2(240, 70), 24)
	end_btn.add_theme_stylebox_override("normal", UIKit.box(Color(0.35, 0.2, 0.05), UIKit.GOLD, 14, 3))
	end_btn.add_theme_stylebox_override("hover", UIKit.box(Color(0.5, 0.3, 0.08), Color.WHITE, 14, 3))
	ui.add_child(end_btn)
	var pp := PanelContainer.new()
	pp.name = "Prompt"
	ui.add_child(pp)
	pp.add_theme_stylebox_override("panel", UIKit.box(Color(0.05, 0.06, 0.14, 0.94), UIKit.ACCENT, 14, 2))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	pp.add_child(pv)
	prompt_title = UIKit.label("", 20, UIKit.GOLD)
	prompt_title.add_theme_font_override("font", UIKit.font("bold"))
	pv.add_child(prompt_title)
	prompt_label = UIKit.label("", 16, UIKit.TEXT)
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_label.custom_minimum_size = Vector2(236, 0)
	pv.add_child(prompt_label)
	prompt_buttons = HBoxContainer.new()
	prompt_buttons.add_theme_constant_override("separation", 8)
	pv.add_child(prompt_buttons)
	log_box = VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 2)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(log_box)
	opp_hand_box = Control.new()
	opp_hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(opp_hand_box)
	_layout_ui()


func _layout_ui() -> void:
	# Disposizione a colonne: a sinistra la carta ingrandita, al centro l'arena e la mano,
	# a destra cronaca, istruzioni e pulsanti. Così nulla copre le carte.
	var w := W()
	var h := H()
	board.get_node("Mid").position = Vector2(w * 0.5 - 230, _row_y(CPU) + UNIT_SIZE.y + 7)
	board.get_node("Mid").size = Vector2(460, 2)
	zoom_holder.position = Vector2(14, 70)
	zoom_hint.position = Vector2(14, 70 + ZOOM_SIZE.y + 8)
	energy_opp.position = Vector2(w * 0.5 + LEADER_SIZE.x * 0.5 + 16, 14)
	info_opp.position = Vector2(w * 0.5 + LEADER_SIZE.x * 0.5 + 16, 44)
	energy_me.position = Vector2(14, h - LEADER_SIZE.y - 62)
	info_me.position = Vector2(14, h - LEADER_SIZE.y - 34)
	var rx := w - 276
	opp_hand_box.position = Vector2(rx, 8)
	log_box.position = Vector2(rx, 72)
	var pp: Control = ui.get_node("Prompt")
	pp.position = Vector2(rx, 214)
	pp.size = Vector2(256, 0)
	pp.custom_minimum_size = Vector2(256, 150)
	tech_btn.position = Vector2(rx + 8, h - 160)
	end_btn.position = Vector2(rx + 8, h - 96)


# ------------------------------------------------------------------ aggiornamento

func refresh() -> void:
	_layout_ui()
	var s := eng.state
	var present := {}
	for i in 2:
		var ps: GameState.PlayerState = s.players[i]
		var lv := _ensure_view(ps.leader, LEADER_SIZE)
		lv.seals = ps.seals
		lv.max_seals = int(CardDB.leader(ps.leader_id).get("seals", 2))
		lv.position = _leader_pos(i)
		present[ps.leader.uid] = true
		for j in ps.field.size():
			var u: GameState.Unit = ps.field[j]
			var v := _ensure_view(u, UNIT_SIZE)
			v.position = _slot_pos(i, j)
			present[u.uid] = true
	_update_table()
	for uid in unit_views.keys():
		if not present.has(uid):
			unit_views[uid].queue_free()
			unit_views.erase(uid)
	for v in unit_views.values():
		v.queue_redraw()
	_refresh_hand()
	_refresh_opp_hand()
	var me: GameState.PlayerState = s.players[HUMAN]
	var op: GameState.PlayerState = s.players[CPU]
	energy_me.text = "Energia %d / %d" % [me.energy, me.energy_max]
	energy_opp.text = "Energia %d / %d" % [op.energy, op.energy_max]
	info_me.text = "Mazzo %d · Scarti %d" % [me.deck.size(), me.discard.size()]
	info_opp.text = "Mano %d · Mazzo %d · Scarti %d" % [op.hand.size(), op.deck.size(), op.discard.size()]
	_update_prompt()
	_fit_prompt()


func _update_table() -> void:
	var s := eng.state
	var x0 := 14.0 + ZOOM_SIZE.x + 16
	var x1 := W() - 282
	var y1 := _row_y(HUMAN) + UNIT_SIZE.y + 12
	var rect := Rect2(x0, 4, x1 - x0, y1 - 4)
	var mid := _row_y(CPU) + UNIT_SIZE.y + 8
	var lt := CardDB.leader(s.players[CPU].leader_id)
	var lb := CardDB.leader(s.players[HUMAN].leader_id)
	table.configure(rect, mid, CardDB.IDENTITY_COLORS[lt["identity"]], CardDB.IDENTITY_COLORS[lb["identity"]])
	table.slots_top = []
	table.slots_bottom = []
	for j in 3:
		table.slots_top.append(Rect2(_slot_pos(CPU, j) - rect.position, UNIT_SIZE))
		table.slots_bottom.append(Rect2(_slot_pos(HUMAN, j) - rect.position, UNIT_SIZE))
	table.used_top = s.players[CPU].field.size()
	table.used_bottom = s.players[HUMAN].field.size()
	table.leaders = [[Rect2(_leader_pos(CPU) - rect.position, LEADER_SIZE), CardDB.IDENTITY_COLORS[lt["identity"]]], [Rect2(_leader_pos(HUMAN) - rect.position, LEADER_SIZE), CardDB.IDENTITY_COLORS[lb["identity"]]]]
	var glow := false
	if sel_hand >= 0 and target_mode == "" and eng.acting_player() == HUMAN and eng.decision_kind() == "main":
		var inst := _hand_inst(sel_hand)
		glow = not inst.is_empty() and CardDB.card(inst["id"])["type"] == "character" and eng.can_play(HUMAN, inst)
	table.glow_bottom = glow
	table.queue_redraw()


func _ensure_view(u: GameState.Unit, sz: Vector2) -> UnitView:
	if unit_views.has(u.uid) and unit_views[u.uid].unit == u:
		return unit_views[u.uid]
	if unit_views.has(u.uid):
		unit_views[u.uid].queue_free()
	var v := UnitView.new().setup(u, sz)
	v.drag_enabled = true
	v.clicked.connect(_on_unit_clicked)
	v.pressed_at.connect(_on_unit_pressed)
	v.hovered.connect(func(view): _show_zoom_unit(view.unit))
	board.add_child(v)
	unit_views[u.uid] = v
	return v


func _leader_pos(p: int) -> Vector2:
	if p == CPU:
		return Vector2(W() * 0.5 - LEADER_SIZE.x * 0.5, 8)
	return Vector2(40, H() - LEADER_SIZE.y - 8)


func _slot_pos(p: int, j: int) -> Vector2:
	var cx := W() * 0.5 + (j - 1) * (UNIT_SIZE.x + 24)
	return Vector2(cx - UNIT_SIZE.x * 0.5, _row_y(p))


func _row_y(p: int) -> float:
	var top := LEADER_SIZE.y + 14
	return top if p == CPU else top + UNIT_SIZE.y + 16


func _hand_pos(i: int, n: int, raised: bool) -> Vector2:
	# mano al centro in basso, tra il Leader (sinistra) e i pulsanti (destra)
	var x0 := 40.0 + LEADER_SIZE.x + 20
	var x1 := W() - 280 - HAND_SIZE.x
	var step := HAND_SIZE.x + 8
	if n > 1:
		step = minf(step, (x1 - x0) / float(n - 1))
	var total := step * (n - 1) + HAND_SIZE.x
	var start := maxf(x0, (x0 + x1 + HAND_SIZE.x) * 0.5 - total * 0.5)
	var y := H() - HAND_PEEK
	if raised:
		y = H() - HAND_SIZE.y - 14
	return Vector2(start + i * step, y)


func _refresh_hand() -> void:
	for v in hand_views:
		v.queue_free()
	hand_views.clear()
	var hand: Array = _ordered_hand()
	for i in hand.size():
		var inst: Dictionary = hand[i]
		var cv := CardView.new().setup(inst["printing"], HAND_SIZE)
		cv.set_meta("uid", inst["uid"])
		cv.drag_enabled = true
		cv.clicked.connect(_on_hand_clicked)
		cv.pressed_at.connect(_on_hand_pressed)
		cv.hovered.connect(_on_hand_hover)
		cv.mouse_exited.connect(_on_hand_unhover.bind(cv))
		hand_layer.add_child(cv)
		var raised: bool = inst["uid"] == sel_hand or inst["uid"] in block_sel or inst["uid"] in discard_sel or inst["uid"] == hover_hand
		cv.position = _hand_pos(i, hand.size(), raised)
		cv.block_mark = inst["uid"] in block_sel
		cv.selected = inst["uid"] == sel_hand
		hand_views.append(cv)


## La mano nell'ordine scelto dal giocatore; le carte nuove vanno in fondo.
func _ordered_hand() -> Array:
	var hand: Array = eng.state.players[HUMAN].hand
	var out: Array = []
	for uid in hand_order:
		for inst in hand:
			if inst["uid"] == uid:
				out.append(inst)
	for inst in hand:
		if not out.has(inst):
			out.append(inst)
	hand_order = out.map(func(x): return x["uid"])
	return out


func _on_hand_hover(view: CardView) -> void:
	_show_zoom(view.printing_id)
	var uid: int = view.get_meta("uid")
	if hover_hand != uid:
		hover_hand = uid
		var i := hand_views.find(view)
		if i >= 0:
			var tw := create_tween()
			tw.tween_property(view, "position:y", H() - HAND_SIZE.y - 14, 0.08)
			view.z_index = 5


func _on_hand_unhover(view: CardView) -> void:
	if not is_instance_valid(view):
		return
	var uid: int = view.get_meta("uid")
	if hover_hand == uid:
		hover_hand = -1
	view.z_index = 0
	var keep: bool = uid == sel_hand or uid in block_sel or uid in discard_sel
	if not keep:
		var tw := create_tween()
		tw.tween_property(view, "position:y", H() - HAND_PEEK, 0.1)


func _refresh_opp_hand() -> void:
	for ch in opp_hand_box.get_children():
		ch.queue_free()
	var n: int = eng.state.players[CPU].hand.size()
	for i in n:
		var b := CardView.new()
		b.face_up = false
		b.interactive = false
		b.setup("", Vector2(40, 56))
		b.position = Vector2(i * 26, 0)
		opp_hand_box.add_child(b)


func _show_zoom(pid: String) -> void:
	for ch in zoom_holder.get_children():
		ch.queue_free()
	if pid == "":
		_zoom_placeholder()
		return
	var cv := CardView.new()
	cv.interactive = false
	cv.setup(pid, ZOOM_SIZE)
	zoom_holder.add_child(cv)
	zoom_hint.text = _hint_for_card(CardDB.card_of_printing(pid))


func _zoom_placeholder() -> void:
	var ph := Panel.new()
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.size = ZOOM_SIZE
	ph.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.14), 12, 2))
	zoom_holder.add_child(ph)
	zoom_hint.text = "Tocca o passa sopra una carta per leggerla qui."


## Una riga sotto la carta ingrandita: cosa puoi farci adesso, o perché no.
func _hint_for_card(cid: String) -> String:
	var c := CardDB.card(cid)
	if c.is_empty():
		return ""
	var inst := {}
	for h in eng.state.players[HUMAN].hand:
		if h["id"] == cid:
			inst = h
			break
	if inst.is_empty():
		return "Block %d · costo %d" % [int(c.get("block", 0)), int(c["cost"])]
	var me: GameState.PlayerState = eng.state.players[HUMAN]
	var kind := eng.decision_kind()
	var mine := eng.acting_player() == HUMAN
	if mine and kind == "block":
		return "Puoi impegnarla coperta come Block: +%d DEF in questo combattimento, poi va negli scarti." % int(c.get("block", 0))
	if mine and kind == "reaction":
		if eng.can_react_with(HUMAN, inst):
			return "Reazione giocabile ora: toccala due volte (costo %d)." % int(c["cost"])
		return "Ora puoi giocare solo Tattiche di tipo Reazione."
	if mine and kind == "main":
		if eng.can_play(HUMAN, inst):
			return "Giocabile: toccala due volte o premi Gioca (costo %d, hai %d Energia)." % [int(c["cost"]), me.energy]
		if int(c["cost"]) > me.energy:
			return "Serve %d Energia, ne hai %d." % [int(c["cost"]), me.energy]
		if c["type"] == "character" and me.field.size() >= 3:
			return "Hai già 3 Personaggi in campo."
		if c["type"] == "tactic" and c.get("speed", "") == "reaction":
			return "È una Reazione: si gioca durante un combattimento."
		return "Ora non ha un bersaglio valido."
	return "In combattimento vale anche come Block %d." % int(c.get("block", 0))


func _show_zoom_unit(u: GameState.Unit) -> void:
	if u.is_leader:
		for ch in zoom_holder.get_children():
			ch.queue_free()
		var l := CardDB.leader(u.card_id)
		zoom_hint.text = ""
		var t := UIKit.label("%s\nATK %d · DEF %d · Sigilli %d\n\nPassiva: %s\n\nTecnica «%s» (%d Energia): %s" % [String(l["name"]).to_upper(), u.atk(), u.def(), eng.state.players[u.owner].seals, l["passive_text"], l["technique"].get("name", "Tecnica"), int(l["technique"]["cost"]), l["technique_text"]], 14, UIKit.TEXT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UIKit.box(Color(0.05, 0.06, 0.14, 0.94), UIKit.GOLD, 10, 2))
		pc.add_child(t)
		pc.position = Vector2.ZERO
		pc.custom_minimum_size = Vector2(ZOOM_SIZE.x, 0)
		t.custom_minimum_size = Vector2(ZOOM_SIZE.x - 24, 0)
		zoom_holder.add_child(pc)
	else:
		_show_zoom(u.printing)
		var parts: PackedStringArray = []
		parts.append("In campo: ATK %d · DEF %d" % [u.atk(), u.def()])
		if not u.equip.is_empty():
			parts.append("Equipaggiato: " + String(CardDB.card(u.equip["id"])["name"]))
		parts.append("Esausto: non può attaccare né intercettare." if u.exhausted else "Pronto.")
		zoom_hint.text = "\n".join(parts)


# ------------------------------------------------------------------ prompt ed evidenziazioni

func _clear_buttons() -> void:
	for ch in prompt_buttons.get_children():
		ch.queue_free()


func _btn(text: String, cb: Callable) -> void:
	prompt_buttons.add_child(UIKit.button(text, cb, Vector2(110, 48), 16))


func _update_prompt() -> void:
	var kind := eng.decision_kind()
	var who := eng.acting_player()
	var mine := who == HUMAN
	for v in unit_views.values():
		v.highlight = Color(0, 0, 0, 0)
		v.selected = v.uid == sel_attacker
		v.label_text = ""
	for cv in hand_views:
		cv.highlight = Color(0, 0, 0, 0)
		cv.dim = false
	prompt_title.text = ""
	end_btn.modulate = Color.WHITE
	end_btn.disabled = not (mine and kind == "main")
	tech_btn.visible = true
	var me: GameState.PlayerState = eng.state.players[HUMAN]
	var tech: Dictionary = CardDB.leader(me.leader_id)["technique"]
	tech_btn.text = "%s (%d)" % [tech.get("name", "Tecnica"), int(tech.get("cost", 2))]
	tech_btn.disabled = not (mine and ((kind == "main" and eng.technique_available(HUMAN, false)) or (kind == "reaction" and eng.technique_available(HUMAN, true))))
	_clear_buttons()
	_close_overlay_if(kind)
	if eng.state.is_over():
		prompt_title.text = "FINE"
		prompt_label.text = "Partita conclusa"
		return
	_maybe_phase_banner(kind, mine)
	if not mine:
		prompt_title.text = "TURNO CPU" if eng.state.active == CPU else "ATTENDI"
		prompt_label.text = "L'avversario gioca…" if eng.state.active == CPU else "L'avversario sta decidendo…"
		for cv in hand_views:
			cv.dim = true
		return
	match kind:
		"mulligan":
			prompt_title.text = "MANO INIZIALE"
			prompt_label.text = "Mulligan: tocca le carte da rimescolare nel mazzo."
			_show_mulligan()
		"scry":
			prompt_label.text = "Guarda la prima carta del mazzo."
			_show_scry()
		"discard":
			var n := int(eng.state.choices[0]["n"])
			prompt_title.text = "TROPPE CARTE"
			prompt_label.text = "Massimo 6 carte: scegli %d carte da scartare (%d/%d)." % [n, discard_sel.size(), n]
			for cv in hand_views:
				cv.highlight = Color(1, 0.4, 0.4)
			_btn("Scarta", _confirm_discard)
		"intercept":
			var cb: Dictionary = eng.state.combat
			prompt_title.text = "ATTACCO IN ARRIVO"
			prompt_label.text = "Tocca un tuo Personaggio pronto (bordo azzurro) per mettersi in mezzo, oppure lascia passare."
			for uid0 in eng.interceptors(HUMAN):
				unit_views[uid0].label_text = "INTERCETTA"
			for uid in eng.interceptors(HUMAN):
				unit_views[uid].highlight = UIKit.ACCENT
			_mark_combat(cb)
			_btn("Non intercettare", func(): _act({"type": "no_intercept", "p": HUMAN}))
		"block":
			var cb2: Dictionary = eng.state.combat
			var tot := 0
			for uid in block_sel:
				tot += int(CardDB.card(_hand_id(uid)).get("block", 0))
			var a := eng.state.find_unit(int(cb2["attacker"]))
			var t := eng.state.find_unit(int(cb2["target"]))
			prompt_title.text = "DIFENDITI"
			var verdict := "passa: il difensore cade" if a.atk() > t.def() + tot else "regge"
			prompt_label.text = "Tocca le carte da usare come Block coperti, o trascinale sul campo.\nATK %d contro DEF %d + Block %d: %s." % [a.atk(), t.def(), tot, verdict]
			for cv in hand_views:
				cv.highlight = UIKit.GOLD
			_mark_combat(cb2)
			_btn("Conferma" if not block_sel.is_empty() else "Nessun Block", _confirm_block)
		"reaction":
			var cb3: Dictionary = eng.state.combat
			var a2 := eng.state.find_unit(int(cb3["attacker"]))
			var t2 := eng.state.find_unit(int(cb3["target"]))
			var blocks: int = cb3["blocks"].size()
			prompt_title.text = "REAZIONI"
			prompt_label.text = "ATK %d contro DEF %d%s. Tocca una Reazione due volte per giocarla." % [a2.atk() if a2 else 0, t2.def() if t2 else 0, (" + %d Block coperti" % blocks) if blocks > 0 else ""]
			for cv in hand_views:
				if eng.can_react_with(HUMAN, _hand_inst(cv.get_meta("uid"))):
					cv.highlight = Color(0.75, 0.5, 1.0)
				else:
					cv.dim = true
			_mark_combat(cb3)
			if sel_hand >= 0 and eng.can_react_with(HUMAN, _hand_inst(sel_hand)):
				_btn("Gioca", func(): _act({"type": "react", "p": HUMAN, "uid": sel_hand}))
			_btn("Passa", func(): _act({"type": "pass", "p": HUMAN}))
			if target_mode == "technique":
				_tech_targets()
			elif tech.has("modes") and pending_tech_mode == -1:
				_tech_modes()
		"main":
			_main_prompt()
	_fit_prompt()


func _fit_prompt() -> void:
	var pp: Control = ui.get_node("Prompt")
	pp.size = Vector2(256, 0)
	pp.reset_size()


func _mark_combat(cb: Dictionary) -> void:
	if unit_views.has(int(cb["attacker"])):
		unit_views[int(cb["attacker"])].label_text = "ATTACCA"
		unit_views[int(cb["attacker"])].highlight = Color(1, 0.3, 0.3)
	if unit_views.has(int(cb["target"])):
		unit_views[int(cb["target"])].label_text = "DIFENDE"
		unit_views[int(cb["target"])].highlight = Color(1, 0.8, 0.3)


func _main_prompt() -> void:
	var me: GameState.PlayerState = eng.state.players[HUMAN]
	prompt_title.text = "IL TUO TURNO"
	if target_mode != "":
		prompt_title.text = {"play": "SCEGLI IL BERSAGLIO", "technique": "SCEGLI IL BERSAGLIO", "attack": "CHI ATTACCHI?"}[target_mode]
		prompt_label.text = {"play": "Tocca uno dei combattenti evidenziati.", "technique": "Tocca uno dei combattenti evidenziati.", "attack": "Tocca un nemico evidenziato in rosso. Se il tuo ATK supera la sua DEF, cade (il Leader perde un Sigillo)."}[target_mode]
		var col := Color(1, 0.35, 0.3) if target_mode == "attack" else UIKit.GOLD
		for uid in target_list:
			if unit_views.has(uid):
				unit_views[uid].highlight = col
				unit_views[uid].label_text = "SCEGLI"
				if target_mode == "attack":
					# anteprima dell'esito (senza Block e Reazioni, che restano nascosti)
					var att := eng.state.find_unit(sel_attacker)
					var tg := eng.state.find_unit(uid)
					if att != null and tg != null:
						var wins := att.atk() > tg.def()
						var what := ("-1 SIGILLO" if tg.is_leader else "CADE") if wins else "REGGE"
						unit_views[uid].label_text = "%d vs %d · %s" % [att.atk(), tg.def(), what]
						if not wins:
							unit_views[uid].highlight = Color(0.75, 0.6, 0.6)
		for cv in hand_views:
			cv.dim = cv.get_meta("uid") != sel_hand
		_btn("Annulla", _cancel_selection)
		return
	var playable := 0
	for cv in hand_views:
		if eng.can_play(HUMAN, _hand_inst(cv.get_meta("uid"))):
			cv.highlight = Color(0.4, 1.0, 0.5)
			playable += 1
		else:
			cv.dim = true
	var ready := 0
	for u in me.units():
		if unit_views.has(u.uid) and eng.can_attack(HUMAN, u.uid):
			unit_views[u.uid].highlight = UIKit.ACCENT
			unit_views[u.uid].label_text = "PUÒ ATTACCARE"
			ready += 1
	var lines: PackedStringArray = []
	if playable > 0:
		lines.append("• %d %s (bordo verde): trascinala sul campo o toccala due volte." % [playable, "carta giocabile" if playable == 1 else "carte giocabili"])
	if ready > 0:
		lines.append("• %d %s (bordo azzurro): trascinalo su un nemico.\n• Trascina le carte nella mano per riordinarle." % [ready, "combattente pronto" if ready == 1 else "combattenti pronti"])
	if eng.technique_available(HUMAN, false):
		lines.append("• Tecnica del Leader disponibile.")
	if lines.is_empty():
		lines.append("Nessuna mossa utile: premi Fine turno.")
		end_btn.modulate = Color(1.2, 1.2, 1.2)
	prompt_label.text = "\n".join(lines)
	if sel_hand >= 0:
		var inst := _hand_inst(sel_hand)
		if eng.can_play(HUMAN, inst):
			prompt_title.text = String(CardDB.card(inst["id"])["name"]).to_upper()
			prompt_label.text = "Tocca di nuovo la carta o premi Gioca."
			_btn("Gioca", func(): _try_play(sel_hand))
		_btn("Annulla", _cancel_selection)


func _hand_inst(uid: int) -> Dictionary:
	for inst in eng.state.players[HUMAN].hand:
		if inst["uid"] == uid:
			return inst
	return {}


func _hand_id(uid: int) -> String:
	return String(_hand_inst(uid).get("id", ""))


func _cancel_selection() -> void:
	sel_hand = -1
	sel_attacker = -1
	target_mode = ""
	target_list = []
	refresh()


# ------------------------------------------------------------------ input

func _busy() -> bool:
	return animating or eng.acting_player() != HUMAN


func _on_hand_clicked(cv: CardView) -> void:
	_show_zoom(cv.printing_id)
	if _busy():
		return
	var uid: int = cv.get_meta("uid")
	var kind := eng.decision_kind()
	match kind:
		"block":
			if uid in block_sel:
				block_sel.erase(uid)
			else:
				block_sel.append(uid)
			UIKit.sfx("block", 1.4)
			refresh()
		"discard":
			if uid in discard_sel:
				discard_sel.erase(uid)
			elif discard_sel.size() < int(eng.state.choices[0]["n"]):
				discard_sel.append(uid)
			refresh()
		"reaction":
			if sel_hand == uid and eng.can_react_with(HUMAN, _hand_inst(uid)):
				_act({"type": "react", "p": HUMAN, "uid": uid})
			else:
				sel_hand = uid
				refresh()
		"main":
			if target_mode == "attack":
				_cancel_selection()
			if sel_hand == uid:
				_try_play(uid)
			else:
				sel_hand = uid
				sel_attacker = -1
				target_mode = ""
				refresh()


func _try_play(uid: int) -> void:
	var inst := _hand_inst(uid)
	if not eng.can_play(HUMAN, inst):
		UIKit.sfx("error")
		_toast("Non puoi giocare questa carta ora (Energia o bersagli).")
		return
	var targets := eng.targets_for_card(HUMAN, inst["id"])
	if not targets.is_empty():
		sel_hand = uid
		target_mode = "play"
		target_list = targets
		refresh()
		return
	_act({"type": "play", "p": HUMAN, "uid": uid, "target": -1})


func _on_unit_clicked(v: UnitView) -> void:
	_show_zoom_unit(v.unit)
	if _busy():
		return
	var kind := eng.decision_kind()
	if kind == "intercept":
		if v.uid in eng.interceptors(HUMAN):
			_act({"type": "intercept", "p": HUMAN, "uid": v.uid})
		return
	if kind == "reaction" and target_mode == "technique":
		if v.uid in target_list:
			target_mode = ""
			_act({"type": "technique", "p": HUMAN, "target": v.uid})
		return
	if kind != "main":
		return
	if target_mode != "" and v.uid in target_list:
		match target_mode:
			"play":
				var uid := sel_hand
				_act({"type": "play", "p": HUMAN, "uid": uid, "target": v.uid})
			"technique":
				_act({"type": "technique", "p": HUMAN, "target": v.uid})
			"attack":
				_act({"type": "attack", "p": HUMAN, "attacker": sel_attacker, "target": v.uid})
		return
	if v.unit.owner == HUMAN and eng.can_attack(HUMAN, v.uid):
		if sel_attacker == v.uid:
			_cancel_selection()
			return
		sel_hand = -1
		sel_attacker = v.uid
		target_mode = "attack"
		target_list = []
		for u in eng.state.players[CPU].units():
			target_list.append(u.uid)
		UIKit.sfx("hover")
		refresh()


func _on_technique() -> void:
	if _busy():
		return
	var tech: Dictionary = CardDB.leader(eng.state.players[HUMAN].leader_id)["technique"]
	var in_combat := not eng.state.combat.is_empty()
	if tech.has("modes"):
		pending_tech_mode = -1
		_tech_modes()
		return
	if tech.has("target"):
		target_mode = "technique"
		target_list = eng.valid_targets(HUMAN, tech["target"])
		if in_combat:
			_tech_targets()
		else:
			refresh()
		return
	_act({"type": "technique", "p": HUMAN})


func _tech_modes() -> void:
	var tech: Dictionary = CardDB.leader(eng.state.players[HUMAN].leader_id)["technique"]
	_clear_buttons()
	prompt_label.text = "%s: scegli l'effetto." % tech.get("name", "Tecnica")
	for i in tech["modes"].size():
		var idx: int = i
		_btn(tech["modes"][i]["label"], func():
			pending_tech_mode = 0
			_act({"type": "technique", "p": HUMAN, "mode": idx}))
	_btn("Annulla", func():
		pending_tech_mode = 0
		refresh())


func _tech_targets() -> void:
	for uid in target_list:
		if unit_views.has(uid):
			unit_views[uid].highlight = UIKit.GOLD
	prompt_label.text = "Scegli il Personaggio che riceve la tecnica."


func _on_end_turn() -> void:
	if _busy() or eng.decision_kind() != "main":
		return
	_act({"type": "end_turn", "p": HUMAN})


func _confirm_block() -> void:
	var uids := block_sel.duplicate()
	block_sel.clear()
	_act({"type": "block", "p": HUMAN, "uids": uids})


func _confirm_discard() -> void:
	var n := int(eng.state.choices[0]["n"])
	if discard_sel.size() != n:
		UIKit.sfx("error")
		return
	var uids := discard_sel.duplicate()
	discard_sel.clear()
	_act({"type": "discard", "p": HUMAN, "uids": uids})


func _act(a: Dictionary) -> void:
	if animating:
		return
	if not eng.apply(a):
		UIKit.sfx("error")
		_toast(eng.last_error)
		refresh()
		return
	sel_hand = -1
	sel_attacker = -1
	target_mode = ""
	target_list = []
	await _play_events()
	refresh()


# ------------------------------------------------------------------ trascinamento

func _on_hand_pressed(cv: CardView, at: Vector2) -> void:
	if _busy():
		_on_hand_clicked(cv)
		return
	drag = {"kind": "card", "view": cv, "uid": cv.get_meta("uid"), "start": at, "offset": at - cv.global_position, "active": false}


func _on_unit_pressed(v: UnitView, at: Vector2) -> void:
	# si trascina solo un proprio combattente pronto ad attaccare; per il resto vale il tocco
	if _busy() or eng.decision_kind() != "main" or v.unit.owner != HUMAN or not eng.can_attack(HUMAN, v.uid):
		_on_unit_clicked(v)
		return
	drag = {"kind": "unit", "view": v, "uid": v.uid, "start": at, "active": false}


func _input(ev: InputEvent) -> void:
	if drag.is_empty():
		return
	if ev is InputEventMouseMotion:
		var pos: Vector2 = get_global_mouse_position()
		if not drag["active"] and pos.distance_to(drag["start"]) > 12.0:
			_begin_drag()
		if drag["active"]:
			_update_drag(pos)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		var d0 := drag
		drag = {}
		get_viewport().set_input_as_handled()
		if not d0["active"]:
			if not is_instance_valid(d0["view"]):
				return
			if d0["kind"] == "card":
				_on_hand_clicked(d0["view"])
			else:
				_on_unit_clicked(d0["view"])
			return
		_end_drag(d0, get_global_mouse_position())


func _begin_drag() -> void:
	drag["active"] = true
	if drag_tip == null:
		drag_tip = UIKit.label("", 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		drag_tip.add_theme_color_override("font_outline_color", Color.BLACK)
		drag_tip.add_theme_constant_override("outline_size", 6)
		drag_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drag_tip.size = Vector2(320, 30)
		drag_tip.z_index = 60
		fx.add_child(drag_tip)
	drag_tip.visible = true
	if drag["kind"] == "card":
		var cv: CardView = drag["view"]
		cv.z_index = 40
		cv.scale = Vector2(1.06, 1.06)
		_show_zoom(cv.printing_id)
		var inst := _hand_inst(drag["uid"])
		if eng.decision_kind() == "main" and eng.can_play(HUMAN, inst):
			sel_hand = drag["uid"]
			_update_table()
			for uid in eng.targets_for_card(HUMAN, inst["id"]):
				if unit_views.has(uid):
					unit_views[uid].highlight = UIKit.GOLD
					unit_views[uid].label_text = "RILASCIA QUI"
	else:
		if drag_line == null:
			drag_line = Line2D.new()
			drag_line.width = 6.0
			drag_line.default_color = Color(1, 0.35, 0.3, 0.9)
			drag_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
			drag_line.end_cap_mode = Line2D.LINE_CAP_ROUND
			fx.add_child(drag_line)
		drag_line.visible = true
		sel_attacker = drag["uid"]
		for u in eng.state.players[CPU].units():
			if unit_views.has(u.uid):
				unit_views[u.uid].highlight = Color(1, 0.35, 0.3)
	UIKit.sfx("hover")


func _update_drag(pos: Vector2) -> void:
	drag_tip.position = pos + Vector2(-160, -70)
	if drag["kind"] == "card":
		var cv: CardView = drag["view"]
		if is_instance_valid(cv):
			cv.global_position = pos - drag["offset"]
		drag_tip.text = _drop_hint(drag["uid"], pos)
	else:
		var a := _center_of(drag["uid"])
		drag_line.points = PackedVector2Array([a, pos])
		var t := _unit_at(pos)
		var tu := eng.state.find_unit(t) if t >= 0 else null
		var au := eng.state.find_unit(drag["uid"])
		if tu != null and tu.owner == CPU and au != null:
			var wins := au.atk() > tu.def()
			drag_tip.text = "Attacca: %d vs %d · %s" % [au.atk(), tu.def(), ("-1 SIGILLO" if tu.is_leader else "CADE") if wins else "REGGE"]
		else:
			drag_tip.text = "Rilascia su un nemico per attaccare"


func _drop_hint(uid: int, pos: Vector2) -> String:
	if _over_hand(pos):
		return "Rilascia per riordinare la mano"
	var inst := _hand_inst(uid)
	match eng.decision_kind():
		"main":
			if not eng.can_play(HUMAN, inst):
				return _hint_for_card(inst["id"])
			var targets := eng.targets_for_card(HUMAN, inst["id"])
			if targets.is_empty():
				return "Rilascia sul campo per giocarla"
			var t := _unit_at(pos)
			return "Rilascia per giocarla su questo bersaglio" if t in targets else "Portala su un bersaglio dorato"
		"block":
			return "Rilascia sul campo: la usi come Block"
		"reaction":
			return "Rilascia sul campo per giocare la Reazione" if eng.can_react_with(HUMAN, inst) else "Ora puoi giocare solo Reazioni"
		"discard":
			return "Rilascia sul campo per scartarla"
	return ""


func _unit_at(pos: Vector2) -> int:
	for uid in unit_views:
		var v: UnitView = unit_views[uid]
		if v.get_global_rect().has_point(pos):
			return uid
	return -1


func _over_hand(pos: Vector2) -> bool:
	return pos.y > H() - HAND_SIZE.y - 10 and pos.x > 40.0 + LEADER_SIZE.x and pos.x < W() - 280


func _over_table(pos: Vector2) -> bool:
	return table.get_global_rect().has_point(pos) and not _over_hand(pos)


func _end_drag(d0: Dictionary, pos: Vector2) -> void:
	if drag_tip != null:
		drag_tip.visible = false
	if drag_line != null:
		drag_line.visible = false
	var uid: int = d0["uid"]
	if d0["kind"] == "unit":
		sel_attacker = -1
		var t := _unit_at(pos)
		var tu := eng.state.find_unit(t) if t >= 0 else null
		if tu != null and tu.owner == CPU:
			_act({"type": "attack", "p": HUMAN, "attacker": uid, "target": t})
		else:
			refresh()
		return
	# carta dalla mano
	if _over_hand(pos):
		var others := 0
		for cv in hand_views:
			if cv.get_meta("uid") != uid and cv.global_position.x + HAND_SIZE.x * 0.5 < pos.x:
				others += 1
		hand_order.erase(uid)
		hand_order.insert(mini(others, hand_order.size()), uid)
		sel_hand = -1
		refresh()
		return
	var inst := _hand_inst(uid)
	var kind := eng.decision_kind()
	match kind:
		"main":
			if not eng.can_play(HUMAN, inst):
				UIKit.sfx("error")
				_toast(_hint_for_card(inst["id"]))
				sel_hand = -1
				refresh()
				return
			var targets := eng.targets_for_card(HUMAN, inst["id"])
			var t2 := _unit_at(pos)
			if targets.is_empty():
				if _over_table(pos) or t2 >= 0:
					_act({"type": "play", "p": HUMAN, "uid": uid, "target": -1})
					return
			elif t2 in targets:
				_act({"type": "play", "p": HUMAN, "uid": uid, "target": t2})
				return
			elif _over_table(pos):
				sel_hand = uid
				target_mode = "play"
				target_list = targets
				refresh()
				return
		"block":
			if _over_table(pos) and not uid in block_sel:
				block_sel.append(uid)
				UIKit.sfx("block", 1.4)
		"reaction":
			if _over_table(pos) and eng.can_react_with(HUMAN, inst):
				_act({"type": "react", "p": HUMAN, "uid": uid})
				return
		"discard":
			if _over_table(pos) and not uid in discard_sel and discard_sel.size() < int(eng.state.choices[0]["n"]):
				discard_sel.append(uid)
	sel_hand = -1 if kind == "main" else sel_hand
	refresh()


# ------------------------------------------------------------------ banner delle fasi

## Un banner al centro del tavolo a ogni cambio di fase: titolo grande e una riga su cosa fare.
func _phase_banner(title: String, sub: String, col: Color) -> void:
	var band := PanelContainer.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_theme_stylebox_override("panel", UIKit.box(Color(0.02, 0.03, 0.08, 0.9), col, 16, 3))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(vb)
	var t := UIKit.label(title, 46, col, HORIZONTAL_ALIGNMENT_CENTER)
	t.add_theme_font_override("font", UIKit.font("display"))
	t.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.08))
	t.add_theme_constant_override("outline_size", 8)
	vb.add_child(t)
	var st := UIKit.label(sub, 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(560, 0)
	vb.add_child(st)
	fx.add_child(band)
	band.reset_size()
	var tr := table.get_global_rect()
	band.custom_minimum_size = Vector2(600, 0)
	band.reset_size()
	band.position = Vector2(tr.get_center().x - band.size.x * 0.5, table.position.y + table.mid_y - band.size.y * 0.5)
	band.pivot_offset = band.size * 0.5
	band.scale = Vector2(1.15, 1.15)
	band.modulate.a = 0.0
	var tw := band.create_tween()
	tw.set_parallel()
	tw.tween_property(band, "scale", Vector2.ONE, d(0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(band, "modulate:a", 1.0, d(0.15))
	tw.chain().tween_interval(d(1.9))
	tw.chain().tween_property(band, "modulate:a", 0.0, d(0.3))
	tw.chain().tween_callback(band.queue_free)


func _maybe_phase_banner(kind: String, mine: bool) -> void:
	var s := eng.state
	var key := "%s|%d|%d|%s" % [kind, s.turn, int(s.combat.get("attacker", -1)) if not s.combat.is_empty() else -1, str(mine)]
	if not mine:
		key = "cpu|%d" % s.turn if s.active == CPU else ""
	if key == "" or key == last_banner_key or s.is_over():
		return
	last_banner_key = key
	if not mine:
		_phase_banner("TURNO AVVERSARIO", "La CPU gioca le sue carte e può attaccarti: tieniti pronto a difenderti.", Color(1, 0.5, 0.45))
		return
	match kind:
		"main":
			if target_mode == "" and sel_hand < 0:
				_phase_banner("IL TUO TURNO", "Trascina le carte col bordo verde sul campo per giocarle. Trascina un combattente pronto su un nemico per attaccare.", UIKit.GOLD)
		"intercept":
			_phase_banner("INTERCETTA?", "Un nemico ti attacca: tocca un tuo Personaggio pronto per metterlo in mezzo, oppure lascia passare.", UIKit.ACCENT)
		"block":
			_phase_banner("BLOCK", "Scarta dalla mano le carte che vuoi usare per difenderti: ognuna aggiunge il suo valore Block alla DEF.", UIKit.GOLD)
		"reaction":
			_phase_banner("REAZIONI", "Puoi giocare una Tattica Reazione (bordo viola) per cambiare il combattimento, oppure Passa.", Color(0.75, 0.55, 1.0))
		"discard":
			_phase_banner("SCARTA", "Hai più di 6 carte: scegli quali carte scartare dalla mano.", Color(1, 0.5, 0.45))


# ------------------------------------------------------------------ CPU

func _process(delta: float) -> void:
	if eng == null or animating:
		return
	if eng.state.is_over():
		if not results_shown:
			results_shown = true
			_show_results()
		return
	if eng.acting_player() == CPU:
		ai_wait += delta
		if ai_wait >= d(0.5):
			ai_wait = 0.0
			_cpu_step()
	else:
		ai_wait = 0.0


func _cpu_step() -> void:
	animating = true
	GameManager.ai_step(eng, ai)
	animating = false
	await _play_events()
	refresh()


# ------------------------------------------------------------------ animazioni

func _play_events() -> void:
	animating = true
	var evs: Array = eng.state.events.duplicate()
	eng.state.events.clear()
	for ev in evs:
		await _animate(ev)
	animating = false


func _wait(t: float) -> void:
	await get_tree().create_timer(d(t)).timeout


func _center_of(uid: int) -> Vector2:
	if unit_views.has(uid):
		var v: UnitView = unit_views[uid]
		return v.position + v.size * 0.5
	return Vector2(W() * 0.5, H() * 0.5)


func _animate(ev: Dictionary) -> void:
	var t := String(ev.get("t", ""))
	var name := String(CardDB.card(String(ev.get("id", ""))).get("name", ""))
	match t:
		"turn_start":
			refresh()
			var mine: bool = ev["p"] == HUMAN
			_log("Turno %d: %s" % [ev["turn"], "tu" if mine else "CPU"])
			UIKit.sfx("turn")
			await _banner("IL TUO TURNO" if mine else "TURNO AVVERSARIO", UIKit.GOLD if mine else Color(1, 0.45, 0.4), 0.7)
		"draw":
			if ev["p"] == HUMAN:
				refresh()
				for cv in hand_views:
					if cv.get_meta("uid") == ev["uid"]:
						var end: Vector2 = cv.position
						cv.position = Vector2(W() + 20, end.y)
						cv.create_tween().tween_property(cv, "position", end, d(0.25)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				UIKit.sfx("draw")
				await _wait(0.12)
			else:
				_refresh_opp_hand()
		"play":
			_log("%s gioca %s" % ["Tu" if ev["p"] == HUMAN else "CPU", name])
			UIKit.sfx("play")
			var c := CardDB.card(ev["id"])
			if ev["p"] == CPU or c["type"] == "tactic":
				await _show_card_center(ev.get("printing", ev["id"]), "CPU GIOCA" if ev["p"] == CPU else "", 0.8)
		"summon":
			refresh()
			if unit_views.has(ev["uid"]):
				var v: UnitView = unit_views[ev["uid"]]
				v.scale = Vector2(0.3, 0.3)
				v.modulate = Color(2, 2, 2, 0)
				var tw := v.create_tween().set_parallel()
				tw.tween_property(v, "scale", Vector2.ONE, d(0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(v, "modulate", Color.WHITE, d(0.35))
				UIKit.sfx("summon")
				_burst(_center_of(ev["uid"]), UIKit.ACCENT)
				await _wait(0.35)
		"equip":
			refresh()
			_float_text(_center_of(ev["uid"]), "+ " + name, UIKit.GOLD)
			_burst(_center_of(ev["uid"]), UIKit.GOLD)
			await _wait(0.4)
		"attack":
			refresh()
			var a: int = ev["attacker"]
			var tg: int = ev["target"]
			_log("%s attacca %s" % [_uname(a), _uname(tg)])
			if unit_views.has(a):
				var v2: UnitView = unit_views[a]
				var start := v2.position
				var dir := (_center_of(tg) - _center_of(a)) * 0.35
				UIKit.sfx("attack")
				var tw2 := v2.create_tween()
				tw2.tween_property(v2, "position", start + dir, d(0.18)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw2.tween_property(v2, "position", start, d(0.2))
				_line_fx(_center_of(a), _center_of(tg), Color(1, 0.3, 0.25))
				await _wait(0.4)
		"intercept":
			refresh()
			_log("%s intercetta" % ev.get("name", _uname(ev["uid"])))
			_float_text(_center_of(ev["uid"]), "INTERCETTA!", UIKit.ACCENT)
			_burst(_center_of(ev["uid"]), UIKit.ACCENT)
			UIKit.sfx("block", 0.8)
			await _wait(0.5)
		"block":
			if int(ev["count"]) > 0:
				_log("%s impegna %d Block" % ["Tu" if ev["p"] == HUMAN else "CPU", ev["count"]])
				UIKit.sfx("block")
				_spawn_block_fx(int(ev["p"]), int(ev["count"]))
				await _wait(0.35)
		"reaction":
			_log("%s: Reazione %s" % ["Tu" if ev["p"] == HUMAN else "CPU", name])
			UIKit.sfx("reaction")
			refresh()
			await _show_card_center(ev.get("printing", ev["id"]), "REAZIONE!", 0.85)
		"technique":
			var l := CardDB.leader(ev["leader"])
			_log("%s usa %s" % [l["name"], l["technique"].get("name", "Tecnica")])
			UIKit.sfx("reaction", 0.8)
			refresh()
			await _banner("%s · %s" % [String(l["name"]).to_upper(), l["technique"].get("name", "")], CardDB.IDENTITY_COLORS[l["identity"]], 0.6)
		"passive":
			var l2 := CardDB.leader(ev["leader"])
			_float_text(_center_of(eng.state.players[ev["p"]].leader.uid), "PASSIVA", CardDB.IDENTITY_COLORS[l2["identity"]])
			await _wait(0.25)
		"reveal_blocks":
			await _reveal_block_fx(ev["ids"], int(ev["total"]))
		"resolve":
			pass
		"buff":
			var txt := ""
			if int(ev["atk"]) != 0:
				txt += "%+d ATK " % int(ev["atk"])
			if int(ev["def"]) != 0:
				txt += "%+d DEF" % int(ev["def"])
			if unit_views.has(ev["uid"]):
				unit_views[ev["uid"]].queue_redraw()
			_float_text(_center_of(ev["uid"]), txt.strip_edges(), Color(0.5, 1.0, 0.6) if int(ev["atk"]) + int(ev["def"]) >= 0 else Color(1, 0.5, 0.5))
			await _wait(0.25)
		"clash":
			var ok: bool = ev["success"]
			var s := "%d ATK  contro  %d DEF" % [ev["atk"], ev["def"]]
			if int(ev["block"]) > 0:
				s = "%d ATK  contro  %d DEF (Block %d)" % [ev["atk"], ev["def"], ev["block"]]
			UIKit.sfx("hit" if ok else "block")
			await _banner(s, Color(1, 0.5, 0.35) if ok else UIKit.ACCENT, 0.75, 38)
		"survive":
			_float_text(_center_of(ev["uid"]), "RESISTE", UIKit.ACCENT)
			await _wait(0.3)
		"cancel_attack":
			await _banner("ATTACCO ANNULLATO", UIKit.ACCENT, 0.6)
		"eliminate":
			_log("%s eliminato" % name)
			if unit_views.has(ev["uid"]):
				var v3: UnitView = unit_views[ev["uid"]]
				_burst(_center_of(ev["uid"]), Color(1, 0.4, 0.3), 18)
				UIKit.sfx("eliminate")
				var tw3 := v3.create_tween().set_parallel()
				tw3.tween_property(v3, "scale", Vector2(1.3, 0.1), d(0.35)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
				tw3.tween_property(v3, "modulate", Color(3, 1, 1, 0), d(0.35))
				await _wait(0.4)
			refresh()
		"bounce":
			_log("%s torna in mano" % name)
			if unit_views.has(ev["uid"]):
				var v4: UnitView = unit_views[ev["uid"]]
				v4.create_tween().tween_property(v4, "modulate:a", 0.0, d(0.3))
				await _wait(0.3)
			refresh()
		"seal":
			var lv: int = eng.state.players[ev["p"]].leader.uid
			_log("%s perde un Sigillo (%d rimasti)" % ["Il tuo Leader" if ev["p"] == HUMAN else "Il Leader avversario", ev["left"]])
			UIKit.sfx("seal")
			_shake(lv)
			_burst(_center_of(lv), UIKit.GOLD, 24)
			refresh()
			await _banner("SIGILLO SPEZZATO", UIKit.GOLD, 0.8, 48)
		"leader_down":
			var lv2: int = eng.state.players[ev["p"]].leader.uid
			_shake(lv2)
			_burst(_center_of(lv2), Color(1, 0.3, 0.3), 40)
			await _wait(0.6)
		"deck_out":
			await _banner("MAZZO ESAURITO", Color(1, 0.4, 0.4), 0.8)
		"combat_end":
			_clear_block_fx()
			refresh()
		"discard":
			if ev["p"] == HUMAN:
				_log("Scarti %s" % name)
			refresh()
		"scry", "mulligan", "no_intercept", "pass", "trigger", "exhaust", "ready", "energy", "next_attack", "unequip", "turn_end", "setup":
			if t == "exhaust" or t == "ready" or t == "energy":
				refresh()
			if t == "next_attack":
				_float_text(_center_of(eng.state.players[ev["p"]].leader.uid), "+%d ATK al prossimo attacco" % ev["atk"], Color(1, 0.6, 0.3))
		"game_over":
			pass


func _uname(uid: int) -> String:
	var u := eng.state.find_unit(uid)
	if u == null:
		return "?"
	return ("il tuo " if u.owner == HUMAN else "") + u.name()


func _log(s: String) -> void:
	var l := UIKit.label(s, 14, Color(0.78, 0.82, 0.95))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.custom_minimum_size = Vector2(256, 0)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	log_box.add_child(l)
	while log_box.get_child_count() > 5:
		var c := log_box.get_child(0)
		log_box.remove_child(c)
		c.queue_free()


func _banner(text: String, col: Color, hold: float, fs: int = 44) -> void:
	var l := UIKit.label(text, fs, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.08))
	l.add_theme_constant_override("outline_size", 10)
	l.size = Vector2(W(), 80)
	l.position = Vector2(0, H() * 0.5 - 40)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(1.4, 1.4)
	l.modulate.a = 0.0
	fx.add_child(l)
	var tw := l.create_tween()
	tw.set_parallel()
	tw.tween_property(l, "scale", Vector2.ONE, d(0.18)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 1.0, d(0.12))
	tw.chain().tween_interval(d(hold))
	tw.chain().tween_property(l, "modulate:a", 0.0, d(0.18))
	await tw.finished
	l.queue_free()


func _toast(text: String) -> void:
	var l := UIKit.label(text, 18, Color(1, 0.75, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	l.size = Vector2(W(), 30)
	l.position = Vector2(0, H() * 0.5 + 50)
	fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


func _float_text(at: Vector2, text: String, col: Color) -> void:
	var l := UIKit.label(text, 26, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	l.size = Vector2(260, 34)
	l.position = at - Vector2(130, 17)
	fx.add_child(l)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 56, d(1.1))
	tw.tween_property(l, "modulate:a", 0.0, d(0.6)).set_delay(d(0.6))
	tw.chain().tween_callback(l.queue_free)


func _burst(at: Vector2, col: Color, n: int = 12) -> void:
	for i in n:
		var p := ColorRect.new()
		p.color = col.lightened(randf() * 0.4)
		p.size = Vector2(6, 6)
		p.position = at
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.rotation = randf() * TAU
		fx.add_child(p)
		var dir := Vector2.from_angle(randf() * TAU) * randf_range(50, 130)
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "position", at + dir, d(0.45)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 0.0, d(0.45))
		tw.chain().tween_callback(p.queue_free)


func _line_fx(a: Vector2, b: Vector2, col: Color) -> void:
	var ln := Line2D.new()
	ln.points = PackedVector2Array([a, b])
	ln.width = 6
	ln.default_color = Color(col, 0.8)
	fx.add_child(ln)
	var tw := ln.create_tween()
	tw.tween_property(ln, "modulate:a", 0.0, d(0.5))
	tw.tween_callback(ln.queue_free)


func _shake(uid: int) -> void:
	if not unit_views.has(uid):
		return
	var v: UnitView = unit_views[uid]
	var base := v.position
	var tw := v.create_tween()
	for i in 6:
		tw.tween_property(v, "position", base + Vector2(randf_range(-10, 10), randf_range(-6, 6)), d(0.04))
	tw.tween_property(v, "position", base, d(0.05))


func _show_card_center(pid: String, caption: String, hold: float) -> void:
	var cv := CardView.new()
	cv.interactive = false
	cv.setup(pid, Vector2(200, 280))
	cv.position = Vector2(W() * 0.5 - 100, H() * 0.5 - 140)
	cv.pivot_offset = Vector2(100, 140)
	cv.scale = Vector2(0.5, 0.5)
	cv.modulate.a = 0.0
	fx.add_child(cv)
	if caption != "":
		var l := UIKit.label(caption, 26, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		l.size = Vector2(200, 30)
		l.position = Vector2(0, -36)
		cv.add_child(l)
	var tw := cv.create_tween()
	tw.set_parallel()
	tw.tween_property(cv, "scale", Vector2.ONE, d(0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(cv, "modulate:a", 1.0, d(0.15))
	tw.chain().tween_interval(d(hold))
	tw.chain().tween_property(cv, "modulate:a", 0.0, d(0.15))
	await tw.finished
	cv.queue_free()


func _spawn_block_fx(p: int, n: int) -> void:
	var lv: int = eng.state.players[p].leader.uid
	var base := _center_of(lv) + (Vector2(-230, -40) if p == HUMAN else Vector2(-230, 0))
	for i in n:
		var b := CardView.new()
		b.face_up = false
		b.interactive = false
		b.setup("", Vector2(64, 90))
		b.position = base + Vector2(i * 30, 0)
		fx.add_child(b)
		block_fx.append(b)
		UIKit.fade_in(b, 0.15)


func _reveal_block_fx(ids: Array, total: int) -> void:
	for i in mini(ids.size(), block_fx.size()):
		var old: CardView = block_fx[i]
		var cv := CardView.new()
		cv.interactive = false
		cv.setup(ids[i], Vector2(64, 90))
		cv.position = old.position
		cv.badge = "+%d" % int(CardDB.card(ids[i]).get("block", 0))
		fx.add_child(cv)
		old.queue_free()
		block_fx[i] = cv
	if not ids.is_empty():
		_float_text(block_fx[0].position + Vector2(60, -10), "BLOCK +%d" % total, UIKit.GOLD)
		UIKit.sfx("block", 1.2)
		await _wait(0.5)


func _clear_block_fx() -> void:
	for b in block_fx:
		if is_instance_valid(b):
			b.queue_free()
	block_fx.clear()


# ------------------------------------------------------------------ sovrapposizioni

func _close_overlay_if(kind: String) -> void:
	if overlay != null and is_instance_valid(overlay) and overlay.get_meta("kind", "") != kind:
		overlay.queue_free()
		overlay = null


func _new_overlay(kind: String) -> Control:
	if overlay != null and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(0.01, 0.01, 0.05, 0.82)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.set_meta("kind", kind)
	add_child(overlay)
	return overlay


func _show_mulligan() -> void:
	var ov := _new_overlay("mulligan")
	var t := UIKit.title("MULLIGAN", 40)
	t.size = Vector2(W(), 60)
	t.position = Vector2(0, 40)
	ov.add_child(t)
	var sub := UIKit.label("Tocca le carte da rimettere nel mazzo: ne peschi altrettante. Puoi farlo una sola volta.", 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	sub.size = Vector2(W(), 30)
	sub.position = Vector2(0, 100)
	ov.add_child(sub)
	var hand: Array = eng.state.players[HUMAN].hand
	var cw := 170.0
	var x0 := W() * 0.5 - (hand.size() * (cw + 16) - 16) * 0.5
	for i in hand.size():
		var inst: Dictionary = hand[i]
		var cv := CardView.new().setup(inst["printing"], Vector2(cw, cw * 1.4))
		cv.position = Vector2(x0 + i * (cw + 16), 160)
		cv.dim = inst["uid"] in mull_sel
		cv.badge = "CAMBIA" if inst["uid"] in mull_sel else ""
		var uid: int = inst["uid"]
		cv.clicked.connect(func(_v):
			if uid in mull_sel:
				mull_sel.erase(uid)
			else:
				mull_sel.append(uid)
			UIKit.sfx("click")
			_show_mulligan())
		ov.add_child(cv)
	var info := UIKit.label("Inizia %s" % ("tu" if eng.state.first_player == HUMAN else "la CPU (tu peschi al primo turno)"), 20, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	info.size = Vector2(W(), 30)
	info.position = Vector2(0, 160 + cw * 1.4 + 20)
	ov.add_child(info)
	var b := UIKit.button("Conferma (%d da cambiare)" % mull_sel.size(), func():
		var u := mull_sel.duplicate()
		mull_sel.clear()
		overlay.queue_free()
		overlay = null
		_act({"type": "mulligan", "p": HUMAN, "uids": u}), Vector2(340, 60))
	b.position = Vector2(W() * 0.5 - 170, H() - 110)
	ov.add_child(b)


func _show_scry() -> void:
	if overlay != null and is_instance_valid(overlay) and overlay.get_meta("kind", "") == "scry":
		return
	var ov := _new_overlay("scry")
	var ch: Dictionary = eng.state.choices[0]
	var t := UIKit.title("PRIMA CARTA DEL MAZZO", 34)
	t.size = Vector2(W(), 50)
	t.position = Vector2(0, 50)
	ov.add_child(t)
	var top_pid := String(ch["id"])
	for inst in eng.state.players[HUMAN].deck:
		if inst["uid"] == ch["uid"]:
			top_pid = inst["printing"]
	var cv := CardView.new().setup(top_pid, Vector2(220, 308))
	cv.position = Vector2(W() * 0.5 - 110, 120)
	ov.add_child(cv)
	var hb := HBoxContainer.new()
	hb.position = Vector2(W() * 0.5 - 250, 450)
	hb.add_child(UIKit.button("Lascia in cima", func(): _act({"type": "scry", "p": HUMAN, "bottom": false}), Vector2(240, 60)))
	hb.add_child(UIKit.button("Metti in fondo", func(): _act({"type": "scry", "p": HUMAN, "bottom": true}), Vector2(240, 60)))
	ov.add_child(hb)


func _open_pause() -> void:
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.75)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var vb := VBoxContainer.new()
	vb.position = Vector2(W() * 0.5 - 150, H() * 0.5 - 140)
	vb.add_child(UIKit.title("PAUSA", 40))
	vb.add_child(UIKit.button("Riprendi", func(): ov.queue_free(), Vector2(300, 60)))
	var spd = UIKit.button("Modalità rapida: %s" % ("SÌ" if UIKit.profile().settings().get("fast_mode", false) else "NO"), func(): pass, Vector2(300, 60))
	spd.pressed.connect(func():
		UIKit.profile().set_setting("fast_mode", not UIKit.profile().settings().get("fast_mode", false))
		spd.text = "Modalità rapida: %s" % ("SÌ" if UIKit.profile().settings().get("fast_mode", false) else "NO"))
	vb.add_child(spd)
	vb.add_child(UIKit.button("Abbandona (nessun credito)", func():
		UIKit.profile().pd.abandon_match(my_deck["leader"])
		UIKit.go(get_tree(), "menu"), Vector2(300, 60)))
	ov.add_child(vb)


func _show_results() -> void:
	var w := eng.state.winner
	var result := "draw" if w == 2 else ("win" if w == HUMAN else "loss")
	var rew = UIKit.profile().pd.finish_match(result, difficulty, my_deck["leader"])
	UIKit.sfx("win" if result == "win" else "lose")
	var ov := ColorRect.new()
	ov.color = Color(0.01, 0.01, 0.05, 0.0)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	ov.create_tween().tween_property(ov, "color:a", 0.85, 0.4)
	var vb := VBoxContainer.new()
	vb.position = Vector2(W() * 0.5 - 260, 50)
	vb.custom_minimum_size = Vector2(520, 0)
	ov.add_child(vb)
	var title_text: String = {"win": "VITTORIA", "loss": "SCONFITTA", "draw": "PAREGGIO"}[result]
	var tl := UIKit.title(title_text, 72)
	tl.add_theme_color_override("font_color", UIKit.GOLD if result == "win" else (Color(1, 0.45, 0.4) if result == "loss" else UIKit.ACCENT))
	vb.add_child(tl)
	vb.add_child(UIKit.label("Crediti ottenuti: +%d%s" % [rew["credits"], ("   Bonus prima vittoria: +%d" % rew["bonus"]) if rew["bonus"] > 0 else ""], 26, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UIKit.label("Saldo: %d crediti" % rew["balance"], 22, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var me: Dictionary = eng.state.players[HUMAN].stats
	var op: Dictionary = eng.state.players[CPU].stats
	var secs := (Time.get_ticks_msec() - start_msec) / 1000
	var st := "Durata %d:%02d · Turni %d · Difficoltà %s\n\nTu: carte giocate %d · eliminazioni %d · Block %d · Reazioni %d · intercettazioni %d\nCPU: carte giocate %d · eliminazioni %d · Block %d · Reazioni %d · intercettazioni %d" % [
		secs / 60, secs % 60, eng.state.turn, {"easy": "Facile", "normal": "Normale", "hard": "Difficile"}[difficulty],
		me["cards_played"], me["eliminations"], me["blocks"], me["reactions"], me["intercepts"],
		op["cards_played"], op["eliminations"], op["blocks"], op["reactions"], op["intercepts"]]
	var sl := UIKit.label(st, 17, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.custom_minimum_size = Vector2(520, 0)
	vb.add_child(sl)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(UIKit.button("Rigioca", func(): get_tree().reload_current_scene(), Vector2(160, 60)))
	hb.add_child(UIKit.button("Shop", func(): UIKit.go(get_tree(), "shop"), Vector2(160, 60)))
	hb.add_child(UIKit.button("Menu", func(): UIKit.go(get_tree(), "menu"), Vector2(160, 60)))
	vb.add_child(hb)
	UIKit.fade_in(vb, 0.5)
