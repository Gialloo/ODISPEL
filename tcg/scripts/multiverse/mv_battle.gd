extends Control
## Multiverse TCG battle screen (you vs CPU). The engine (MVGame) runs as a coroutine; every
## decision of the human player arrives as a request from MVHuman and is answered here.
## Layout 1280x720 landscape, phone first: big cards, one tap per action, long press to zoom.

## Punto di vista: chi sta in basso (HUMAN) e chi in alto (CPU). Contro la CPU restano 0 e 1;
## in Hotseat si scambiano quando il dispositivo passa all'altro giocatore.
var HUMAN := 0
var CPU := 1
var hotseat := false
var agents: Array = []          # agenti MVHuman per giocatore (in Hotseat due)
var _modal_ov: Control = null   # finestrella di conferma (fine turno, menu): blocca il tavolo finché è aperta
var _curtain: Control = null    # schermata di passaggio: copre la mano finché il nuovo giocatore non tocca
var online: Dictionary = {}     # partita in rete: {seat, seed, decks, names} (vuoto = locale)
var remote: MVHuman = null      # l'avversario in rete: le sue risposte arrivano dal server
var _remote_req: Dictionary = {}
var _rq: Array = []             # risposte dell'avversario arrivate e non ancora applicate
var _my_seq := 0
var _r_seq := 0
var _sent_log: Array = []      # le mie risposte già inviate: si rimandano se l'avversario rientra
var _net_banner: Label = null
var _spectator := false         # guarda una partita online senza giocare (13/12/2026)
var auth := false               # partita con arbitro sul server: il motore gira là, qui c'è la copia locale
var mirror: MVStateCodec.Mirror = null
var _auth_rid := 0   # avviso fisso durante una caduta di rete
var _net_dead := false

var g: MVGame
var human: MVHuman
var ai: MVAI
var my_deck: Dictionary
var cpu_deck: Dictionary
# annulla contro la CPU (QoL 9): la partita ha un seme fisso e la CPU non tira a caso,
# quindi rigiocando le stesse risposte si torna esattamente allo stesso punto
var _seed := 0
var _replay_log: Array = []      # risposte date in questa partita: {k, v, t}
var _replay_queue: Array = []    # risposte da rigiocare dopo un Annulla
var _replaying := false
var _watching := false          # replay dell'ultima partita (Profilo): le tue mosse si rigiocano da sole, con le animazioni
var _challenge := ""             # Sfida in corso (MVChallenges): una posizione da risolvere in un turno
var _arena := false              # partita dell'Arena: il risultato conta per la corsa (mv_modes)
var _tutorial := false           # partita guidata (Tutorial): un consiglio alla prima occasione di ogni mossa
var _tips_seen := {}
var _ai_delay := 0.0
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
var side_scroll: ScrollContainer
var info: Label
var banner: Label
var log_box: RichTextLabel
var zoom: Control
var table: TableView
var hud_me: MVHud
var hud_op: MVHud
## Disposizione «arena» (richiesta dell'autore, 14/12/2026, riferimenti Shadowverse: Worlds Beyond): Champion in alto
## e in basso al centro con lo scudo dei Sigilli, due file al centro su un palco a tutto schermo, Energia e pulsante
## rotondo di fine turno a destra, contatori mano/mazzo/scarti agli angoli, mano a ventaglio in basso a destra.
## La disposizione precedente resta: Impostazioni › «Tavolo classico».
var _stage := true
var end_round: Button
var _arena_cx := 0.0
var _arena_band := Rect2()
var _end_tw: Tween
var cnt_me: MVHud
var cnt_op: MVHud
var name_me: Label
var name_op: Label
var big_ov: Control             # zoom grande della carta (mouse / tocco)
var viewer: Control             # colonna sinistra: ultima carta indicata, sempre visibile (come OPTCGSim)
var _viewer_unit = null
var _viewer_card = null
var deck_me: MVPile
var disc_me: MVPile
var seal_me: MVPile
var deck_op: MVPile
var disc_op: MVPile
var seal_op: MVPile
var log_bg: Panel
var info_bg: Panel
var name_bgs: Array = []
var hint_lbl: Label
var _detail_unit = null
var _detail_card = null
var turn_lbl: Label
var arrow: MVArrow            # freccia di mira dalla carta scelta al bersaglio (Hearthstone/Shadowverse)
var _arrow_col := Color(1, 0.85, 0.3)
var _sel_view: MVCardView = null
var fx: Control                 # effetti sopra il tavolo (scintille, carte che si spezzano): sopravvivono al refresh
var preview: Control            # carta ingrandita al passaggio del mouse
var _views := {}                # unità/Leader -> vista corrente
var _view_pos := {}             # unità/Leader o "h<iid>" -> posizione dell'ultimo refresh (per le animazioni)
var _hover_inst = null          # carta in mano sotto il mouse: anteprima del costo sulle gemme
var _hover_view: MVCardView = null
var _anim_delay := 0.0
var _leader_boost := {}         # controller -> alone forte del Leader dopo un'azione importante (si spegne da solo)
var _prev_pos := {}             # posizioni del refresh precedente: servono per le carte appena distrutte


func _ready() -> void:
	theme = UIKit.theme()
	_apply_palette()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	UIKit.background(self, Color(0.45, 0.35, 1.0), false)
	MVCards.load_all()
	var cfg: Dictionary = UIKit.profile().match_config if UIKit.profile().match_config != null else {}
	difficulty = cfg.get("difficulty", "normal")
	_tutorial = bool(cfg.get("mv_tutorial", false))
	_seed = int(cfg.get("mv_seed", 0))
	_replay_queue = (cfg.get("mv_replay", []) as Array).duplicate(true) if cfg.get("mv_replay", null) is Array else []
	var undo_cpu := String(cfg.get("mv_replay_cpu", ""))
	for key in ["mv_seed", "mv_replay", "mv_replay_cpu"]:   # valgono una volta sola: «Gioca ancora» riparte da zero
		cfg.erase(key)
	my_deck = MVCards.deck(cfg.get("mv_deck", "A1"))
	if cfg.get("mv_custom", null) is Dictionary:   # mazzo costruito dal giocatore (Deck Builder Multiverse)
		my_deck = cfg["mv_custom"].duplicate(true)
		my_deck["id"] = "custom"
	if my_deck.is_empty():
		my_deck = MVCards.decks[0]
	var others := MVCards.decks.filter(func(d): return d["id"] != my_deck["id"])
	cpu_deck = MVCards.deck(cfg.get("mv_cpu_deck", "")) if cfg.has("mv_cpu_deck") else others[randi() % others.size()]
	if undo_cpu != "":
		cpu_deck = MVCards.deck(undo_cpu)
	if cfg.get("mv_watch", null) is Dictionary:
		var w: Dictionary = cfg["mv_watch"]
		cfg.erase("mv_watch")
		_watching = true
		difficulty = String(w.get("difficulty", "normal"))
		_seed = int(w.get("seed", 0))
		_replay_queue = (w.get("log", []) as Array).duplicate(true)
		my_deck = (w["my_deck"] as Dictionary).duplicate(true)
		cpu_deck = (w["cpu_deck"] as Dictionary).duplicate(true)
	_challenge = String(cfg.get("mv_challenge", ""))
	_arena = bool(cfg.get("mv_arena", false))
	if _challenge != "":
		var cds: Array = MVChallenges.decks(_challenge)
		my_deck = cds[0]
		cpu_deck = cds[1]
	hotseat = bool(cfg.get("mv_hotseat", false))
	if cfg.get("mv_online", null) is Dictionary:
		online = cfg["mv_online"]
		HUMAN = int(online["seat"])
		CPU = 1 - HUMAN
		auth = bool(online.get("auth", false))
		_spectator = bool(online.get("spectator", false))
		if auth:
			# il mazzo avversario resta segreto: si conosce solo il suo Leader
			my_deck = online["deck"]
			cpu_deck = {"id": "opp", "name": "", "leader": String(online["leaders"][CPU]), "cards": []}
		else:
			my_deck = online["decks"][HUMAN]
			cpu_deck = online["decks"][CPU]
	human = MVHuman.new()
	ai = MVAI.new({"easy": "BALANCED", "normal": "ADAPTIVE", "hard": "ADAPTIVE"}.get(difficulty, "ADAPTIVE"))
	ai.reserve_block = difficulty != "easy"
	ai.expert = difficulty == "hard"     # Difficile = CPU Esperta (vince il 54% contro la normale a parità di mazzo)
	ai.think_delay = 0.9 / maxf(0.25, UIKit.profile().anim_speed())
	if hotseat:
		agents = [human, MVHuman.new()]
		if cfg.get("mv_custom2", null) is Dictionary:
			cpu_deck = cfg["mv_custom2"].duplicate(true)
			cpu_deck["id"] = "custom2"
	else:
		agents = [human, null]
	if not online.is_empty():
		if auth:
			mirror = MVStateCodec.Mirror.new(online["leaders"])
			g = mirror.g
		else:
			remote = MVHuman.new()
			agents = [human, remote] if HUMAN == 0 else [remote, human]
			var d0: Dictionary = online["decks"][0]
			var d1: Dictionary = online["decks"][1]
			g = MVGame.new([d0["cards"], d1["cards"]], [d0["leader"], d1["leader"]], agents, int(online["seed"]))
			remote.request.connect(_on_remote_request)
		var net := MVNet.get_session(get_tree())
		net.relay.connect(_on_relay)
		for m in net.backlog:
			_on_relay(m)
		net.backlog.clear()
		net.chat.connect(_on_net_chat)
		net.peer_left.connect(_on_net_peer_left)
		net.room_closed.connect(_on_net_room_closed)
		net.disconnected.connect(_on_net_disconnected)
		net.peer_away.connect(_on_net_peer_away)
		net.peer_back.connect(_on_net_peer_back)
		net.resumed.connect(_on_net_resumed)
		net.reconnecting.connect(_on_net_reconnecting)
		net.in_match = true
	else:
		if not hotseat:
			if _seed == 0:
				_seed = randi_range(1, 2000000000)
			_replaying = not _replay_queue.is_empty() and not _watching
		g = MVGame.new([my_deck["cards"], cpu_deck["cards"]], [my_deck["leader"], cpu_deck["leader"]], [human, agents[1] if hotseat else ai], _seed)
		if _challenge != "":
			MVChallenges.apply(g, _challenge)
		if _replaying:
			_ai_delay = ai.think_delay
			ai.think_delay = 0.0
	# arena ibrida (§3): Grand Arena + ambiente delle due Fazioni (in alto l'avversario, in basso tu)
	var arena := MVArenaBG.new()
	arena.top_faction = String(MVCards.leader(cpu_deck["leader"]).get("arch", ""))
	arena.bottom_faction = String(MVCards.leader(my_deck["leader"]).get("arch", ""))
	add_child(arena)
	move_child(arena, 1)
	human.request.connect(_on_request.bind(HUMAN))
	if hotseat:
		agents[1].request.connect(_on_request.bind(1))
	g.changed.connect(func(): _dirty = true)
	g.game_over.connect(_on_over)
	UIKit.profile().pd.begin_match()
	start_msec = Time.get_ticks_msec()
	_stage = not bool(_setting("classic_table", false))
	_build_ui()
	resized.connect(func(): _dirty = true)
	UIKit.music("play", arena.bottom_faction if arena.bottom_faction != "" else "menu")   # tema della tua Fazione
	_intro_lines()
	if not auth:
		g.play(_challenge != "")


# ------------------------------------------------------------------ voci dei Leader (bozza demo, §7-§8)

var _said := {}


## Presentazione: prima il Leader avversario (battuta di rivalità se c'è), poi il tuo. Rare e disattivabili.
func _intro_lines() -> void:
	var me := String(my_deck["leader"])
	var op := String(cpu_deck["leader"])
	var k := "vs_" + me if MVStory.line(op, "vs_" + me) != "" else "intro"
	get_tree().create_timer(0.8).timeout.connect(func(): _leader_line(CPU, op, k))
	get_tree().create_timer(3.6).timeout.connect(func(): _leader_line(HUMAN, me, "intro"))


func _leader_line(p: int, lid: String, key: String) -> void:
	var text := MVStory.line(lid, key)
	if text == "" or not is_inside_tree() or not bool(UIKit.profile().settings().get("voices", true)):
		return
	UIKit.music("speak", lid, MVStory.line_en(lid, key))
	var l := UIKit.label("%s: %s" % [MVCards.name(MVCards.leader(lid)), text], 16, MVFx.LEADER_SIGNATURE.get(lid, {"col": UIKit.TEXT})["col"].lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UIKit.box(Color(GRAPHITE, 0.9), Color(MVFx.LEADER_SIGNATURE.get(lid, {"col": UIKit.GOLD})["col"], 0.8), 14, 2))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size = Vector2(minf(560, W() - LEFT_W - RIGHT_W - 40), 0)
	pill.add_child(l)
	fx.add_child(pill)
	pill.position = Vector2(LEFT_W + 20, 150 if p == CPU else H() - 260)
	if _stage and _arena_cx > 0.0:   # arena: la battuta sta al centro del palco, sotto o sopra il suo Champion
		pill.position.x = _arena_cx - pill.get_combined_minimum_size().x * 0.5
	pill.modulate.a = 0.0
	var tw := pill.create_tween()
	tw.tween_property(pill, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.6)
	tw.tween_property(pill, "modulate:a", 0.0, 0.4)
	tw.tween_callback(pill.queue_free)
	_boost_leader(p)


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
	for i in 6:
		var pl := MVPile.new()
		add_child(pl)
		[func(x): deck_me = x, func(x): disc_me = x, func(x): seal_me = x, func(x): deck_op = x, func(x): disc_op = x, func(x): seal_op = x][i].call(pl)
	insp_bg = Panel.new()
	insp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insp_bg.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("0A1019", 0.98), Color(GOLD_ACCENT), 16, false))
	add_child(insp_bg)
	viewer = Control.new()
	viewer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(viewer)
	pile_top = Control.new()   # sopra le pile: ultima carta degli Scarti e contatori, rifatti a ogni aggiornamento
	pile_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	pile_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pile_top)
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
	log_bg.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("090F18", 0.98), Color(SILVER), 14, false))
	add_child(log_bg)
	info_bg = Panel.new()
	info_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_bg.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("0A1019", 0.99), Color(GOLD_ACCENT), 14, true))
	add_child(info_bg)
	action_bg = Panel.new()
	action_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_bg.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("090F18", 0.98), Color(SILVER), 14, false))
	add_child(action_bg)
	for i in 2:
		var nb := Panel.new()
		nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nb.add_theme_stylebox_override("panel", UIKit.premium_surface(Color(GRAPHITE, 0.88), Color(SILVER), 10, false))
		add_child(nb)
		name_bgs.append(nb)
	move_child(info_bg, mini(turn_lbl.get_index(), banner.get_index()))   # dietro a turno e istruzioni, non sopra
	for nb2 in name_bgs:
		move_child(nb2, name_op.get_index())
	hint_lbl = UIKit.label("", 14, UIKit.ACCENT)
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint_lbl)
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_active = false
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_box.add_theme_font_size_override("normal_font_size", 13)
	log_box.add_theme_font_size_override("bold_font_size", 13)
	log_box.add_theme_font_override("bold_font", UIKit.font("bold"))
	log_box.add_theme_color_override("default_color", Color(0.78, 0.8, 0.9))
	add_child(log_box)
	side_scroll = ScrollContainer.new()
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	side_scroll.follow_focus = true
	side_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(side_scroll)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.add_child(side)
	end_round = Button.new()
	end_round.text = tr("End turn")
	end_round.visible = false
	end_round.focus_mode = Control.FOCUS_ALL
	end_round.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_round.add_theme_font_override("font", UIKit.font("display"))
	end_round.pressed.connect(_try_end_turn)
	add_child(end_round)
	var menu_b := UIKit.button("Menu", _battle_menu, Vector2(64, 40), 15)
	_style_battle_button(menu_b, GOLD_ACCENT)
	menu_b.position = Vector2(8, 8)
	add_child(menu_b)
	_log_open = not DisplayServer.is_touchscreen_available()   # telefono: registro chiuso, si apre a richiesta
	log_btn = UIKit.button(tr("Log"), _toggle_log, Vector2(96, 40), 14)
	_style_battle_button(log_btn, SILVER)
	log_btn.position = Vector2(76, 8)
	add_child(log_btn)
	help_btn = UIKit.button("?", _toggle_rules, Vector2(34, 40), 18)
	_style_battle_button(help_btn, GOLD_ACCENT)
	help_btn.position = Vector2(176, 8)
	add_child(help_btn)
	if not online.is_empty() and not _spectator:   # emote: 6 frasi fisse, l'avversario si può silenziare (QoL 13/12/2026)
		var eb := UIKit.button(tr("Emote"), _emote_panel, Vector2(96, 40), 14)
		eb.position = Vector2(216, 8)
		add_child(eb)
	fx = Control.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx)
	arrow = MVArrow.new()
	add_child(arrow)
	preview = Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.visible = false
	add_child(preview)
	zoom = Control.new()
	zoom.set_anchors_preset(Control.PRESET_FULL_RECT)
	zoom.visible = false
	add_child(zoom)
	_dirty = true


