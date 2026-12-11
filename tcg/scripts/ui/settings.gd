extends Control
## Impostazioni: audio, volume, velocità animazioni, modalità rapida, risoluzione, difficoltà predefinita.

const RESOLUTIONS := ["1280x720", "1366x768", "1600x900", "1920x1080"]


func _ready() -> void:
	var P = UIKit.profile()
	theme = UIKit.theme()
	UIKit.background(self, Color(0.6, 0.6, 0.9), false)
	UIKit.top_bar(self, "SETTINGS", func(): UIKit.go(get_tree(), "menu"))
	var s: Dictionary = P.settings()
	var vb := VBoxContainer.new()
	vb.position = Vector2(get_viewport_rect().size.x * 0.5 - 330, 100)
	vb.add_theme_constant_override("separation", 14)
	add_child(vb)
	var lh := HBoxContainer.new()
	lh.add_child(_lab("Lingua"))
	var lo := OptionButton.new()
	lo.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # i nomi delle lingue restano nella loro lingua
	for code in Lang.CODES:
		lo.add_item(Lang.NAMES[code])
	lo.select(maxi(0, Lang.CODES.find(TranslationServer.get_locale().substr(0, 2))))
	lo.custom_minimum_size = Vector2(220, 46)
	lo.item_selected.connect(func(i):
		P.set_setting("language", Lang.CODES[i])
		get_tree().reload_current_scene())
	lh.add_child(lo)
	vb.add_child(lh)
	var audio := CheckButton.new()
	audio.text = "Audio"
	audio.button_pressed = s.get("audio", true)
	audio.add_theme_font_size_override("font_size", 22)
	audio.toggled.connect(func(v): P.set_setting("audio", v))
	vb.add_child(audio)
	vb.add_child(_slider("Volume generale", float(s.get("master_volume", 0.8)), 0.0, 1.0, func(v): P.set_setting("master_volume", v)))
	vb.add_child(_slider("Volume effetti", float(s.get("sfx_volume", 0.8)), 0.0, 1.0, func(v):
		P.set_setting("sfx_volume", v)
		UIKit.sfx("click")))
	vb.add_child(_slider("Velocità animazioni", float(s.get("anim_speed", 1.0)), 0.5, 2.5, func(v): P.set_setting("anim_speed", v)))
	var fast := CheckButton.new()
	fast.text = "Modalità rapida (animazioni al triplo)"
	fast.button_pressed = s.get("fast_mode", false)
	fast.add_theme_font_size_override("font_size", 22)
	fast.toggled.connect(func(v): P.set_setting("fast_mode", v))
	vb.add_child(fast)
	var desktop := OS.get_name() in ["Windows", "Linux", "macOS"]
	if desktop:
		var rh := HBoxContainer.new()
		rh.add_child(_lab("Risoluzione"))
		var ro := OptionButton.new()
		for r in RESOLUTIONS:
			ro.add_item(r)
		ro.select(maxi(0, RESOLUTIONS.find(s.get("resolution", "1280x720"))))
		ro.custom_minimum_size = Vector2(220, 46)
		ro.item_selected.connect(func(i): P.set_setting("resolution", RESOLUTIONS[i]))
		rh.add_child(ro)
		var fs := CheckButton.new()
		fs.text = "Schermo intero"
		fs.button_pressed = s.get("fullscreen", false)
		fs.add_theme_font_size_override("font_size", 20)
		fs.toggled.connect(func(v): P.set_setting("fullscreen", v))
		rh.add_child(fs)
		vb.add_child(rh)
	var fh := HBoxContainer.new()
	fh.add_child(_lab("FPS massimi"))
	var fo := OptionButton.new()
	var fps_names := {"auto": "Automatico", "schermo": "Come lo schermo (V-Sync)", "60": "60", "120": "120", "144": "144", "240": "240", "360": "360", "illimitati": "Illimitati"}
	var choices: Array = P.FPS_CHOICES
	for c in choices:
		fo.add_item(fps_names[c])
	fo.select(maxi(0, choices.find(String(s.get("fps", "auto")))))
	fo.custom_minimum_size = Vector2(300, 46)
	fo.item_selected.connect(func(i): P.set_setting("fps", choices[i]))
	fh.add_child(fo)
	vb.add_child(fh)
	var dh := HBoxContainer.new()
	dh.add_child(_lab("Difficoltà predefinita"))
	var dopt := OptionButton.new()
	var keys := ["easy", "normal", "hard"]
	for k in ["Facile", "Normale", "Difficile"]:
		dopt.add_item(k)
	dopt.select(maxi(0, keys.find(s.get("default_difficulty", "normal"))))
	dopt.custom_minimum_size = Vector2(220, 46)
	dopt.item_selected.connect(func(i): P.set_setting("default_difficulty", keys[i]))
	dh.add_child(dopt)
	vb.add_child(dh)
	vb.add_child(UIKit.label("Le impostazioni si salvano da sole. Il gioco funziona completamente offline.", 16, UIKit.MUTED))


func _lab(t: String) -> Label:
	var l := UIKit.label(t, 22, UIKit.TEXT)
	l.custom_minimum_size = Vector2(280, 0)
	return l


func _slider(t: String, v: float, lo: float, hi: float, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_child(_lab(t))
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = v
	s.custom_minimum_size = Vector2(300, 40)
	var val := UIKit.label("%.2f" % v, 20, UIKit.ACCENT)
	s.value_changed.connect(func(x):
		val.text = "%.2f" % x
		cb.call(x))
	h.add_child(s)
	h.add_child(val)
	return h
