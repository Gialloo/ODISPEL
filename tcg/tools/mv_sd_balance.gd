extends SceneTree
## Special Deck DARK MOLA: partite IA contro IA (6 sfide dirette + contro i 9 Structure Deck E0), entrambe le posizioni.
## Misura vittorie, durata, abilità del Leader e token. È l'IA euristica: i numeri sono indicativi, non un bilanciamento.
## godot --headless -s tools/mv_sd_balance.gd -- 40

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	MVCards.load_all()
	var n := 40
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		n = int(args[0])
	var sd := ["SD01", "SD02", "SD03", "SD04"]
	var e0: Array = MVCards.decks.map(func(d): return String(d["id"]))
	var tot := {}
	for a in sd:
		tot[a] = {"w": 0, "g": 0, "turns": 0, "abil": 0, "tok": 0}
	print("SFIDE (%d partite per verso, seme fisso)" % n)
	for a in sd:
		for b in sd + e0:
			if a == b:
				continue
			var w := 0
			for i in n:
				var r := await _game(a, b, 1000 + i, tot)
				if r.get("win", -1) == 0:
					w += 1
			print("  %s contro %s: %d%% vittorie" % [a, b, roundi(100.0 * w / n)])
	for a in sd:
		var t: Dictionary = tot[a]
		print("%s: %d%% vittorie su %d partite, %.1f turni medi, %.1f abilità Leader e %.1f token a partita" % [a, roundi(100.0 * t["w"] / t["g"]), t["g"], float(t["turns"]) / t["g"], float(t["abil"]) / t["g"], float(t["tok"]) / t["g"]])
	quit()


func _game(a: String, b: String, seed_v: int, tot: Dictionary) -> Dictionary:
	var ka := MVCards.deck(a)
	var kb := MVCards.deck(b)
	var g := MVGame.new([ka["cards"], kb["cards"]], [ka["leader"], kb["leader"]], [MVAI.new(), MVAI.new()], seed_v)
	var r: Dictionary = await g.play()
	var t: Dictionary = tot[a]
	t["g"] += 1
	t["turns"] += g.turn
	t["abil"] += int(g.stats.get("leader_abilities", 0))   # conta entrambi i lati se anche b è SD: indicativo
	t["tok"] += int(g.stats.get("tokens", 0))
	if r.get("win", -1) == 0:
		t["w"] += 1
	return r
