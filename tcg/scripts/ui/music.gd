extends Node
## Autoload "Music": colonna sonora SEGNAPOSTO generata dal gioco (zero crediti, nessun file da scaricare).
## Art Bible §8: ibrida orchestrale + elettronica a prevalenza epica, musica per fase, temi di Fazione.
## Qui: pad di accordi (archi), arpeggio (elettronica), basso e percussioni sintetiche, un tema per Fazione.
## Anche le «voci» dei Leader sono segnaposto: un mormorio sintetico con il timbro del Leader + sottotitolo.
## Tutto sarà sostituito dalla musica e dal doppiaggio definitivi (inglese).

const RATE := 11025
const BARS := 8

## Temi: tonalità (radice in Hz), progressione (gradi), bpm, forma d'onda dell'arpeggio, percussioni.
const THEMES := {
	"menu": {"root": 110.0, "prog": [0, -4, 3, -2], "minor": true, "bpm": 76, "arp": "sine", "drums": false},
	"AS": {"root": 98.0, "prog": [0, 0, -2, -4], "minor": true, "bpm": 132, "arp": "saw", "drums": true},
	"DO": {"root": 87.31, "prog": [0, 5, -3, 7], "minor": false, "bpm": 104, "arp": "tri", "drums": true},
	"DE": {"root": 103.83, "prog": [0, 1, -2, 1], "minor": true, "bpm": 116, "arp": "sine", "drums": true},
}

## Colonna sonora vera (autore, 13/12/2026): Ethereal Dawn in tutti i menu, Thunderous Charge in tutte le battaglie,
## entrambe in loop. I temi sintetici restano solo come riserva se il file mancasse.
const TRACKS := {
	"menu": "res://assets/audio/music/ethereal_dawn.mp3",
	"battle": "res://assets/audio/music/thunderous_charge.mp3",
}

var _player: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _cache := {}
var _current := ""
var _pending := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_voice = AudioStreamPlayer.new()
	add_child(_voice)


func _enabled() -> bool:
	var p = get_node_or_null("/root/Profile")
	if p == null or p.pd == null:
		return true
	return bool(p.settings().get("audio", true)) and float(p.settings().get("music_volume", 0.6)) > 0.01


func _vol(key: String, def: float) -> float:
	var p = get_node_or_null("/root/Profile")
	var v := def
	if p != null and p.pd != null:
		v = float(p.settings().get(key, def)) * float(p.settings().get("master_volume", 0.8))
	return linear_to_db(maxf(v, 0.0001))


## Suona un tema ("menu", "AS", "DO", "DE"). Il brano si genera in un thread la prima volta.
func play(theme: String) -> void:
	if not THEMES.has(theme) or DisplayServer.get_name() == "headless":
		return
	_current = theme
	if not _enabled():
		_player.stop()
		return
	var track := _track(theme)
	if track != null:
		if _player.stream == track and _player.playing:
			return
		_player.stream = track
		_player.volume_db = _vol("music_volume", 0.6) - 4.0
		_player.pitch_scale = 1.0
		_player.play()
		return
	if _cache.has(theme):
		_start(theme)
	elif not _pending.has(theme):
		_pending[theme] = true
		WorkerThreadPool.add_task(func():
			var s := _compose(THEMES[theme])
			call_deferred("_ready_track", theme, s))


## I temi di Fazione (AS, DO, DE) sono le battaglie: tutte usano lo stesso brano.
func _track(theme: String) -> AudioStream:
	var key := "menu" if theme == "menu" else "battle"
	if _cache.has("file_" + key):
		return _cache["file_" + key]
	if not ResourceLoader.exists(TRACKS[key]):
		return null
	var st = load(TRACKS[key])
	if st is AudioStreamMP3:
		st.loop = true          # quando finisce ricomincia
	_cache["file_" + key] = st
	return st


func _ready_track(theme: String, s: AudioStreamWAV) -> void:
	_cache[theme] = s
	_pending.erase(theme)
	if _current == theme:
		_start(theme)


func _start(theme: String) -> void:
	if _player.stream == _cache[theme] and _player.playing:
		return
	_player.stream = _cache[theme]
	_player.volume_db = _vol("music_volume", 0.6) - 4.0
	_player.pitch_scale = 1.0
	_player.play()


func refresh_settings() -> void:
	if _player == null:
		return
	if not _enabled():
		_player.stop()
	elif _player.playing:
		_player.volume_db = _vol("music_volume", 0.6) - 4.0
	elif _current != "":
		play(_current)


func stop() -> void:
	_current = ""
	_player.stop()


## Musica dinamica: nei momenti decisivi (pochi Sigilli) il brano accelera un poco.
func intensity(high: bool) -> void:
	if _player.playing and not (_player.stream is AudioStreamMP3):   # il brano vero non si stona
		_player.pitch_scale = 1.06 if high else 1.0


