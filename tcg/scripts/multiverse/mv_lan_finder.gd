class_name MVLanFinder
extends Node
## Ascolta gli annunci UDP delle partite LAN (MVLanServer) e tiene l'elenco aggiornato.

signal found(games: Array)   # [{ip, code, name, port}]

var udp := PacketPeerUDP.new()
var games := {}              # ip -> {ip, code, name, port, seen}
var ok := false
var _retry := 0.0


func _ready() -> void:
	ok = udp.bind(MVLanServer.BEACON_PORT, "*") == OK


func _exit_tree() -> void:
	udp.close()


func _process(d: float) -> void:
	if not ok:
		# porta occupata (per esempio da un'altra copia del gioco sullo stesso dispositivo): si riprova
		_retry -= d
		if _retry <= 0.0:
			_retry = 1.0
			udp.close()
			ok = udp.bind(MVLanServer.BEACON_PORT, "*") == OK
		return
	var changed := false
	while udp.get_available_packet_count() > 0:
		var pkt := udp.get_packet()
		var ip := udp.get_packet_ip()
		var m = JSON.parse_string(pkt.get_string_from_utf8())
		if not (m is Dictionary) or String(m.get("g", "")) != MVNet.GAME:
			continue
		if not games.has(ip):
			changed = true
		games[ip] = {"ip": ip, "code": String(m.get("code", "")), "name": String(m.get("name", "")),
			"port": int(m.get("port", MVLanServer.PORT)), "seen": Time.get_ticks_msec()}
	# una partita che non si annuncia da 4 secondi non c'è più (iniziata o chiusa)
	for ip in games.keys():
		if Time.get_ticks_msec() - int(games[ip]["seen"]) > 4000:
			games.erase(ip)
			changed = true
	if changed:
		found.emit(games.values())
