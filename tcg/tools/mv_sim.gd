extends SceneTree
## Multiverse TCG GDScript engine: headless tournament (parity check with tcg/multiverse/sim.py).
## godot --headless -s tools/mv_sim.gd -- [games_per_pair] [econ]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 else 4
	var econ := String(args[1]) if args.size() > 1 else "ADAPTIVE"
	MVCards.load_all()
	var ids: Array = []
	for d in MVCards.decks:
		ids.append(d["id"])
		var err := MVGame.check_deck(d["cards"])
		if err != "":
			print("DECK ERROR ", d["id"], " ", err)
	var res := {}
	for i in ids:
		res[i] = [0, 0, 0, 0]
	var seed := 1
	var turns := 0
	var n := 0
	var t0 := Time.get_ticks_msec()
	for x in ids:
		for y in ids:
			for k in games:
				var dx := MVCards.deck(x)
				var dy := MVCards.deck(y)
				var g := MVGame.new([dx["cards"], dy["cards"]], [dx["leader"], dy["leader"]], [MVAI.new(econ), MVAI.new(econ)], seed)
				seed += 1
				g.play()
				if g.phase != "over":
					print("ERROR: game did not finish synchronously")
					quit(1)
					return
				n += 1
				turns += g.turn
				var r := g.result
				if r.has("win"):
					var w: int = r["win"]
					res[[x, y][w]][0] += 1
					res[[x, y][1 - w]][1] += 1
				elif r.has("draw"):
					res[x][2] += 1
					res[y][2] += 1
				else:
					res[x][3] += 1
					res[y][3] += 1
	print("MVSIM games=%d avg_turns=%.1f time=%dms" % [n, float(turns) / n, Time.get_ticks_msec() - t0])
	for i in ids:
		var w: int = res[i][0]
		var l: int = res[i][1]
		print("%s W%d L%d D%d T%d win%% %.1f" % [i, w, l, res[i][2], res[i][3], 100.0 * w / maxi(1, w + l)])
	quit(0)
