class_name MVNet
extends Node
## Multiverse online (Closed Alpha M4/M5): client del server ODISPEL della V1/V2 (`odispel-signaling`),
## esteso l'11/12/2026 con codici d'invito, lobby, chat e relay dei messaggi di gioco.
## Un solo nodo per sessione, appeso alla radice: sopravvive ai cambi di scena (lobby -> battaglia -> lobby).
## Il server fa da centralino; la partita la decide il motore regole (lo stesso su tutti i dispositivi),
## che controlla ogni mossa ricevuta prima di applicarla (vedi MVNetCodec.validate).

signal connected
signal disconnected(reason: String)
signal joined(code: String, role: String, info: Dictionary)
signal peer_joined(peer_id: String, name: String)
signal peer_left(peer_id: String)
signal room_closed(reason: String)
signal rooms(list: Array)
signal chat(from_name: String, text: String, mine: bool)
signal relay(payload: Dictionary)
signal error(code: String)
signal peer_away(peer_id: String, grace_ms: int)
signal peer_back(peer_id: String)
signal resumed
signal reconnecting(seconds_left: int)
signal match_created(code: String)

const GAME := "mvtcg"
const PROTOCOL := "mvtcg-1"            # protocollo dei messaggi di gioco (relay)
const SERVER_PROTOCOL := "odispel-2"   # protocollo del server (messaggi connected/hello_ok)
const DEFAULT_URL := "wss://odispel-signaling.onrender.com"

static var session: MVNet = null

var ws := WebSocketPeer.new()
var url := ""
var peer_id := ""
var code := ""
var role := ""                 # "host" | "client" | ""
var display_name := "Guest"
var guest_token := ""
var server_protocol := ""
var _was_open := false
var resume_token := ""        # dal server: serve a riprendere il posto se la connessione cade
var in_match := false          # in partita la caduta non chiude: si riprova per RESUME_SECONDS
const RESUME_SECONDS := 120    # Q5 approvata: 2 minuti per rientrare, poi la partita è persa
var _resuming := false
var _resume_until := 0
var _retry_at := 0
var backlog: Array = []        # messaggi di gioco arrivati mentre nessuno ascoltava (cambio di scena)


## La sessione unica: la crea se non c'è e la appende alla radice dell'albero.
static func get_session(tree: SceneTree) -> MVNet:
	if session == null or not is_instance_valid(session):
		session = MVNet.new()
		session.name = "MVNetSession"
		tree.root.add_child(session)
	return session


static func server_url() -> String:
	var s: Dictionary = UIKit.profile().settings()
	var u := String(s.get("mv_server", ""))
	return u if u != "" else DEFAULT_URL


## Ospite: nome e token temporaneo salvati nel profilo (stesso giocatore se l'app si riapre).
static func guest_identity() -> Dictionary:
	var s: Dictionary = UIKit.profile().settings()
	if String(s.get("mv_guest_token", "")) == "":
		var c := Crypto.new()
		s["mv_guest_token"] = c.generate_random_bytes(12).hex_encode()
		s["mv_guest_name"] = "Guest-%04d" % (randi() % 10000)
		UIKit.profile().pd.save()
	return {"token": String(s["mv_guest_token"]), "name": String(s.get("mv_guest_name", "Guest"))}


func open(u: String = "") -> void:
	url = u if u != "" else server_url()
	var id := guest_identity()
	guest_token = id["token"]
	if display_name == "Guest":
		display_name = id["name"]
	ws = WebSocketPeer.new()
	_was_open = false
	var err := ws.connect_to_url(url)
	if err != OK:
		error.emit("connect_failed")


func is_open() -> bool:
	return ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func close() -> void:
	if role != "" and is_open():
		send({"type": "leave"})   # uscita voluta: l'avversario lo sa subito
	in_match = false
	_resuming = false
	ws.close()
	role = ""
	code = ""


func is_resuming() -> bool:
	return _resuming


func send(msg: Dictionary) -> void:
	if is_open():
		ws.send_text(JSON.stringify(msg))


func host_room(public: bool, room_name: String) -> void:
	send({"type": "join", "role": "host", "game": GAME, "public": public, "name": room_name, "max_players": 2, "display_name": display_name})


## Partita con arbitro sul server (server autoritativo): il server avvia l'arbitro e risponde match_created.
func create_match(public: bool, room_name: String) -> void:
	send({"type": "create_match", "public": public, "name": room_name, "display_name": display_name})


