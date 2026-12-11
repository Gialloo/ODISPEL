class_name MVLanServer
extends Node
## Partita in rete locale (LAN/Wi-Fi) senza internet e senza un PC con Node:
## il telefono o il PC che crea la partita fa da piccolo server, con lo stesso
## protocollo del server online (odispel-signaling), quindi MVNet, la lobby e la
## battaglia funzionano uguali. Gli altri dispositivi lo trovano da soli grazie a un
## annuncio UDP in broadcast, oppure scrivendo l'indirizzo IP mostrato dall'host.
## Decisione tecnica (Closed Alpha M4): un solo motore di regole e un solo protocollo
## per online e LAN; qui c'è solo il trasporto.

const PORT := 9089           # WebSocket della partita
const BEACON_PORT := 9088    # annunci UDP "c'è una partita qui"
const PROTOCOL := "odispel-2"
const GRACE_MS := 120000     # come il server online (Q5): 2 minuti per rientrare

static var instance: MVLanServer = null

var tcp := TCPServer.new()
var udp := PacketPeerUDP.new()
var peers: Array = []        # [{ws, id, name, role, token, away, away_until}]
var room_code := ""
var room_name := ""
var started := false
var _beacon_t := 0.0
var _n := 0


## Avvia (o riusa) il server LAN, appeso alla radice: sopravvive ai cambi di scena.
static func start(tree: SceneTree, name_: String) -> MVLanServer:
	if instance != null and is_instance_valid(instance):
		instance.room_name = name_
		return instance
	var s := MVLanServer.new()
	s.name = "MVLanServer"
	s.room_name = name_
	if s.tcp.listen(PORT, "*") != OK:
		s.free()
		return null
	s.udp.set_broadcast_enabled(true)
	tree.root.add_child(s)
	instance = s
	return s


static func stop() -> void:
	if instance != null and is_instance_valid(instance):
		instance.queue_free()
	instance = null


static func running() -> bool:
	return instance != null and is_instance_valid(instance)


## Indirizzi IPv4 di rete locale di questo dispositivo (da mostrare a chi entra a mano).
static func local_ips() -> Array:
	var out: Array = []
	for ip in IP.get_local_addresses():
		var s := String(ip)
		if s.count(".") == 3 and not s.begins_with("127.") and not s.begins_with("169.254."):
			out.append(s)
	return out


func _exit_tree() -> void:
	for p in peers:
		(p["ws"] as WebSocketPeer).close()
	tcp.stop()
	udp.close()
	if instance == self:
		instance = null


func _process(delta: float) -> void:
	while tcp.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.accept_stream(tcp.take_connection())
		_n += 1
		peers.append({"ws": ws, "id": "lan-%d-%d" % [_n, randi() % 100000], "name": "", "role": "", "token": "", "away": false, "open": false})
	var now := Time.get_ticks_msec()
	for p in peers.duplicate():
		if not peers.has(p):
			continue   # già sostituito da un rientro
		var ws: WebSocketPeer = p["ws"]
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN and not p["open"]:
			p["open"] = true
			_send(p, {"type": "connected", "peer_id": p["id"], "protocol": PROTOCOL})
		while ws.get_available_packet_count() > 0:
			var m = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if m is Dictionary:
				_handle(p, m)
				if not peers.has(p):
					break
			else:
				_send(p, {"type": "error", "code": "invalid_json"})
		if not peers.has(p):
			continue
		if st == WebSocketPeer.STATE_CLOSED and not p["away"]:
			_drop(p)
		if p["away"] and now >= int(p["away_until"]):
			p["away"] = false
			_leave(p)
	# annuncio in broadcast finché la stanza aspetta un avversario
	_beacon_t -= delta
	if _beacon_t <= 0.0 and room_code != "" and not started:
		_beacon_t = 1.0
		var b := JSON.stringify({"g": MVNet.GAME, "code": room_code, "name": room_name, "port": PORT}).to_utf8_buffer()
		udp.set_dest_address("255.255.255.255", BEACON_PORT)
		udp.put_packet(b)


func _send(p: Dictionary, m: Dictionary) -> void:
	var ws: WebSocketPeer = p["ws"]
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(m))


func _members() -> Array:
	return peers.filter(func(q): return q["role"] != "")


func _host() -> Dictionary:
	for q in peers:
		if q["role"] == "host":
			return q
	return {}


func _new_code() -> String:
	const A := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
	var c := ""
	for i in 6:
		c += A[randi() % A.length()]
	return c