func _wave(kind: String, ph: float) -> float:
	match kind:
		"saw":
			return fmod(ph, 1.0) * 2.0 - 1.0
		"tri":
			return absf(fmod(ph, 1.0) * 4.0 - 2.0) - 1.0
	return sin(ph * TAU)


func _compose(th: Dictionary) -> AudioStreamWAV:
	var bpm: float = th["bpm"]
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var total := int(bar * BARS * RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	var third := 3 if th["minor"] else 4
	var root: float = th["root"]
	var prog: Array = th["prog"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(root * 100)
	for i in total:
		var t := float(i) / RATE
		var b := int(t / bar)
		var deg: int = prog[b % prog.size()]
		var f0 := root * pow(2.0, deg / 12.0)
		var tb := fmod(t, bar)
		# pad (archi): triade lenta con vibrato
		var vib := 1.0 + 0.003 * sin(t * 5.0)
		var pad := 0.0
		for st in [0, third, 7, 12]:
			pad += sin(TAU * f0 * 2.0 * pow(2.0, st / 12.0) * vib * t)
		pad *= 0.06 * minf(1.0, tb * 2.0)
		# arpeggio (elettronica): sedicesimi sulla triade
		var step := int(t / (beat / 4.0))
		var arp_st: int = [0, third, 7, 12, 7, third][step % 6]
		var tn := fmod(t, beat / 4.0)
		var arp := _wave(th["arp"], f0 * 4.0 * pow(2.0, arp_st / 12.0) * t) * exp(-tn * 18.0) * 0.07
		# basso sulle crome
		var tq := fmod(t, beat / 2.0)
		var bass := sin(TAU * f0 * t) * exp(-tq * 6.0) * 0.16
		var s := pad + arp + bass
		if th["drums"]:
			var tbt := fmod(t, beat)
			s += sin(TAU * (55.0 + 90.0 * exp(-tbt * 30.0)) * tbt) * exp(-tbt * 12.0) * 0.28   # cassa
			var beat_i := int(t / beat) % 4
			if beat_i == 1 or beat_i == 3:
				s += (rng.randf() * 2.0 - 1.0) * exp(-tbt * 22.0) * 0.12   # rullante
			s += (rng.randf() * 2.0 - 1.0) * exp(-tq * 60.0) * 0.03         # charleston
		else:
			s += sin(TAU * f0 * 0.5 * t) * 0.05 * (0.5 + 0.5 * sin(t * 0.5))   # timpano lontano
		buf[i] = s
	# dissolvenza agli estremi per un loop pulito
	var fade := int(0.05 * RATE)
	for i in fade:
		buf[i] *= float(i) / fade
		buf[total - 1 - i] *= float(i) / fade
	var data := PackedByteArray()
	data.resize(total * 2)
	for i in total:
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = total
	return w


## Voce segnaposto del Leader: sillabe sintetiche col timbro del personaggio, durata in base alla battuta.
const VOICE := {"E0-L01": {"f": 120.0, "rate": 9.0, "kind": "saw"}, "E0-L02": {"f": 190.0, "rate": 6.0, "kind": "tri"},
	"E0-L03": {"f": 150.0, "rate": 5.0, "kind": "sine"}}


func speak(leader_id: String, text: String) -> void:
	var p = get_node_or_null("/root/Profile")
	if p != null and p.pd != null and not bool(p.settings().get("voices", true)):
		return
	if DisplayServer.get_name() == "headless" or not bool(p.settings().get("audio", true) if p != null else true):
		return
	var v: Dictionary = VOICE.get(leader_id, {"f": 150.0, "rate": 7.0, "kind": "sine"})
	var dur := clampf(text.length() * 0.045, 0.6, 2.6)
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = text.hash()
	var syl := 1.0 / float(v["rate"])
	var pitch := 1.0
	for i in n:
		var t := float(i) / RATE
		var si := int(t / syl)
		if fmod(t, syl) < 1.0 / RATE:
			pitch = 1.0 + rng.randf_range(-0.12, 0.12)
		var ts := fmod(t, syl)
		var env := sin(clampf(ts / syl, 0.0, 1.0) * PI) * (0.0 if si % 5 == 4 else 1.0)
		var f: float = float(v["f"]) * pitch * (1.0 - 0.15 * t / dur)
		var s := _wave(v["kind"], f * t) * 0.5 + sin(TAU * f * 2.7 * t) * 0.2 + sin(TAU * f * 4.1 * t) * 0.1   # formanti
		data.encode_s16(i * 2, int(clampf(s * env * 0.5, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	_voice.stream = w
	_voice.volume_db = _vol("sfx_volume", 0.8) - 2.0
	_voice.play()