var _pad_key = null  # ultima carta col cursore di tastiera/controller


## Timer del turno online (QoL 13/12/2026): 90 s per turno più 3 minuti di riserva a partita.
## Finito il tempo, il gioco risponde da solo con la scelta più prudente (passa, nessuna difesa, fine turno).
const TURN_SECONDS := 90.0
const RESERVE_SECONDS := 180.0
var _clock_turn := -1
var _turn_left := TURN_SECONDS
var _reserve_left := RESERVE_SECONDS
var _clock_lbl: Label


func _tick_clock(d: float) -> void:
	if online.is_empty() or g == null or not g.result.is_empty() or results_shown:
		return
	if req.is_empty() or g.active != HUMAN and String(req.get("kind", "")) == "main":
		return
	if g.turn != _clock_turn and g.active == HUMAN:
		_clock_turn = g.turn
		_turn_left = TURN_SECONDS
	if _turn_left > 0.0:
		_turn_left -= d
	else:
		_reserve_left -= d
	if _clock_lbl == null:
		_clock_lbl = UIKit.label("", 20, UIKit.GOLD)
		_clock_lbl.position = Vector2(320, 14)
		add_child(_clock_lbl)
	var left := maxf(0.0, _turn_left) if _turn_left > 0.0 else maxf(0.0, _reserve_left)
	_clock_lbl.text = (tr("Time %d s") if _turn_left > 0.0 else tr("Reserve %d s")) % int(ceil(left))
	_clock_lbl.add_theme_color_override("font_color", UIKit.DANGER if left <= 15.0 else UIKit.GOLD)
	if _turn_left <= 0.0 and _reserve_left <= 0.0:
		_answer(timeout_answer(req))


## La risposta più prudente per ogni tipo di richiesta (sempre valida per MVNetCodec.validate).
static func timeout_answer(r: Dictionary):
	var opts: Array = r.get("options", [])
	match String(r.get("kind", "")):
		"main":
			return {"type": "end"}
		"dp":
			return "1E1D"
		"counter_choice":
			return "COUNTER"
		"order_top":
			return (r.get("cards", []) as Array)[0]
		"hand_pick":
			return opts.slice(0, int(r.get("min", 0)))
		"targets":
			return [] if bool(r.get("optional", false)) or opts.is_empty() else opts.slice(0, 1)
		"redirect", "defend", "guard":
			return opts[0] if bool(r.get("forced", false)) and not opts.is_empty() else null
	return false


func _process(_d: float) -> void:
	_tick_clock(_d)
	# ricorda l'ultima carta col cursore: le viste possono sparire prima del refresh
	var fo := get_viewport().gui_get_focus_owner()
	if fo is MVCardView:
		var cv := fo as MVCardView
		_pad_key = cv.inst if cv.inst != null else cv.unit
	if _dirty:
		_dirty = false
		refresh()
		if _pad_active():
			call_deferred("_refocus", _pad_key)
	elif fo == null and _pad_active():
		# il cursore è sparso (vista ricostruita fuori dal refresh): lo rimetto sulla carta
		_refocus(_pad_key)


func _pad_active() -> bool:
	var pn := get_node_or_null("/root/PadNav")
	return pn != null and bool(pn.get("active"))


func _refocus(key) -> void:
	var cur := get_viewport().gui_get_focus_owner()
	if cur != null and cur.is_visible_in_tree() and not (cur is MVCardView):
		return  # il cursore è già su un pulsante (es. Gioca): lo lascio lì
	var first: MVCardView = null
	for v in _all_views(self):
		if not (v.interactive and v.is_visible_in_tree()):
			continue
		if first == null:
			first = v
		if key != null and (is_same(v.inst, key) or is_same(v.unit, key)):
			v.focus_mode = Control.FOCUS_ALL
			v.grab_focus()
			return
	if first != null and (cur == null or not cur.is_visible_in_tree()):
		first.focus_mode = Control.FOCUS_ALL
		first.grab_focus()


