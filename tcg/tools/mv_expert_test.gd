extends SceneTree
## CPU Esperta contro CPU normale, stesso mazzo per entrambe, posti alternati: godot --headless -s tools/mv_expert_test.gd -- 10
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	MVCards.load_all()
	var per := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 10
	var w := 0
	var n := 0
	var rows := []
	for dk in MVCards.decks:
		var dw := 0
		for i in per:
			var ex_first := i % 2 == 0
			var ex := MVAI.new()
			ex.expert = true
			var ais := [ex, MVAI.new()] if ex_first else [MVAI.new(), ex]
			var g := MVGame.new([dk["cards"], dk["cards"]], [dk["leader"], dk["leader"]], ais, 9000 + n)
			await g.play()
			if g.result.has("win") and int(g.result["win"]) == (0 if ex_first else 1):
				w += 1
				dw += 1
			n += 1
		rows.append("%s:%d%%" % [dk["id"], dw * 100 / per])
	print("MVEXPERT esperta vince %.1f%% su %d partite (specchio) %s" % [100.0 * w / n, n, " ".join(rows)])
	quit()
