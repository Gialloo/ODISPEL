extends Node
## Autoload "Profile": il profilo del giocatore, caricato all'avvio e salvato in user://.

var pd: ProfileData
var match_config = null   # {deck, difficulty, opponent} per la prossima partita
var last_pack: Array = []   # carte dell'ultimo pacchetto aperto


func _ready() -> void:
	pd = ProfileData.new()
	pd.load_or_create()
	apply_settings()


func settings() -> Dictionary:
	return pd.data["settings"]


func set_setting(key: String, value) -> void:
	pd.data["settings"][key] = value
	pd.save()
	apply_settings()


func anim_speed() -> float:
	var s := settings()
	return 3.0 if s.get("fast_mode", false) else float(s.get("anim_speed", 1.0))


func apply_settings() -> void:
	var s := settings()
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, not s.get("audio", true))
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, float(s.get("master_volume", 0.8)))))
	if OS.get_name() in ["Windows", "Linux", "macOS"] and not OS.has_feature("headless") and DisplayServer.get_name() != "headless":
		if s.get("fullscreen", false):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var res := String(s.get("resolution", "1280x720")).split("x")
			if res.size() == 2:
				DisplayServer.window_set_size(Vector2i(int(res[0]), int(res[1])))
