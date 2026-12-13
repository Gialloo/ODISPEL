class_name MVReferee
extends Node
## Arbitro autoritativo di una partita online (Technical Architecture §7, Closed Alpha §4.2).
## Gira sul server, senza grafica: entra nella stanza come host, riceve i mazzi dei due giocatori,
## fa girare il motore delle regole (lo stesso MVGame del gioco) e manda a ciascuno solo il suo
## punto di vista (MVStateCodec). Le risposte dei giocatori sono controllate con le regole prima di
## essere applicate: un client modificato non può fare mosse illegali né vedere la mano avversaria.

signal finished

var net: MVNet
var code := ""
var public := false
var room_name := ""
var key := ""
var spectators: Array = []       # [{peer, seen}]: guardano la partita senza vedere nessuna mano (13/12/2026)
var players: Array = []          # [{peer, name, deck, seat}] in ordine di ingresso (il primo è chi ha creato)
var g: MVGame = null
var humans: Array = []
var reqs := [{}, {}]             # richiesta in attesa per posto
var rids := [0, 0]
var seen := [0, 0]
var _dirty := false
var _over := false


func _ready() -> void:
	net = MVNet.get_session(get_tree())
	net.display_name = "Arbitro"
	net.connected.connect(func(): net.host_referee(code, public, room_name, key))
	net.relay.connect(_on_relay)
	net.peer_left.connect(_on_left)
	net.peer_joined.connect(func(_id, _n): pass)
	net.disconnected.connect(func(_r): _quit("server lost"))
	net.room_closed.connect(func(_r): _quit("room closed"))
	net.open()
	# nessuno avvia la partita entro 10 minuti: l'arbitro si spegne e libera il posto sul server
	get_tree().create_timer(600.0).timeout.connect(func():
		if g == null:
			net.close()
			_quit("idle"))


func _quit(why: String) -> void:
	printerr("arbitro ", code, ": fine (", why, ")")
	finished.emit()


func _peer_of(m: Dictionary) -> String:
	return String(m.get("_from", ""))


func _player(peer: String) -> Dictionary:
	for p in players:
		if p["peer"] == peer:
			return p
	return {}


func _to(peer: String, payload: Dictionary) -> void:
	payload["proto"] = MVNet.PROTOCOL
	net.send({"type": "relay", "target_peer_id": peer, "payload": payload})


func _lobby() -> void:
	for p in players:
		var others: Array = players.filter(func(q): return q != p).map(func(q): return {"name": q["name"], "leader": q["deck"]["leader"]})
		_to(p["peer"], {"t": "lobby", "creator": p == players[0], "opp": others[0] if not others.is_empty() else {}})


func _on_relay(m: Dictionary) -> void:
	var peer := _peer_of(m)
	match String(m.get("t", "")):
		"deck":
			if g != null:
				return
			var d: Dictionary = m.get("deck", {})
			var err := MVGame.check_deck(d.get("cards", []))
			if MVCards.leader(String(d.get("leader", ""))).is_empty():
				err = "leader"
			var ver: Dictionary = m.get("ver", {})
			if String(ver.get("rules", "")) != MVGame.RULES_VERSION or String(ver.get("cards", "")) != String(MVCards.version):
				_to(peer, {"t": "reject", "why": "version"})
				return
			if err != "":
				_to(peer, {"t": "reject", "why": "deck: " + err})
				return
			var pl := _player(peer)
			if pl.is_empty():
				if players.size() >= 2:
					_to(peer, {"t": "reject", "why": "full"})
					return
				pl = {"peer": peer}
				players.append(pl)
			pl["name"] = String(m.get("name", "Guest")).left(24)
			pl["deck"] = {"name": String(d.get("name", "")), "leader": String(d["leader"]), "cards": (d["cards"] as Array).map(func(x): return String(x))}
			_lobby()
		"watch":
			if g == null or not _player(peer).is_empty() or spectators.size() >= 4:
				_to(peer, {"t": "reject", "why": "watch"})
				return
			var names := [players[0]["name"], players[1]["name"]]
			var leaders := [players[0]["deck"]["leader"], players[1]["deck"]["leader"]]
			_to(peer, {"t": "auth_start", "seat": 0, "spectator": true, "names": names, "leaders": leaders,
				"deck": {"name": "", "leader": leaders[0], "cards": []}})
			_to(peer, {"t": "snap", "s": MVStateCodec.snapshot(g, -1), "e": [], "full": true})
			spectators.append({"peer": peer, "seen": g.events.size()})
		"start_req":
			if g == null and players.size() == 2 and peer == players[0]["peer"]:
				_start()
		"ans":
			_on_answer(peer, m)
		"sync":
			# rientro dopo una caduta: stato completo e richiesta in attesa
			var pl2 := _player(peer)
			if g != null and not pl2.is_empty():
				var s: int = pl2["seat"]
				seen[s] = 0
				_to(peer, {"t": "snap", "s": MVStateCodec.snapshot(g, s), "e": [], "full": true})
				seen[s] = g.events.size()
				if not reqs[s].is_empty():
					_send_req(s)
		"resign":
			var pl3 := _player(peer)
			if g != null and not pl3.is_empty():
				_forfeit(1 - int(pl3["seat"]), "resign")


