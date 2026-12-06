extends SceneTree

# IL SUONO FUORI DALLA BATTAGLIA (0.67): titolo, strada e scene hanno la musica del quartiere col dosaggio giusto,
# un dialogo aperto abbassa batteria e tema, la battaglia non viene toccata, le voci si spengono dalle Impostazioni.
var fails: int = 0


func _chk(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + what)


func _init() -> void:
	Settings.path = "user://settings_prova_suoni_citta.cfg"
	Settings.ensure_loaded()
	_run()


func _run() -> void:
	await process_frame
	for scr in ["menu", "area", "scene", "card", "ending"]:
		_chk(Sfx.MIX_SCHERMATA.has(scr) and (Sfx.MIX_SCHERMATA[scr] as Array).size() == Sfx.STEMS.size(), "dosaggio per " + scr)
	_chk(not Sfx.MIX_SCHERMATA.has("battle"), "la battaglia sceglie da sola la sua musica")
	for id in ["lance", "nox", "rio", "saul", "echo"]:
		_chk(Sfx.VOCI.has(id), "voce di " + id)
	Sfx.music_for("menu")
	for i in 5:
		await process_frame
	var s: Sfx = Sfx._me
	_chk(s != null and s._track == "quartiere" and s._music.playing, "il titolo ha la musica del quartiere")
	if s != null:
		_chk(float(s._want[1]) == 0.0 and float(s._want[3]) == 1.0, "titolo: senza batteria, col tema")
		var stream_before: AudioStream = s._music.stream
		Sfx.music_for("area")
		await process_frame
		_chk(s._music.stream == stream_before, "dal titolo alla strada la musica non riparte da capo")
		_chk(float(s._want[1]) > 0.5 and float(s._want[3]) == 0.0, "strada: batteria si', tema no")
		Sfx.music_talk(true)
		for i in 90:
			await process_frame
		_chk(float(s._vol[1]) < float(s._want[1]) * 0.7, "dialogo aperto: la batteria si abbassa (%.2f)" % float(s._vol[1]))
		Sfx.music_talk(false)
		Sfx.music_for("battle")
		_chk(s._track == "quartiere", "music_for(battle) non fa niente")
		Sfx.music_start("battaglia")
		await process_frame
		Sfx.music_talk(true)
		_chk(s._track == "battaglia", "la battaglia cambia musica")
		for i in 30:
			await process_frame
		_chk(float(s._vol[0]) > 0.9, "in battaglia un dialogo non abbassa la musica")
		Sfx.music_talk(false)
		Settings.voices = false
		var before: int = s._next
		Sfx.voice("rio")
		await process_frame
		_chk(s._next == before, "voci spente: nessun tic")
		Settings.voices = true
		Sfx.voice("")
		await process_frame
		_chk(s._next == before, "il narratore non ha tic")
		Sfx.voice("rio")
		await process_frame
		await process_frame
		_chk(s._next != before, "voci accese: Rio fa il suo tic")
	print("SUONI CITTA: " + ("OK" if fails == 0 else "%d FALLITI" % fails))
	quit(1 if fails > 0 else 0)
