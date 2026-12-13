extends SceneTree
## Closed Alpha M5: partita online vera tra due processi Godot attraverso il server ODISPEL (odispel-signaling).
## Uno fa l'host, l'altro entra con il codice; entrambi giocano da soli (risposte come quelle della UI).
## Alla fine ognuno stampa un'impronta dello stato: le due impronte devono coincidere (nessuna desincronizzazione).
## godot --headless -s tools/mv_online_test.gd -- host|client ws://127.0.0.1:19090 <file_codice> [mazzo] [drop]
## Con "lan" al posto dell'indirizzo prova la partita LAN: l'host fa da server, il client lo trova con l'annuncio UDP.

func _init() -> void:
	_run.call_deferred(OS.get_cmdline_user_args())

func _run(a: Array) -> void:
	await process_frame
	var role := String(a[0])
	var url := String(a[1])
	var code_file := String(a[2])
	var prof = root.get_node("Profile")
	prof.settings()["mv_server"] = url
	prof.pd.data["settings"]["fast_mode"] = true
	MVNet.get_session(self).display_name = "Test-" + role
	change_scene_to_file(UIKit.SCENES["mv_online"])
	var t0 := Time.get_ticks_msec()
	await create_timer(1.0).timeout
	var lobby = current_scene
	while not MVNet.session.is_open() and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	if a.size() > 3:
		for i in lobby.deck_choices.size():
			if lobby.deck_choices[i]["id"] == a[3]:
				lobby.deck_idx = i
	var lan := url == "lan"
	if lan and role == "host":
		lobby._host_lan()
		while MVNet.session.code == "" and Time.get_ticks_msec() - t0 < 15000:
			await process_frame
		var fl := FileAccess.open(code_file, FileAccess.WRITE)
		fl.store_string(MVNet.session.code)
		fl.close()
		while lobby.opp.is_empty() and Time.get_ticks_msec() - t0 < 30000:
			await process_frame
		if lobby.opp.is_empty():
			print("MVONLINE FAIL no opponent")
			quit(1)
			return
		await create_timer(0.5).timeout
		lobby._start()
	elif lan:
		while not FileAccess.file_exists(code_file) and Time.get_ticks_msec() - t0 < 20000:
			await process_frame
		var t1 := Time.get_ticks_msec()
		while lobby.lan_games.is_empty() and Time.get_ticks_msec() - t1 < 6000:
			await process_frame
		print("MVONLINE lan discovery=", not lobby.lan_games.is_empty(), " ", lobby.lan_games)
		if lobby.lan_games.is_empty():
			lobby._join_lan("127.0.0.1", "LAN")   # come chi scrive l'IP a mano
		else:
			lobby._join_lan(String(lobby.lan_games[0]["ip"]), String(lobby.lan_games[0]["code"]))
	elif role == "host":
		lobby._host(false)
		while MVNet.session.code == "" and Time.get_ticks_msec() - t0 < 15000:
			await process_frame
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(MVNet.session.code)
		f.close()
		while lobby.opp.is_empty() and Time.get_ticks_msec() - t0 < 30000:
			await process_frame
		if lobby.opp.is_empty():
			print("MVONLINE FAIL no opponent")
			quit(1)
			return
		MVNet.session.say("ciao dall'host")
		await create_timer(0.5).timeout
		lobby._start()
	elif role == "watch":
		# spettatore: entra a partita iniziata e non deve mai vedere una mano né il mazzo
		while not FileAccess.file_exists(code_file) and Time.get_ticks_msec() - t0 < 20000:
			await process_frame
		await create_timer(float(a[3]) if a.size() > 3 else 7.0).timeout
		lobby.code_edit.text = FileAccess.get_file_as_string(code_file).strip_edges()
		lobby._watch_code()
		while not (current_scene != null and current_scene.has_method("_pump")) and Time.get_ticks_msec() - t0 < 40000:
			await process_frame
		var bw = current_scene
		if not bw.has_method("_pump"):
			print("MVONLINE watch FAIL no battle")
			quit(1)
			return
		var seen_ok := true
		var snaps := 0
		var last_turn := -1
		while bw.g.result.is_empty() and not bw._net_dead and Time.get_ticks_msec() - t0 < 400000:
			await process_frame
			if bw.g.turn != last_turn:
				last_turn = bw.g.turn
				snaps += 1
			for pl in bw.g.players:
				if pl.hand_revealed_turn != bw.g.turn:
					for c in pl.hand:
						if String(c.card["id"]) != "HIDDEN":
							seen_ok = false
			if not bw.req.is_empty():
				seen_ok = false      # a chi guarda non arriva mai una domanda
		await create_timer(1.0).timeout
		var gw = bw.g
		print("MVONLINE watch spectator=%s hidden_ok=%s turns_seen=%d turn=%d result=%s seals=%d/%d" % [bw._spectator, seen_ok, snaps, gw.turn, str(gw.result), gw.players[0].leader.seals, gw.players[1].leader.seals])
		quit(0)
		return
	else:
		while not FileAccess.file_exists(code_file) and Time.get_ticks_msec() - t0 < 20000:
			await process_frame
		await create_timer(0.3).timeout
		lobby.code_edit.text = FileAccess.get_file_as_string(code_file).strip_edges()
		lobby._join_code()
	# aspetta la battaglia
	while not (current_scene != null and current_scene.has_method("_pump")) and Time.get_ticks_msec() - t0 < 40000:
		await process_frame
	var b = current_scene
	if not b.has_method("_pump"):
		print("MVONLINE FAIL no battle")
		quit(1)
		return
	var driver := MVAI.new("ADAPTIVE")
	var me: int = b.HUMAN
	var drop := a.size() > 4 and String(a[4]) == "drop"
	var dropped := false
	var cheat := a.size() > 4 and String(a[4]) == "cheat"
	var cheated := false
	var hidden_ok := true
	var resumed := [false]
	MVNet.session.resumed.connect(func(): resumed[0] = true)
	while b.g.result.is_empty() and not b._net_dead and Time.get_ticks_msec() - t0 < 400000:
		await process_frame
		if drop and not dropped and b.g.turn >= 4:
			# caduta simulata: la connessione si chiude senza "leave" (come un telefono che perde la rete)
			dropped = true
			print("MVONLINE drop at turn ", b.g.turn)
			MVNet.session.ws.close()
		var r: Dictionary = b.req
		if b.auth:
			# server autoritativo: la mano e il mazzo avversari non arrivano mai sul dispositivo
			var o: int = 1 - me
			if b.g.players[o].hand_revealed_turn != b.g.turn:
				for c in b.g.players[o].hand:
					if String(c.card["id"]) != "HIDDEN":
						hidden_ok = false
			for c in b.g.players[o].deck:
				if String(c.card["id"]) != "HIDDEN":
					hidden_ok = false
		if cheat and not cheated and b.auth and String(r.get("kind", "")) == "main" and not b.g.players[1 - me].hand.is_empty():
			# client truccato: prova a giocare una carta dalla mano dell'avversario
			cheated = true
			print("MVONLINE cheat: sending an illegal move")
			MVNet.session.game({"t": "ans", "rid": b._auth_rid, "v": {"type": "play", "card": {"C": "hand", "p": 1 - me, "k": 0}}})
			await create_timer(1.0).timeout
			continue
		if r.is_empty():
			continue
		var g = b.g
		match String(r["kind"]):
			"hand_pick": b._answer([] if String(r.get("key", "")) == "mulligan" else [r["options"][0]])
			"mulligan": b._answer(driver.want_mulligan(g, me))
			"dp": b._answer(driver.choose_dp(g, me))
			"main": b._answer(_main_choice(driver, g, me))
			"targets": b._answer(driver.choose_targets(g, me, r["key"], r["options"], r["n"]))
			"redirect": b._answer(driver.choose_redirect(g, me, g.combat, r["options"], r.get("forced", false)) if g.combat != null else driver.mirror_sigil(g, r["target"], r["options"]))
			"defend": b._answer(driver.defender_response(g, me, r["combat"], r["options"]))
			"order_top": b._answer(driver.order_top(g, me, r["cards"]))
			"bottom_top": b._answer(driver.bottom_top(g, me, r["card"]))
			"yes_no", "power": b._answer(true)
			"guard": b._answer(null)
			"counter_choice": b._answer("COUNTER")
	await create_timer(1.0).timeout
	var g2 = b.g
	var fp := "turn=%d result=%s seals=%d/%d hand=%d/%d field=%d/%d deck=%d/%d" % [g2.turn, str(g2.result), g2.players[0].leader.seals, g2.players[1].leader.seals,
		g2.players[0].hand.size(), g2.players[1].hand.size(), g2.players[0].field.size(), g2.players[1].field.size(), g2.players[0].deck.size(), g2.players[1].deck.size()]
	print("MVONLINE ", role, " seat=", me, " dead=", b._net_dead, " ", fp)
	if drop:
		print("MVONLINE resumed=", resumed[0])
	if b.auth:
		print("MVONLINE auth hidden_ok=", hidden_ok)
	quit(0 if not g2.result.is_empty() else 1)

func _main_choice(driver, g, p: int) -> Dictionary:
	if g.players[p].field.size() < 5:
		for inst in g.players[p].hand:
			if String(inst.card["type"]) == "CH" and g.can_play(p, inst):
				return {"type": "play", "card": inst}
	# ogni tanto un Equipaggiamento o una Tecnica senza bersagli, per provare anche quei messaggi
	for inst in g.players[p].hand:
		if String(inst.card["type"]) == "EQ" and g.can_play(p, inst) and not g.players[p].field.is_empty():
			return {"type": "equip", "card": inst, "unit": g.players[p].field[0]}
	var best: Array = driver.best_attack(g, p)
	if not best.is_empty():
		return {"type": "attack", "attacker": best[1], "target": best[2]}
	return {"type": "end"}