func _all_views(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is MVCardView:
			out.append(c)
		out.append_array(_all_views(c))
	return out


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
	for ch in pile_top.get_children():
		ch.queue_free()
	# Zone fisse (mappa dell'autore, 11/12/2026, per PC e telefono):
	#  alto a sinistra: Menu, Registro, «?» e sotto l'ispettore della carta (il registro, se aperto, in basso);
	#  centro: le due file di Personaggi, con davanti a ogni lato la riga Sigilli · Leader · Mazzo · Scarti (OPTCGSim);
	#  alto a destra: Energia della CPU e fascia del turno; basso a destra: la tua Energia e i pulsanti, staccati dalla mano;
	#  basso al centro: la tua mano. Il centro del tavolo resta libero per frecce e animazioni.
	var w := W()
	var h := H()
	var left_w := LEFT_W
	var right_w := RIGHT_W
	var fx0 := left_w + 8
	var fx1 := w - right_w - 8
	var fw := fx1 - fx0
	# Su telefoni in orizzontale riduco le fasce verticali per mantenere visibili
	# entrambe le linee di Personaggi, i Leader e una parte utile della mano.
	var compact_battle := h < 520.0
	var rowh := clampf(h * 0.19, 68.0, 140.0) if compact_battle else 140.0
	var lh := rowh
	var lw := lh / 1.4
	var band := clampf(h * 0.05, 16.0, 26.0) if compact_battle else 26.0
	var ch_ := clampf((h - 2.0 * rowh - band - 12.0 - 64.0) / 2.0, 48.0, 220.0) if compact_battle else clampf((h - 2 * rowh - band - 24) / 2.0, 110, 220)
	var cw := minf(ch_ / 1.4, (fw - 6 * 10) / 5.0)
	ch_ = cw * 1.4
	var y_op_row := 4.0
	var y_op := y_op_row + rowh + 6
	var y_me := y_op + ch_ + band
	var cx := (fx0 + fx1) * 0.5
	var y_me_row_override := 0.0
	if _stage:
		# palco a tutto schermo: colonna destra (Energia, fine turno, azioni), campo centrato nel resto
		right_w = ARENA_RIGHT_W
		fx0 = 12.0
		fx1 = w - right_w - 8.0
		fw = fx1 - fx0
		cx = (fx0 + fx1) * 0.5
		rowh = clampf(h * 0.17, 74.0, 128.0)
		lh = rowh
		lw = lh / 1.4
		y_op_row = 6.0
		y_op = y_op_row + lh + clampf(h * 0.02, 6.0, 16.0)
		var bottom_row := h - lh - 6.0
		var avail := bottom_row - clampf(h * 0.02, 6.0, 16.0) - y_op
		ch_ = minf(h * 0.25, (avail - 24.0) / 2.0)
		cw = minf(ch_ / 1.4, (minf(fw, 900.0) - 4 * 14.0) / 5.0)
		ch_ = cw * 1.4
		band = avail - 2.0 * ch_
		# il campo non passa mai sotto l'ispettore della colonna sinistra
		cx = maxf(cx, LEFT_W + 14.0 + (5.0 * cw + 4.0 * clampf(cw * 0.1, 8.0, 16.0)) * 0.5)
		y_me = y_op + ch_ + band
		y_me_row_override = bottom_row
	_band_y = y_op + ch_
	var y_me_row := y_me + ch_ + 6
	if _stage:
		y_me_row = y_me_row_override
	_hand_top = y_me_row
	var me: MVGame.Player = g.players[HUMAN]
	var op: MVGame.Player = g.players[CPU]
	var my_col: Color = MVCardView.ARCH_COLORS.get(String(me.leader.card()["arch"]), UIKit.ACCENT)
	var op_col: Color = MVCardView.ARCH_COLORS.get(String(op.leader.card()["arch"]), UIKit.ACCENT)
	var cost := -1
	if sel_card != null:
		cost = int(sel_card.card["cost"])
	elif _hover_inst != null and req.get("kind") == "main":
		cost = int(_hover_inst.card["cost"])
	# la tua riga: Sigilli | Leader | Mazzo | Scarti ... mano
	var sx := fx0
	seal_me.position = Vector2(sx, y_me_row)
	seal_me.size = Vector2(62, rowh)
	seal_me.set_state("seals", me.leader.seals, int(me.leader.card().get("seals", 5)), NEUTRAL, tr("Seals"))
	var lead_me_pos := Vector2(sx + 70, y_me_row)
	deck_me.position = Vector2(lead_me_pos.x + lw + 10, y_me_row)
	deck_me.size = Vector2(68, rowh)
	deck_me.set_state("deck", me.deck.size(), 0, NEUTRAL, tr("Deck"))
	disc_me.position = Vector2(deck_me.position.x + 74, y_me_row)
	disc_me.size = Vector2(68, rowh)
	disc_me.set_state("discard", me.discard.size(), 0, NEUTRAL, tr("Discard"))
	# riga della CPU, specchiata: dorsi della mano ... Scarti | Mazzo | Leader | Sigilli
	seal_op.position = Vector2(fx1 - 62, y_op_row)
	seal_op.size = Vector2(62, rowh)
	seal_op.set_state("seals", op.leader.seals, int(op.leader.card().get("seals", 5)), NEUTRAL, tr("Seals"))
	var lead_op_pos := Vector2(fx1 - 70 - lw, y_op_row)
	deck_op.position = Vector2(lead_op_pos.x - 10 - 68, y_op_row)
	deck_op.size = Vector2(68, rowh)
	deck_op.set_state("deck", op.deck.size(), 0, NEUTRAL, tr("Deck"))
	disc_op.position = Vector2(deck_op.position.x - 74, y_op_row)
	disc_op.size = Vector2(68, rowh)
	disc_op.set_state("discard", op.discard.size(), 0, NEUTRAL, tr("Discard"))
	if _stage:
		# Champion al centro; a destra lo scudo dei Sigilli; Mazzo e Scarti accanto (a sinistra i tuoi, a destra della CPU)
		var pw := clampf(lh * 0.5, 44.0, 62.0)
		var bw_ := clampf(lh * 0.52, 48.0, 66.0)
		lead_me_pos = Vector2(cx - lw * 0.5, y_me_row)
		seal_me.position = Vector2(lead_me_pos.x + lw + 10, y_me_row)
		seal_me.size = Vector2(bw_, lh)
		seal_me.set_state("seal_badge", me.leader.seals, int(me.leader.card().get("seals", 5)), my_col, tr("Seals"))
		disc_me.position = Vector2(lead_me_pos.x - 12 - pw, y_me_row)
		disc_me.size = Vector2(pw, lh)
		deck_me.position = Vector2(disc_me.position.x - 8 - pw, y_me_row)
		deck_me.size = Vector2(pw, lh)
		lead_op_pos = Vector2(cx - lw * 0.5, y_op_row)
		seal_op.position = Vector2(lead_op_pos.x + lw + 10, y_op_row)
		seal_op.size = Vector2(bw_, lh)
		seal_op.set_state("seal_badge", op.leader.seals, int(op.leader.card().get("seals", 5)), op_col, tr("Seals"))
		deck_op.position = Vector2(seal_op.position.x + bw_ + 12, y_op_row)
		deck_op.size = Vector2(pw, lh)
		disc_op.position = Vector2(deck_op.position.x + pw + 8, y_op_row)
		disc_op.size = Vector2(pw, lh)
	# colonna destra: Energia CPU in alto, la tua in basso
	var rx := w - right_w + 2
	hud_op.position = Vector2(rx, 6)
	hud_op.size = Vector2(right_w - 10, 96)
	hud_op.set_state(op, _who(CPU), NEUTRAL, g.active == CPU and g.result.is_empty(), -1)
	hud_me.position = Vector2(rx, h - 110)
	hud_me.size = Vector2(right_w - 10, 104)
	hud_me.set_state(me, "", NEUTRAL, g.active == HUMAN and g.result.is_empty(), cost)
	for x in [cnt_me, cnt_op, name_me, name_op] + name_bgs:
		x.visible = false
	var end_d := clampf(h * 0.16, 84.0, 116.0)
	var mid_y := y_op + ch_ + band * 0.5
	if _stage:
		# colonna destra: contatori CPU in alto, Energia CPU, fine turno rotondo all'altezza della linea centrale, la tua Energia
		var colw := right_w - 12.0
		hud_op.position = Vector2(rx + 2, mid_y - end_d * 0.5 - 12 - 84)
		hud_op.size = Vector2(colw, 84)
		hud_me.position = Vector2(rx + 2, mid_y + end_d * 0.5 + 12)
		hud_me.size = Vector2(colw, 100)
		cnt_op.visible = true
		cnt_op.position = Vector2(rx + 2, 6)
		cnt_op.size = Vector2(colw, 48)
		cnt_op.set_state(op, "", op_col, false, -1)
		cnt_me.visible = true
		cnt_me.position = Vector2(8, h - 54)
		cnt_me.size = Vector2(minf(colw, deck_me.position.x - 20), 48)
		cnt_me.set_state(me, "", my_col, false, -1)
		end_round.size = Vector2(end_d, end_d)
		end_round.position = Vector2(rx + 2 + (colw - end_d) * 0.5, mid_y - end_d * 0.5)
		end_round.pivot_offset = end_round.size * 0.5
		_style_end_round(end_d)
		_arena_cx = cx
		_arena_band = Rect2(fx0, y_op + ch_, fw, band)
	# tavolo: solo le due file di Personaggi
	var trect := Rect2(fx0 - 6, y_op - 6, fw + 12, y_me + ch_ + 6 - (y_op - 6))
	table.stage = _stage
	if _stage:
		trect = Rect2(0, 0, w, h)   # il palco copre tutto lo schermo
		table.stage_center = Vector2(cx, mid_y)
	table.configure(trect, _band_y + band * 0.5, op_col, my_col)
	table.quiet_slots = true
	table.slots_top = []
	table.slots_bottom = []
	table.used_top = op.field.size()
	table.used_bottom = me.field.size()
	table.glow_bottom = sel_card != null and String(sel_card.card["type"]) == "CH" and me.field.size() < MVGame.FIELD_SLOTS
	table.leaders = []
	_place(_unit_view(op.leader, Vector2(lw, lh)), op.leader, lead_op_pos, old_pos, -1)
	_place(_unit_view(me.leader, Vector2(lw, lh)), me.leader, lead_me_pos, old_pos, 1)
	var gap := (fw - 5 * cw) / 6.0
	var row_x0 := fx0 + gap
	if _stage:
		gap = clampf(cw * 0.1, 8.0, 16.0)   # file compatte e centrate
		row_x0 = cx - (5 * cw + 4 * gap) * 0.5
		table.stage_rows = [Rect2(Vector2(row_x0, y_op), Vector2(5 * cw + 4 * gap, ch_)), Rect2(Vector2(row_x0, y_me), Vector2(5 * cw + 4 * gap, ch_))]
	for i in MVGame.FIELD_SLOTS:
		var x := row_x0 + i * (cw + gap)
		table.slots_top.append(Rect2(Vector2(x, y_op) - trect.position, Vector2(cw, ch_)))
		table.slots_bottom.append(Rect2(Vector2(x, y_me) - trect.position, Vector2(cw, ch_)))
		if i < op.field.size():
			_place(_unit_view(op.field[i], Vector2(cw, ch_)), op.field[i], Vector2(x, y_op), old_pos, -1)
		if i < me.field.size():
			_place(_unit_view(me.field[i], Vector2(cw, ch_)), me.field[i], Vector2(x, y_me), old_pos, 1)
	_board_rect = Rect2(fx0 - 6, y_op - 6, fw + 12, y_me + ch_ - y_op + 12)
	table.queue_redraw()
	# mano della CPU: dorsi a ventaglio in alto a sinistra del tavolo
	var bw := 52.0
	var nb := op.hand.size()
	for i in nb:
		var back := MVCardView.new().setup_card({"id": "back", "arch": op.leader.card()["arch"]}, Vector2(bw, bw * 1.4))
		back.face_up = false
		back.interactive = false
		back.position = Vector2(fx0 + 10 + i * 30, y_op_row + 30 + absf(i - (nb - 1) * 0.5) * 2)
		if _stage:   # dorsi a ventaglio a sinistra del Champion avversario
			back.position = Vector2(lead_op_pos.x - 24 - bw - (nb - 1 - i) * 26, y_op_row + 18 + absf(i - (nb - 1) * 0.5) * 2)
		back.pivot_offset = back.size * 0.5
		back.rotation = deg_to_rad((i - (nb - 1) * 0.5) * -5.0)
		board.add_child(back)
	if _stage:
		_count_pill(Vector2(lead_op_pos.x - 24 - bw - maxi(0, nb - 1) * 26 - 8, y_op_row + 4), nb, tr("in hand"))
	else:
		_count_pill(Vector2(fx0 + 14 + maxi(0, nb - 1) * 30 + bw - 8, y_op_row + 18), nb, tr("in hand"))
	# Scarti: l'ultima carta scartata è scoperta e si può ispezionare; tenendola premuta (o col tasto destro) si apre l'elenco
	for pp in [[disc_me, me, HUMAN], [disc_op, op, CPU]]:
		var pile: MVPile = pp[0]
		var pl: MVGame.Player = pp[1]
		if pl.discard.is_empty():
			continue
		var top = pl.discard[pl.discard.size() - 1]
		var tc: Dictionary = top.card if top is Object else top
		var tv := MVCardView.new().setup_card(tc, Vector2(pile.size.x - 6, (pile.size.x - 6) * 1.4))
		tv.position = pile.position + Vector2(0, 26)
		var who: int = pp[2]
		tv.clicked.connect(func(vv): _set_detail(null, vv.card))
		tv.long_pressed.connect(func(_vv): _show_discard_list(who))
		tv.mouse_entered.connect(func(): if not DisplayServer.is_touchscreen_available(): _set_detail(null, tc))
		pile_top.add_child(tv)
		_count_pill(pile.position + Vector2(pile.size.x - 30, pile.size.y - 26), pl.discard.size(), "")
	# la tua mano: dagli Scarti al bordo del tavolo; la carta scelta sale e si ingrandisce
	var hand_top := y_me_row + 2
	var hh := clampf((h - hand_top) * 0.92, 56.0, 150.0) if compact_battle else clampf((h - hand_top) / 0.72, 120.0, 190.0)
	var hw := hh / 1.4
	var n := me.hand.size()
	var hx0 := disc_me.position.x + disc_me.size.x + 12
	var hspan := fx1 - hx0
	if _stage:
		# mano a ventaglio in basso a destra, dallo scudo dei Sigilli alla colonna destra
		hh = clampf(lh * 1.12, 76.0, 150.0)
		hw = hh / 1.4
		hand_top = h - hh - 6.0
		hx0 = seal_me.position.x + seal_me.size.x + 14
		hspan = w - right_w - 6.0 - hx0
	var step := minf(hw + 6, (hspan - hw) / maxf(1, n - 1)) if n > 1 else 0.0
	var hx := hx0 + maxf(0.0, (hspan - (step * (n - 1) + hw)) * 0.5)
	var sel_view: MVCardView = null
	for i in n:
		var inst = me.hand[i]
		var is_sel: bool = inst == sel_card and _drag_view == null
		var selected_scale := 1.0
		if is_sel:
			selected_scale = 1.32 if compact_battle else 1.5
		var sz := Vector2(hw, hh) * selected_scale
		var cv := MVCardView.new().setup_card(inst.card, sz)
		cv.inst = inst
		var target := Vector2(hx + i * step, hand_top)
		var mid := (n - 1) * 0.5
		if is_sel:
			target = Vector2(clampf(target.x - (sz.x - hw) * 0.5, fx0, fx1 - sz.x), h - sz.y - 6)
			sel_view = cv
		else:
			target.y += absf(i - mid) * absf(i - mid) * 2.0
		cv.selected = is_sel
		cv.pivot_offset = sz * 0.5
		if not is_sel:
			cv.rotation = deg_to_rad((i - mid) * 2.5)
		if req.get("kind") == "hand_pick" and inst in req.get("options", []):
			cv.highlight = TARGET
			cv.selected = inst in picked
		elif req.get("kind") == "main" and g.can_play(HUMAN, inst):
			cv.highlight = PLAYABLE
		elif req.get("kind") == "main":
			cv.dim = true
			cv.cost_blocked = int(inst.card["cost"]) > me.energy()
		if inst == sel_card and _drag_view != null:
			cv.modulate.a = 0.25   # la carta trascinata è sotto il dito: qui ne resta l'ombra
		cv.clicked.connect(_on_hand_click)
		cv.pressed_at.connect(_on_press)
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
			cv.position = deck_me.position   # carta pescata: esce dal mazzo
			cv.modulate.a = 0.0
			var tw := cv.create_tween()
			tw.tween_property(cv, "position", target, _t(0.3)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(cv, "modulate:a", 1.0, _t(0.2))
			UIKit.sfx("draw")
			MVFx.card_draw(fx, deck_me.position + deck_me.size * 0.5, target + sz * 0.5, my_col, 0.0)
		else:
			cv.position = target
	if sel_view != null:
		hand_box.move_child(sel_view, -1)
	_sel_view = sel_view
	_update_arrow()
	# colonna sinistra: pulsanti, ispettore, registro (aperto o chiuso)
	_layout_left()
	# colonna destra: fascia del turno, suggerimento breve, pulsanti sopra la tua Energia
	_build_side()
	banner.text = MVCards.localize(banner.text)
	info.text = MVCards.localize(info.text)
	turn_lbl.text = (tr("TURN %d") % g.turn) if g.turn > 0 else ""
	var iy := 60.0 if _stage else 108.0   # arena: la fascia del turno sale sotto i contatori della CPU
	info_bg.position = Vector2(rx - 4, iy)
	turn_lbl.position = Vector2(rx + 6, iy + 6)
	turn_lbl.size = Vector2(right_w - 24, 26)
	banner.position = Vector2(rx + 6, iy + 32)
	banner.size = Vector2(right_w - 24, 26)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	banner.add_theme_font_size_override("font_size", 16 if banner.text.length() > 16 else 18)
	info.position = Vector2(rx + 6, iy + 60)
	info.size = Vector2(right_w - 24, 60)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var ih := 0.0
	if info.text != "":
		ih = info.get_theme_font("font").get_multiline_string_size(info.text, HORIZONTAL_ALIGNMENT_LEFT, info.size.x, info.get_theme_font_size("font_size")).y + 10
	var info_max := 110.0
	if _stage:
		info_max = maxf(20.0, hud_op.position.y - 10.0 - iy - 66.0)
	info_bg.size = Vector2(right_w, (66.0 if banner.text != "" else 40.0) + minf(ih, info_max))
	if _stage and not end_round.visible:
		# testo lungo (difese, BURST...): la fascia si allunga e l'Energia della CPU scende sotto, mai sopra il testo
		info_bg.size.y = (66.0 if banner.text != "" else 40.0) + minf(ih, 190.0)
		info.size.y = info_bg.size.y - 60.0
		hud_op.position.y = maxf(hud_op.position.y, info_bg.position.y + info_bg.size.y + 8.0)
	_toast_top = info_bg.position.y + info_bg.size.y + 10
	var sh := 0.0
	for b in side.get_children():
		if not b.is_queued_for_deletion():
			sh += (b as Control).custom_minimum_size.y + 8
	# Le scelte numerose (difese, bersagli, abilità) scorrono nel pannello invece di invadere mano e tavolo.
	var side_h := minf(sh, maxf(112.0, h - _toast_top - 132.0))
	side_scroll.position = Vector2(rx - 2, h - 118 - side_h)
	side_scroll.size = Vector2(right_w - 8, side_h)
	side_scroll.visible = sh > 0.0
	side_scroll.scroll_vertical = 0
	# Il contenuto deve avere la stessa larghezza del viewport: prima i pulsanti
	# da 196 px superavano il VBox da 184 px e potevano venire tagliati sui telefoni.
	side.size = Vector2(right_w - 8, sh)
	action_bg.visible = sh > 0.0
	action_bg.position = side_scroll.position - Vector2(5, 9)
	action_bg.size = side_scroll.size + Vector2(10, 18)
	_toast_bottom = side_scroll.position.y - 8
	if _stage:
		# azioni sotto la tua Energia; se il pulsante rotondo non serve, salgono al suo posto e l'Energia scende
		var top := hud_me.position.y + hud_me.size.y + 10.0
		var bottom := h - 8.0
		if not end_round.visible:
			top = hud_op.position.y + hud_op.size.y + 10.0
			hud_me.position.y = h - hud_me.size.y - 6.0
			bottom = hud_me.position.y - 10.0
		side_h = minf(sh, maxf(60.0, bottom - top))
		side_scroll.position = Vector2(rx - 2, top)
		side_scroll.size = Vector2(right_w - 8, side_h)
		action_bg.position = side_scroll.position - Vector2(5, 9)
		action_bg.size = side_scroll.size + Vector2(10, 18)
		_toast_bottom = side_scroll.position.y - 8
	_show_events()


const LEFT_W := 214.0
const RIGHT_W := 206.0
const ARENA_RIGHT_W := 200.0
# Palette globale approvata dall'autore (11/12/2026): Graphite, Midnight Blue, Silver, Gold.
const GRAPHITE := Color("11151B")                # superfici e pannelli
const MIDNIGHT := Color("172638")                # profondità
const SILVER := Color("AEB9C6")                  # bordi e testi secondari
const GOLD_ACCENT := Color("C6A15B")             # solo accento: rarità, Leader, prestigio
const NEUTRAL := SILVER                          # cornici e pannelli: neutri; i colori accesi solo per gli stati
# Colori funzionali (mai usati da soli: sempre con icona o testo accanto)
# Colori funzionali: Emerald / Crimson; con la modalità daltonici (Impostazioni) blu e arancio Okabe-Ito,
# distinguibili con ogni tipo di daltonismo. I testi accanto (ESAUSTO, freccia, numeri) restano sempre.
static var PLAYABLE := Color(0.25, 0.88, 0.58, 0.9)   # Emerald: puoi giocarla / zona valida
static var READY := Color(0.25, 0.88, 0.58, 0.95)     # Emerald: può attaccare (stato Ready)
static var TARGET := Color(0.9, 0.2, 0.28, 1.0)       # Crimson: bersaglio valido / attacco che riesce
static var TARGET_WEAK := Color(1.0, 0.62, 0.25, 0.65) # arancio spento: bersaglio possibile ma troppo forte


static func _apply_palette() -> void:
	var cb := bool(UIKit.profile().pd.data["settings"].get("colorblind", false))
	MVCardView.apply_palette()
	PLAYABLE = Color("0072B2", 0.95) if cb else Color(0.25, 0.88, 0.58, 0.9)
	READY = Color("56B4E9", 0.95) if cb else Color(0.25, 0.88, 0.58, 0.95)
	TARGET = Color("E69F00", 1.0) if cb else Color(0.9, 0.2, 0.28, 1.0)
	TARGET_WEAK = Color("F0E442", 0.6) if cb else Color(1.0, 0.62, 0.25, 0.65)
var _hand_top := 560.0
var _board_rect := Rect2()
var _toast_top := 200.0
var _toast_bottom := 400.0
var _log_open := true
var log_btn: Button
var help_btn: Button
var insp_bg: Panel
var action_bg: Panel
var pile_top: Control
var _rules_ov: Control = null


## Colonna sinistra: Menu, Registro e «?» in alto; sotto l'ispettore della carta (alla Master Duel / MTG Arena);
## il registro compatto in basso, chiuso di partenza sul telefono.
func _layout_left() -> void:
	var h := H()
	var log_top := h * 0.7 if _log_open else h
	if _stage:
		log_top = maxf(h * 0.5, h - 60.0 - 170.0) if _log_open else h - 60.0   # registro corto, sopra i tuoi contatori
	insp_bg.position = Vector2(6, 54)
	insp_bg.size = Vector2(LEFT_W - 8, log_top - 54 - (8 if _log_open else 6))
	_layout_viewer(LEFT_W, log_top)
	if _stage:   # arena: l'ispettore compare solo quando indichi o tocchi una carta, il palco resta libero
		var on := _viewer_unit != null or (_viewer_card != null and not (_viewer_card as Dictionary).is_empty())
		insp_bg.visible = on
		viewer.visible = on
	hint_lbl.visible = false
	log_bg.visible = _log_open
	log_box.visible = _log_open
	log_btn.text = tr("Log") + (" ▾" if _log_open else " ▸")
	if not _log_open:
		return
	var log_bottom := h - 60.0 if _stage else h
	log_bg.position = Vector2(6, log_top)
	log_bg.size = Vector2(LEFT_W - 8, log_bottom - log_top - 6)
	log_box.position = Vector2(12, log_top + 6)
	log_box.size = Vector2(LEFT_W - 20, log_bottom - log_top - 16)
	log_box.text = _log_bbcode(6)


## Registro compatto: righe brevi con un segno colorato per tipo (giocata, attacco, distruzione, Sigillo, turno).
func _log_bbcode(nmax: int) -> String:
	var out: Array = []
	var src: Array = g.log_lines.slice(maxi(0, g.log_lines.size() - nmax * 2))
	for raw in src:
		var s := MVCards.localize(String(raw).replace("P0 ", _who(0) + ": ").replace("P1 ", _who(1) + ": ").replace("P0:", _who(0) + ":").replace("P1:", _who(1) + ":").replace("P0", _who(0)).replace("P1", _who(1)))
		if s.begins_with("---"):
			out.append("[color=#e8c060][b]%s[/b][/color]" % s.replace("-", "").strip_edges().trim_suffix(":").capitalize())
			continue
		var low := s.to_lower()
		var mark := "[color=#8a93b8]•[/color]"
		if "destr" in low:
			mark = "[color=#ff6a5a]✖[/color]"
		elif "attac" in low:
			mark = "[color=#ffb347]»[/color]"
		elif "sigill" in low or "seal" in low:
			mark = "[color=#ffd75e]◆[/color]"
		elif "gioca" in low or "plays" in low or "equip" in low:
			mark = "[color=#66e0ff]+[/color]"
		out.append("%s %s" % [mark, s])
	return "\n".join(out.slice(maxi(0, out.size() - nmax)))


func _toggle_log() -> void:
	_log_open = not _log_open
	_layout_left()


## Regole in breve, a richiesta (pulsante «?»): il pannello di destra resta corto.
func _toggle_rules() -> void:
	if _rules_ov != null and is_instance_valid(_rules_ov):
		_rules_ov.queue_free()
		_rules_ov = null
		return
	_rules_ov = PanelContainer.new()
	_rules_ov.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("0A1019", 0.99), Color(NEUTRAL), 14, true))
	var l := UIKit.label(tr("RULES_SHORT"), 17, UIKit.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(560, 0)
	_rules_ov.add_child(l)
	_rules_ov.position = Vector2(LEFT_W + 40, 60)
	_rules_ov.gui_input.connect(func(e): if (e is InputEventMouseButton and e.pressed): _toggle_rules())
	add_child(_rules_ov)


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
	bg.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("090F18", 0.99), MVCardView.ARCH_COLORS.get(String(c.get("arch", "")), UIKit.ACCENT), 18, true))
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
		tline = tr("CHAMPION · ") + MVCards.term(String(MVCards.ARCH_NAME.get(String(c["arch"]), "")))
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
	if not kws.is_empty():
		vb.add_child(_kw_chips(kws, ac, 17, pw - 16))
	# effetto
	var txt := MVCards.text(c)
	if txt != "":
		var eb := PanelContainer.new()
		eb.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("050A11", 0.96), ac, 8, false))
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
			# evocazione in 6 fasi (Art Bible §6): portale, materializzazione, ingresso, posa, integrazione
			MVFx.summon(fx, v, pos, MVCardView.ARCH_COLORS.get(String(u.card()["arch"]), UIKit.ACCENT), side_dir, 0.0)
	if u.is_leader:
		# presenza dinamica e firma visiva del Leader (§7)
		var au := MVFx.attach_aura(v, String(u.card()["id"]))
		au.boost = float(_leader_boost.get(u.controller, 0.0))


