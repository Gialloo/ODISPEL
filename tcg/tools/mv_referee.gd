extends SceneTree
## Avvio dell'arbitro autoritativo (lo lancia il server odispel-signaling, uno per partita):
## godot --headless [--main-pack mvtcg.pck | --path tcg] -s res://tools/mv_referee.gd -- <url> <codice> <public|private> <nome>
## La chiave per entrare come arbitro arriva nella variabile d'ambiente MVTCG_REFEREE_KEY.

func _init() -> void:
	_run.call_deferred(OS.get_cmdline_user_args())


func _run(a: Array) -> void:
	await process_frame
	if a.size() < 2:
		printerr("uso: -- <url> <codice> [public|private] [nome]")
		quit(2)
		return
	MVCards.load_all()
	var prof = root.get_node_or_null("Profile")
	if prof != null:
		prof.settings()["mv_server"] = String(a[0])
	var r := MVReferee.new()
	r.code = String(a[1])
	r.public = a.size() > 2 and String(a[2]) == "public"
	r.room_name = String(a[3]) if a.size() > 3 else "Multiverse TCG"
	r.key = OS.get_environment("MVTCG_REFEREE_KEY")
	r.finished.connect(func(): quit(0))
	root.add_child(r)
	# limite di sicurezza: nessun arbitro resta acceso più di 3 ore
	create_timer(3 * 3600).timeout.connect(func(): quit(0))
