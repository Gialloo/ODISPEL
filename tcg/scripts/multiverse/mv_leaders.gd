extends Control
## Multiverse: i tre Leader di Expansion 0, ognuno con la sua firma visiva (Art Bible §7): carta con aura,
## Fazione, statistiche, abilità, mazzi che lo usano e le tue partite con lui. Solo dati già canonici:
## storia e personalità arriveranno quando l'autore le avrà scritte.

func _ready() -> void:
	theme = UIKit.theme()
	var arena := MVArenaBG.new()
	arena.cycle = true
	add_child(arena)
	MVCards.load_all()
	var vs := get_viewport_rect().size
	var bar := HBoxContainer.new()
	bar.position = Vector2(16, 10)
	bar.size = Vector2(vs.x - 32, 56)
	bar.add_child(UIKit.button(tr("Back"), func(): UIKit.go(get_tree(), "menu"), Vector2(150, 52)))
	var t := UIKit.label(tr("CHAMPIONS"), 30, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(t)
	bar.add_child(Control.new())
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.position = Vector2(24, 78)
	add_child(row)
	var colw := (vs.x - 48 - 40) / 3.0
	var stats: Dictionary = UIKit.profile().pd.data.get("stats", {}).get("per_leader", {})
	for lid in ["E0-L01", "E0-L02", "E0-L03"]:
		var ld := MVCards.leader(lid)
		var sig: Color = MVFx.LEADER_SIGNATURE[lid]["col"]
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(colw, vs.y - 96)
		p.add_theme_stylebox_override("panel", UIKit.box(Color(Color("11151B"), 0.9), Color(sig, 0.6), 14, 2))
		row.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		p.add_child(v)
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(colw - 20, 204)
		v.add_child(holder)
		var u := MVGame.Leader.new()
		u.card_data = ld
		u.seals = int(ld["seals"])
		var cv := MVCardView.new()
		cv.interactive = false
		cv.setup_unit(null, u, Vector2(140, 196))
		holder.add_child(cv)
		MVFx.attach_aura(cv, lid).boost = 0.4
		v.add_child(_wrap(UIKit.label(MVCards.name(ld), 20, sig), colw))
		v.add_child(UIKit.label("%s · ATK %d · %d %s" % [MVCards.term(String(MVCards.ARCH_NAME.get(String(ld["arch"]), ""))), int(ld["atk"]), int(ld["seals"]), tr("Seals")], 16, UIKit.TEXT))
		v.add_child(_wrap(UIKit.label(MVCards.text(ld), 15, Color("AEB9C6")), colw))
		var info := MVStory.leader(lid)
		if not info.is_empty():   # bozza demo: personalità e battuta di presentazione
			v.add_child(_wrap(UIKit.label(MVStory.loc(info.get("personality", "")), 14, UIKit.TEXT), colw))
			v.add_child(_wrap(UIKit.label("« %s »" % MVStory.line(lid, "intro"), 15, sig), colw))
		var decks: Array = []
		for d in MVCards.decks:
			if d["leader"] == lid:
				decks.append("%s %s" % [d["id"], MVCards.localize(String(d["name"]))])
		v.add_child(_wrap(UIKit.label(tr("Structure Decks: %s") % ", ".join(decks), 14, UIKit.MUTED), colw))
		var st: Dictionary = stats.get(lid, {"played": 0, "wins": 0})
		v.add_child(UIKit.label(tr("Your matches: %d · wins %d") % [int(st.get("played", 0)), int(st.get("wins", 0))], 15, MVEconomy.GOLD_COL))


func _wrap(l: Label, w: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w - 24, 0)
	return l
