extends SceneTree
## Schermata della lobby online (stanza creata, chat). xvfb-run -a godot --rendering-driver opengl3 -s tools/mv_online_shot.gd -- <url> <png>
func _init() -> void:
	_run.call_deferred(OS.get_cmdline_user_args())

func _run(a: Array) -> void:
	await process_frame
	Lang.apply("it")
	root.get_node("Profile").settings()["mv_server"] = a[0]
	change_scene_to_file(UIKit.SCENES["mv_online"])
	await create_timer(2.0).timeout
	current_scene._host(true)
	await create_timer(1.0).timeout
	MVNet.session.say("Ciao! Codice pronto, entra quando vuoi.")
	await create_timer(1.0).timeout
	root.get_viewport().get_texture().get_image().save_png(a[1])
	print("SHOT ", MVNet.session.code)
	quit()
