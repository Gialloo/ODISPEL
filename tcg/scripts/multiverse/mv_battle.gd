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
var top_bar: Label
var my_bar: Label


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
	ai.think_delay = 0.55 / maxf(0.25, UIKit.profile().anim_speed())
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
	hand_box = Control.new()
	hand_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_box)
	top_bar = UIKit.label("", 17, UIKit.TEXT)
	add_child(top_bar)
	my_bar = UIKit.label("", 17, UIKit.TEXT)
	add_child(my_bar)
	banner = UIKit.label("", 22, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	banner.add_theme_font_override("font", UIKit.font("bold"))
	add_child(banner)
	info = UIKit.label("", 16, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(info)
	log_box = UIKit.label("", 13, UIKit.MUTED)
	log_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_box.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(log_box)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	add_child(side)
	var menu_b := UIKit.button("Menu", func(): _confirm_quit(), Vector2(80, 40), 16)
	menu_b.position = Vector2(8, 8)
	add_child(menu_b)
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
	for ch in board.get_children():
		ch.queue_free()
	for ch in hand_box.get_children():
		ch.queue_free()
	var w := W()
	var h := H()
	var side_w := 250.0
	var play_w := w - side_w - 24
	var cw := clampf(play_w / 5.8, 90, 128)
	var ch_ := cw * 1.4
	var y_op := 50.0
	var band := 92.0
	var y_me := y_op + ch_ + band
	_band_y = y_op + ch_
	var me: MVGame.Player = g.players[HUMAN]
	var op: MVGame.Player = g.players[CPU]
	# bars
	top_bar.text = tr("CPU · %s   Energy %d   Hand %d   Deck %d   Seals %d") % [cpu_deck["name"], op.energy(), op.hand.size(), op.deck.size(), op.leader.seals]
	top_bar.position = Vector2(100, 14)
	my_bar.text = tr("YOU · %s   Energy %d%s   Deck %d   Seals %d   Turn %d") % [my_deck["name"], me.energy(),
		(tr(" (+%d temp)") % me.bonus_energy) if me.bonus_energy > 0 else "", me.deck.size(), me.leader.seals, g.turn]
	my_bar.position = Vector2(34 + cw, y_me - 26)
	# leaders
	var lw := cw
	var lead_op := _unit_view(op.leader, Vector2(lw, lw * 1.4))
	lead_op.position = Vector2(12, y_op)
	board.add_child(lead_op)
	var lead_me := _unit_view(me.leader, Vector2(lw, lw * 1.4))
	lead_me.position = Vector2(12, y_me)
	board.add_child(lead_me)
	# fields
	var fx := 24 + lw + 10
	var fw := play_w - fx
	var gap := (fw - 5 * cw) / 6.0
	for i in MVGame.FIELD_SLOTS:
		var x := fx + gap + i * (cw + gap)
		_slot(Rect2(x, y_op, cw, ch_))
		_slot(Rect2(x, y_me, cw, ch_))
		if i < op.field.size():
			var v := _unit_view(op.field[i], Vector2(cw, ch_))
			v.position = Vector2(x, y_op)
			board.add_child(v)
		if i < me.field.size():
			var v2 := _unit_view(me.field[i], Vector2(cw, ch_))
			v2.position = Vector2(x, y_me)
			board.add_child(v2)
	# hand (bottom, overlapping the lower edge so the field stays readable)
	var hand_top := y_me + ch_ + 8
	var hh := clampf((h - 30 - hand_top) / 0.8, 120, 200)
	var hw := hh / 1.4
	var n := me.hand.size()
	var step := minf(hw + 6, (play_w - 120) / maxf(1, n))
	var hx := fx + (fw - (step * (n - 1) + hw)) * 0.5
	for i in n:
		var inst = me.hand[i]
		var cv := MVCardView.new().setup_card(inst.card, Vector2(hw, hh))
		cv.inst = inst
		cv.position = Vector2(hx + i * step, hand_top + (-hh * 0.45 if inst == sel_card else 0.0))
		cv.selected = inst == sel_card
		if req.get("kind") == "main" and g.can_play(HUMAN, inst):
			cv.highlight = Color(0.4, 1.0, 0.6, 0.9)
		elif req.get("kind") == "main":
			cv.dim = true
		cv.clicked.connect(_on_hand_click)
		cv.long_pressed.connect(_show_zoom)
		hand_box.add_child(cv)
	# texts
	banner.position = Vector2(w - side_w - 8, h * 0.5 - 120)
	banner.size = Vector2(side_w, 30)
	info.position = Vector2(w - side_w - 8, h * 0.5 - 88)
	info.size = Vector2(side_w, 114)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	log_box.position = Vector2(w - side_w - 8, 56)
	log_box.size = Vector2(side_w, h * 0.5 - 186)
	log_box.clip_text = true
	var lines: Array = g.log_lines.slice(maxi(0, g.log_lines.size() - 6))
	log_box.text = "\n".join(lines).replace("P0 ", tr("You: ")).replace("P1 ", tr("CPU: ")).replace("P0:", tr("You:")).replace("P1:", tr("CPU:")).replace("P0", tr("You")).replace("P1", "CPU")
	side.position = Vector2(w - side_w - 8, h * 0.5 + 34)  # spazio per 4 righe di istruzioni (in italiano sono più lunghe)
	side.size = Vector2(side_w, h * 0.5 - 46)
	_build_side()
	_show_events()


func _slot(r: Rect2) -> void:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.12), 12, 2))
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(p)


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
	v.long_pressed.connect(_show_zoom)
	return v


