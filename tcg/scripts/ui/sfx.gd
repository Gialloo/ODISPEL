extends Node
## Autoload "Sfx": effetti sonori sintetizzati all'avvio (nessun file audio da scaricare).

const RATE := 22050

var _streams := {}
var _players: Array = []
var _next := 0


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_streams["click"] = _make([[880, 0.05]], 0.25, "square")
	_streams["hover"] = _make([[1320, 0.03]], 0.12, "sine")
	_streams["draw"] = _make([[600, 0.04], [900, 0.05]], 0.25, "sine")
	_streams["play"] = _make([[330, 0.06], [494, 0.06], [660, 0.1]], 0.35, "tri")
	_streams["summon"] = _make([[220, 0.08], [330, 0.08], [440, 0.08], [660, 0.18]], 0.4, "tri")
	_streams["attack"] = _noise(0.18, 0.5, 900.0)
	_streams["hit"] = _noise(0.25, 0.7, 300.0)
	_streams["block"] = _make([[180, 0.12]], 0.5, "square")
	_streams["reaction"] = _make([[988, 0.05], [1319, 0.05], [1760, 0.12]], 0.3, "sine")
	_streams["eliminate"] = _make([[440, 0.08], [330, 0.08], [220, 0.08], [110, 0.2]], 0.45, "saw")
	_streams["seal"] = _make([[150, 0.1], [100, 0.3]], 0.6, "saw")
	_streams["turn"] = _make([[523, 0.08], [784, 0.16]], 0.3, "sine")
	_streams["win"] = _make([[523, 0.12], [659, 0.12], [784, 0.12], [1047, 0.4]], 0.4, "tri")
	_streams["lose"] = _make([[392, 0.18], [330, 0.18], [262, 0.45]], 0.4, "tri")
	_streams["pack"] = _noise(0.35, 0.4, 2500.0)
	_streams["rare"] = _make([[784, 0.07], [988, 0.07], [1175, 0.07], [1568, 0.3]], 0.35, "sine")
	_streams["legend"] = _make([[523, 0.1], [784, 0.1], [1047, 0.1], [1319, 0.1], [1568, 0.5]], 0.4, "sine")
	_streams["coins"] = _make([[1568, 0.04], [2093, 0.08]], 0.25, "square")
	_streams["error"] = _make([[200, 0.08], [150, 0.12]], 0.3, "square")


func play(name: String, pitch: float = 1.0) -> void:
	if not _streams.has(name) or _players.is_empty():
		return
	var vol := 0.8
	var prof = get_node_or_null("/root/Profile")
	if prof != null and prof.pd != null:
		var settings: Dictionary = prof.settings()
		if not bool(settings.get("audio", true)):
			return
		vol = float(settings.get("sfx_volume", 0.8)) * float(settings.get("master_volume", 0.8))
	if vol <= 0.001:
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(maxf(vol, 0.0001))
	p.play()


func _wave(kind: String, ph: float) -> float:
	match kind:
		"square":
			return 1.0 if fmod(ph, 1.0) < 0.5 else -1.0
		"saw":
			return fmod(ph, 1.0) * 2.0 - 1.0
		"tri":
			return absf(fmod(ph, 1.0) * 4.0 - 2.0) - 1.0
	return sin(ph * TAU)


func _make(notes: Array, vol: float, kind: String) -> AudioStreamWAV:
	var data := PackedByteArray()
	for n in notes:
		var freq: float = n[0]
		var dur: float = n[1]
		var count := int(dur * RATE)
		for i in count:
			var t := float(i) / RATE
			var env := minf(1.0, t * 200.0) * (1.0 - float(i) / count) ** 1.5
			var v := _wave(kind, t * freq) * env * vol * 0.6
			var s := int(clampf(v, -1.0, 1.0) * 32767.0)
			data.append(s & 0xff)
			data.append((s >> 8) & 0xff)
	return _stream(data)


func _noise(dur: float, vol: float, cutoff: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var count := int(dur * RATE)
	var prev := 0.0
	var a := clampf(cutoff / RATE * TAU, 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cutoff)
	for i in count:
		var env := (1.0 - float(i) / count) ** 2.0
		prev += a * (rng.randf_range(-1.0, 1.0) - prev)
		var s := int(clampf(prev * env * vol * 1.5, -1.0, 1.0) * 32767.0)
		data.append(s & 0xff)
		data.append((s >> 8) & 0xff)
	return _stream(data)


func _stream(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
