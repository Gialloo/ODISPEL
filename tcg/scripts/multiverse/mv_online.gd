extends Control
## Multiverse online (Closed Alpha M5/M6): lobby sul server ODISPEL della V2.
## Crea una stanza (pubblica o privata, con codice d'invito), entra con un codice o dalla lista,
## chat di stanza, scelta del mazzo, controllo delle versioni, avvio della partita 1 contro 1.
## Accesso ospite: nome e token temporaneo nel profilo, nessuna registrazione (gli account: domanda Q4).

var net: MVNet
var status: Label
var name_edit: LineEdit
var code_edit: LineEdit
var _watch := false        # entra come spettatore (solo partite con arbitro)
var rooms_box: VBoxContainer
var _rp: PanelContainer
var room_panel: VBoxContainer
var chat_log: RichTextLabel
var chat_edit: LineEdit
var deck_btn: Button
var start_btn: Button
var opp_label: Label
var deck_choices: Array = []     # [{id, name, leader, cards}]
var deck_idx := 0
var opp: Dictionary = {}         # {name, deck, ver}
var host_info: Dictionary = {}   # visto dal client: {name, leader}
var finder: MVLanFinder
var lan_games: Array = []
var online_rooms: Array = []
var auth := false                # stanza con arbitro sul server (server autoritativo)
var auth_creator := false        # in una stanza con arbitro: chi l'ha creata avvia la partita
var _want_public := false
var _lan_pending := ""           # "host" oppure il codice/LAN da usare appena connessi al server LAN


func _ready() -> void:
	theme = UIKit.theme()
	var arena := MVArenaBG.new()
	arena.cycle = true
	add_child(arena)
	MVCards.load_all()
	for d in MVCards.decks:
		deck_choices.append(d)
	for d in MVEconomy.decks():
		if MVGame.check_deck(d["cards"]) == "" and MVEconomy.check_owned(d["cards"]) == "":
			deck_choices.append({"id": "custom", "name": String(d["name"]), "leader": d["leader"], "cards": d["cards"]})
	net = MVNet.get_session(get_tree())
	net.connected.connect(_on_connected)
	net.disconnected.connect(_on_disconnected)
	net.joined.connect(_on_joined)
	net.peer_joined.connect(_on_peer_joined)
	net.peer_left.connect(_on_peer_left)
	net.room_closed.connect(_on_room_closed)
	net.rooms.connect(_on_rooms)
	net.chat.connect(_on_chat)
	net.relay.connect(_on_relay)
	net.error.connect(_on_error)
	net.match_created.connect(_on_match_created)
	_build()
	finder = MVLanFinder.new()
	finder.found.connect(func(gs): lan_games = gs; _show_rooms())
	add_child(finder)
	if MVLanServer.running() and net.role == "":
		MVLanServer.stop()   # di ritorno da una partita LAN: si torna all'online
		net.close()
	if net.is_open() and not net.url.begins_with("ws://127.0.0.1:%d" % MVLanServer.PORT):
		_on_connected()
		if net.role != "":
			net.close()          # di ritorno da una partita: si riparte puliti
			net.open()
	else:
		net.open()
	_set_status(tr("Connecting to %s ...") % net.url)


func _exit_tree() -> void:
	for c in [[net.connected, _on_connected], [net.disconnected, _on_disconnected], [net.joined, _on_joined], [net.peer_joined, _on_peer_joined],
			[net.peer_left, _on_peer_left], [net.room_closed, _on_room_closed], [net.rooms, _on_rooms], [net.chat, _on_chat],
			[net.relay, _on_relay], [net.error, _on_error], [net.match_created, _on_match_created]]:
		if (c[0] as Signal).is_connected(c[1]):
			(c[0] as Signal).disconnect(c[1])


