extends Control
## Multiverse: Storia di Expansion 0 a capitoli. BOZZA DEMO da sostituire con i testi dell'autore.

var idx := 0
var body: Control


func _ready() -> void:
	theme = UIKit.theme()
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
	var bar := HBoxContainer.new()
	bar.position = Vector2(16, 10)
	bar.size = Vector2(vs.x - 32, 56)
	bar.add_child(UIKit.button(tr("Back"), func(): UIKit.go(get_tree(), "menu"), Vector2(150, 52)))
	var t := UIKit.label(tr("STORY") + " · " + MVStory.loc(d.get("title", "")), 28, MVEconomy.GOLD_COL, HORIZONTAL_ALIGNMENT_CENTER)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(t)
	bar.add_child(UIKit.label(tr("Demo draft"), 14, UIKit.MUTED))
	body.add_child(bar)
	var left := VBoxContainer.new()
	left.position = Vector2(24, 84)
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	for i in chs.size():
		var ci := i
		var b := UIKit.button("%d · %s" % [i + 1, MVStory.loc(chs[i]["title"])], _pick.bind(ci), Vector2(280, 54), 17)
		if i == idx:
			b.add_theme_stylebox_override("normal", UIKit.box(Color(0.3, 0.25, 0.08), MVEconomy.GOLD_COL, 10, 2))
		left.add_child(b)
	if chs.is_empty():
		return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(Color("11151B"), 0.92), Color("C6A15B", 0.5), 14, 2))
	p.position = Vector2(330, 84)
	p.size = Vector2(vs.x - 360, vs.y - 110)
	body.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var ht := UIKit.label(MVStory.loc(chs[idx]["title"]), 26, MVEconomy.GOLD_COL)
	ht.add_theme_font_override("font", UIKit.font("display"))
	v.add_child(ht)
	var tx := UIKit.label(MVStory.loc(chs[idx]["text"]), 19, UIKit.TEXT)
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.custom_minimum_size = Vector2(vs.x - 400, 0)
	v.add_child(tx)
	tx.modulate.a = 0.0
	tx.create_tween().tween_property(tx, "modulate:a", 1.0, 0.5)
