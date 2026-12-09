extends SceneTree
## Simula partite IA contro IA tra i tre mazzi iniziali.
## godot --headless --path . -s tools/simulate.gd -- [partite_per_coppia] [difficolta]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 100
	var diff := args[1] if args.size() > 1 else "normal"
	CardDB.load_all()
	var ids := ["starter_razor", "starter_varen", "starter_nyx"]
	var wins := {}
	var games := {}
	var tot := {"turns": 0, "actions": 0, "blocks": 0, "reactions": 0, "intercepts": 0, "deck_out": 0, "timeout": 0, "draws": 0, "games": 0}
	var t0 := Time.get_ticks_msec()
	var seed_v := 1000
	var matchups: Array = []
	for i in ids.size():
		for j in ids.size():
			if i == j:
				continue
			var mw := 0
			var d0 := DeckValidator.starter_deck(ids[i])
			var d1 := DeckValidator.starter_deck(ids[j])
			for g in n:
				seed_v += 1
				var eng := GameManager.new_match(d0["leader"], DeckValidator.to_list(d0), d1["leader"], DeckValidator.to_list(d1), seed_v, g % 2)
				var r := GameManager.simulate(eng, AIPlayer.new(0, diff, seed_v * 3), AIPlayer.new(1, diff, seed_v * 7))
				var l0: String = d0["leader"]
				var l1: String = d1["leader"]
				games[l0] = int(games.get(l0, 0)) + 1
				games[l1] = int(games.get(l1, 0)) + 1
				if r["winner"] == 0:
					mw += 1
					wins[l0] = int(wins.get(l0, 0)) + 1
				elif r["winner"] == 1:
					wins[l1] = int(wins.get(l1, 0)) + 1
				elif r["winner"] == 2:
					tot["draws"] += 1
				tot["games"] += 1
				tot["turns"] += r["turns"]
				tot["actions"] += r["actions"]
				for k in ["blocks", "reactions", "intercepts"]:
					tot[k] += r["stats0"][k] + r["stats1"][k]
				if r["deck_out"]:
					tot["deck_out"] += 1
				if r["timeout"]:
					tot["timeout"] += 1
			matchups.append("  %s contro %s: %d/%d" % [d0["leader"], d1["leader"], mw, n])
	var g_n := float(tot["games"])
	print("SIMULAZIONE difficolta=%s partite=%d tempo=%dms" % [diff, tot["games"], Time.get_ticks_msec() - t0])
	for l in ["razor", "varen", "nyx"]:
		print("  %s: vittorie %d / %d (%.1f%%)" % [l, wins.get(l, 0), games.get(l, 0), 100.0 * wins.get(l, 0) / maxf(1, games.get(l, 0))])
	for m in matchups:
		print(m)
	print("  turni medi %.1f | azioni medie %.1f" % [tot["turns"] / g_n, tot["actions"] / g_n])
	print("  per partita: Block %.2f | Reazioni %.2f | Intercettazioni %.2f" % [tot["blocks"] / g_n, tot["reactions"] / g_n, tot["intercepts"] / g_n])
	print("  finite per mazzo esaurito %d | pareggi %d | interrotte %d" % [tot["deck_out"], tot["draws"], tot["timeout"]])
	quit()
