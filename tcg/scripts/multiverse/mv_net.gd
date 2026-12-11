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
	ws.close()
	role = ""
	code = ""


func send(msg: Dictionary) -> void:
	if is_open():
		ws.send_text(JSON.stringify(msg))


func host_room(public: bool, room_name: String) -> void:
	send({"type": "join", "role": "host", "game": GAME, "public": public, "name": room_name, "max_players": 2, "display_name": display_name})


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
	if st == WebSocketPeer.STATE_CLOSED and _was_open:
		_was_open = false
		role = ""
		disconnected.emit(ws.get_close_reason())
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
			if p is Dictionary and String(p.get("proto", "")) == PROTOCOL:
				if relay.get_connections().is_empty():
					backlog.append(p)
				else:
					relay.emit(p)
			elif p is Dictionary:
				error.emit("protocol_mismatch")
		"error":
			error.emit(String(m.get("code", "")))
