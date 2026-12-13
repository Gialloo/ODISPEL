extends Control
## Profilo: crediti, collezione, versioni speciali, partite, vittorie, statistiche per Leader.

func _ready() -> void:
	var P = UIKit.profile()
	theme = UIKit.theme()
	UIKit.background(self, Color(0.9, 0.5, 0.9), false)
	UIKit.top_bar(self, "PROFILE", func(): UIKit.go(get_tree(), "menu"))
	var st: Dictionary = P.pd.data["stats"]
	var s := Collection.summary(P.pd.owned())
	var played := int(st["played"])
	var wins := int(st["wins"])
	var left := VBoxContainer.new()
	left.position = Vector2(60, 100)
	add_child(left)
	var rows := [
		["Crediti", str(P.pd.credits())],
		["Carte possedute", tr("%d (%d diverse su %d)") % [s["total_cards"], s["owned_unique"], s["set_size"]]],
		["Completamento Set 01", "%.0f%%" % s["completion"]],
		["Legendary possedute", str(s["legendary"])],
		["Variant", str(s["variants"])],
		["Alternative Art", str(s["alt_arts"])],
		["Pacchetti aperti", str(int(st.get("packs_opened", 0)))],
		["Partite giocate", str(played)],
		["Vittorie", str(wins)],
		["Sconfitte", str(int(st["losses"]))],
		["Pareggi", str(int(st.get("draws", 0)))],
		["Partite abbandonate", str(int(st.get("abandoned", 0)))],
		["Percentuale vittorie", "%.0f%%" % (100.0 * wins / maxf(1.0, played))],
		["Crediti guadagnati", str(int(st.get("credits_earned", 0)))],
	]
	for r in rows:
		var h := HBoxContainer.new()
		var a := UIKit.label(r[0], 21, UIKit.MUTED)
		a.custom_minimum_size = Vector2(280, 0)
		h.add_child(a)
		h.add_child(UIKit.label(r[1], 21, UIKit.TEXT))
		left.add_child(h)
	var right := VBoxContainer.new()
	right.position = Vector2(get_viewport_rect().size.x * 0.5 + 40, 100)
	add_child(right)
	right.add_child(UIKit.label("Statistiche per Leader", 24, UIKit.GOLD))
	for lid in CardDB.leader_order:
		var pl: Dictionary = st["per_leader"].get(lid, {"played": 0, "wins": 0})
		var p := int(pl.get("played", 0))
		var w := int(pl.get("wins", 0))
		var h2 := HBoxContainer.new()
		var cv := CardView.new()
		cv.interactive = false
		cv.setup_leader(lid, Vector2(90, 126))
		h2.add_child(cv)
		h2.add_child(UIKit.label(tr("%s\nPartite %d · Vittorie %d · %.0f%%") % [CardDB.leader(lid)["name"], p, w, 100.0 * w / maxf(1.0, p)], 19, UIKit.TEXT))
		right.add_child(h2)
	var fw: Dictionary = P.pd.data.get("first_wins", {})
	right.add_child(UIKit.label(tr("Bonus prima vittoria: Facile %s · Normale %s · Difficile %s") % [tr("sì") if fw.get("easy") else "—", tr("sì") if fw.get("normal") else "—", tr("sì") if fw.get("hard") else "—"], 16, UIKit.MUTED))
	_mv_block()


## Multiverse (13/12/2026): statistiche delle partite e replay dell'ultima partita contro la CPU.
func _mv_block() -> void:
	var vs := get_viewport_rect().size
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.position = Vector2(60, vs.y - 84)
	add_child(hb)
	hb.add_child(UIKit.button(tr("Multiverse statistics"), _mv_stats_panel, Vector2(300, 60)))
	var rp = UIKit.profile().pd.data.get("mv_last_replay", null)
	var b := UIKit.button(tr("Watch the last match"), func():
		UIKit.profile().match_config = {"mv_watch": rp}
		UIKit.go(get_tree(), "mv_battle"), Vector2(300, 60))
	b.disabled = not (rp is Dictionary)
	hb.add_child(b)
	var hist: Array = UIKit.profile().pd.data.get("mv_history", [])
	var hbtn := UIKit.button(tr("Match history"), _mv_history_panel, Vector2(260, 60))
	hbtn.disabled = hist.is_empty()
	hb.add_child(hbtn)


