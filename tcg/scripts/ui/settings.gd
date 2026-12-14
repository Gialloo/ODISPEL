extends Control
## Impostazioni: audio, volume, velocità animazioni, modalità rapida, risoluzione, difficoltà predefinita.

const RESOLUTIONS := ["1280x720", "1366x768", "1600x900", "1920x1080"]


var _row: Control

func _ready() -> void:
	var P = UIKit.profile()
	theme = UIKit.theme()
	UIKit.background(self, Color(0.45, 0.4, 0.9), true)
	UIKit.top_bar(self, "SETTINGS", func(): UIKit.go(get_tree(), "menu"))
	var s: Dictionary = P.settings()
	var vb := VBoxContainer.new()
	# le due colonne (660 + 300 px) centrate insieme: prima la colonna di destra usciva dallo schermo (segnalazione dell'autore, 11/12/2026)
	# le due colonne in una fila centrata che si adatta alla larghezza dello schermo:
	# prima la colonna di destra usciva dallo schermo su tablet e telefoni (segnalazione dell'autore, 11/12/2026)
	var compact := get_viewport_rect().size.x < 900.0
	if compact:
		var sc := ScrollContainer.new()
		sc.position = Vector2(12, 88)
		sc.size = Vector2(get_viewport_rect().size.x - 24, get_viewport_rect().size.y - 100)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(sc)
		_row = VBoxContainer.new()
		_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(_row)
	else:
		_row = HBoxContainer.new()
		_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
		_row.offset_top = 88
		_row.offset_left = 12
		_row.offset_right = -12
		(_row as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		add_child(_row)
	_row.add_theme_constant_override("separation", 14 if compact else 28)
	vb.add_theme_constant_override("separation", 14)
	_row.add_child(_panel(vb, tr("AUDIO AND SCREEN"), UIKit.ACCENT))
	var lh := _setting_row()
	lh.add_child(_lab("Lingua"))
	var lo := OptionButton.new()
	lo.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # i nomi delle lingue restano nella loro lingua
	for code in Lang.CODES:
		lo.add_item(Lang.NAMES[code])
	lo.select(maxi(0, Lang.CODES.find(TranslationServer.get_locale().substr(0, 2))))
	lo.custom_minimum_size = Vector2(minf(220.0, get_viewport_rect().size.x - 48.0), 46)
	lo.item_selected.connect(func(i):
		P.set_setting("language", Lang.CODES[i])
		get_tree().reload_current_scene())
	lh.add_child(lo)
	vb.add_child(lh)
	var audio := CheckButton.new()
	audio.text = "Audio"
	audio.button_pressed = s.get("audio", true)
	audio.add_theme_font_size_override("font_size", 22)
	audio.toggled.connect(func(v):
		P.set_setting("audio", v)
		_refresh_music())
	vb.add_child(audio)
	vb.add_child(_slider("Volume generale", float(s.get("master_volume", 0.8)), 0.0, 1.0, func(v):
		P.set_setting("master_volume", v)
		_refresh_music()))
	vb.add_child(_slider("Volume musica", float(s.get("music_volume", 0.6)), 0.0, 1.0, func(v):
		P.set_setting("music_volume", v)
		_refresh_music()))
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
	for opt in [["confirm_end_turn", "Avviso se finisci il turno con azioni ancora possibili"], ["vibration", "Vibrazione sul telefono"]]:
		var cbx := CheckButton.new()
		cbx.text = opt[1]
		cbx.button_pressed = s.get(opt[0], true)
		cbx.add_theme_font_size_override("font_size", 22)
		var key: String = opt[0]
		cbx.toggled.connect(func(v): P.set_setting(key, v))
		vb.add_child(cbx)
	var desktop := OS.get_name() in ["Windows", "Linux", "macOS"]
	if desktop:
		var rh := _setting_row()
		rh.add_child(_lab("Risoluzione"))
		var ro := OptionButton.new()
		for r in RESOLUTIONS:
			ro.add_item(r)
		ro.select(maxi(0, RESOLUTIONS.find(s.get("resolution", "1280x720"))))
		ro.custom_minimum_size = Vector2(minf(220.0, get_viewport_rect().size.x - 48.0), 46)
		ro.item_selected.connect(func(i): P.set_setting("resolution", RESOLUTIONS[i]))
		rh.add_child(ro)
		var fs := CheckButton.new()
		fs.text = "Schermo intero"
		fs.button_pressed = s.get("fullscreen", false)
		fs.add_theme_font_size_override("font_size", 20)
		fs.toggled.connect(func(v): P.set_setting("fullscreen", v))
		rh.add_child(fs)
		vb.add_child(rh)
	var fh := _setting_row()
	fh.add_child(_lab("FPS massimi"))
	var fo := OptionButton.new()
	var fps_names := {"auto": "Automatico", "schermo": "Come lo schermo (V-Sync)", "60": "60", "120": "120", "144": "144", "240": "240", "360": "360", "illimitati": "Illimitati"}
	var choices: Array = P.FPS_CHOICES
	for c in choices:
		fo.add_item(fps_names[c])
	fo.select(maxi(0, choices.find(String(s.get("fps", "auto")))))
	fo.custom_minimum_size = Vector2(minf(300.0, get_viewport_rect().size.x - 48.0), 46)
	fo.item_selected.connect(func(i): P.set_setting("fps", choices[i]))
	fh.add_child(fo)
	vb.add_child(fh)
	_mv_column(P, s)
	var dh := _setting_row()
	dh.add_child(_lab("Difficoltà predefinita"))
	var dopt := OptionButton.new()
	var keys := ["easy", "normal", "hard"]
	for k in ["Facile", "Normale", "Difficile"]:
		dopt.add_item(k)
	dopt.select(maxi(0, keys.find(s.get("default_difficulty", "normal"))))
	dopt.custom_minimum_size = Vector2(minf(220.0, get_viewport_rect().size.x - 48.0), 46)
	dopt.item_selected.connect(func(i): P.set_setting("default_difficulty", keys[i]))
	dh.add_child(dopt)
	vb.add_child(dh)
	vb.add_child(UIKit.label("Le impostazioni si salvano da sole. Il gioco funziona completamente offline.", 16, UIKit.MUTED))


## Pannello a strati con intestazione sfumata che racchiude una colonna di impostazioni.
func _panel(content: VBoxContainer, title: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.premium_surface(Color("090F18", 0.98), col, 14, true))
	content.add_child(UIKit.section_title(title, col, 18))
	content.move_child(content.get_child(content.get_child_count() - 1), 0)
	p.add_child(content)
	return p


func _setting_row() -> Control:
	var row: Control = VBoxContainer.new() if get_viewport_rect().size.x < 900.0 else HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	return row


func _lab(t: String) -> Label:
	var l := UIKit.label(t, 18 if get_viewport_rect().size.x < 900.0 else 22, UIKit.TEXT)
	l.custom_minimum_size = Vector2(minf(280.0, get_viewport_rect().size.x - 48.0), 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _slider(t: String, v: float, lo: float, hi: float, cb: Callable) -> Control:
	var compact := get_viewport_rect().size.x < 900.0
	var h: Control = VBoxContainer.new() if compact else HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.add_child(_lab(t))
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = v
	s.custom_minimum_size = Vector2(maxf(120.0, get_viewport_rect().size.x - 112.0) if compact else 300.0, 40)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val := UIKit.label("%.2f" % v, 18, UIKit.ACCENT)
	val.custom_minimum_size.x = 48
	s.value_changed.connect(func(x):
		val.text = "%.2f" % x
		cb.call(x))
	controls.add_child(s)
	controls.add_child(val)
	h.add_child(controls)
	return h


## Multiverse (Art Bible §4 e §6): livello degli effetti, testo più grande, modalità daltonici.
func _mv_column(P, s: Dictionary) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.custom_minimum_size = Vector2(minf(300.0, get_viewport_rect().size.x - 48.0), 0)
	_row.add_child(_panel(col, tr("GAME AND ACCESSIBILITY"), UIKit.GOLD))
	col.add_child(_lab("Effetti di battaglia"))
	var ao := OptionButton.new()
	var akeys := ["full", "balanced", "competitive"]
	for n in ["Completa", "Bilanciata", "Competitiva"]:
		ao.add_item(n)
	ao.select(maxi(0, akeys.find(String(s.get("mv_anim", "full")))))
	ao.custom_minimum_size = Vector2(minf(260.0, get_viewport_rect().size.x - 48.0), 46)
	ao.item_selected.connect(func(i): P.set_setting("mv_anim", akeys[i]))
	col.add_child(ao)
	col.add_child(_lab("Dimensione del testo"))
	var to := OptionButton.new()
	var tvals := [1.0, 1.15, 1.3]
	for n in ["Normale", "Grande", "Molto grande"]:
		to.add_item(n)
	to.select(maxi(0, tvals.find(float(s.get("text_scale", 1.0)))))
	to.custom_minimum_size = Vector2(minf(260.0, get_viewport_rect().size.x - 48.0), 46)
	to.item_selected.connect(func(i):
		P.set_setting("text_scale", tvals[i])
		get_tree().reload_current_scene())
	col.add_child(to)
	var cbb := CheckButton.new()
	cbb.text = "Modalità daltonici"
	cbb.button_pressed = s.get("colorblind", false)
	cbb.add_theme_font_size_override("font_size", 20)
	cbb.toggled.connect(func(v):
		P.set_setting("colorblind", v)
		MVCardView.apply_palette())
	col.add_child(cbb)
	var ct := CheckButton.new()   # 14/12/2026: la nuova disposizione «arena» è quella di partenza; la vecchia resta qui
	ct.text = "Tavolo classico (disposizione precedente)"
	ct.button_pressed = s.get("classic_table", false)
	ct.add_theme_font_size_override("font_size", 20)
	ct.toggled.connect(func(v): P.set_setting("classic_table", v))
	col.add_child(ct)
	var vo := CheckButton.new()
	vo.text = "Voci dei Champion"
	vo.button_pressed = s.get("voices", true)
	vo.add_theme_font_size_override("font_size", 20)
	vo.toggled.connect(func(v): P.set_setting("voices", v))
	col.add_child(vo)
	var note := UIKit.label("Gli effetti non cambiano mai regole, tempi o risultati.", 14, UIKit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(minf(260.0, get_viewport_rect().size.x - 48.0), 0)
	col.add_child(note)
	# server online (Closed Alpha): vuoto = server ODISPEL predefinito; per le prove in locale ws://IP:9080
	col.add_child(_lab("Server online"))
	var srv := LineEdit.new()
	srv.placeholder_text = MVNet.DEFAULT_URL
	srv.text = String(UIKit.profile().settings().get("mv_server", ""))
	srv.custom_minimum_size = Vector2(minf(260.0, get_viewport_rect().size.x - 48.0), 40)
	srv.text_changed.connect(_set_server)
	col.add_child(srv)
	MVCards.load_all()
	var ver := MVNetCodec.versions()
	var vl := UIKit.label("Versione %s · regole %s · protocollo %s\nCarte %s" % [ver["client"], ver["rules"], ver["proto"], ver["cards"]], 13, UIKit.MUTED)
	vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vl.custom_minimum_size = Vector2(minf(300.0, get_viewport_rect().size.x - 48.0), 0)
	col.add_child(vl)


func _set_server(t: String) -> void:
	UIKit.profile().settings()["mv_server"] = t.strip_edges()
	UIKit.profile().pd.save()


## La musica è un autoload: si raggiunge dal nodo, così lo script compila anche senza autoload (prove senza testa).
func _refresh_music() -> void:
	var m := get_node_or_null("/root/Music")
	if m != null and m.has_method("refresh_settings"):
		m.refresh_settings()
