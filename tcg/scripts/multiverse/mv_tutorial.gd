extends Control
## Tutorial del Multiverse (regole 0.6): sostituisce nel menu quello del Digital TCG 1.x, che aveva
## regole diverse (audit UI-01, P0). Ogni pagina è controllata sul motore (mv_game.gd); le carte
## d'esempio sono prese dal catalogo, mai scritte a mano. Il vecchio tutorial resta in scripts/ui/tutorial.gd.

const PAGES := [
	["TUT_MV_GOAL_T", "TUT_MV_GOAL"],
	["TUT_MV_ENERGY_T", "TUT_MV_ENERGY"],
	["TUT_MV_CARDS_T", "TUT_MV_CARDS"],
	["TUT_MV_ATTACK_T", "TUT_MV_ATTACK"],
	["TUT_MV_DEFEND_T", "TUT_MV_DEFEND"],
	["TUT_MV_CONTROLS_T", "TUT_MV_CONTROLS"],
]

var page := 0
var holder: Control


func _ready() -> void:
	theme = MVTheme.battle_theme()
	MVCards.load_all()
	var vs := get_viewport_rect().size
	var arena := MVBattlefield.new()
	add_child(arena)
	arena.frame(Rect2(Vector2(vs.x * 0.27, vs.y * 0.42), Vector2(vs.x * 0.46, vs.y * 0.5)), vs.y * 0.7)
	UIKit.page_header(self, "TUTORIAL", func(): UIKit.go(get_tree(), "menu"), null, MVTheme.GOLD_LIGHT)
	holder = Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var tut: Dictionary = UIKit.profile().pd.data["tutorial"]
	page = 0 if tut.get("done", false) else clampi(int(tut.get("pages_seen", 0)), 0, PAGES.size() - 1)
	_show()


## Carte d'esempio di ogni pagina, cercate nel catalogo per tipo o parola chiave.
func _examples(i: int) -> Array:
	match i:
		0:
			return [_unit(MVCards.leader("E0-L01"))]
		2:
			return [_find(func(c): return c.get("type") == "CH" and c.get("keywords", []).is_empty()), _find(func(c): return c.get("type") == "EQ"), _find(func(c): return c.get("type") == "TC")]
		3:
			return [_find(func(c): return "BREACH" in c.get("keywords", [])), _find(func(c): return "INTERCEPT" in c.get("keywords", []))]
		4:
			return [_find(func(c): return int(c.get("block", -1)) > 0), _find(func(c): return "COUNTER" in c.get("keywords", [])), _find(func(c): return "SPIKES" in c.get("keywords", []))]
	return []


func _find(cond: Callable) -> Dictionary:
	var ids: Array = MVCards.cards.keys()
	ids.sort()
	for id in ids:
		var c: Dictionary = MVCards.cards[id]
		if cond.call(c):
			return c
	return {}


func _unit(ld: Dictionary) -> Dictionary:
	return {"_leader": ld}


func _show() -> void:
	for ch in holder.get_children():
		ch.queue_free()
	var vs := get_viewport_rect().size
	var p: Array = PAGES[page]
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MVTheme.metal_box(Color(MVTheme.OBSIDIAN, 0.92), Color(MVTheme.GOLD, 0.7), 2, 8))
	panel.position = Vector2(40, 84)
	panel.custom_minimum_size = Vector2(vs.x * 0.52, 0)   # alto quanto il testo: niente vuoto sotto
	holder.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var t := UIKit.label("%d / %d · %s" % [page + 1, PAGES.size(), tr(p[0])], 28, MVTheme.GOLD_LIGHT)
	t.add_theme_font_override("font", UIKit.font("display"))
	v.add_child(t)
	var body := UIKit.label(tr(p[1]), 19, Color("ECEAF4"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(vs.x * 0.52 - 30, 0)
	v.add_child(body)
	# pallini di avanzamento: pagina attuale in oro, già viste in argento
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 8)
	for i in PAGES.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(28 if i == page else 12, 6)
		d.color = MVTheme.GOLD_LIGHT if i == page else (MVTheme.SILVER_TEXT if i < page else Color(MVTheme.COLD_SILVER, 0.4))
		dots.add_child(d)
	v.add_child(dots)
	var ex := _examples(page).filter(func(c): return not c.is_empty())
	var cw := 150.0 if ex.size() >= 3 else 180.0
	var x := vs.x * 0.52 + 70
	var gap := minf(cw + 14, (vs.x - x - 30 - cw) / maxf(1, ex.size() - 1)) if ex.size() > 1 else 0.0
	for i in ex.size():
		var c: Dictionary = ex[i]
		var cv := MVCardView.new()
		cv.interactive = false
		if c.has("_leader"):
			var u := MVGame.Leader.new()
			u.card_data = c["_leader"]
			u.seals = int(c["_leader"]["seals"])
			cv.setup_unit(null, u, Vector2(cw, cw * 1.4))
		else:
			cv.setup_card(c, Vector2(cw, cw * 1.4))
		cv.position = Vector2(x + i * gap, 110 + (i % 2) * 40)
		holder.add_child(cv)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 20)
	nav.position = Vector2(vs.x * 0.5 - 210, vs.y - 86)
	holder.add_child(nav)
	var prev := UIKit.button(tr("Back"), func():
		page = maxi(0, page - 1)
		_show(), Vector2(200, 60))
	prev.disabled = page == 0
	nav.add_child(prev)
	var last := page == PAGES.size() - 1
	var nxt := UIKit.button(tr("Done") if last else tr("Next"), func():
		_mark(page + 1, last)
		if last:
			UIKit.go(get_tree(), "menu")
		else:
			page += 1
			_show(), Vector2(200, 60))
	UIKit.select_style(nxt, MVTheme.GOLD, 10)
	nav.add_child(nxt)


func _mark(seen: int, done: bool) -> void:
	var tut: Dictionary = UIKit.profile().pd.data["tutorial"]
	tut["pages_seen"] = maxi(int(tut.get("pages_seen", 0)), seen)
	if done:
		tut["done"] = true
	UIKit.profile().pd.save()
