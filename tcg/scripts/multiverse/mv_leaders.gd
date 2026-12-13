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
	UIKit.page_header(self, tr("CHAMPIONS"), func(): UIKit.go(get_tree(), "menu"), null, MVEconomy.GOLD_COL)
	# Griglia adattiva: tre colonne su desktop, due su tablet, una su telefono.
	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 76)
	sc.size = Vector2(vs.x - 32, vs.y - 88)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var row := GridContainer.new()
	row.columns = 1 if vs.x < 620 else (2 if vs.x < 1080 else 3)
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 14)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(row)
	var colw := (vs.x - 32 - 14 * (row.columns - 1) - 16) / float(row.columns)
	var stats: Dictionary = UIKit.profile().pd.data.get("stats", {}).get("per_leader", {})
	var reveal_index := 0
	for lid in MVCards.leader_ids(MVEconomy.owns_leader):
		var ld := MVCards.leader(lid)
		var sig: Color = MVFx.LEADER_SIGNATURE.get(lid, {"col": UIKit.ACCENT})["col"]
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(colw, 440 if row.columns == 1 else 420)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("080D16", 0.98), sig, 18, true))
		row.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		p.add_child(v)
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(colw - 20, 226)
		v.add_child(holder)
		var u := MVGame.Leader.new()
		u.card_data = ld
		u.seals = int(ld["seals"])
		var cv := MVCardView.new()
		cv.interactive = false
		cv.setup_unit(null, u, Vector2(150, 210))
		cv.pivot_offset = Vector2(75, 105)
		cv.scale = Vector2(0.9, 0.9)
		cv.modulate.a = 0.0
		MVFx.ring(holder, Vector2((colw - 20) * 0.5, 113), 82, 96, Color(sig, 0.62), 1.6, 0.72, reveal_index * 0.08)
		holder.add_child(cv)
		MVFx.attach_aura(cv, lid).boost = 0.9
		var reveal := cv.create_tween()
		reveal.tween_interval(reveal_index * 0.08)
		reveal.tween_property(cv, "modulate:a", 1.0, 0.24)
		reveal.parallel().tween_property(cv, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		reveal_index += 1
		var nm := UIKit.section_title(MVCards.name(ld), sig, 18)
		nm.get_child(2).clip_text = true
		v.add_child(nm)
		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 6)
		chips.add_theme_constant_override("v_separation", 4)
		for ct in [MVCards.term(String(MVCards.ARCH_NAME.get(String(ld["arch"]), ""))), "ATK %d" % int(ld["atk"]), "%d %s" % [int(ld["seals"]), tr("Seals")]]:
			var cp := PanelContainer.new()
			var csb := UIKit.box(Color(sig.r * 0.16, sig.g * 0.16, sig.b * 0.16, 0.95), Color(sig, 0.72), 10, 1)
			csb.content_margin_top = 3
			csb.content_margin_bottom = 3
			cp.add_theme_stylebox_override("panel", csb)
			cp.add_child(UIKit.label(String(ct), 14, UIKit.TEXT))
			chips.add_child(cp)
		v.add_child(chips)
		var ab := PanelContainer.new()
		ab.add_theme_stylebox_override("panel", UIKit.box(Color(0.03, 0.04, 0.09, 0.8), Color(sig, 0.32), 10, 1))
		ab.add_child(_wrap(UIKit.label(MVCards.text(ld), 15, Color("D5DCE6")), colw - 24))
		v.add_child(ab)
		var info := MVStory.leader(lid)
		if not info.is_empty():   # bozza demo: personalità e battuta di presentazione
			v.add_child(_wrap(UIKit.label(MVStory.loc(info.get("personality", "")), 14, UIKit.TEXT), colw))
			v.add_child(_wrap(UIKit.label("« %s »" % MVStory.line(lid, "intro"), 15, sig), colw))
		var decks: Array = []
		for d in MVCards.decks + MVCards.special_decks:
			if d["leader"] == lid:
				decks.append("%s %s" % [d["id"], MVCards.localize(String(d["name"]))])
		v.add_child(_wrap(UIKit.label(tr("Structure Decks: %s") % ", ".join(decks), 14, UIKit.MUTED), colw))
		var st: Dictionary = stats.get(lid, {"played": 0, "wins": 0})
		v.add_child(UIKit.label(tr("Your matches: %d · wins %d") % [int(st.get("played", 0)), int(st.get("wins", 0))], 15, MVEconomy.GOLD_COL))


func _wrap(l: Label, w: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w - 24, 0)
	return l