func _unit_view(u, sz: Vector2) -> MVCardView:
	var v := MVCardView.new().setup_unit(g, u, sz)
	var k := String(req.get("kind", ""))
	if u == sel_attacker:
		v.selected = true
	if k == "main" and u.controller == HUMAN and sel_card == null and sel_attacker == null and not g.attack_targets(HUMAN, u).is_empty():
		v.highlight = READY
	if sel_attacker != null and u in g.attack_targets(HUMAN, sel_attacker):
		var need: int = g.seal_threshold(u) if u.is_leader else g.defense(u)
		# red: the attack succeeds; orange: it can be declared but would fail
		v.highlight = TARGET if g.atk(sel_attacker) >= need else TARGET_WEAK
		var pv: Dictionary = g.attack_preview(sel_attacker, u)
		var ft := ""
		if pv["zero"]:
			ft = tr("No effect")
		elif u.is_leader:
			ft = (tr("VICTORY") if pv["win"] else tr("−1 Seal")) if pv["hit"] else tr("Not enough")
		else:
			ft = tr("Destroys") if pv["hit"] else tr("Survives")
		if pv["dies"]:
			ft += "\n✖ " + tr("Yours dies")
		v.forecast = ft
		v.forecast_good = pv["hit"] and not pv["dies"]
	if sel_card != null and _card_targets(sel_card).has(u):
		v.highlight = TARGET
		v.selected = u in picked
	if k in ["targets", "redirect"] and u in req.get("options", []):
		v.highlight = TARGET
		v.selected = u in picked
	if _targeting() and v.highlight.a == 0 and u != sel_attacker:
		v.dim = true   # mentre miri restano accesi solo i bersagli possibili
	v.clicked.connect(_on_unit_click)
	v.pressed_at.connect(_on_press)
	v.long_pressed.connect(func(vv): _set_detail(vv.unit, vv.card if vv.unit == null else null))
	return v


func _targeting() -> bool:
	if sel_attacker != null:
		return true
	if sel_card != null and not _card_targets(sel_card).is_empty():
		return true
	return String(req.get("kind", "")) in ["targets", "redirect"]


func _update_arrow() -> void:
	arrow.queue_redraw()   # anche quando si spegne: altrimenti resta disegnata l'ultima
	arrow.snap = null
	arrow.dst = null
	arrow.active = false
	var src = null
	if sel_attacker != null and _view_pos.has(sel_attacker) and _views.has(sel_attacker):
		src = (_view_pos[sel_attacker] as Vector2) + Vector2(_views[sel_attacker].size.x * 0.5, _views[sel_attacker].size.y * 0.3)
		_arrow_col = TARGET
	elif sel_card != null and _sel_view != null and not _card_targets(sel_card).is_empty():
		src = _view_pos.get("h%d" % sel_card.iid, _sel_view.position) + Vector2(_sel_view.size.x * 0.5, 20)
		var t := String(sel_card.card["type"])
		if t == "CH" or (t == "TC" and g.technique_max_targets(sel_card.card) == 0):
			src = null
		_arrow_col = TARGET
	if src != null:
		arrow.src = src
		arrow.col = _arrow_col
		arrow.active = true


func _card_targets(inst) -> Array:
	if inst.card["type"] == "EQ":
		return g.players[HUMAN].field
	if inst.card["type"] == "TC":
		return g.technique_options(HUMAN, inst.card)
	return []


# ------------------------------------------------------------------ side panel (buttons for the current decision)

func _style_battle_button(b: Button, accent: Color = GOLD_ACCENT) -> void:
	var normal := UIKit.premium_surface(Color("151C26", 0.98), SILVER, 10, false)
	var hover := UIKit.premium_surface(Color("202B38", 1.0), accent.lightened(0.16), 10, true)
	var pressed := UIKit.premium_surface(Color("0A1018", 1.0), accent, 10, true)
	var focus := UIKit.premium_surface(Color("182331", 1.0), accent.lightened(0.35), 10, true)
	var disabled := UIKit.premium_surface(Color("10151C", 0.72), SILVER.darkened(0.35), 10, false)
	disabled.shadow_size = 0
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_color_override("font_color", Color("E8EDF4"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", accent.lightened(0.35))
	b.add_theme_color_override("font_disabled_color", Color("788391"))


## Fine turno rotondo (disposizione arena): disco blu notte con doppio anello d'oro e bronzo, testo grande.
func _style_end_round(d: float) -> void:
	var r := int(d * 0.5)
	var mk := func(bg: Color, border: Color, glow: float) -> StyleBoxFlat:
		var sb := UIKit.box(bg, border, r, 5)
		sb.shadow_color = Color(UIKit.GOLD, glow)
		sb.shadow_size = 14 if glow > 0.0 else 0
		sb.anti_aliasing = true
		return sb
	end_round.add_theme_stylebox_override("normal", mk.call(Color("13233A"), Color(GOLD_ACCENT), 0.35))
	end_round.add_theme_stylebox_override("hover", mk.call(Color("1B3352"), Color(GOLD_ACCENT).lightened(0.25), 0.55))
	end_round.add_theme_stylebox_override("pressed", mk.call(Color("0C1726"), Color("8C5A2E"), 0.2))
	end_round.add_theme_stylebox_override("focus", mk.call(Color(0, 0, 0, 0), Color.WHITE, 0.0))
	end_round.add_theme_stylebox_override("disabled", mk.call(Color("11151B"), Color(SILVER, 0.4), 0.0))
	end_round.add_theme_font_size_override("font_size", int(clampf(d * 0.2, 16.0, 23.0)))
	end_round.add_theme_color_override("font_color", Color("F3E2B8"))
	end_round.add_theme_color_override("font_hover_color", Color.WHITE)
	end_round.add_theme_constant_override("outline_size", 4)
	end_round.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))


func _btn(text: String, cb: Callable, gold := false) -> Button:
	text = MVCards.localize(text)
	var compact_ui := H() < 520.0
	var button_font := (13 if text.length() > 20 else 15) if compact_ui else (14 if text.length() > 20 else 17)
	var b := UIKit.button(text, cb, Vector2(196, 50), button_font)
	b.clip_text = true
	b.tooltip_text = text  # il testo completo resta disponibile anche quando il pulsante è stretto
	b.custom_minimum_size = Vector2(196, 58 if gold else 48)
	if gold:
		UIKit.select_style(b, UIKit.GOLD, 12)
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(st, Color(1, 0.97, 0.88))
	else:
		_style_battle_button(b)
	side.add_child(b)
	return b