func _start() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var seed_value := rng.randi_range(1, 2000000000)   # seme scelto dal server: nessun giocatore lo conosce
	for i in 2:
		players[i]["seat"] = i
	humans = [MVHuman.new(), MVHuman.new()]
	g = MVGame.new([players[0]["deck"]["cards"], players[1]["deck"]["cards"]], [players[0]["deck"]["leader"], players[1]["deck"]["leader"]], humans, seed_value)
	for i in 2:
		humans[i].request.connect(_on_request.bind(i))
	g.changed.connect(func(): _dirty = true)
	net.mark_started(true)
	var names := [players[0]["name"], players[1]["name"]]
	var leaders := [players[0]["deck"]["leader"], players[1]["deck"]["leader"]]
	for i in 2:
		_to(players[i]["peer"], {"t": "auth_start", "seat": i, "names": names, "leaders": leaders, "deck": players[i]["deck"]})
	_run_game()


func _run_game() -> void:
	var r: Dictionary = await g.play()
	_flush()
	_over = true
	printerr("arbitro ", code, ": partita finita ", r, " al turno ", g.turn)
	await get_tree().create_timer(20.0).timeout
	net.close()
	_quit("game over")


func _process(_d: float) -> void:
	if _dirty:
		_flush()


func _flush() -> void:
	_dirty = false
	if g == null:
		return
	for i in 2:
		var evs := MVStateCodec.events(g, i, seen[i])
		seen[i] = g.events.size()
		_to(players[i]["peer"], {"t": "snap", "s": MVStateCodec.snapshot(g, i), "e": evs})
	if not spectators.is_empty():
		var pub := MVStateCodec.snapshot(g, -1)
		for sp in spectators:
			var evs2 := MVStateCodec.events(g, -1, int(sp["seen"]))
			sp["seen"] = g.events.size()
			_to(sp["peer"], {"t": "snap", "s": pub, "e": evs2})


func _on_request(r: Dictionary, p: int) -> void:
	reqs[p] = r
	rids[p] += 1
	_flush()            # prima lo stato, poi la domanda: le posizioni devono combaciare
	_send_req(p)


func _send_req(p: int) -> void:
	var d := MVStateCodec.encode_req(g, p, reqs[p])
	d["rid"] = rids[p]
	_to(players[p]["peer"], {"t": "req", "r": d})


func _on_answer(peer: String, m: Dictionary) -> void:
	var pl := _player(peer)
	if g == null or pl.is_empty():
		return
	var p: int = pl["seat"]
	var r: Dictionary = reqs[p]
	if r.is_empty() or int(m.get("rid", -1)) != rids[p]:
		return                   # risposta vecchia o doppia
	var v = MVNetCodec.deref(g, m.get("v"))
	if String(r.get("kind", "")) in ["defend", "redirect", "guard"]:
		v = MVNetCodec.canonical(v, r.get("options", []))
	elif String(r.get("kind", "")) == "order_top":
		v = MVNetCodec.canonical(v, r.get("cards", []))
	var err := MVNetCodec.validate(g, p, r, v)
	if err != "":
		printerr("arbitro ", code, ": mossa rifiutata da P", p, " (", err, ")")
		_to(peer, {"t": "bad", "why": err})
		_flush()
		_send_req(p)             # stessa domanda di nuovo: il client si riallinea
		return
	reqs[p] = {}
	humans[p].answer(v)


func _on_left(peer: String) -> void:
	var pl := _player(peer)
	if pl.is_empty():
		return
	if g == null:
		players.erase(pl)
		if players.is_empty():
			net.close()
			_quit("empty")      # chi aveva creato la stanza se n'è andato prima di iniziare
			return
		_lobby()
		return
	_forfeit(1 - int(pl["seat"]), "left")


func _forfeit(winner: int, why: String) -> void:
	if _over:
		return
	_over = true
	g.result = {"win": winner}
	for p in players:
		_to(p["peer"], {"t": "forfeit", "winner": winner, "why": why})
	await get_tree().create_timer(5.0).timeout
	net.close()
	_quit("forfeit")