func _build() -> void:
	var vs := get_viewport_rect().size
	UIKit.background(self, Color(0.3, 0.7, 0.9))
	move_child(get_child(get_child_count() - 1), 1)
	UIKit.page_header(self, tr("ONLINE") + " · 1 vs 1", _back, UIKit.label("Closed Alpha", 16, UIKit.MUTED), Color("3FD0E0"))
	status = UIKit.label("", 15, UIKit.MUTED)
	status.position = Vector2(20, 76)
	status.size = Vector2(vs.x - 40, 22)
	status.clip_text = true
	add_child(status)
	# colonna sinistra: chi sei, mazzo, crea o entra
	var lp := PanelContainer.new()
	lp.position = Vector2(16, 104)
	lp.add_theme_stylebox_override("panel", UIKit.box(Color(Color("11151B"), 0.94), Color("3FD0E0", 0.6), 14, 2))
	add_child(lp)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(minf(560, vs.x * 0.5 - 40), 0)
	left.size = left.custom_minimum_size
	left.add_theme_constant_override("separation", 10)
	lp.add_child(left)
	left.add_child(UIKit.section_title(tr("LOBBY"), Color("3FD0E0"), 18))
	left.add_child(UIKit.label(tr("Your name (guest)"), 16, UIKit.MUTED))
	name_edit = LineEdit.new()
	name_edit.text = net.display_name if net.display_name != "Guest" else MVNet.guest_identity()["name"]
	name_edit.max_length = 24
	name_edit.custom_minimum_size = Vector2(0, 48)
	name_edit.text_changed.connect(_on_name)
	left.add_child(name_edit)
	deck_btn = UIKit.button("", _next_deck, Vector2(0, 64), 16)
	deck_btn.clip_text = true
	left.add_child(deck_btn)
	_show_deck()
	var hb := HBoxContainer.new()
	var bw := (left.size.x - 8) * 0.5
	hb.add_child(UIKit.button(tr("Create public room"), _host.bind(true), Vector2(bw, 54), 16))
	hb.add_child(UIKit.button(tr("Create private room"), _host.bind(false), Vector2(bw, 54), 16))
	left.add_child(hb)
	var jb := HBoxContainer.new()
	code_edit = LineEdit.new()
	code_edit.placeholder_text = tr("Invite code")
	code_edit.max_length = 48
	code_edit.custom_minimum_size = Vector2(left.size.x - 306, 52)
	code_edit.text_submitted.connect(func(_t): _join_code())
	jb.add_child(code_edit)
	jb.add_child(UIKit.button(tr("Join"), _join_code, Vector2(160, 52), 18))
	jb.add_child(UIKit.button(tr("Watch"), _watch_code, Vector2(130, 52), 18))
	left.add_child(jb)
	var lb := HBoxContainer.new()
	lb.add_child(UIKit.button(tr("Create LAN game"), _host_lan, Vector2(bw, 48), 15))
	var lan_tip := UIKit.label(tr("Same Wi-Fi, no internet needed. Games nearby appear below; or type the host's IP above."), 12, UIKit.MUTED)
	lan_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lan_tip.custom_minimum_size = Vector2(bw, 0)
	lb.add_child(lan_tip)
	left.add_child(lb)
	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 14)
	lh.add_child(UIKit.label(tr("Public rooms"), 20, UIKit.GOLD))
	lh.add_child(UIKit.button(tr("Refresh"), func(): net.list_rooms(), Vector2(150, 40), 15))
	left.add_child(lh)
	rooms_box = VBoxContainer.new()
	left.add_child(rooms_box)
	# colonna destra: la stanza
	var rp := PanelContainer.new()
	rp.position = Vector2(vs.x * 0.5 + 10, 104)
	rp.size = Vector2(vs.x * 0.5 - 26, 10)
	_rp = rp
	rp.add_theme_stylebox_override("panel", UIKit.box(Color(Color("11151B"), 0.94), Color("FFD479", 0.55), 14, 2))
	add_child(rp)
	room_panel = VBoxContainer.new()
	room_panel.custom_minimum_size = Vector2(vs.x * 0.5 - 60, 0)
	room_panel.add_theme_constant_override("separation", 8)
	rp.add_child(room_panel)
	_room_view()