func _build_side() -> void:
	for ch in side.get_children():
		ch.queue_free()
	if _end_tw != null and _end_tw.is_valid():
		_end_tw.kill()
	end_round.visible = false
	end_round.scale = Vector2.ONE
	var k := String(req.get("kind", ""))
	banner.text = ""
	info.text = ""
	if g.result.size() > 0:
		return
	if k == "":
		banner.text = (tr("CPU turn") if not hotseat else _who(CPU)) if g.active == CPU else ""
		if g.combat != null:
			info.text = _combat_text(g.combat)
		return
	match k:
		"hand_pick":
			if String(req.get("key", "")) == "mulligan":
				banner.text = tr("Opening hand")
				info.text = tr("Tap the cards to put back: you draw as many new ones. Once only.")
				_btn(tr("Keep hand") if picked.is_empty() else tr("Redraw %d") % picked.size(), func(): _answer(picked.duplicate()), true)
			else:
				banner.text = tr("2 DRAW · you drew 3")
				info.text = tr("Tap the card to put at the bottom of your deck.")
				_btn(tr("To the bottom"), func(): _answer(picked.duplicate()), true).disabled = picked.size() < int(req.get("min", 0))
		"mulligan":
			banner.text = tr("Opening hand")
			info.text = tr("Keep them, or redraw 5 once.")
			_btn(tr("Keep hand"), func(): _answer(false), true)
			_btn(tr("Mulligan"), func(): _answer(true))
		"dp":
			banner.text = tr("DEVELOP · turn %d") % g.turn
			var base_next := clampi(g.players[HUMAN].own_turns, 1, MVGame.MAX_ENERGY)   # own_turns already counts this turn
			info.text = tr("Base Energy this turn: %d. Spend 2 Development Points: extra Energy lasts only this turn.") % base_next
			_btn(tr("2 Energy"), func(): _answer("2E"), true)
			_btn(tr("1 Energy + 1 Draw"), func(): _answer("1E1D"))
			_btn(tr("3 Draw, 1 to the bottom"), func(): _answer("2D"))
		"main":
			banner.text = tr("YOUR MAIN PHASE")
			if sel_card != null:
				var t := String(sel_card.card["type"])
				var direct := t == "CH" or (t == "TC" and g.technique_max_targets(sel_card.card) == 0)
				if direct:
					info.text = tr("Tap again or drag it onto the field.")
					_btn(tr("Play"), _play_selected, true)
				else:
					info.text = tr("Choose a Character.") if t == "EQ" else tr("Choose the targets.")
				if t == "TC" and not direct:
					var nmax := g.technique_max_targets(sel_card.card)
					_btn(tr("Use (%d/%d)") % [picked.size(), nmax], _confirm_technique, true).disabled = picked.is_empty()
				_btn(tr("Cancel"), _clear_sel)
			elif sel_attacker != null:
				info.text = tr("Red: it hits. Orange: too strong.")
				if g.can_charge(HUMAN, sel_attacker):     # regole 1.3: Energia assegnata
					var su = sel_attacker
					var ch := g.charge_of(su)
					_btn(tr("Give Energy: +1 ATK (1 E)") if ch == 0 else tr("Give Energy: +1 ATK (1 E) · now +%d") % ch, func(): _answer({"type": "charge", "unit": su}), true)
				_btn(tr("Cancel"), _clear_sel)
			else:
				if g.turn <= 4:   # dopo i primi turni l'aiuto sparisce: lo dicono già le luci sulle carte
					info.text = tr("Green: playable. Gold: can attack.") if g.turn > MVGame.NO_ATTACK_GLOBAL_TURNS else tr("Green: playable. No attacks yet.")
				if _can_undo():
					_btn(tr("Undo"), _undo)
				for ab in g.activatables(HUMAN):        # Special Deck: abilità del Leader e delle carte
					var aid := String(ab["id"])
					_btn("%s (%d E)" % [ab["label"], int(ab["cost"])], func(): _answer({"type": "ability", "id": aid}))
				var eb: Button = end_round
				if _stage:   # pulsante rotondo a destra, all'altezza della linea centrale
					end_round.visible = true
				else:
					eb = _btn(tr("End turn"), _try_end_turn, true)
					var end_turn_h := 60.0 if H() < 520.0 else 76.0
					eb.custom_minimum_size = Vector2(196, end_turn_h)
					eb.add_theme_font_size_override("font_size", 18 if H() < 520.0 else 23)
					eb.pivot_offset = Vector2(98, end_turn_h * 0.5)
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
					if eb == end_round:
						_end_tw = tw
					tw.tween_property(eb, "scale", Vector2(1.05, 1.05), 0.5).set_trans(Tween.TRANS_SINE)
					tw.tween_property(eb, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
		"targets":
			banner.text = _key_title(String(req.get("key", "")))
			info.text = tr("Choose up to %d.") % int(req["n"])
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
				var label := "%s %s (%d E)" % [(tr("BLOCK %d ·") % int(o[1].card["block"])) if o[0] == "BLOCK" else (tr("QUICK ·") if o[0] == "QUICK" else tr("REACTION ·")), o[1].card["name"], (0 if o[0] == "BLOCK" and o[1].card.get("timing") != "REACTION" else int(o[1].card["cost"]))]
				_btn(label, func(): _answer(oo))
			_btn(tr("Pass"), func(): _answer(null), true)
		"order_top":
			banner.text = "ECHO THIEF"
			info.text = tr("Choose the card to keep on top; the other goes to the bottom.")
			for cdx in req["cards"]:
				var cc = cdx
				_btn(tr("Top: ") + String(cc.card["name"]), func(): _answer(cc))
		"card_pick":
			# Special Deck: scelta fra carte fuori dal tavolo (cima del mazzo, Scarto, mano)
			banner.text = _key_title(String(req.get("key", "")))
			info.text = tr("Choose a card.")
			var seen_c := {}
			for cdx in req["cards"]:
				var cc = cdx
				if seen_c.has(cc.cid()):
					continue
				seen_c[cc.cid()] = true
				_btn("%s (%d E)" % [cc.card["name"], int(cc.card["cost"])], func(): _answer(cc))
			if req.get("optional", true):
				_btn(tr("Skip"), func(): _answer(null), true)
		"bottom_top":
			banner.text = tr("Top card of your deck")
			info.text = tr("%s: keep it on top or put it on the bottom?") % req["card"].card["name"]
			_btn(tr("Keep on top"), func(): _answer(false), true)
			_btn(tr("To the bottom"), func(): _answer(true))
		"guard":
			# Guardia (regole 0.7): scarti un Character dalla mano e l'attacco non passa
			banner.text = tr("GUARD")
			info.text = tr("Attack on %s. Discard a Character to stop it?") % req["unit"].name()
			var seen_g := {}
			for o in req["options"]:
				var og = o
				if seen_g.has(String(o.card["id"])):
					continue
				seen_g[String(o.card["id"])] = true
				_btn("+%d DEF · %s" % [MVGame.guard_value(o), o.card["name"]], func(): _answer(og))
			_btn(tr("No guard"), func(): _answer(null), true)
		"counter_choice":
			banner.text = tr("COUNTERATTACK")
			info.text = tr("%s has COUNTER and SPIKES. Which one does it use against %s (DEF %d)?") % [req["unit"].name(), req["attacker"].name(), g.defense(req["attacker"])]
			_btn(tr("COUNTER · ATK %d") % int(req.get("atk", 0)), func(): _answer("COUNTER"), int(req.get("atk", 0)) >= int(req.get("def", 0)))
			_btn(tr("SPIKES · DEF %d") % int(req.get("def", 0)), func(): _answer("SPIKES"), int(req.get("def", 0)) > int(req.get("atk", 0)))
		"power":
			# «Vuoi attivare l'abilità del Champion?» (alla One Piece TCG)
			var src := String(req.get("src", ""))
			var champ := src.begins_with("E0-L")
			var cname := MVCards.name(MVCards.leader(src) if champ else MVCards.card(src))
			banner.text = tr("CHAMPION ABILITY") if champ else cname
			info.text = (tr("Activate %s's ability? %s gets +1 %s for this combat.") % [cname, req["unit"].name(), String(req.get("stat", "ATK"))])
			_btn(tr("Activate"), func(): _answer(true), true)
			_btn(tr("Not now"), func(): _answer(false))
		"yes_no":
			if String(req.get("key", "")) == "burst":
				banner.text = "BURST"
				info.text = tr("Your broken Seal was %s. Use its BURST for free?") % MVCards.localize(String(req.get("name", "")))
				_btn(tr("Use it"), func(): _answer(true), true)
				_btn(tr("Discard it"), func(): _answer(false))
				return
			if String(req.get("key", "")) == "mask":
				banner.text = "MASK OF A THOUSAND"
				info.text = tr("Top card of the opponent's deck: %s. Put it at the bottom?") % String(req["card"].card["name"])
				_btn(tr("To the bottom"), func(): _answer(true), true)
				_btn(tr("Leave it"), func(): _answer(false))
				return
			banner.text = "VEIL OF THE UNSEEN"
			info.text = tr("%s would be destroyed. Return it to your hand instead?") % req["unit"].name()
			_btn(tr("Yes, to hand"), func(): _answer(true), true)
			_btn("No", func(): _answer(false))


func _key_title(key: String) -> String:
	return {"buff_atk": tr("+1 ATK to another Character"), "warpath": tr("WARPATH CAPTAIN: +1 ATK until end of turn"),
		"exhaust": tr("Exhaust an opposing Character"), "bounce": tr("Return a Character to hand"),
		"debuff_atk": tr("DISRUPT: -1 ATK to an opposing Character"),
		"replace": tr("Field full: choose the Character to replace"),
		"bounce_own": tr("Return your Character to hand"), "recall_return": tr("DARK RECALL: Character to return"),
		"recall_play": tr("DARK RECALL: Character to play for free"), "search": tr("Reveal a card and add it to your hand"),
		"recover": tr("Return a Technique from the Discard"), "discard": tr("Discard a card"),
		"buff_def": tr("+1 DEF to a Character"), "debuff_def": tr("DEF malus to an opposing Character"),
		"lock": tr("Opposing Character: no RESTAND"), "destroy": tr("Destroy an opposing Character")}.get(key, tr("Choose"))


func _combat_text(c) -> String:
	var a = c.attacker
	var t = c.target
	var s := tr("%s (ATK %d) attacks %s") % [a.name(), g.atk(a, c), t.name()]
	if t.is_leader:
		s += tr(" (Champion ATK %d)") % g.seal_threshold(t)
	else:
		s += tr(" (DEF %d)") % g.defense(t, c)
	return s


# ------------------------------------------------------------------ input

func _on_request(r: Dictionary, p: int = 0) -> void:
	if _watching and p == HUMAN:
		if not _replay_queue.is_empty():
			var e: Dictionary = _replay_queue.pop_front()
			var v = MVNetCodec.deref(g, e["v"])
			req = {}
			_dirty = true
			get_tree().create_timer(0.8 / maxf(0.25, UIKit.profile().anim_speed())).timeout.connect(func(): human.answer(v))
			return
		_watching = false   # il replay è finito prima della partita: da qui si gioca
	if _replaying and p == HUMAN:
		var e: Dictionary = _replay_queue[0] if not _replay_queue.is_empty() else {}
		if not e.is_empty() and String(e.get("k", "")) == String(r.get("kind", "")):
			_replay_queue.pop_front()
			_replay_log.append(e)
			human.answer.call_deferred(MVNetCodec.deref(g, e["v"]))
			if _replay_queue.is_empty():
				_end_replay.call_deferred()
			return
		_end_replay()   # qualcosa non torna: da qui si gioca normalmente
	if hotseat and p != HUMAN:
		HUMAN = p
		CPU = 1 - p
		_show_curtain(p)
	req = r
	picked = []
	sel_card = null
	sel_attacker = null
	_dirty = true
	if r["kind"] in ["main", "dp"]:
		UIKit.sfx("click")
	if _tutorial:
		_tutorial_tip(r)


func _answer(v) -> void:
	var _k := String(req.get("kind", ""))
	req = {}
	sel_card = null
	sel_attacker = null
	picked = []
	_dirty = true
	if auth:
		# la risposta va all'arbitro, che la controlla e manda il nuovo stato
		MVNet.get_session(get_tree()).game({"t": "ans", "rid": _auth_rid, "v": MVNetCodec.ref(g, v)})
		return
	if not online.is_empty():
		# la mossa parte verso l'avversario prima di applicarla: le posizioni degli oggetti sono quelle di adesso
		_my_seq += 1
		var pay := {"t": "ans", "seq": _my_seq, "v": MVNetCodec.ref(g, v)}
		_sent_log.append(pay.duplicate(true))
		MVNet.get_session(get_tree()).game(pay)
		if OS.has_environment("MV_NET_DEBUG"):
			print("SEND ", _my_seq, " ", _k, " ", JSON.stringify(MVNetCodec.ref(g, v)), " t", g.turn)
	if not hotseat:
		_replay_log.append({"k": _k, "v": MVNetCodec.ref(g, v), "t": g.turn})
	(agents[HUMAN] if hotseat else human).answer(v)


## Statistiche Multiverse (Profilo) e replay dell'ultima partita contro la CPU.
func _record_mv(res: String) -> void:
	var pd = UIKit.profile().pd
	var st: Dictionary = pd.data.get("mv_stats", {})
	for key in ["played", "wins", "losses", "draws", "first_played", "first_wins"]:
		st[key] = int(st.get(key, 0))
	st["played"] += 1
	st[{"win": "wins", "loss": "losses"}.get(res, "draws")] += 1
	if g.first == HUMAN:
		st["first_played"] += 1
		if res == "win":
			st["first_wins"] += 1
	for grp in [["per_leader", String(my_deck.get("leader", ""))], ["per_deck", String(my_deck.get("id", "custom"))]]:
		var m: Dictionary = st.get(grp[0], {})
		var row: Dictionary = m.get(grp[1], {"p": 0, "w": 0})
		row["p"] = int(row["p"]) + 1
		row["w"] = int(row["w"]) + (1 if res == "win" else 0)
		m[grp[1]] = row
		st[grp[0]] = m
	pd.data["mv_stats"] = st
	if online.is_empty() and not hotseat and not _replay_log.is_empty():
		pd.data["mv_last_replay"] = {"seed": _seed, "log": _replay_log.duplicate(true), "difficulty": difficulty,
			"my_deck": my_deck.duplicate(true), "cpu_deck": cpu_deck.duplicate(true), "result": res}
		# storico delle ultime 20 partite, ognuna col suo replay (QoL 13/12/2026)
		var hist: Array = pd.data.get("mv_history", [])
		var rp: Dictionary = pd.data["mv_last_replay"].duplicate(true)
		rp["date"] = Time.get_datetime_string_from_system().replace("T", " ").left(16)
		rp["turns"] = g.turn
		rp["mode"] = "arena" if _arena else ("challenge" if _challenge != "" else "cpu")
		hist.push_front(rp)
		pd.data["mv_history"] = hist.slice(0, 20)
	pd.save()


## Partita guidata: il consiglio giusto, una volta sola per tipo di mossa.
func _tutorial_tip(r: Dictionary) -> void:
	var k := String(r.get("kind", ""))
	if k == "hand_pick":
		k += ":" + String(r.get("key", ""))
	if k == "main":
		var can_attack := false
		for u in g.players[HUMAN].field + [g.players[HUMAN].leader]:
			if not g.attack_targets(HUMAN, u).is_empty():
				can_attack = true
		if can_attack:
			k = "main_attack"
	var tips := {
		"hand_pick:mulligan": tr("TIP: this is your opening hand. Tap the expensive cards you can't play soon, then Redraw. Or keep them all."),
		"mulligan": tr("TIP: you can redraw your entire opening hand once. Keep all five, or shuffle all five back and draw five new cards."),
		"dp": tr("TIP: choose your Development Points. Early on, Energy helps you play more; later, cards give you options."),
		"main": tr("TIP: the green cards can be played. Tap one, then tap it again (or drag it to the field)."),
		"main_attack": tr("TIP: you can attack! Tap a ready Character, then the target. The label on the target tells you how it ends."),
		"hand_pick:dp_bottom": tr("TIP: you drew 3 cards. Put at the bottom the one you need least."),
		"guard": tr("TIP: GUARD. Discard a cheap Character from your hand to stop this attack. Worth it to save your Champion."),
		"defend": tr("TIP: you are attacked. You can use a BLOCK or REACTION card from your hand, or pass."),
		"counter_choice": tr("TIP: your Character has both COUNTER and SPIKES. Pick the higher value."),
		"power": tr("TIP: your Champion's ability can be used now, once per turn."),
		"targets": tr("TIP: choose the targets of the effect by tapping them."),
	}
	if not tips.has(k) or _tips_seen.has(k):
		return
	_tips_seen[k] = true
	_modal(String(tips[k]), [[tr("Got it"), func(): pass]])


func _end_replay() -> void:
	if not _replaying:
		return
	_replaying = false
	_replay_queue.clear()
	ai.think_delay = _ai_delay
	_seen_events = g.events.size()
	_dirty = true


## Annulla è possibile contro la CPU se in questo turno hai già fatto una mossa.
func _can_undo() -> bool:
	if hotseat or not online.is_empty() or auth or _replaying or g == null or not g.result.is_empty():
		return false
	return _undo_index() >= 0


func _undo_index() -> int:
	for i in range(_replay_log.size() - 1, -1, -1):
		var e: Dictionary = _replay_log[i]
		if int(e.get("t", -1)) != g.turn:
			return -1
		if String(e.get("k", "")) == "main" and not (e.get("v") is Dictionary and String(e["v"].get("t", e["v"].get("type", ""))) == "end"):
			return i
	return -1


func _undo() -> void:
	var i := _undo_index()
	if i < 0:
		return
	var cfg: Dictionary = UIKit.profile().match_config
	cfg["mv_seed"] = _seed
	cfg["mv_replay"] = _replay_log.slice(0, i)
	cfg["mv_replay_cpu"] = String(cpu_deck.get("id", "")) if not String(cpu_deck.get("id", "")).begins_with("custom") else ""
	UIKit.sfx("click")
	get_tree().reload_current_scene()


func _clear_sel() -> void:
	sel_card = null
	sel_attacker = null
	picked = []
	_dirty = true


func _on_hand_click(v: MVCardView) -> void:
	if req.get("kind") == "hand_pick" and v.inst in req.get("options", []):
		if v.inst in picked:
			picked.erase(v.inst)
		elif picked.size() < int(req.get("n", 1)):
			picked.append(v.inst)
		elif int(req.get("n", 1)) == 1:
			picked = [v.inst]
		_dirty = true
		return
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
	# una carta della mano selezionata non blocca più il Leader e i Personaggi (segnalazione dell'autore, 11/12/2026):
	# se il tocco non è un bersaglio della carta, la carta torna giù e il tocco vale come al solito
	if sel_card != null and not ((sel_card.card["type"] == "EQ" and u in g.players[HUMAN].field) or (sel_card.card["type"] == "TC" and u in _card_targets(sel_card))):
		_clear_sel()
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


## Lo zoom grande si chiude con qualunque tocco (segnalazione dell'autore, 11/12/2026: toccando non si chiudeva,
## perché i pannelli dello zoom e le carte del campo si prendevano il tocco). Se tocchi fuori dallo zoom il tocco
## passa anche a quello che c'è sotto, così il Leader si seleziona per attaccare al primo tocco.
func _close_big_on_press(e: InputEvent) -> void:
	if big_ov == null or not big_ov.visible:
		return
	var press: bool = (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)
	if not press:
		return
	var inside := false
	for ch in big_ov.get_children():
		if ch is Control and (ch as Control).get_global_rect().has_point(e.position):
			inside = true
	_hide_big()
	if inside:
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	# tastiera e controller: E / Y (pulsante 3) chiude il turno quando si può
	if (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E) or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_Y):
		if req.get("kind") == "main" and _curtain == null and _modal_ov == null:
			_try_end_turn()
			get_viewport().set_input_as_handled()
			return
	if _shortcut(e):
		get_viewport().set_input_as_handled()
		return
	if _curtain != null and e.is_action_pressed("ui_accept"):
		_hide_curtain()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("ui_cancel") or (e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT):
		if sel_card != null or sel_attacker != null:
			_clear_sel()
	if big_ov.visible and ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)):
		_hide_big()
	elif _stage and insp_bg.visible and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_set_detail(null, null)   # tocco sul palco vuoto: l'ispettore si chiude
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
	if _replaying:
		_seen_events = g.events.size()
		return
	while _seen_events < g.events.size():
		var e: Dictionary = g.events[_seen_events]
		_seen_events += 1
		match String(e["t"]):
			"attack":
				_anim_attack(e["attacker"], e["target"])
			"turn":
				UIKit.sfx("turn")
				if e["p"] == HUMAN:
					_splash(tr("YOUR TURN"), UIKit.GOLD)
			"technique", "equip":
				if e["p"] == CPU:
					UIKit.sfx("play")
					_show_played(e["card"].card)
			"exhaust", "bounce", "mod":
				_pulse(e["unit"], Color(0.6, 0.85, 1.0))
			"seal":
				_anim_seal(e["p"])
				if not _said.has("seal%d" % e["p"]):
					_said["seal%d" % e["p"]] = true
					var sp: int = e["p"]
					get_tree().create_timer(_anim_delay + 0.9).timeout.connect(func(): _leader_line(sp, String(g.players[sp].leader.card()["id"]), "seal_lost"))
				UIKit.music("intensity", int(e["left"]) <= 2)
				var lp = _pos_of(g.players[e["p"]].leader)
				if lp != null:
					_float(tr("-1 Seal"), (lp as Vector2) + Vector2(50, 40), UIKit.GOLD, 24, _anim_delay + _t(0.2))
				_toast((tr("Seal broken! %s has %d left") % [_who(CPU), e["left"]]) if e["p"] == CPU else (tr("Seal broken! You have %d left") % e["left"]), UIKit.GOLD)
				UIKit.sfx("seal")
				_buzz(90 if e["p"] == HUMAN else 40)
			"destroy":
				UIKit.sfx("eliminate")
				_anim_destroy(e["unit"])
				var dp = _pos_of(e["unit"])
				if dp != null:
					_float(tr("Destroyed"), (dp as Vector2) + Vector2(70, 60), Color(1, 0.45, 0.4), 20, _anim_delay + _t(0.2))
				_toast(tr("%s destroyed") % e["unit"].name(), UIKit.DANGER)
				_buzz(35)
			"counter":
				_anim_attack(g.players[e["p"]].leader, e["unit"])
				_toast(tr("Champion counterattack!"), UIKit.DANGER)
			"strike_back":
				_toast(tr("%s strikes back") % e["unit"].name(), Color(1, 0.6, 0.4))
			"redirect":
				UIKit.sfx("block")
				_toast(tr("%s: attack redirected") % e["source"], UIKit.ACCENT)
			"reaction":
				UIKit.sfx("reaction")
				if e["p"] == CPU:
					_show_played(e["card"].card)
				_toast("%s: %s" % [_who(e["p"]), e["card"].card["name"]], UIKit.ACCENT)
			"guard":
				UIKit.sfx("block")
				if e["p"] == CPU:
					_show_played(e["card"].card)
				_toast(tr("%s: GUARD with %s (+%d DEF)") % [_who(e["p"]), e["card"].card["name"], int(e["value"])], UIKit.ACCENT)
			"awaken":
				UIKit.sfx("legend")
				_toast(tr("%s AWAKENS: Champion ability twice per turn") % g.players[e["p"]].leader.name(), UIKit.GOLD)
			"shield":
				_toast(tr("%s: Champion protected from attacks until the next turn") % _who(e["p"]), UIKit.ACCENT)
			"negate":
				_toast(tr("MIRROR WRAITH negates the effect"), UIKit.ACCENT)
			"prevent":
				_toast(tr("SOVEREIGN BULWARK prevents the destruction"), UIKit.ACCENT)
			"deckout":
				_toast(tr("%s cannot draw: Deck-Out") % _who(e["p"]), UIKit.DANGER)
			"develop":
				pass   # la scelta della CPU resta nel registro: un messaggio in più al centro distraeva


