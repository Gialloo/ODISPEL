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
