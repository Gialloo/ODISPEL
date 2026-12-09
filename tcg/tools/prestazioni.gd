extends SceneTree
## Misura gli FPS senza limiti (V-Sync spento) in una schermata.
## xvfb-run -a godot --rendering-driver opengl3 -s tools/prestazioni.gd -- <schermata> [secondi]
## Nota: in un container il disegno è software (llvmpipe), quindi i numeri servono a confrontare versioni, non sono gli FPS di un PC vero.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var key: String = a[0] if a.size() > 0 else "battle"
	var secs := float(a[1]) if a.size() > 1 else 4.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if key == "battle":
		root.get_node("Profile").match_config = {"deck": DeckValidator.starter_deck("starter_razor"), "difficulty": "normal", "opponent": DeckValidator.starter_deck("starter_nyx")}
	change_scene_to_file(UIKit.SCENES[key])
	await create_timer(1.5).timeout
	var frames := 0
	var t0 := Time.get_ticks_usec()
	var proc := 0.0
	while Time.get_ticks_usec() - t0 < int(secs * 1e6):
		await process_frame
		frames += 1
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
	var dt := (Time.get_ticks_usec() - t0) / 1e6
	print("PRESTAZIONI %s: %.0f FPS medi, CPU script %.2f ms/frame, draw call %d, oggetti %d" % [key, frames / dt, proc / frames * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_COUNT)])
	quit()
