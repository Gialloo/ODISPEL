extends SceneTree
## Strumento interno (HANDOVER 03 §16 «test delle animazioni», HANDOVER 11 fase D): sul campo 2.5D due carte vere
## e la sequenza visiva del combattimento: mirino sul bersaglio, impatto, contrattacco COUNTER e SPIKES.
## Fotografa i momenti chiave in una striscia. Solo grafica: nessuna regola viene eseguita qui.
## xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/mv_vfx_test.gd -- <cartella>

var out := "/tmp/mv_vfx"


func _init() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	# velocità normale e effetti «Completa» per questa prova (non si salva nel profilo)
	root.get_node("Profile").pd.data["settings"]["fast_mode"] = false
	root.get_node("Profile").pd.data["settings"]["anim_speed"] = 1.0
	root.get_node("Profile").pd.data["settings"]["mv_anim"] = "full"
	MVCards.load_all()
	var c := Control.new()
	c.theme = MVTheme.battle_theme()
	root.add_child(c)
	c.size = Vector2(1280, 720)
	var bf := MVBattlefield.new()
	bf.top_faction = "DE"
	bf.bottom_faction = "AS"
	c.add_child(bf)
	await process_frame
	bf.frame(Rect2(220, 150, 850, 420), 360)
	var tv := TableView.new()
	tv.style = "mv"
	c.add_child(tv)
	tv.configure(Rect2(220, 150, 850, 420), 360, MVTheme.faction("DE"), MVTheme.faction("AS"))
	var fx := Control.new()
	fx.size = c.size
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# attaccante (in basso) e difensore con COUNTER o SPIKES (in alto)
	var att: Dictionary = MVCards.card("E0-003")
	var def_c: Dictionary = {}
	var def_s: Dictionary = {}
	for id in MVCards.cards:
		var cc: Dictionary = MVCards.cards[id]
		if def_c.is_empty() and "COUNTER" in cc.get("keywords", []):
			def_c = cc
		if def_s.is_empty() and "SPIKES" in cc.get("keywords", []):
			def_s = cc
	var sz := Vector2(128, 179)
	var va := MVCardView.new().setup_card(att, sz)
	va.position = Vector2(576, 380)
	c.add_child(va)
	var vd := MVCardView.new().setup_card(def_c, sz)
	vd.position = Vector2(576, 165)
	c.add_child(vd)
	c.add_child(fx)
	for i in 10:
		await process_frame
	_shot("00_inizio")
	var ra := Rect2(va.position, sz)
	var rd := Rect2(vd.position, sz)
	# 1. dichiarazione: mirino
	MVFx.target_lock(fx, rd, 0.0)
	await create_timer(0.16).timeout
	_shot("01_mirino")
	# 2. impatto (stesso effetto della battaglia: tipo «physical» per un Personaggio d'assalto)
	MVFx.impact(fx, rd.get_center(), MVFx.impact_kind(att, false), MVTheme.faction("AS"), 0.0)
	await create_timer(0.12).timeout
	_shot("02_impatto")
	await create_timer(0.5).timeout
	# 3. COUNTER: il difensore risponde con l'ATK
	MVFx.strike_back(fx, rd, ra, "COUNTER", int(def_c.get("atk", 0)), 0.0)
	await create_timer(0.3).timeout
	_shot("03_counter_sigillo")
	await create_timer(0.3).timeout
	_shot("04_counter_colpo")
	await create_timer(0.8).timeout
	# 4. SPIKES: cambia il difensore
	vd.queue_free()
	var vs := MVCardView.new().setup_card(def_s, sz)
	vs.position = rd.position
	c.add_child(vs)
	c.move_child(fx, -1)
	await create_timer(0.1).timeout
	MVFx.strike_back(fx, rd, ra, "SPIKES", int(def_s.get("def", 0)), 0.0)
	await create_timer(0.3).timeout
	_shot("05_spikes_sigillo")
	await create_timer(0.3).timeout
	_shot("06_spikes_colpo")
	print("VFX ", out)
	quit()
