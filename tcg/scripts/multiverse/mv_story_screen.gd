extends Control
## Multiverse: Storia di Expansion 0 a capitoli. BOZZA DEMO da sostituire con i testi dell'autore.

var idx := 0
var body: Control


func _ready() -> void:
	theme = MVTheme.battle_theme()   # H11: stesso metallo e oro della battaglia
	var arena := MVArenaBG.new()
	arena.cycle = true
	add_child(arena)
	MVCards.load_all()
	_build()


func _pick(i: int) -> void:
	idx = i
	_build()


func _build() -> void:
	if body != null:
		body.queue_free()
	body = Control.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(body)
	var vs := get_viewport_rect().size
	var d := MVStory.data()
	var chs: Array = d.get("chapters", [])
	var tag := UIKit.label(tr("Demo draft"), 15, UIKit.MUTED)
	UIKit.page_header(body, tr("STORY") + " · " + MVStory.loc(d.get("title", "")), func(): UIKit.go(get_tree(), "menu"), tag, MVTheme.GOLD_LIGHT)
	var left := VBoxContainer.new()
	left.position = Vector2(24, 86)
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	for i in chs.size():
		var ci := i
		var b := UIKit.button("%d · %s" % [i + 1, MVStory.loc(chs[i]["title"])], _pick.bind(ci), Vector2(280, 58), 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		if i == idx:
			UIKit.select_style(b, MVEconomy.GOLD_COL, 12)
		left.add_child(b)
	if chs.is_empty():
		return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(MVTheme.OBSIDIAN, 0.94), Color("C6A15B", 0.7), 14, 2))
	p.position = Vector2(330, 86)
	p.custom_minimum_size = Vector2(vs.x - 360, minf(vs.y - 100, 380))
	p.size = Vector2(vs.x - 360, 10)   # si adatta al testo: niente cornice vuota
	body.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var ht := UIKit.section_title("%d · %s" % [idx + 1, MVStory.loc(chs[idx]["title"])], MVEconomy.GOLD_COL, 24)
	ht.custom_minimum_size.y = 46
	v.add_child(ht)
	var tx := UIKit.label(MVStory.loc(chs[idx]["text"]), 21, UIKit.TEXT)
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.custom_minimum_size = Vector2(vs.x - 400, 0)
	tx.add_theme_constant_override("line_spacing", 6)
	v.add_child(tx)
	tx.modulate.a = 0.0
	tx.create_tween().tween_property(tx, "modulate:a", 1.0, 0.5)
