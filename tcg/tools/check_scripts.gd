extends SceneTree
## Compila tutti gli script del progetto e segnala gli errori. godot --headless --path . -s tools/check_scripts.gd

func _init() -> void:
	var bad := 0
	for dir in ["res://scripts", "res://tests", "res://tools"]:
		bad += _scan(dir)
	print("CONTROLLO SCRIPT: %d con errori" % bad)
	quit(1 if bad > 0 else 0)

func _scan(dir: String) -> int:
	var bad := 0
	var da := DirAccess.open(dir)
	if da == null:
		return 0
	for f in da.get_files():
		if f.ends_with(".gd"):
			var s = load(dir + "/" + f)
			if s == null or not s.can_instantiate():
				print("  ERRORE: ", dir + "/" + f)
				bad += 1
	for sub in da.get_directories():
		bad += _scan(dir + "/" + sub)
	return bad