## L'arbitro entra nella stanza preparata dal server con la chiave segreta (solo lato server).
func host_referee(room_id: String, public: bool, room_name: String, key: String) -> void:
	send({"type": "join", "role": "host", "room_id": room_id, "game": GAME, "public": public, "name": room_name,
		"max_players": 3, "display_name": "Arbitro", "referee_key": key})


func join_room(room_code: String) -> void:
	send({"type": "join", "role": "client", "room_id": room_code.strip_edges(), "game": GAME, "display_name": display_name})


func list_rooms() -> void:
	send({"type": "list_rooms", "game": GAME})


func say(text: String) -> void:
	send({"type": "chat", "text": text})


func game(payload: Dictionary) -> void:
	payload["proto"] = PROTOCOL
	send({"type": "relay", "payload": payload})


func mark_started(started: bool) -> void:
	if role == "host":
		send({"type": "room_update", "started": started})


func _process(_delta: float) -> void:
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN and not _was_open:
		_was_open = true
		send({"type": "hello", "display_name": display_name, "guest_token": guest_token})
		if _resuming:
			send({"type": "resume", "room_id": code, "resume_token": resume_token})
	if st == WebSocketPeer.STATE_CLOSED and _was_open:
		_was_open = false
		if in_match and resume_token != "" and code != "":
			# caduta in partita: si riprova finché c'è tempo, il posto resta nostro
			if not _resuming:
				_resuming = true
				_resume_until = Time.get_ticks_msec() + RESUME_SECONDS * 1000
			_retry_at = Time.get_ticks_msec() + 2000
		else:
			role = ""
			disconnected.emit(ws.get_close_reason())
	if _resuming and st == WebSocketPeer.STATE_CLOSED and Time.get_ticks_msec() >= _retry_at:
		var left := (_resume_until - Time.get_ticks_msec()) / 1000
		if left <= 0:
			_resuming = false
			in_match = false
			role = ""
			disconnected.emit("resume_timeout")
			return
		reconnecting.emit(left)
		_retry_at = Time.get_ticks_msec() + 3000
		ws = WebSocketPeer.new()
		ws.connect_to_url(url)
	while ws.get_available_packet_count() > 0:
		var txt := ws.get_packet().get_string_from_utf8()
		var m = JSON.parse_string(txt)
		if m is Dictionary:
			_handle(m)


func _handle(m: Dictionary) -> void:
	match String(m.get("type", "")):
		"connected":
			peer_id = String(m.get("peer_id", ""))
			server_protocol = String(m.get("protocol", ""))
		"hello_ok":
			connected.emit()
		"joined":
			code = String(m["room_id"])
			role = String(m["role"])
			resume_token = String(m.get("resume_token", ""))
			joined.emit(code, role, m)
		"peer_joined":
			peer_joined.emit(String(m.get("peer_id", "")), String(m.get("display_name", "")))
		"peer_left":
			peer_left.emit(String(m.get("peer_id", "")))
		"room_closed":
			role = ""
			room_closed.emit(String(m.get("reason", "")))
		"rooms":
			rooms.emit(m.get("rooms", []))
		"chat":
			chat.emit(String(m.get("from_name", "")), String(m.get("text", "")), String(m.get("from_peer_id", "")) == peer_id)
		"relay":
			var p = m.get("payload", null)
			if p is Dictionary:
				p["_from"] = String(m.get("from_peer_id", ""))   # chi l'ha mandato (serve all'arbitro)
			if p is Dictionary and String(p.get("proto", "")) == PROTOCOL:
				if relay.get_connections().is_empty():
					backlog.append(p)
				else:
					relay.emit(p)
			elif p is Dictionary:
				error.emit("protocol_mismatch")
		"match_created":
			match_created.emit(String(m.get("room_id", "")))
		"resumed":
			_resuming = false
			role = String(m.get("role", role))
			resumed.emit()
		"peer_away":
			peer_away.emit(String(m.get("peer_id", "")), int(m.get("grace_ms", 0)))
		"peer_back":
			peer_back.emit(String(m.get("peer_id", "")))
		"error":
			if String(m.get("code", "")) == "resume_failed" and _resuming:
				_resuming = false
				in_match = false
				role = ""
				disconnected.emit("resume_failed")
				return
			error.emit(String(m.get("code", "")))