func _handle(p: Dictionary, m: Dictionary) -> void:
	var t := String(m.get("type", ""))
	match t:
		"hello":
			p["name"] = String(m.get("display_name", "")).left(24)
			_send(p, {"type": "hello_ok", "peer_id": p["id"], "protocol": PROTOCOL})
		"ping":
			_send(p, {"type": "pong", "t": m.get("t", null)})
		"list_rooms":
			_send(p, {"type": "rooms", "rooms": []})   # in LAN si trova la partita con l'annuncio UDP
		"join":
			_join(p, m)
		"resume":
			_resume(p, m)
		"leave":
			_leave(p)
			_send(p, {"type": "left"})
		"chat":
			if p["role"] == "":
				_send(p, {"type": "error", "code": "not_in_room"})
				return
			var text := String(m.get("text", "")).strip_edges().left(300)
			if text == "":
				return
			for q in _members():
				_send(q, {"type": "chat", "from_peer_id": p["id"], "from_name": p["name"], "text": text, "t": Time.get_ticks_msec()})
		"relay":
			if p["role"] == "":
				_send(p, {"type": "error", "code": "not_in_room"})
				return
			for q in _members():
				if q != p and (p["role"] == "host" or q["role"] == "host"):
					_send(q, {"type": "relay", "from_peer_id": p["id"], "payload": m.get("payload", null)})
		"room_update":
			if p["role"] != "host":
				_send(p, {"type": "error", "code": "not_host"})
				return
			if m.get("started") is bool:
				started = bool(m["started"])
			_send(p, {"type": "room_updated", "started": started, "public": false})
		_:
			_send(p, {"type": "error", "code": "unknown_type"})


func _join(p: Dictionary, m: Dictionary) -> void:
	if p["role"] != "":
		_send(p, {"type": "error", "code": "already_in_room"})
		return
	if String(m.get("display_name", "")) != "":
		p["name"] = String(m["display_name"]).left(24)
	p["token"] = "%x%x" % [randi(), randi()]
	if String(m.get("role", "")) == "host":
		if not _host().is_empty():
			_send(p, {"type": "error", "code": "room_taken"})
			return
		room_code = _new_code()
		p["role"] = "host"
		_send(p, {"type": "joined", "room_id": room_code, "role": "host", "peer_id": p["id"], "peers": [], "resume_token": p["token"]})
		return
	var h := _host()
	var want := String(m.get("room_id", "")).strip_edges().to_upper()
	# in LAN basta l'indirizzo: "LAN" (o vuoto) entra nell'unica stanza che c'è
	if h.is_empty() or not (want == room_code or want == "LAN" or want == ""):
		_send(p, {"type": "error", "code": "no_host"})
		return
	if _members().size() >= 2:
		_send(p, {"type": "error", "code": "room_full"})
		return
	p["role"] = "client"
	_send(p, {"type": "joined", "room_id": room_code, "role": "client", "peer_id": p["id"], "host_peer_id": h["id"],
		"peers": [h["id"]], "host_name": h["name"], "game": MVNet.GAME, "resume_token": p["token"]})
	_send(h, {"type": "peer_joined", "peer_id": p["id"], "display_name": p["name"]})


func _drop(p: Dictionary) -> void:
	if p["role"] != "" and started:
		p["away"] = true
		p["away_until"] = Time.get_ticks_msec() + GRACE_MS
		for q in _members():
			if q != p:
				_send(q, {"type": "peer_away", "peer_id": p["id"], "grace_ms": GRACE_MS})
		return
	_leave(p)


func _resume(p: Dictionary, m: Dictionary) -> void:
	var tok := String(m.get("resume_token", ""))
	for old in peers:
		if old != p and old["away"] and old["token"] != "" and old["token"] == tok:
			old["away"] = false
			old["ws"] = p["ws"]    # il posto torna a chi ha il token, sul nuovo collegamento
			old["open"] = true
			peers.erase(p)
			_send(old, {"type": "resumed", "room_id": room_code, "role": old["role"], "peer_id": old["id"],
				"host_peer_id": _host().get("id", ""), "resume_token": tok})
			for q in _members():
				if q != old:
					_send(q, {"type": "peer_back", "peer_id": old["id"]})
			return
	_send(p, {"type": "error", "code": "resume_failed"})


func _leave(p: Dictionary) -> void:
	var role := String(p["role"])
	peers.erase(p)
	if role == "host":
		for q in _members():
			q["role"] = ""
			_send(q, {"type": "room_closed", "reason": "host_left"})
		room_code = ""
		started = false
	elif role == "client":
		var h := _host()
		if not h.is_empty():
			_send(h, {"type": "peer_left", "peer_id": p["id"]})