func _card_targets(inst) -> Array:
	if inst.card["type"] == "EQ":
		return g.players[HUMAN].field
	if inst.card["type"] == "TC":
		return g.technique_options(HUMAN, inst.card)
	return []


# ------------------------------------------------------------------ side panel (buttons for the current decision)

func _btn(text: String, cb: Callable, gold := false) -> Button:
	var b := UIKit.button(text, cb, Vector2(240, 50), 15 if text.length() > 22 else 18)
	b.clip_text = true
	b.custom_minimum_size = Vector2(240, 50)
	if gold:
		b.add_theme_stylebox_override("normal", UIKit.box(Color(0.35, 0.22, 0.05), UIKit.GOLD, 12, 3))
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
				info.text = (tr("Tap one of your Characters to equip %s.") if t == "EQ" else tr("Choose the targets for %s.")) % sel_card.card["name"]
				if t == "TC":
					var nmax := g.technique_max_targets(sel_card.card)
					_btn(tr("Use (%d/%d)") % [picked.size(), nmax], _confirm_technique, true).disabled = picked.is_empty()
				_btn(tr("Cancel"), _clear_sel)
			elif sel_attacker != null:
				info.text = tr("Tap a target to attack with %s. Red: it hits. Orange: too strong.") % sel_attacker.name()
				_btn(tr("Cancel"), _clear_sel)
			else:
				info.text = tr("Tap a green card to play it, a gold-outlined unit to attack.") if g.turn > MVGame.NO_ATTACK_GLOBAL_TURNS else tr("Tap a green card to play it. No attacks in the first two turns.")
				_btn(tr("End turn"), func(): _answer({"type": "end"}), true)
		"targets":
			banner.text = _key_title(String(req.get("key", "")))
			info.text = tr("Choose up to %d (tap to select).") % int(req["n"])
			_btn(tr("Confirm (%d)") % picked.size(), func(): _answer(picked.duplicate()), true)
			_btn(tr("Skip"), func(): _answer([]))
		"redirect":
			banner.text = String(req.get("source", "REDIRECT"))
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
		_show_zoom(v)
		return
	var inst = v.inst
	if not g.can_play(HUMAN, inst):
		_show_zoom(v)
		return
	match String(inst.card["type"]):
		"CH":
			_answer({"type": "play", "card": inst})
		"EQ":
			sel_card = inst
			sel_attacker = null
			_dirty = true
		"TC":
			if g.technique_max_targets(inst.card) == 0:
				_answer({"type": "technique", "card": inst, "targets": []})
			else:
				sel_card = inst
				sel_attacker = null
				picked = []
				_dirty = true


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
		_show_zoom(v)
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
	_show_zoom(v)


func _unhandled_input(e: InputEvent) -> void:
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
	while _seen_events < g.events.size():
		var e: Dictionary = g.events[_seen_events]
		_seen_events += 1
		match String(e["t"]):
			"seal":
				_toast((tr("Seal broken! CPU has %d left") if e["p"] == CPU else tr("Seal broken! You have %d left")) % e["left"], UIKit.GOLD)
				UIKit.sfx("hit")
			"destroy":
				_toast(tr("%s destroyed") % e["unit"].name(), UIKit.DANGER)
			"counter":
				_toast(tr("Leader counterattack!"), UIKit.DANGER)
			"strike_back":
				_toast(tr("%s strikes back") % e["unit"].name(), Color(1, 0.6, 0.4))
			"redirect":
				_toast(tr("%s: attack redirected") % e["source"], UIKit.ACCENT)
			"reaction":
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
var _band_y := 260.0


func _toast(text: String, col: Color) -> void:
	var l := UIKit.label(text, 20, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", UIKit.font("bold"))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.size = Vector2(W() - 270, 30)
	l.position = Vector2(0, _band_y + 4 + _toast_y)
	_toast_y = fmod(_toast_y + 28, 84)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 40, 1.6 / maxf(0.25, UIKit.profile().anim_speed()))
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.6 / maxf(0.25, UIKit.profile().anim_speed()))
	tw.tween_callback(l.queue_free)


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
	var st := tr("Time %d:%02d · Turns %d
Seals broken %d · Characters destroyed %d · Blocks %d · Redirects %d") % [secs / 60, secs % 60, g.turn,
		g.stats["seals_broken"], g.stats["destroyed"], g.stats["blocks"], g.stats["redirects"]]
	vb.add_child(UIKit.label(st, 17, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(UIKit.button(tr("Play again"), func(): get_tree().reload_current_scene(), Vector2(180, 60)))
	hb.add_child(UIKit.button("Menu", func(): UIKit.go(get_tree(), "menu"), Vector2(180, 60)))
	vb.add_child(hb)