func _room_view() -> void:
	for c in room_panel.get_children():
		c.queue_free()
	start_btn = null
	opp_label = null
	room_panel.add_child(UIKit.section_title(tr("ROOM"), Color("FFD479"), 18))
	if _rp != null:   # senza stanza il pannello è corto; in stanza si allunga per la chat
		_rp.custom_minimum_size.y = 0.0 if net.role == "" else minf(get_viewport_rect().size.y - 120, 560)
		_rp.size.y = 10
	if net.role == "":
		room_panel.add_child(UIKit.label(tr("Create a room and send the code to a friend, or join one from the list."), 17, UIKit.MUTED))
		(room_panel.get_child(1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	room_panel.add_child(UIKit.label(tr("Room code"), 16, UIKit.MUTED))
	var code := UIKit.title(net.code, 54)
	code.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	code.custom_minimum_size = Vector2(0, 72)
	room_panel.add_child(code)
	opp_label = UIKit.label("", 18, UIKit.TEXT)
	opp_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room_panel.add_child(opp_label)
	_show_opp()
	if net.role == "host" or (auth and auth_creator):
		start_btn = UIKit.button(tr("START MATCH"), _start, Vector2(300, 64), 26)
		start_btn.disabled = opp.is_empty()
		UIKit.select_style(start_btn, UIKit.GOLD, 14)
		room_panel.add_child(start_btn)
	room_panel.add_child(UIKit.button(tr("Leave room"), _leave, Vector2(220, 44), 16))
	chat_log = RichTextLabel.new()
	chat_log.bbcode_enabled = true
	chat_log.scroll_following = true
	chat_log.custom_minimum_size = Vector2(0, 200)
	chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_log.add_theme_font_size_override("normal_font_size", 17)
	room_panel.add_child(chat_log)
	var ch := HBoxContainer.new()
	chat_edit = LineEdit.new()
	chat_edit.placeholder_text = tr("Message")
	chat_edit.max_length = 300
	chat_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_edit.custom_minimum_size = Vector2(0, 46)
	chat_edit.text_submitted.connect(func(_t): _send_chat())
	ch.add_child(chat_edit)
	ch.add_child(UIKit.button(tr("Send"), _send_chat, Vector2(130, 46), 16))
	room_panel.add_child(ch)


func _set_status(s: String) -> void:
	if status != null:
		status.text = s


func _deck() -> Dictionary:
	return deck_choices[deck_idx]


func _show_deck() -> void:
	var d := _deck()
	deck_btn.text = tr("Deck: %s · %s (tap to change)") % [MVCards.localize(String(d["name"])), MVCards.name(MVCards.leader(d["leader"]))]
	var cut := deck_btn.text.find(" · ")
	if cut > 0:
		deck_btn.text = deck_btn.text.left(cut) + "\n" + deck_btn.text.substr(cut + 3)


func _next_deck() -> void:
	if net.role != "":
		return                  # in stanza il mazzo è già stato mandato
	deck_idx = (deck_idx + 1) % deck_choices.size()
	_show_deck()


func _on_name(t: String) -> void:
	net.display_name = t.strip_edges() if t.strip_edges() != "" else "Guest"
	UIKit.profile().settings()["mv_guest_name"] = net.display_name


func _host(public: bool) -> void:
	if not net.is_open() or net.role != "":
		return
	_want_public = public
	if net.url.contains(":%d" % MVLanServer.PORT):
		net.host_room(public, _room_title())     # in LAN niente arbitro: stanza diretta
		return
	# online: prima si chiede una partita con arbitro sul server; se il server non lo ha, stanza diretta
	net.create_match(public, _room_title())
	_set_status(tr("Preparing the match on the server..."))


func _room_title() -> String:
	return "%s · %s" % [net.display_name, MVCards.name(MVCards.leader(_deck()["leader"]))]


func _on_match_created(c: String) -> void:
	auth_creator = true
	net.join_room(c)


func _watch_code() -> void:
	_watch = true
	_join_code(true)


func _join_code(watch := false) -> void:
	_watch = watch
	var c := code_edit.text.strip_edges()
	if c.count(".") == 3:
		_join_lan(c, "LAN")   # un indirizzo IP: partita in rete locale
		return
	if c == "" or not net.is_open() or net.role != "":
		return
	net.join_room(c)


## Crea una partita LAN: questo dispositivo fa da server e da host.
func _host_lan() -> void:
	if net.role != "":
		return
	var s := MVLanServer.start(get_tree(), "%s · %s" % [net.display_name, MVCards.name(MVCards.leader(_deck()["leader"]))])
	if s == null:
		_set_status(tr("Could not open the LAN port %d (already in use?).") % MVLanServer.PORT)
		return
	_lan_pending = "host"
	if finder != null and is_instance_valid(finder):
		finder.queue_free()   # chi ospita non cerca: libera la porta degli annunci per gli altri sullo stesso dispositivo
		finder = null
		lan_games = []
	net.open("ws://127.0.0.1:%d" % MVLanServer.PORT)
	_set_status(tr("LAN game: others on the same Wi-Fi can join. Your IP: %s") % ", ".join(MVLanServer.local_ips()))


func _join_lan(ip: String, code: String) -> void:
	if net.role != "":
		return
	_lan_pending = code
	net.close()
	net.open("ws://%s:%d" % [ip, MVLanServer.PORT])
	_set_status(tr("Connecting to the LAN game at %s ...") % ip)


func _join_listed(c: String) -> void:
	code_edit.text = c
	_join_code()


func _leave() -> void:
	net.close()
	MVLanServer.stop()
	opp = {}
	host_info = {}
	net.open()
	_room_view()


func _back() -> void:
	if net.role != "":
		net.close()
	MVLanServer.stop()
	UIKit.go(get_tree(), "menu")


func _send_chat() -> void:
	var t := chat_edit.text.strip_edges()
	if t != "":
		net.say(t)
	chat_edit.text = ""


func _show_opp() -> void:
	if opp_label == null:
		return
	if auth:
		opp_label.text = (tr("Waiting for an opponent...") if opp.is_empty() else tr("Opponent: %s · Champion %s") % [opp["name"], MVCards.name(MVCards.leader(opp["deck"]["leader"]))]) + "\n" + tr("Rules checked by the server.") + ("" if auth_creator else "\n" + tr("Waiting for the host to start."))
	elif net.role == "host":
		opp_label.text = tr("Waiting for an opponent...") if opp.is_empty() else tr("Opponent: %s · Champion %s") % [opp["name"], MVCards.name(MVCards.leader(opp["deck"]["leader"]))]
	else:
		opp_label.text = tr("Host: %s · Champion %s\nWaiting for the host to start.") % [host_info.get("name", "?"), MVCards.name(MVCards.leader(host_info.get("leader", "")))] if not host_info.is_empty() else tr("Joined. Waiting for the host...")
	if start_btn != null:
		start_btn.disabled = opp.is_empty()


func _deck_payload() -> Dictionary:
	var d := _deck()
	return {"name": String(d["name"]), "leader": String(d["leader"]), "cards": d["cards"].duplicate()}


# ------------------------------------------------------------------ eventi di rete

func _on_connected() -> void:
	if _lan_pending != "":
		var what := _lan_pending
		_lan_pending = ""
		if what == "host":
			net.host_room(false, "LAN")
		else:
			net.join_room(what)
		return
	_set_status(tr("Connected to %s as %s") % [net.url, net.display_name])
	net.list_rooms()


func _on_disconnected(reason: String) -> void:
	_set_status(tr("Disconnected from the server (%s). Retrying in 3 s...") % reason)
	_lan_pending = ""
	if MVLanServer.running() and net.role == "":
		MVLanServer.stop()
	opp = {}
	_room_view()
	get_tree().create_timer(3.0).timeout.connect(func():
		if is_inside_tree() and not net.is_open():
			net.open())


func _on_joined(code: String, role: String, info: Dictionary) -> void:
	auth = bool(info.get("auth", false))
	if not auth:
		auth_creator = false
	_set_status(tr("In room %s as %s") % [code, tr("host") if role == "host" else tr("guest")])
	_room_view()
	if role == "client" and _watch:
		net.game({"t": "watch", "name": net.display_name})     # spettatore: nessun mazzo
	elif role == "client":
		net.game({"t": "deck", "name": net.display_name, "deck": _deck_payload(), "ver": MVNetCodec.versions()})
	UIKit.sfx("click")


func _on_peer_joined(_id: String, n: String) -> void:
	_chat_line("[color=#8fa3b8]%s[/color]" % (tr("%s joined the room") % n))


func _on_peer_left(_id: String) -> void:
	_chat_line("[color=#8fa3b8]%s[/color]" % tr("The opponent left the room"))
	opp = {}
	_show_opp()


func _on_room_closed(_r: String) -> void:
	_set_status(tr("The host closed the room."))
	host_info = {}
	_room_view()


func _on_rooms(list: Array) -> void:
	online_rooms = list
	_show_rooms()


func _show_rooms() -> void:
	if rooms_box == null:
		return
	for c in rooms_box.get_children():
		c.queue_free()
	# prima le partite nella stessa rete (LAN), poi le stanze pubbliche online
	for gm in lan_games:
		var ip := String(gm["ip"])
		rooms_box.add_child(UIKit.button("LAN · %s   (%s)" % [String(gm.get("name", "")).left(30), ip], _join_lan.bind(ip, String(gm["code"])), Vector2(0, 46), 16))
	if online_rooms.is_empty() and lan_games.is_empty():
		rooms_box.add_child(UIKit.label(tr("No public rooms right now."), 16, UIKit.MUTED))
	for r in online_rooms:
		var code := String(r["room_id"])
		rooms_box.add_child(UIKit.button("%s   (%s)" % [String(r.get("name", code)).left(36), code], _join_listed.bind(code), Vector2(0, 46), 16))


func _chat_line(bb: String) -> void:
	if chat_log != null:
		chat_log.append_text(bb + "\n")


func _on_chat(from_name: String, text: String, mine: bool) -> void:
	_chat_line("[b]%s[/b]: %s" % [tr("You") if mine else from_name.replace("[", "("), text.replace("[", "(")])


func _on_error(code: String) -> void:
	if code in ["no_referee", "referee_busy", "referee_timeout", "referee_failed"] and net.role == "":
		net.host_room(_want_public, _room_title())   # ripiego: stanza diretta tra i due giocatori
		return
	var msg: String = {"no_host": tr("No room with this code."), "room_full": tr("The room is full."), "room_taken": tr("Code already in use."),
		"wrong_game": tr("That room is for another game."), "chat_rate_limited": tr("Slow down with the chat."),
		"protocol_mismatch": tr("The other device has a different version of the game.")}.get(code, code)
	_set_status(tr("Error: %s") % msg)


## Messaggi di gioco nella lobby: il client manda il mazzo e le versioni, l'host controlla e risponde;
## all'avvio l'host sceglie il seme e manda a entrambi la stessa configurazione.
func _on_relay(m: Dictionary) -> void:
	match String(m.get("t", "")):
		"lobby":
			var o: Dictionary = m.get("opp", {})
			opp = {} if o.is_empty() else {"name": String(o.get("name", "?")), "deck": {"leader": String(o.get("leader", ""))}}
			auth_creator = bool(m.get("creator", false))
			_room_view()
		"auth_start":
			_go({"auth": true, "seat": int(m["seat"]), "names": m.get("names", ["?", "?"]), "leaders": m.get("leaders", []), "deck": m.get("deck", {}),
				"spectator": bool(m.get("spectator", false))})
		"snap", "req", "forfeit", "bad":
			net.backlog.append(m)      # arriva mentre si apre la battaglia: la battaglia lo legge appena pronta
		"deck":
			if net.role != "host":
				return
			var ver: Dictionary = m.get("ver", {})
			if ver != MVNetCodec.versions():
				net.game({"t": "reject", "reason": "version", "ver": MVNetCodec.versions()})
				_chat_line("[color=#ff8080]%s[/color]" % tr("Opponent rejected: different game version"))
				return
			var d: Dictionary = m.get("deck", {})
			var err := MVGame.check_deck(d.get("cards", []))
			if err != "" or MVCards.leader(String(d.get("leader", ""))).is_empty():
				net.game({"t": "reject", "reason": "deck"})
				_chat_line("[color=#ff8080]%s[/color]" % (tr("Opponent deck not valid: %s") % err))
				return
			opp = {"name": String(m.get("name", "?")).left(24), "deck": d}
			net.game({"t": "host_info", "name": net.display_name, "leader": String(_deck()["leader"])})
			_show_opp()
		"host_info":
			host_info = {"name": String(m.get("name", "?")).left(24), "leader": String(m.get("leader", ""))}
			_show_opp()
		"reject":
			# l'arbitro del server scrive «why», la stanza diretta «reason»: una build vecchia deve dire di aggiornare
			var why := String(m.get("reason", m.get("why", "")))
			if why == "version":
				_set_status(tr("Your game is a different version from the server's (rules %s). Download the latest build from the site.") % MVGame.RULES_VERSION)
			else:
				_set_status(tr("The host refused: %s") % (why if why.begins_with("deck") or why == "full" else tr("deck not valid")))
		"start":
			if net.role != "client":
				return
			var decks: Array = m.get("decks", [])
			if decks.size() != 2 or decks[1].get("cards", []) != _deck_payload()["cards"]:
				_set_status(tr("Start refused: the deck does not match."))
				return
			_go({"seat": 1, "seed": int(m["seed"]), "decks": decks, "names": m.get("names", ["?", "?"])})


func _start() -> void:
	if auth:
		if auth_creator and not opp.is_empty():
			net.game({"t": "start_req"})
		return
	if net.role != "host" or opp.is_empty():
		return
	var seed := 0
	while seed == 0:
		seed = randi()
	var decks := [_deck_payload(), opp["deck"]]
	var names := [net.display_name, opp["name"]]
	net.game({"t": "start", "seed": seed, "decks": decks, "names": names})
	net.mark_started(true)
	_go({"seat": 0, "seed": seed, "decks": decks, "names": names})


func _go(online: Dictionary) -> void:
	UIKit.profile().match_config = {"mv_online": online, "difficulty": "normal"}
	UIKit.go(get_tree(), "mv_battle")