var _toast_y := 0.0
var _splash_until := 0          # msec: i messaggi aspettano che la scritta «Il tuo turno» sia sparita
var _toasts: Array = []
var _band_y := 260.0


func _toast(text: String, col: Color) -> void:
	text = MVCards.localize(text)
	# messaggio su una pastiglia scura al centro della fascia tra i due campi: si legge anche sopra le carte
	var l := UIKit.label(text, 16, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(RIGHT_W - 34, 0)
	l.add_theme_font_override("font", UIKit.font("bold"))
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UIKit.box(Color(GRAPHITE, 0.88), Color(col, 0.8), 16, 2))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(l)
	# i messaggi ancora visibili salgono di una riga: non si sovrappongono mai
	_toasts = _toasts.filter(func(t): return is_instance_valid(t))
	while _toasts.size() >= 2:   # al massimo due messaggi alla volta: il più vecchio sparisce subito
		_toasts.pop_front().queue_free()
	# spazio fisso degli avvisi: colonna destra, tra la fascia del turno e i pulsanti; mai sopra le corsie
	fx.add_child(pill)
	pill.reset_size()
	var ph := pill.get_combined_minimum_size().y
	for old in _toasts:
		old.create_tween().tween_property(old, "position:y", old.position.y + ph + 6, _t(0.15))
	_toasts.append(pill)
	pill.size = Vector2(RIGHT_W - 10, ph)
	pill.position = Vector2(W() - RIGHT_W + 1, _toast_top)
	if _stage:   # arena: gli avvisi nella fascia tra le due file, al centro del palco
		l.custom_minimum_size.x = 340
		pill.reset_size()
		ph = pill.get_combined_minimum_size().y
		pill.size = Vector2(360, ph)
		pill.position = Vector2(_arena_cx - 180, _arena_band.position.y + 4)
	pill.modulate.a = 0.0
	var tw := pill.create_tween()
	var wait := maxf(0.0, (_splash_until - Time.get_ticks_msec()) / 1000.0)
	if wait > 0:
		tw.tween_interval(wait)
	tw.tween_property(pill, "modulate:a", 1.0, _t(0.12))
	tw.tween_interval(_t(1.6))
	tw.tween_property(pill, "modulate:a", 0.0, _t(0.35))
	tw.tween_callback(pill.queue_free)


# ------------------------------------------------------------------ animazioni

func _pos_of(u):
	return _view_pos.get(u, _prev_pos.get(u))


## L'attaccante scatta verso il bersaglio e torna; il bersaglio lampeggia e trema.
func _anim_attack(a, t) -> void:
	UIKit.sfx("attack")
	var va: MVCardView = _views.get(a)
	var pa = _pos_of(a)
	var pt = _pos_of(t)
	if pa == null or pt == null:
		return
	var sz: Vector2 = va.size if va != null else Vector2(100, 140)
	var vt: MVCardView = _views.get(t)
	var tsz: Vector2 = vt.size if vt != null else sz
	if a.controller == CPU:
		# prima si vede la freccia (chi colpisce chi), poi lo scatto: come le intenzioni di Slay the Spire
		var ar := MVArrow.new()
		ar.src = (pa as Vector2) + sz * 0.5
		ar.dst = (pt as Vector2) + tsz * 0.5
		ar.col = Color(1.0, 0.35, 0.3)
		ar.modulate.a = 0.0
		fx.add_child(ar)
		var atw := ar.create_tween()
		atw.tween_interval(_anim_delay)
		atw.tween_callback(func(): ar.active = true)
		atw.tween_property(ar, "modulate:a", 1.0, _t(0.1))
		atw.tween_interval(_t(0.35))
		atw.tween_property(ar, "modulate:a", 0.0, _t(0.15))
		atw.tween_callback(ar.queue_free)
		_anim_delay += _t(0.4)
	var d := _anim_delay
	_anim_delay += _t(0.32)
	var attack_col: Color = MVCardView.ARCH_COLORS.get(String(a.card().get("arch", "")), UIKit.GOLD)
	MVFx.attack_trail(fx, (pa as Vector2) + sz * 0.5, (pt as Vector2) + tsz * 0.5, attack_col, d)
	if not a.is_leader:   # manifestazione 3D segnaposto dell'attaccante (§6), solo nei livelli Completa/Bilanciata
		MVFx.manifest(fx, Rect2(pa, sz), MVCardView.ARCH_COLORS.get(String(a.card().get("arch", "")), UIKit.GOLD), int(a.card().get("cost", 3)), d)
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
	if a.is_leader:
		_boost_leader(a.controller)
	var vt_ref: WeakRef = weakref(vt) if vt != null else null   # la vista può sparire prima dell'impatto
	get_tree().create_timer(d + _t(0.2)).timeout.connect(func():
		_flash(Rect2(pt, tsz), Color(1, 1, 1, 0.75))
		# impatto diverso per tipo di attaccante (§6): sempre chiaro chi colpisce e chi è colpito
		MVFx.impact(fx, impact, MVFx.impact_kind(a.card(), a.is_leader), MVCardView.ARCH_COLORS.get(String(a.card().get("arch", "")), UIKit.GOLD), 0.0)
		var tv2: MVCardView = vt_ref.get_ref() if vt_ref != null else null
		if tv2 != null and is_instance_valid(tv2):
			var sh := tv2.create_tween()
			for i in 4:
				sh.tween_property(tv2, "position", (pt as Vector2) + Vector2(6 if i % 2 == 0 else -6, 0), 0.03)
			sh.tween_property(tv2, "position", pt, 0.03))


## Distruzione ibrida (§6): ogni personaggio ha il suo modo di uscire di scena (dissolvenza, frantumazione,
## implosione, caduta, scomparsa dimensionale), sempre lo stesso per la stessa carta.
func _anim_destroy(u) -> void:
	var p = _pos_of(u)
	if p == null:
		return
	var sz := Vector2(clampf((W() - 274) / 5.8, 90, 128), 0)
	sz.y = sz.x * 1.4
	var col: Color = MVCardView.ARCH_COLORS.get(String(u.card()["arch"]), UIKit.DANGER)
	MVFx.destroy(fx, u.card(), p, sz, col, _anim_delay + _t(0.18))


## Scritta grande al centro (inizio del tuo turno), come in Hearthstone e Shadowverse.
func _splash(text: String, col: Color) -> void:
	_splash_until = Time.get_ticks_msec() + int((_anim_delay + _t(1.3)) * 1000.0)
	for t in _toasts:
		if is_instance_valid(t):
			t.queue_free()
	_toasts.clear()
	var l := UIKit.label(text, 40, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", UIKit.font("display"))
	l.add_theme_constant_override("outline_size", 12)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.95))
	var band := ColorRect.new()
	band.color = Color(0, 0, 0, 0.55)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size = Vector2(W() - LEFT_W - RIGHT_W, 56)
	band.position = Vector2(LEFT_W, _band_y + 13 - 28)
	fx.add_child(band)
	l.size = Vector2(W() - LEFT_W - RIGHT_W, 56)
	l.position = Vector2(LEFT_W, _band_y + 13 - 28)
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
	tw.tween_interval(_t(0.5))
	tw.tween_property(l, "modulate:a", 0.0, _t(0.2))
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
		_flash(Rect2(pos, sz), Color(1.0, 0.85, 0.3, 0.8)))
	# impatto → crepe → frantumazione → esplosione → collasso dimensionale (§6); la conferma resta nell'HUD
	MVFx.seal_break(fx, (pos as Vector2) + sz * 0.5, sz.x * 0.32, d)
	_boost_leader(p)


func _boost_leader(p: int) -> void:
	_leader_boost[p] = 1.0
	var l = g.players[p].leader
	var v: MVCardView = _views.get(l)
	if v != null:
		for ch in v.get_children():
			if ch is MVFx.LeaderAura:
				ch.boost = 1.0
	get_tree().create_timer(1.0).timeout.connect(func(): _leader_boost[p] = 0.0)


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
	# a sinistra, dove sta la carta in grande (come Hearthstone mostra la carta giocata a lato): il campo resta libero
	hz = minf(H() * 0.6 - 60, 300.0)
	big.size = Vector2(hz / 1.4, hz)
	big.pivot_offset = big.size * 0.5
	big.position = Vector2((214.0 - hz / 1.4) * 0.5, 52)
	big.scale = Vector2(0.6, 0.6)
	big.modulate.a = 0.0
	fx.add_child(big)
	var reveal_col: Color = MVCardView.ARCH_COLORS.get(String(c.get("arch", "")), UIKit.GOLD)
	MVFx.reveal(fx, Rect2(big.position, big.size), reveal_col, _anim_delay)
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
	_viewer_unit = u
	_viewer_card = c
	_layout_left()   # solo l'ispettore: lo zoom grande si apre toccando la carta dell'ispettore


## Ispettore della carta (alla Master Duel / MTG Arena): fisso nella colonna sinistra, non copre mai il campo.
## Mostra la carta indicata (mouse) o toccata (telefono): immagine, nome intero, tipo, statistiche attuali,
## parole chiave spiegate ed effetto. Se non hai indicato niente mostra il tuo Leader.
## Toccando la carta dell'ispettore si apre lo zoom grande, solo se lo vuoi.
func _layout_viewer(left_w: float, bottom: float) -> void:
	for ch in viewer.get_children():
		ch.queue_free()
	if _viewer_unit != null and not _views.has(_viewer_unit):
		_viewer_unit = null
	var u = _viewer_unit
	var c = _viewer_card
	if u == null and (c == null or c.is_empty()):
		u = g.players[HUMAN].leader
	var cd: Dictionary = u.card() if u != null else c
	var avail := bottom - 64.0
	var vh := clampf(avail * 0.46, 120.0, 230.0)
	var vw := vh / 1.4
	var v: MVCardView = MVCardView.new().setup_unit(g, u, Vector2(vw, vh)) if u != null else MVCardView.new().setup_card(cd, Vector2(vw, vh))
	v.clicked.connect(func(_vv): _detail_unit = u; _detail_card = cd; _show_big())
	v.position = Vector2((left_w - vw) * 0.5 - 6, 0)
	viewer.add_child(v)
	var pw := left_w - 28.0
	var details_scroll := ScrollContainer.new()
	details_scroll.position = Vector2(6, vh + 6)
	details_scroll.size = Vector2(pw, maxf(0.0, bottom - 54 - vh - 14))
	details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	details_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	details_scroll.follow_focus = true
	details_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	viewer.add_child(details_scroll)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.custom_minimum_size.x = pw
	details_scroll.add_child(vb)
	var ac: Color = MVCardView.ARCH_COLORS.get(String(cd.get("arch", "")), UIKit.ACCENT)
	var nm := UIKit.label(MVCards.name(cd), 16, Color.WHITE)
	nm.add_theme_font_override("font", UIKit.font("bold"))
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(pw, 0)
	vb.add_child(nm)
	var tline := ""
	if u != null and u.is_leader:
		tline = tr("CHAMPION · ") + MVCards.term(String(MVCards.ARCH_NAME.get(String(cd["arch"]), "")))
	else:
		tline = tr(String(MVCards.TYPE_NAME.get(String(cd.get("type", "")), "")))
		if cd.get("type") == "TC":
			tline += " · " + MVCards.term(String(cd.get("timing", "MAIN")))
		tline += " · " + MVCards.term(String(MVCards.ARCH_NAME.get(String(cd.get("arch", "")), "")))
	var tl := UIKit.label(tline, 12, ac.lightened(0.45))
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size = Vector2(pw, 0)
	vb.add_child(tl)
	var stats := ""
	if u != null and u.is_leader:
		stats = tr("ATK %d · Seals %d/%d") % [u.base_atk(), u.seals, int(cd.get("seals", 5))]
	elif cd.get("type") == "CH":
		var a := g.atk(u) if u != null else int(cd["atk"])
		var d := g.defense(u) if u != null else int(cd["def"])
		stats = "ATK %d · DEF %d" % [a, d]
	if stats != "":
		var sl := UIKit.label(stats, 15, UIKit.GOLD)
		sl.add_theme_font_override("font", UIKit.font("bold"))
		vb.add_child(sl)
	var kws: Array = cd.get("keywords", []).duplicate()
	if int(cd.get("block", -1)) > 0:
		kws.append("BLOCK")
	if not kws.is_empty():
		vb.add_child(_kw_chips(kws, ac, 13, pw, false))   # riquadro laterale passivo: la spiegazione è sulla carta col mouse
	var txt := MVCards.text(cd)
	if txt != "":
		var el := UIKit.label(txt, 14, Color(0.95, 0.95, 1.0))
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.custom_minimum_size = Vector2(pw, 0)
		vb.add_child(el)
	if u != null and not u.is_leader and u.equip != null:
		vb.add_child(UIKit.label(tr("Equipped: %s") % MVCards.name(u.equip.card), 13, UIKit.GOLD))
	if u != null and not u.is_leader and not u.ready:
		vb.add_child(UIKit.label(tr("EXHAUSTED"), 13, Color(1, 0.65, 0.55)))
	viewer.position = Vector2(10, 62)