## Storico: le ultime 20 partite contro la CPU, ognuna si può rivedere.
func _mv_history_panel() -> void:
	var hist: Array = UIKit.profile().pd.data.get("mv_history", [])
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.8)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var vs := get_viewport_rect().size
	var vb := VBoxContainer.new()
	vb.position = Vector2(vs.x * 0.5 - 420, 40)
	vb.size = Vector2(840, vs.y - 80)
	vb.add_theme_constant_override("separation", 8)
	ov.add_child(vb)
	vb.add_child(UIKit.label(tr("Match history"), 28, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)
	var res_name := {"win": tr("Win"), "loss": tr("Loss"), "draw": tr("Draw")}
	var res_col := {"win": Color("5FD49A"), "loss": UIKit.DANGER, "draw": UIKit.MUTED}
	for e in hist:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var r := String(e.get("result", ""))
		var l1 := String(MVCards.leader(String(e["my_deck"].get("leader", ""))).get("name", "?"))
		var l2 := String(MVCards.leader(String(e["cpu_deck"].get("leader", ""))).get("name", "?"))
		var t := UIKit.label("%s   %s   %s vs %s · %d %s" % [String(e.get("date", "")), res_name.get(r, r), l1, l2, int(e.get("turns", 0)), tr("turns")], 17, res_col.get(r, UIKit.TEXT))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		var rp: Dictionary = e
		row.add_child(UIKit.button(tr("Watch"), func():
			UIKit.profile().match_config = {"mv_watch": rp}
			UIKit.go(get_tree(), "mv_battle"), Vector2(130, 44), 16))
		list.add_child(row)
	vb.add_child(UIKit.button(tr("Close"), func(): ov.queue_free()))


func _mv_stats_panel() -> void:
	var st: Dictionary = UIKit.profile().pd.data.get("mv_stats", {})
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.75)
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	cc.add_child(vb)
	vb.add_child(UIKit.label(tr("Multiverse statistics"), 28, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var p := int(st.get("played", 0))
	var w := int(st.get("wins", 0))
	vb.add_child(UIKit.label(tr("Matches %d · Wins %d · Losses %d · %.0f%%") % [p, w, int(st.get("losses", 0)), 100.0 * w / maxf(1.0, p)], 21, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var fp := int(st.get("first_played", 0))
	vb.add_child(UIKit.label(tr("Going first: %d matches, %.0f%% won · Going second: %d matches, %.0f%% won") % [fp, 100.0 * int(st.get("first_wins", 0)) / maxf(1.0, fp), p - fp, 100.0 * (w - int(st.get("first_wins", 0))) / maxf(1.0, p - fp)], 18, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	for lid in (st.get("per_leader", {}) as Dictionary):
		var row: Dictionary = st["per_leader"][lid]
		var name := String(MVCards.leader(lid).get("name", lid))
		vb.add_child(UIKit.label(tr("%s: %d matches, %.0f%% won") % [name, int(row["p"]), 100.0 * int(row["w"]) / maxf(1.0, int(row["p"]))], 19, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var decks: Dictionary = st.get("per_deck", {})
	if not decks.is_empty():
		var parts: Array = []
		for did in decks:
			parts.append("%s %d/%d" % [did, int(decks[did]["w"]), int(decks[did]["p"])])
		vb.add_child(UIKit.label(tr("Wins per deck: ") + ", ".join(parts), 17, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UIKit.button(tr("Close"), func(): ov.queue_free(), Vector2(220, 56)))
