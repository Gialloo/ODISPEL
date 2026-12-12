extends Control
## Multiverse: Stagione (2 mesi). Pass gratuito e Premium su 30 livelli, missioni giornaliere e settimanali.

var rng := RandomNumberGenerator.new()
var body: Control
var _sc: ScrollContainer
var _scroll := -1


func _ready() -> void:
	theme = MVTheme.battle_theme()   # H11: stesso metallo e oro della battaglia
	rng.randomize()
	var arena := MVArenaBG.new()
	arena.cycle = true
	add_child(arena)
	MVCards.load_all()
	_build()


func _build() -> void:
	if body != null:
		_scroll = _sc.scroll_horizontal if _sc != null else -1
		body.queue_free()
	body = Control.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(body)
	var vs := get_viewport_rect().size
	var z := MVSeasonData.state()
	UIKit.page_header(body, tr("SEASON %d") % int(z["number"]) + "  ·  " + tr("%d days left") % MVSeasonData.days_left(), func(): UIKit.go(get_tree(), "menu"), MVEconomy.wallet_bar(), Color("FFB347"))
	# barra XP: riempimento oro con alone, livello scritto dentro
	var tier := MVSeasonData.tier()
	var xp := int(z["xp"])
	var into := xp - tier * MVSeasonData.XP_PER_TIER if tier < MVSeasonData.TIERS else MVSeasonData.XP_PER_TIER
	var pb := ProgressBar.new()
	pb.max_value = MVSeasonData.XP_PER_TIER
	pb.value = into
	pb.show_percentage = false
	pb.position = Vector2(24, 80)
	pb.size = Vector2(vs.x - 48, 26)
	pb.add_theme_stylebox_override("background", UIKit.box(Color(0.03, 0.04, 0.09, 0.95), Color(MVEconomy.GOLD_COL, 0.55), 13, 2))
	var fb := UIKit.box(MVEconomy.GOLD_COL, Color(0, 0, 0, 0), 13, 0)
	fb.shadow_color = Color(MVEconomy.GOLD_COL, 0.5)
	fb.shadow_size = 7
	pb.add_theme_stylebox_override("fill", fb)
	body.add_child(pb)
	var lv := UIKit.label(tr("Level %d/%d · %d XP") % [tier, MVSeasonData.TIERS, xp], 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	lv.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lv.add_theme_constant_override("outline_size", 5)
	lv.position = Vector2(24, 80)
	lv.size = Vector2(vs.x - 48, 26)
	lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_child(lv)
	# tracce del Pass: una colonna per livello, gratuito sopra, Premium sotto
	var area := clampf((vs.y - 120) * 0.5, 262.0, 420.0)
	var cell_h := (area - 28 - 16 - 8) * 0.5
	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 114)
	sc.size = Vector2(vs.x - 32, area)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_sc = sc
	var keep := _scroll if _scroll >= 0 else maxi(0, (tier - 3) * 118)
	sc.ready.connect(func(): sc.set_deferred("scroll_horizontal", keep))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	sc.add_child(row)
	for i in range(1, MVSeasonData.TIERS + 1):
		row.add_child(_tier_col(i, z, tier, cell_h))
	# Premium e missioni, ognuno in un pannello con la sua intestazione
	var by := 114 + area + 10
	var bottom := HBoxContainer.new()
	bottom.position = Vector2(16, by)
	bottom.size = Vector2(vs.x - 32, vs.y - by - 12)
	bottom.add_theme_constant_override("separation", 14)
	body.add_child(bottom)
	var pp := PanelContainer.new()
	pp.custom_minimum_size = Vector2(300, 0)
	pp.add_theme_stylebox_override("panel", UIKit.box(Color(MVTheme.OBSIDIAN, 0.94), Color(MVEconomy.GEMS_COL, 0.6), 12, 2))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	pv.add_child(UIKit.section_title(tr("PREMIUM PASS"), MVEconomy.GEMS_COL, 18))
	if bool(z["premium"]):
		pv.add_child(UIKit.label(tr("Premium Pass active"), 20, MVEconomy.GEMS_COL))
	else:
		var b := UIKit.button(tr("Premium Pass · %d GEMS") % MVSeasonData.PREMIUM_GEMS, func():
			if MVSeasonData.buy_premium():
				UIKit.sfx("win")
			_build(), Vector2(270, 54), 18)
		b.disabled = MVEconomy.gems() < MVSeasonData.PREMIUM_GEMS
		if not b.disabled:
			UIKit.select_style(b, MVEconomy.GEMS_COL, 12)
		pv.add_child(b)
	var note := UIKit.label(tr("The Premium Pass gives resources and Premium Boosters, never exclusive cards. Daily missions do not expire: they renew only after you claim them."), 15, UIKit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(270, 0)
	pv.add_child(note)
	pp.add_child(pv)
	bottom.add_child(pp)
	bottom.add_child(_missions(tr("DAILY"), z["missions"]["daily"]))
	bottom.add_child(_missions(tr("WEEKLY"), z["missions"]["weekly"]))


func _tier_col(i: int, z: Dictionary, tier: int, cell_h: float = 96.0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(110, 0)
	v.add_theme_constant_override("separation", 6)
	v.add_child(UIKit.label(tr("Lv %d") % i, 16, MVEconomy.GOLD_COL if i <= tier else UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	for prem in [false, true]:
		var claimed: bool = z["prem" if prem else "free"].has(i)
		var r := MVSeasonData.reward_of(i, prem)
		var txt := MVSeasonData.reward_text(r) if not claimed else tr("Claimed")
		var pi := i
		var pr: bool = prem
		var b := UIKit.button(txt, func(): _claim(pi, pr), Vector2(110, cell_h), 16)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var col := MVEconomy.GEMS_COL if prem else MVEconomy.GOLD_COL
		b.disabled = claimed or i > tier or (prem and not bool(z["premium"]))
		if not b.disabled:
			# da ritirare: oro/azzurro pieno con alone, si vede a colpo d'occhio
			UIKit.select_style(b, col, 10)
			b.add_theme_color_override("font_color", Color.WHITE)
		else:
			b.add_theme_stylebox_override("disabled", UIKit.box(Color(0.06, 0.07, 0.12, 0.92), Color(Color("5FD49A") if claimed else col, 0.5 if claimed else 0.25), 10, 2))
			b.add_theme_color_override("font_disabled_color", Color("5FD49A") if claimed else Color(0.62, 0.65, 0.75))
		v.add_child(b)
	return v


func _claim(i: int, prem: bool) -> void:
	var cards := MVSeasonData.claim(i, prem, rng)
	UIKit.sfx("pack" if not cards.is_empty() else "click")
	if not cards.is_empty():
		_toast(tr("Booster opened: %d cards added to your Collection") % cards.size())
	_build()


func _missions(title: String, lst: Array) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", UIKit.box(Color(MVTheme.OBSIDIAN, 0.94), Color(MVEconomy.GOLD_COL, 0.55), 12, 2))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	v.add_child(UIKit.section_title(title, MVEconomy.GOLD_COL, 18))
	for m in lst:
		var d := MVSeasonData.def(m["id"])
		var hb := HBoxContainer.new()
		var rw := "+%d GOLD" % int(d.get("gold", 0)) + (" +%d GEMS" % int(d["gems"]) if d.has("gems") else "") + " +%d XP" % int(d.get("xp", 0))
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 3)
		var done := int(m["p"]) >= int(d["goal"])
		tv.add_child(UIKit.label("%s  %d/%d" % [tr(d["text"]), int(m["p"]), int(d["goal"])], 16, UIKit.TEXT))
		var mp := ProgressBar.new()
		mp.max_value = maxi(1, int(d["goal"]))
		mp.value = mini(int(m["p"]), int(d["goal"]))
		mp.show_percentage = false
		mp.custom_minimum_size = Vector2(0, 8)
		var mc := Color("5FD49A") if done else MVEconomy.GOLD_COL
		mp.add_theme_stylebox_override("background", UIKit.box(Color(0.03, 0.04, 0.09), Color(0, 0, 0, 0), 4, 0))
		var mf := UIKit.box(mc, Color(0, 0, 0, 0), 4, 0)
		mp.add_theme_stylebox_override("fill", mf)
		tv.add_child(mp)
		tv.add_child(UIKit.label(rw, 14, MVEconomy.GOLD_COL))
		hb.add_child(tv)
		var mid: String = m["id"]
		var b := UIKit.button(tr("Claimed") if bool(m["claimed"]) else tr("Claim"), func():
			if MVSeasonData.claim_mission(mid):
				UIKit.sfx("win", 1.2)
			_build(), Vector2(124, 52), 17)
		b.disabled = bool(m["claimed"]) or not done
		if not b.disabled:
			UIKit.select_style(b, MVEconomy.GOLD_COL, 12)
		hb.add_child(b)
		v.add_child(hb)
	return pc


func _toast(text: String) -> void:
	var l := UIKit.label(text, 20, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -40
	add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)
