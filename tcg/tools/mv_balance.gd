extends SceneTree
## Analisi del bilanciamento (non cambia le carte): chi inizia, archetipo contro archetipo, durata, e per ogni carta
## quante volte viene giocata e con che percentuale di vittoria per chi la gioca.
## Opzionale: "mod=E0-xxx:atk:+1,E0-yyy:cost:-1" prova modifiche solo in memoria.
## godot --headless -s tools/mv_balance.gd -- [partite_per_coppia] [mod=...]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 else 10
	MVCards.load_all()
	for a in args:
		if String(a).begins_with("mod="):
			for m in String(a).substr(4).split(","):
				var p := m.split(":")
				var c: Dictionary = MVCards.cards[p[0]] if MVCards.cards.has(p[0]) else MVCards.leaders[p[0]]
				if p[1] == "kw":       # kw:-COUNTER toglie, kw:+COUNTER aggiunge
					var kws: Array = (c.get("keywords", []) as Array).duplicate()
					var k := String(p[2]).substr(1)
					if String(p[2]).begins_with("-"): kws.erase(k)
					else: kws.append(k)
					c["keywords"] = kws
				else:
					c[p[1]] = int(c[p[1]]) + int(p[2])
	var ids: Array = []
	for d in MVCards.decks:
		ids.append(d["id"])
	var first_w := 0
	var n := 0
	var turns := 0
	var arch := {}
	var cardstat := {}      # id -> [giocate, vittorie di chi la gioca]
	var seed := 1
	var pair := {}          # "X|Y" -> [vittorie di X, partite]
	var res := {}
	for i in ids:
		res[i] = [0, 0]
	for x in ids:
		for y in ids:
			for k in games:
				var dx := MVCards.deck(x)
				var dy := MVCards.deck(y)
				var g := MVGame.new([dx["cards"], dy["cards"]], [dx["leader"], dy["leader"]], [MVAI.new(), MVAI.new()], seed)
				seed += 1
				g.play()
				if not g.result.has("win"):
					continue
				var w: int = g.result["win"]
				n += 1
				turns += g.turn
				for kk2 in ["%s|%s" % [x, y], "%s|%s" % [y, x]]:
					if not pair.has(kk2): pair[kk2] = [0, 0]
				pair["%s|%s" % [x, y]][1] += 1
				pair["%s|%s" % [y, x]][1] += 1
				pair["%s|%s" % [[x, y][w], [x, y][1 - w]]][0] += 1
				res[[x, y][w]][0] += 1
				res[[x, y][1 - w]][1] += 1
				if w == g.first:
					first_w += 1
				var key := "%s-%s" % [String(x)[0], String(y)[0]]
				if not arch.has(key): arch[key] = [0, 0]
				arch[key][0] += 1 if w == 0 else 0
				arch[key][1] += 1
				var seen := {}
				for e in g.events:
					if e.get("t") in ["play", "equip", "technique", "reaction"]:
						var cid := String(e["card"].card["id"])
						var sk := "%d:%s" % [e["p"], cid]
						if seen.has(sk): continue
						seen[sk] = true
						if not cardstat.has(cid): cardstat[cid] = [0, 0]
						cardstat[cid][0] += 1
						if int(e["p"]) == w: cardstat[cid][1] += 1
	print("MVBAL games=%d avg_turns=%.1f primo_giocatore_vince=%.1f%%" % [n, float(turns) / n, 100.0 * first_w / n])
	for i in ids:
		print("%s win%% %.1f" % [i, 100.0 * res[i][0] / maxi(1, res[i][0] + res[i][1])])
	for kk in arch:
		print("ARCH %s %.1f%% (%d)" % [kk, 100.0 * arch[kk][0] / arch[kk][1], arch[kk][1]])
	for x in ids:
		var line := "PAIR %s" % x
		for y in ids:
			var v = pair.get("%s|%s" % [x, y], [0, 0])
			line += " %s:%.0f" % [y, 100.0 * v[0] / maxi(1, v[1])]
		print(line)
	var rows: Array = []
	for cid in cardstat:
		rows.append([cid, cardstat[cid][0], 100.0 * cardstat[cid][1] / cardstat[cid][0]])
	rows.sort_custom(func(a, b): return a[2] > b[2])
	for r in rows:
		print("CARD %s %s giocata=%d win%%=%.1f" % [r[0], String(MVCards.card(r[0]).get("name", "")), r[1], r[2]])
	quit(0)
