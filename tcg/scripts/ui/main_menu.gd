extends Control
## Menu principale e preparazione della partita (Leader, mazzo, difficoltà).

var play_panel: Control
var sel_leader := ""
var sel_deck := -1
var sel_diff := "normal"


func _ready() -> void:
	theme = UIKit.theme()
	UIKit.background(self, Color(0.3, 0.6, 1.0))
	sel_diff = UIKit.profile().settings().get("default_difficulty", "normal")
	var t := UIKit.title("DIGITAL TCG", 76)
	t.set_anchors_preset(Control.PRESET_TOP_WIDE)
	t.offset_top = 40
	add_child(t)
	var sub := UIKit.label("Set 01 · Playable Build 1.0", 22, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sub.offset_top = 130
	add_child(sub)
	var cr = UIKit.label("Crediti: %d" % UIKit.profile().pd.credits(), 24, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	cr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cr.offset_left = -300
	cr.offset_right = -24
	cr.offset_top = 20
	add_child(cr)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	grid.set_anchors_preset(Control.PRESET_CENTER)
	var items := [
		["Play", _open_play], ["Collection", func(): UIKit.go(get_tree(), "collection")],
		["Deck Builder", func(): UIKit.go(get_tree(), "deck_builder")], ["Shop", func(): UIKit.go(get_tree(), "shop")],
		["Profile", func(): UIKit.go(get_tree(), "profile")], ["Tutorial", func(): UIKit.go(get_tree(), "tutorial")],
		["Settings", func(): UIKit.go(get_tree(), "settings")], ["Exit", func(): get_tree().quit()],
	]
	for it in items:
		var b := UIKit.button(it[0], it[1], Vector2(280, 66), 26)
		if it[0] == "Play":
			b.add_theme_stylebox_override("normal", UIKit.box(Color(0.35, 0.22, 0.05), UIKit.GOLD, 14, 3))
		grid.add_child(b)
	add_child(grid)
	grid.position = Vector2(size.x * 0.5 - 289, 200)
	resized.connect(func(): grid.position = Vector2(size.x * 0.5 - 289, maxf(190, size.y * 0.5 - 150)))
	grid.position = Vector2(get_viewport_rect().size.x * 0.5 - 289, maxf(190, get_viewport_rect().size.y * 0.5 - 150))
	if not UIKit.profile().pd.data["tutorial"].get("done", false):
		var tip := UIKit.label("Prima partita? Apri il Tutorial: 7 pagine brevi.", 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		tip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tip.offset_top = -50
		add_child(tip)
	UIKit.fade_in(grid)


func _open_play() -> void:
	if play_panel != null:
		play_panel.queue_free()
	play_panel = ColorRect.new()
	(play_panel as ColorRect).color = Color(0.01, 0.01, 0.05, 0.9)
	play_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(play_panel)
	if sel_leader == "":
		sel_leader = CardDB.leader_order[0]
	_build_play()


func _build_play() -> void:
	for ch in play_panel.get_children():
		ch.queue_free()
	var w := get_viewport_rect().size.x
	var h := get_viewport_rect().size.y
	var t := UIKit.title("PARTITA CONTRO CPU", 36)
	t.size = Vector2(w, 50)
	t.position = Vector2(0, 14)
	play_panel.add_child(t)
	# 1. Leader
	var lx := w * 0.5 - 3 * 165 * 0.5
	for i in CardDB.leader_order.size():
		var lid: String = CardDB.leader_order[i]
		var cv := CardView.new().setup_leader(lid, Vector2(150, 210))
		cv.position = Vector2(lx + i * 165, 74)
		cv.selected = lid == sel_leader
		cv.clicked.connect(func(_v):
			sel_leader = lid
			sel_deck = -1
			UIKit.sfx("click")
			_build_play())
		play_panel.add_child(cv)
	var l := CardDB.leader(sel_leader)
	var desc := UIKit.label("%s · %s\nPassiva: %s\nTecnica: %s" % [l["name"], l["title"], l["passive_text"], l["technique_text"]], 15, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size = Vector2(minf(w - 40, 900), 70)
	desc.position = Vector2(w * 0.5 - desc.size.x * 0.5, 292)
	play_panel.add_child(desc)
	# 2. Mazzo
	var decks: Array = UIKit.profile().pd.decks()
	var valid: Array = []
	for i in decks.size():
		if decks[i].get("leader", "") == sel_leader and DeckValidator.validate(decks[i], UIKit.profile().pd.owned()).is_empty():
			valid.append(i)
	if sel_deck < 0 or not (sel_deck in valid):
		sel_deck = valid[0] if not valid.is_empty() else -1
	var dl := UIKit.label("Mazzo:", 20, UIKit.MUTED)
	dl.position = Vector2(w * 0.5 - 420, 384)
	play_panel.add_child(dl)
	var dh := HBoxContainer.new()
	dh.position = Vector2(w * 0.5 - 330, 372)
	for i in valid:
		var di: int = i
		var b := UIKit.button(decks[i].get("name", "Mazzo"), func():
			sel_deck = di
			_build_play(), Vector2(200, 52), 18)
		if di == sel_deck:
			b.add_theme_stylebox_override("normal", UIKit.box(Color(0.3, 0.25, 0.08), UIKit.GOLD, 12, 3))
		dh.add_child(b)
	if valid.is_empty():
		dh.add_child(UIKit.label("Nessun mazzo valido per questo Leader: crealo nel Deck Builder.", 18, UIKit.DANGER))
	play_panel.add_child(dh)
	# 3. Difficoltà
	var fl := UIKit.label("Difficoltà:", 20, UIKit.MUTED)
	fl.position = Vector2(w * 0.5 - 420, 458)
	play_panel.add_child(fl)
	var fh := HBoxContainer.new()
	fh.position = Vector2(w * 0.5 - 330, 446)
	for dkey in ["easy", "normal", "hard"]:
		var dk: String = dkey
		var b2 := UIKit.button({"easy": "Facile", "normal": "Normale", "hard": "Difficile"}[dk], func():
			sel_diff = dk
			_build_play(), Vector2(200, 52), 18)
		if dk == sel_diff:
			b2.add_theme_stylebox_override("normal", UIKit.box(Color(0.3, 0.25, 0.08), UIKit.GOLD, 12, 3))
		fh.add_child(b2)
	play_panel.add_child(fh)
	var rw := UIKit.label("Ricompense: vittoria %d · sconfitta %d crediti%s" % [Rewards.for_result("win", sel_diff), Rewards.for_result("loss", sel_diff),
		("" if UIKit.profile().pd.data["first_wins"].get(sel_diff, false) else " · bonus prima vittoria +%d" % Rewards.first_win_bonus(sel_diff))], 17, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	rw.size = Vector2(w, 30)
	rw.position = Vector2(0, 512)
	play_panel.add_child(rw)
	var go := HBoxContainer.new()
	go.position = Vector2(w * 0.5 - 250, h - 110)
	go.add_child(UIKit.button("Annulla", func():
		play_panel.queue_free()
		play_panel = null, Vector2(200, 64)))
	var start := UIKit.button("GIOCA", _start, Vector2(280, 64), 28)
	start.disabled = sel_deck < 0
	start.add_theme_stylebox_override("normal", UIKit.box(Color(0.35, 0.22, 0.05), UIKit.GOLD, 14, 3))
	go.add_child(start)
	play_panel.add_child(go)


func _start() -> void:
	var deck: Dictionary = UIKit.profile().pd.decks()[sel_deck]
	UIKit.profile().match_config = {"deck": deck.duplicate(true), "difficulty": sel_diff}
	UIKit.go(get_tree(), "battle")
