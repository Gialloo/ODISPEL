extends Control
## Multiverse: Stagione (2 mesi). Pass gratuito e Premium su 30 livelli, missioni giornaliere e settimanali.

var rng := RandomNumberGenerator.new()
var body: Control
var _sc: ScrollContainer
var _scroll := -1


func _ready() -> void:
	theme = UIKit.theme()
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
	var bar := HBoxContainer.new()
	bar.position = Vector2(16, 10)
	bar.size = Vector2(vs.x - 32, 56)
	bar.add_child(UIKit.button(tr("Back"), func(): UIKit.go(get_tree(), "menu"), Vector2(150, 52)))
	var t := UIKit.label(tr("SEASON %d") % int(z["number"]) + "  ·  " + tr("%d days left") % MVSeasonData.days_left(), 26, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(t)
	bar.add_child(MVEconomy.wallet_bar())
	body.add_child(bar)
	# barra XP
	var tier := MVSeasonData.tier()
	var xp := int(z["xp"])
	var into := xp - tier * MVSeasonData.XP_PER_TIER if tier < MVSeasonData.TIERS else MVSeasonData.XP_PER_TIER
	var pb := ProgressBar.new()
	pb.max_value = MVSeasonData.XP_PER_TIER
	pb.value = into
	pb.show_percentage = false
	pb.position = Vector2(24, 78)
	pb.size = Vector2(vs.x - 48 - 340, 18)
	body.add_child(pb)
	var lv := UIKit.label(tr("Level %d/%d · %d XP") % [tier, MVSeasonData.TIERS, xp], 16, UIKit.TEXT)
	lv.position = Vector2(vs.x - 350, 72)
	body.add_child(lv)
	# tracce del Pass: una colonna per livello, gratuito sopra, Premium sotto
	var sc := ScrollContainer.new()
	sc.position = Vector2(16, 108)
	sc.size = Vector2(vs.x - 32, 250)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_sc = sc
	var keep := _scroll if _scroll >= 0 else maxi(0, (tier - 3) * 118)
	sc.ready.connect(func(): sc.set_deferred("scroll_horizontal", keep))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	sc.add_child(row)
	for i in range(1, MVSeasonData.TIERS + 1):
		row.add_child(_tier_col(i, z, tier))
	# Premium e missioni
	var bottom := HBoxContainer.new()
	bottom.position = Vector2(16, 368)
	bottom.add_theme_constant_override("separation", 16)
	body.add_child(bottom)
	var pv := VBoxContainer.new()
	pv.custom_minimum_size = Vector2(300, 0)
	if bool(z["premium"]):
		pv.add_child(UIKit.label(tr("Premium Pass active"), 18, MVEconomy.GEMS_COL))
	else:
		var b := UIKit.button(tr("Premium Pass · %d GEMS") % MVSeasonData.PREMIUM_GEMS, func():
			if MVSeasonData.buy_premium():
				UIKit.sfx("win")
			_build(), Vector2(290, 50), 17)
		b.disabled = MVEconomy.gems() < MVSeasonData.PREMIUM_GEMS
		pv.add_child(b)
	var note := UIKit.label(tr("The Premium Pass gives resources and Premium Boosters, never exclusive cards. Daily missions do not expire: they renew only after you claim them."), 14, UIKit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(290, 0)
	pv.add_child(note)
	bottom.add_child(pv)
	bottom.add_child(_missions(tr("DAILY"), z["missions"]["daily"]))
	bottom.add_child(_missions(tr("WEEKLY"), z["missions"]["weekly"]))


func _tier_col(i: int, z: Dictionary, tier: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(110, 0)
	v.add_child(UIKit.label(tr("Lv %d") % i, 15, MVEconomy.GOLD_COL if i <= tier else UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	for prem in [false, true]:
		var claimed: bool = z["prem" if prem else "free"].has(i)
		var r := MVSeasonData.reward_of(i, prem)
		var txt := MVSeasonData.reward_text(r) if not claimed else tr("Claimed")
		var pi := i
		var pr: bool = prem
		var b := UIKit.button(txt, func(): _claim(pi, pr), Vector2(110, 96), 14)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var col := MVEconomy.GEMS_COL if prem else MVEconomy.GOLD_COL
		b.add_theme_stylebox_override("normal", UIKit.box(Color(Color("11151B"), 0.92), Color(col, 0.9 if i <= tier and not claimed else 0.3), 10, 2))
		b.disabled = claimed or i > tier or (prem and not bool(z["premium"]))
		v.add_child(b)
	return v


func _claim(i: int, prem: bool) -> void:
	var cards := MVSeasonData.claim(i, prem, rng)
	UIKit.sfx("pack" if not cards.is_empty() else "click")
	if not cards.is_empty():
		_toast(tr("Booster opened: %d cards added to your Collection") % cards.size())
	_build()


func _missions(title: String, lst: Array) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(440, 0)
	v.add_theme_constant_override("separation", 6)
	v.add_child(UIKit.label(title, 18, MVEconomy.GOLD_COL))
	for m in lst:
		var d := MVSeasonData.def(m["id"])
		var hb := HBoxContainer.new()
		var rw := "+%d GOLD" % int(d.get("gold", 0)) + (" +%d GEMS" % int(d["gems"]) if d.has("gems") else "") + " +%d XP" % int(d.get("xp", 0))
		var l := UIKit.label("%s  %d/%d\n%s" % [tr(d["text"]), int(m["p"]), int(d["goal"]), rw], 14, UIKit.TEXT)
		l.custom_minimum_size = Vector2(300, 0)
		hb.add_child(l)
		var mid: String = m["id"]
		var b := UIKit.button(tr("Claimed") if bool(m["claimed"]) else tr("Claim"), func():
			if MVSeasonData.claim_mission(mid):
				UIKit.sfx("win", 1.2)
			_build(), Vector2(120, 44), 15)
		b.disabled = bool(m["claimed"]) or int(m["p"]) < int(d["goal"])
		hb.add_child(b)
		v.add_child(hb)
	return v


func _toast(text: String) -> void:
	var l := UIKit.label(text, 20, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -40
	add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)