func _on_hover(v: MVCardView, entered: bool) -> void:
	if entered:
		_hover_view = v
		if arrow.active and v.unit != null and v.highlight.a > 0:
			arrow.snap = v.get_global_rect().get_center()
			arrow.col = v.highlight
		if v.inst != null and not v.selected and v.get_parent() == hand_box:
			# la carta in mano sale e si mette davanti, come in Hearthstone
			v.set_meta("idx", v.get_index())
			hand_box.move_child(v, -1)
			var base: Vector2 = _view_pos.get("h%d" % v.inst.iid, v.position)
			v.create_tween().tween_property(v, "position:y", base.y - v.size.y * 0.32, 0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			v.rotation = 0.0
		if v.inst != null:
			_hover_inst = v.inst
			hud_me.preview_cost = int(v.inst.card["cost"]) if sel_card == null and req.get("kind") == "main" else hud_me.preview_cost
			hud_me.queue_redraw()
		if DisplayServer.is_touchscreen_available():
			return   # sul telefono c'è la pressione lunga
		_set_detail(v.unit, v.card if v.unit == null else null)   # col mouse: dettaglio a sinistra, come in Shadowverse
	elif _hover_view == v:
		_hover_view = null
		arrow.snap = null
		arrow.col = _arrow_col
		if v.inst != null and not v.selected and v.has_meta("idx") and is_instance_valid(v) and v.get_parent() == hand_box:
			hand_box.move_child(v, mini(int(v.get_meta("idx")), hand_box.get_child_count() - 1))
			var base: Vector2 = _view_pos.get("h%d" % v.inst.iid, v.position)
			v.create_tween().tween_property(v, "position:y", base.y, 0.12)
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
	if not online.is_empty() and MVNet.session != null and is_instance_valid(MVNet.session):
		MVNet.session.in_match = false
	if results_shown:
		return
	results_shown = true
	var res := "draw"
	if result.has("win"):
		res = "win" if int(result["win"]) == HUMAN else "loss"
	if not online.is_empty():
		MVNet.get_session(get_tree()).mark_started(false)
	if hotseat:
		_hotseat_over(result)
		return
	if _spectator:            # chi guarda non vince, non perde e non riceve premi
		var who := String(online.get("names", ["?", "?"])[int(result.get("win", 0))]) if result.has("win") else ""
		_modal(tr("%s wins the match.") % who if who != "" else tr("Draw."), [[tr("Menu"), func(): UIKit.go(get_tree(), "menu")]])
		return
	if _watching:
		_modal(tr("End of the replay."), [[tr("Menu"), func(): UIKit.go(get_tree(), "menu")]])
		return
	if _challenge != "":
		var won := res == "win"
		var gems := 0
		if won:
			gems = MVChallenges.reward_weekly(_challenge)
			MVChallenges.mark_done(_challenge)
			if gems > 0:
				_toast(tr("+%d GEMS") % gems, UIKit.GOLD)
		UIKit.sfx("win" if won else "lose")
		_modal(tr("Challenge complete!") if won else tr("Challenge failed: the turn is over."),
			[[tr("Challenges"), func(): UIKit.go(get_tree(), "mv_modes")], [tr("Retry"), func(): get_tree().reload_current_scene()]])
		return
	if _arena:
		MVArena.record(res)
	_record_mv(res)
	var rew = UIKit.profile().pd.finish_match(res, difficulty, String(my_deck["leader"]))
	var mv_rew := MVEconomy.reward(res)
	if res != "draw":
		_leader_line(HUMAN, String(my_deck["leader"]), "win" if res == "win" else "lose")
	mv_rew["xp"] = MVSeasonData.on_match(res, {"seals": g.stats["seals_broken"], "destroyed": g.stats["destroyed"]})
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
	vb.add_child(UIKit.label("GOLD +%d%s    XP +%d" % [mv_rew["gold"], ("    GEMS +%d" % mv_rew["gems"]) if mv_rew["gems"] > 0 else "", mv_rew["xp"]], 26, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER))
	var secs := (Time.get_ticks_msec() - start_msec) / 1000
	var st := tr("Time %d:%02d · Turns %d\nSeals broken %d · Characters destroyed %d · Blocks %d · Redirects %d") % [secs / 60, secs % 60, g.turn,
		g.stats["seals_broken"], g.stats["destroyed"], g.stats["blocks"], g.stats["redirects"]]
	vb.add_child(UIKit.label(st, 17, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	if online.is_empty():
		hb.add_child(UIKit.button(tr("Play again"), func(): get_tree().reload_current_scene(), Vector2(180, 60)))
	else:
		hb.add_child(UIKit.button(tr("Online lobby"), func(): UIKit.go(get_tree(), "mv_online"), Vector2(220, 60)))
	hb.add_child(UIKit.button("Menu", func(): UIKit.go(get_tree(), "menu"), Vector2(180, 60)))
	vb.add_child(hb)


# ------------------------------------------------------------------ trascinamento (PC e telefono)
# Soglia di 14 px: un tocco breve resta un tocco (ispeziona / sceglie), solo un movimento vero diventa trascinamento.
# Carta dalla mano: sale sopra il dito, le zone valide si accendono, il rilascio sul tavolo la gioca, altrove torna in mano.
# Personaggio pronto: parte la freccia; il rilascio su un bersaglio acceso attacca, altrove annulla.

const DRAG_DEADZONE := 14.0
var _press_view: MVCardView = null
var _press_pos := Vector2.ZERO
var _drag_view: MVCardView = null     # copia della carta che segue il dito
var _drag_kind := ""                 # "hand_play" | "hand_target" | "attack"
var _drag_hover: MVCardView = null


var _press_inst = null   # la vista può essere ricostruita da un refresh durante il tocco: si ritrova dalla carta


func _on_press(v: MVCardView, pos: Vector2) -> void:
	_press_view = v
	_press_inst = v.inst
	_press_pos = pos


func _press_view_live() -> MVCardView:
	if _press_view != null and is_instance_valid(_press_view):
		return _press_view
	if _press_inst == null:
		return null
	for c in hand_box.get_children():
		if c is MVCardView and c.inst == _press_inst:
			_press_view = c
			return c
	var v = _views.get(_press_inst)
	if v != null and is_instance_valid(v):
		_press_view = v
		return v
	return null


func _input(e: InputEvent) -> void:
	_close_big_on_press(e)
	if e is InputEventMouseMotion and _press_view_live() != null:
		var pos: Vector2 = e.position
		if _drag_kind == "" and pos.distance_to(_press_pos) > DRAG_DEADZONE and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_start_drag(_press_view)
		if _drag_kind != "":
			_drag_move(pos)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		if _drag_kind != "":
			_end_drag(e.position)
			get_viewport().set_input_as_handled()
		_press_view = null


func _start_drag(v: MVCardView) -> void:
	if req.get("kind") != "main":
		return
	v.cancel_click = true
	if v.inst != null and v.get_parent() == hand_box:
		var inst = v.inst
		if not g.can_play(HUMAN, inst):
			_deny(v, tr("Not enough Energy") if int(inst.card["cost"]) > g.players[HUMAN].energy() else tr("Can't play it now"))
			_press_view = null
			return
		sel_card = inst
		sel_attacker = null
		picked = []
		var t := String(inst.card["type"])
		_drag_kind = "hand_play" if (t == "CH" or (t == "TC" and g.technique_max_targets(inst.card) == 0)) else "hand_target"
		_set_detail(null, inst.card)
		if _drag_kind == "hand_play":
			_drag_view = MVCardView.new().setup_card(inst.card, v.size * 1.1)
			_drag_view.interactive = false
			_drag_view.highlight = PLAYABLE
			_drag_view.z_index = 20
			_drag_view.pivot_offset = _drag_view.size * 0.5
			fx.add_child(_drag_view)
		UIKit.sfx("click")
		refresh()
		_drag_move(get_global_mouse_position())
	elif v.unit != null and v.unit.controller == HUMAN:
		if g.attack_targets(HUMAN, v.unit).is_empty():
			_deny(v, tr("Exhausted") if not v.unit.is_leader and not v.unit.ready else tr("It can't attack now"))
			_press_view = null
			return
		sel_attacker = v.unit
		sel_card = null
		_drag_kind = "attack"
		_set_detail(v.unit, null)
		refresh()


func _drag_move(pos: Vector2) -> void:
	if _drag_view != null and is_instance_valid(_drag_view):
		# sopra il dito, non sotto: su telefono la carta resta visibile
		var lift := _drag_view.size.y * (0.85 if DisplayServer.is_touchscreen_available() else 0.5)
		_drag_view.position = pos - Vector2(_drag_view.size.x * 0.5, lift)
		var over := _board_rect.has_point(pos)
		_drag_view.scale = Vector2.ONE * (1.06 if over else 1.0)
		table.glow_bottom = true
	# bersaglio sotto il puntatore: la freccia si aggancia (gli altri controlli non ricevono il passaggio durante il trascinamento)
	var hit: MVCardView = _view_at(pos)
	if hit != _drag_hover:
		_drag_hover = hit
		if hit != null:
			arrow.snap = hit.get_global_rect().get_center()
			arrow.col = hit.highlight
			UIKit.sfx("hover")
		else:
			arrow.snap = null
			arrow.col = _arrow_col


func _view_at(pos: Vector2) -> MVCardView:
	for v in _views.values():
		if is_instance_valid(v) and v.highlight.a > 0 and v.get_global_rect().has_point(pos) and v.unit != sel_attacker:
			return v
	return null


func _end_drag(pos: Vector2) -> void:
	var kind := _drag_kind
	_drag_kind = ""
	if _drag_view != null and is_instance_valid(_drag_view):
		_drag_view.queue_free()
	_drag_view = null
	var hit := _view_at(pos)
	_drag_hover = null
	match kind:
		"hand_play":
			if _board_rect.has_point(pos):
				_play_selected()
				return
		"hand_target", "attack":
			if hit != null:
				_on_unit_click(hit)
				return
	_clear_sel()   # rilascio fuori: tutto torna com'era


## Azione non consentita: piccola oscillazione e il motivo, vicino alla carta.
func _deny(v: MVCardView, why: String) -> void:
	var base := v.position
	var tw := v.create_tween()
	for i in 4:
		tw.tween_property(v, "position:x", base.x + (7 if i % 2 == 0 else -7), 0.035)
	tw.tween_property(v, "position:x", base.x, 0.035)
	_float(why, v.get_global_rect().get_center() + Vector2(0, -v.size.y * 0.5 - 10), Color(1, 0.55, 0.45), 16)
	UIKit.sfx("error")


## Numero o parola che sale e svanisce (-1 Sigillo, Distrutto, motivi): rapido, leggibile, non blocca.
func _float(text: String, at: Vector2, col: Color, fs := 26, delay := 0.0) -> void:
	var l := UIKit.label(MVCards.localize(text), fs, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", UIKit.font("display"))
	l.add_theme_constant_override("outline_size", 7)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(240, fs + 10)
	l.position = at - Vector2(120, fs * 0.5)
	l.modulate.a = 0.0
	fx.add_child(l)
	var tw := l.create_tween()
	if delay > 0:
		tw.tween_interval(delay)
	tw.tween_property(l, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(l, "position:y", l.position.y - 34, _t(0.7)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, _t(0.25))
	tw.tween_callback(l.queue_free)



## Numero su pastiglia scura (carte in mano della CPU, carte negli Scarti): si legge a colpo d'occhio.
func _count_pill(at: Vector2, n: int, suffix: String) -> void:
	var t := str(n) if suffix == "" else "%d %s" % [n, suffix]
	var l := UIKit.label(t, 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", UIKit.font("bold"))
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", UIKit.box(Color(GRAPHITE, 0.9), Color(SILVER, 0.40), 10, 1))
	pill.add_child(l)
	pill.position = at
	pile_top.add_child(pill)


## Elenco degli Scarti: carte piccole in griglia, toccane una per leggerla nell'ispettore; tocco fuori chiude.
func _show_discard_list(p: int) -> void:
	var ov := Panel.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_theme_stylebox_override("panel", UIKit.box(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 0, 0))
	ov.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: ov.queue_free())
	add_child(ov)
	var pl: MVGame.Player = g.players[p]
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("0A1019", 0.99), Color(NEUTRAL), 14, true))
	var vb := VBoxContainer.new()
	box.add_child(vb)
	vb.add_child(UIKit.label((tr("Your discard") if p == HUMAN else tr("CPU discard")) + " (%d)" % pl.discard.size(), 18, UIKit.GOLD))
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for i in range(pl.discard.size() - 1, -1, -1):
		var it = pl.discard[i]
		var cd: Dictionary = it.card if it is Object else it
		var cv := MVCardView.new().setup_card(cd, Vector2(84, 118))
		cv.custom_minimum_size = Vector2(84, 118)
		cv.clicked.connect(func(vv): _set_detail(null, vv.card))
		grid.add_child(cv)
	box.position = Vector2(LEFT_W + 30, 60)
	ov.add_child(box)


# ------------------------------------------------------------------ Hotseat (Closed Alpha M3)
# Due giocatori sullo stesso dispositivo. Quando il motore chiede una scelta all'altro giocatore,
# il tavolo si gira (il richiedente sta in basso) e una tenda opaca copre tutto finché il nuovo
# giocatore non tocca «Sono pronto»: così la mano dell'altro non si vede mai per sbaglio.

func _who(p: int) -> String:
	if not online.is_empty():
		return tr("You") if p == HUMAN else String(online["names"][p])
	if hotseat:
		return tr("Player %d") % (p + 1)
	return tr("You") if p == HUMAN else "CPU"


func _show_curtain(p: int) -> void:
	_hide_curtain()
	_curtain = ColorRect.new()
	(_curtain as ColorRect).color = Color(0.03, 0.04, 0.07, 1.0)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_curtain)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.add_child(cc)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.custom_minimum_size = Vector2(minf(W() - 40, 760), 0)
	vb.add_theme_constant_override("separation", 22)
	cc.add_child(vb)
	var lid := String(g.players[p].leader.card()["id"])
	var tt := UIKit.title(tr("Pass the device to %s") % _who(p), 38)
	tt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(tt)
	vb.add_child(UIKit.label(MVCards.name(MVCards.leader(lid)), 24, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UIKit.label(tr("The other player must not look at the screen."), 20, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var b := UIKit.button(tr("I'm ready"), _hide_curtain, Vector2(260, 70))
	b.name = "Ready"
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(b)
	vb.add_child(hb)
	b.call_deferred("grab_focus")
	_dirty = true


## Per i test: quante carte a faccia in su sono nella mano mostrata.
func _hand_visible_cards() -> int:
	return hand_box.get_child_count() if hand_box != null else 0


func _hide_curtain() -> void:
	if _curtain != null and is_instance_valid(_curtain):
		_curtain.queue_free()
	_curtain = null
	_dirty = true


## Fine partita in Hotseat: nessuna ricompensa (si giocherebbe contro se stessi per farmare), solo il vincitore.
func _hotseat_over(result: Dictionary) -> void:
	_hide_curtain()
	UIKit.sfx("win")
	var ov := ColorRect.new()
	ov.color = Color(0.01, 0.01, 0.05, 0.88)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var vb := VBoxContainer.new()
	vb.position = Vector2(W() * 0.5 - 300, 90)
	vb.custom_minimum_size = Vector2(600, 0)
	vb.add_theme_constant_override("separation", 18)
	ov.add_child(vb)
	var t := tr("DRAW")
	if result.has("win"):
		var w := int(result["win"])
		t = tr("%s WINS") % _who(w).to_upper()
		_leader_line(w, String(g.players[w].leader.card()["id"]), "win")
	vb.add_child(UIKit.title(t, 64))
	vb.add_child(UIKit.label(tr("Hotseat match: no rewards."), 20, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var secs := (Time.get_ticks_msec() - start_msec) / 1000
	vb.add_child(UIKit.label(tr("Time %d:%02d · Turns %d") % [secs / 60, secs % 60, g.turn], 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(UIKit.button(tr("Play again"), func(): get_tree().reload_current_scene(), Vector2(180, 60)))
	hb.add_child(UIKit.button("Menu", func(): UIKit.go(get_tree(), "menu"), Vector2(180, 60)))
	vb.add_child(hb)


# ------------------------------------------------------------------ partita online (Closed Alpha M5)
# Stesso motore e stesso seme sui due dispositivi; si scambiano solo le risposte, con un numero d'ordine.
# Ogni risposta dell'avversario viene controllata con le regole prima di essere applicata.

func _on_remote_request(r: Dictionary) -> void:
	_remote_req = r
	_dirty = true
	call_deferred("_pump")   # differito: la richiesta deve essere già in attesa quando arriva la risposta


func _on_relay(m: Dictionary) -> void:
	match String(m.get("t", "")):
		"ans":
			var sq := int(m.get("seq", 0))
			if sq <= _r_seq:
				return            # doppione: già applicato
			_rq.append(m)
			call_deferred("_pump")
		"resign":
			_net_lost(tr("The opponent resigned."))
		"snap":
			if not auth:
				return
			mirror.apply(m["s"])
			mirror.add_events(m.get("e", []))
			_dirty = true
			if not g.result.is_empty() and not results_shown:
				call_deferred("_on_over", g.result)
		"req":
			if not auth:
				return
			_auth_rid = int(m["r"].get("rid", 0))
			_on_request(mirror.decode_req(m["r"]), HUMAN)
		"bad":
			_toast(tr("Move refused by the server: %s") % String(m.get("why", "")), UIKit.DANGER)
		"forfeit":
			if int(m.get("winner", -1)) == HUMAN:
				_net_lost(tr("The opponent did not come back in time: you win by forfeit.") if String(m.get("why", "")) == "left" else tr("The opponent resigned."), true)
			else:
				_net_lost(tr("You did not reconnect in time: the match is lost."))
		"sync":
			# l'avversario è rientrato: gli rimando le mie risposte che potrebbe non avere
			var have := int(m.get("have", 0))
			var net := MVNet.get_session(get_tree())
			for pay in _sent_log:
				if int(pay["seq"]) > have:
					net.game((pay as Dictionary).duplicate(true))


func _pump() -> void:
	if _net_dead or _remote_req.is_empty() or _rq.is_empty() or not g.result.is_empty():
		return
	_rq.sort_custom(func(a, b): return int(a["seq"]) < int(b["seq"]))
	var m: Dictionary = _rq[0]
	if int(m["seq"]) != _r_seq + 1:
		return                # manca una risposta precedente: si aspetta
	_rq.pop_front()
	_r_seq += 1
	var v = MVNetCodec.deref(g, m.get("v"))
	if String(_remote_req.get("kind", "")) in ["defend", "redirect", "guard"]:
		v = MVNetCodec.canonical(v, _remote_req.get("options", []))
	elif String(_remote_req.get("kind", "")) == "order_top":
		v = MVNetCodec.canonical(v, _remote_req.get("cards", []))
	var err := MVNetCodec.validate(g, CPU, _remote_req, v)
	if err != "":
		g.glog("NET: invalid move from the opponent (%s)" % err)
		_net_lost(tr("Invalid move received (%s): the match is stopped.") % err)
		return
	if OS.has_environment("MV_NET_DEBUG"):
		print("RECV ", _r_seq, " ", _remote_req.get("kind", "?"), " ", JSON.stringify(m.get("v")), " t", g.turn)
	_remote_req = {}
	remote.answer(v)
	_dirty = true


func _on_net_peer_left(_id: String) -> void:
	if _net_banner != null and _net_banner.visible:
		# era caduto e non è rientrato in tempo: la partita è sua persa (Q5)
		_net_lost(tr("The opponent did not come back in time: you win by forfeit."), true)
		return
	_net_lost(tr("The opponent left the match."))


func _set_net_banner(text: String) -> void:
	if _net_banner == null:
		_net_banner = UIKit.label("", 22, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
		_net_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_net_banner.position = Vector2(W() / 2.0 - 400, 70)
		_net_banner.custom_minimum_size = Vector2(800, 0)
		_net_banner.add_theme_color_override("font_outline_color", Color.BLACK)
		_net_banner.add_theme_constant_override("outline_size", 6)
		add_child(_net_banner)
	_net_banner.text = text
	_net_banner.visible = text != ""
	if text != "":
		move_child(_net_banner, -1)


func _on_net_peer_away(_id: String, grace_ms: int) -> void:
	_set_net_banner(tr("The opponent lost the connection: waiting up to %d seconds.") % int(grace_ms / 1000))


func _on_net_peer_back(_id: String) -> void:
	_set_net_banner("")
	_toast(tr("The opponent is back."), UIKit.ACCENT)
	MVNet.get_session(get_tree()).game({"t": "sync", "have": _r_seq})


func _on_net_resumed() -> void:
	_set_net_banner("")
	_toast(tr("Reconnected."), UIKit.ACCENT)
	MVNet.get_session(get_tree()).game({"t": "sync", "have": _r_seq})


func _on_net_reconnecting(seconds_left: int) -> void:
	_set_net_banner(tr("Connection lost: reconnecting (%d s left).") % seconds_left)


func _on_net_room_closed(_r: String) -> void:
	_net_lost(tr("The room was closed."))


func _on_net_disconnected(r: String) -> void:
	_set_net_banner("")
	if r == "resume_timeout" or r == "resume_failed":
		_net_lost(tr("You did not reconnect in time: the match is lost."))
		return
	_net_lost(tr("Connection to the server lost."))


## La sessione di rete sopravvive alla scena: qui si staccano i collegamenti verso la battaglia.
func _exit_tree() -> void:
	if online.is_empty() or MVNet.session == null or not is_instance_valid(MVNet.session):
		return
	var net := MVNet.session
	net.in_match = false
	for pair in [[net.relay, _on_relay], [net.chat, _on_net_chat], [net.peer_left, _on_net_peer_left], [net.room_closed, _on_net_room_closed], [net.disconnected, _on_net_disconnected], [net.peer_away, _on_net_peer_away], [net.peer_back, _on_net_peer_back], [net.resumed, _on_net_resumed], [net.reconnecting, _on_net_reconnecting]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])


const EMOTES := ["Hello!", "Good game!", "Well played.", "Nice move!", "Hmm...", "Oops!"]
var _emotes_muted := false
var _emote_box: Control


func _emote_panel() -> void:
	if _emote_box != null and is_instance_valid(_emote_box):
		_emote_box.queue_free()
		_emote_box = null
		return
	_emote_box = VBoxContainer.new()
	_emote_box.position = Vector2(216, 52)
	_emote_box.z_index = 40
	add_child(_emote_box)
	for i in EMOTES.size():
		var idx := i
		_emote_box.add_child(UIKit.button(tr(EMOTES[i]), func():
			var net := MVNet.get_session(get_tree())
			if net != null:
				net.say("§e:%d" % idx)
			_emote_panel(), Vector2(190, 38), 15))
	_emote_box.add_child(UIKit.button(tr("Unmute opponent") if _emotes_muted else tr("Mute opponent"), func():
		_emotes_muted = not _emotes_muted
		_emote_panel(), Vector2(190, 38), 14))


func _on_net_chat(from_name: String, text: String, mine: bool) -> void:
	if text.begins_with("§e:"):
		if _emotes_muted and not mine:
			return
		var i := int(text.substr(3))
		if i < 0 or i >= EMOTES.size():
			return
		text = tr(EMOTES[i])
	_toast("%s: %s" % [tr("You") if mine else from_name, text], UIKit.ACCENT)


func _net_lost(reason: String, won := false) -> void:
	if _net_dead or results_shown or not is_inside_tree():
		return
	_net_dead = true
	if MVNet.session != null and is_instance_valid(MVNet.session):
		MVNet.session.in_match = false
	print("MVNET lost: ", reason)
	results_shown = true
	var ov := ColorRect.new()
	ov.color = Color(0.01, 0.01, 0.05, 0.9)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	cc.add_child(vb)
	vb.add_child(UIKit.title(tr("VICTORY BY FORFEIT") if won else tr("MATCH INTERRUPTED"), 52))
	var l := UIKit.label(reason, 22, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(minf(W() - 60, 700), 0)
	vb.add_child(l)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(UIKit.button(tr("Online lobby"), func(): UIKit.go(get_tree(), "mv_online"), Vector2(220, 60)))
	hb.add_child(UIKit.button("Menu", func(): UIKit.go(get_tree(), "menu"), Vector2(180, 60)))
	vb.add_child(hb)


## Parole chiave come gettoni col solo nome (richiesta dell'autore, 13/12/2026: più spazio all'illustrazione).
## La spiegazione compare solo se ci passi sopra col mouse o la tocchi; un secondo tocco la richiude.
func _kw_chips(kws: Array, ac: Color, fs: int, width: float, clickable := true) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	if not clickable:
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flow := HFlowContainer.new()
	flow.custom_minimum_size = Vector2(width, 0)
	if not clickable:
		flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 4)
	col.add_child(flow)
	var help := UIKit.label("", fs, Color(1, 0.95, 0.8))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(width, 0)
	help.visible = false
	for kw in kws:
		var k := String(kw)
		var line := "%s — %s" % [MVCards.term(k), tr("KW_" + k)]
		var b := Button.new()
		b.text = MVCards.term(k)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP if clickable else Control.MOUSE_FILTER_IGNORE
		b.tooltip_text = line
		b.add_theme_font_override("font", UIKit.font("bold"))
		b.add_theme_font_size_override("font_size", fs)
		b.add_theme_color_override("font_color", Color(1, 0.93, 0.7))
		b.add_theme_stylebox_override("normal", UIKit.box(Color(ac.darkened(0.7), 0.95), Color(0.86, 0.69, 0.36, 0.9), 6, 1))
		b.add_theme_stylebox_override("hover", UIKit.box(Color(ac.darkened(0.5), 0.95), Color(1, 0.9, 0.62), 6, 1))
		b.add_theme_stylebox_override("pressed", UIKit.box(Color(ac.darkened(0.4), 0.95), Color(1, 0.9, 0.62), 6, 2))
		b.pressed.connect(func() -> void:
			help.visible = not (help.visible and help.text == line)
			help.text = line)
		flow.add_child(b)
	col.add_child(help)
	return col


# ------------------------------------------------------------------ qualità della vita (13/12/2026)

## Finestrella al centro con un testo e dei pulsanti [[testo, Callable]]; il primo è quello principale.
func _modal(text: String, buttons: Array) -> void:
	if _modal_ov != null:
		_modal_ov.queue_free()
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.6)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(ov)
	_modal_ov = ov
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(cc)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("090F18", 0.99), GOLD_ACCENT, 14, true))
	cc.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	pc.add_child(vb)
	var l := UIKit.label(text, 22, Color(1, 0.95, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(440, 0)
	vb.add_child(l)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	for b in buttons:
		var cb: Callable = b[1]
		hb.add_child(UIKit.button(String(b[0]), func() -> void:
			_close_modal()
			cb.call(), Vector2(190, 58), 20))


func _close_modal() -> void:
	if _modal_ov != null:
		_modal_ov.queue_free()
		_modal_ov = null


func _setting(key: String, def = true):
	return UIKit.profile().pd.data["settings"].get(key, def)


## Fine turno con avviso se restano attacchi o carte giocabili (si spegne nelle Impostazioni).
func _try_end_turn() -> void:
	if req.get("kind") != "main":
		return
	var atk_left := 0
	var me = g.players[HUMAN]
	for u in me.field + [me.leader]:
		if not g.attack_targets(HUMAN, u).is_empty():
			atk_left += 1
	var play_left := 0
	for inst in me.hand:
		if g.can_play(HUMAN, inst):
			play_left += 1
	if not bool(_setting("confirm_end_turn", true)) or (atk_left == 0 and play_left == 0):
		_answer({"type": "end"})
		return
	var parts: Array = []
	if atk_left > 0:
		parts.append(tr("%d attacks") % atk_left if atk_left > 1 else tr("1 attack"))
	if play_left > 0:
		parts.append(tr("%d playable cards") % play_left if play_left > 1 else tr("1 playable card"))
	_modal(tr("You still have %s. End the turn?") % tr(" and ").join(parts),
		[[tr("End turn"), func(): _answer({"type": "end"})], [tr("Back"), func(): pass]])


## Menu della partita: riprendere, arrendersi (conta come sconfitta) o tornare al menu a partita finita.
func _battle_menu() -> void:
	if results_shown:
		_confirm_quit()
		return
	_modal(tr("Match menu"), [[tr("Resume"), func(): pass], [tr("Surrender"), func():
		_modal(tr("Surrender? The match counts as a loss."), [[tr("Surrender"), func(): _confirm_quit()], [tr("Back"), func(): pass]])]])


## Scorciatoie su PC: Spazio/Invio fine turno, 1-9 carta della mano, Tab attaccante successivo.
func _shortcut(e: InputEvent) -> bool:
	if not (e is InputEventKey and e.pressed and not e.echo) or _curtain != null:
		return false
	var key: int = (e as InputEventKey).keycode
	if _modal_ov != null:
		if key == KEY_ESCAPE:
			_close_modal()
			return true
		return false
	if req.get("kind") != "main":
		return false
	if key == KEY_Z and (e as InputEventKey).is_command_or_control_pressed() and _can_undo():
		_undo()
		return true
	if key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and sel_card == null and sel_attacker == null:
		_try_end_turn()
		return true
	if key >= KEY_1 and key <= KEY_9:
		var i := key - KEY_1
		var hand: Array = g.players[HUMAN].hand
		if i < hand.size():
			for v in find_children("*", "MVCardView", true, false):
				if v.inst == hand[i] and v.unit == null:
					_on_hand_click(v)
					return true
	if key == KEY_TAB:
		var me = g.players[HUMAN]
		var ready_units: Array = (me.field + [me.leader]).filter(func(u): return not g.attack_targets(HUMAN, u).is_empty())
		if not ready_units.is_empty():
			var j := (ready_units.find(sel_attacker) + 1) % ready_units.size()
			sel_attacker = ready_units[j]
			sel_card = null
			_dirty = true
			return true
	return false


## Vibrazione leggera sul telefono (si spegne nelle Impostazioni).
func _buzz(ms: int) -> void:
	if OS.has_feature("mobile") and bool(_setting("vibration", true)):
		Input.vibrate_handheld(ms)
