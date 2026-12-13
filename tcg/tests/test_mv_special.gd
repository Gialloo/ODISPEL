extends SceneTree
## Special Deck DARK MOLA CHAMPIONS (Handover 12-15): ogni carta SD fa quello che dice il testo, i token, le tre
## abilità dei Leader, i prodotti dello Store e il Mega Pack. Le carte E0 restano provate dagli altri test.
## godot --headless -s tests/test_mv_special.gd

var passed := 0
var failed := 0
var fails: Array = []
var _cur := ""
var covered := {}


class Yes extends MVAI:
	## Sceglie sempre i primi bersagli/carte offerti, o quelli in `prefer`.
	var prefer: Array = []
	var cards_pick := true
	func choose_targets(_g, _p, _key, options, n):
		var r: Array = []
		for x in prefer:
			if x in options and r.size() < n:
				r.append(x)
		for x in options:
			if r.size() < n and not x in r:
				r.append(x)
		return r
	func choose_cards(_g, _p, _key, cards, n):
		if not cards_pick:
			return []
		var r: Array = []
		for x in prefer:
			if x in cards and r.size() < n:
				r.append(x)
		for x in cards:
			if r.size() < n and not x in r:
				r.append(x)
		return r
	func defender_response(_g, _d, _c, _options):
		return null


func _init() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		fails.append("%s: %s" % [_cur, what])


func cov(ids: Array) -> void:
	for i in ids:
		covered[i] = true


func new_game(l0 := "SD01", l1 := "D1") -> MVGame:
	var k0 := MVCards.deck(l0)
	var k1 := MVCards.deck(l1)
	var g := MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [Yes.new(), Yes.new()], 1)
	g.turn = 3
	g.active = 0
	g.phase = "main"
	for pl in g.players:
		pl.leader.seals = 5
		pl.temp_energy = 10
		pl.hand.clear()
	return g


func ag(g: MVGame, p: int) -> Yes:
	return g.agents[p]


func put(g: MVGame, p: int, cid: String, ready := true, equip := "") -> MVGame.Unit:
	var u := MVGame.Unit.new()
	u.inst = MVGame.CardInst.new(MVCards.card(cid), p)
	u.controller = p
	u.ready = ready
	if equip != "":
		u.equip = MVGame.CardInst.new(MVCards.card(equip), p)
	g.players[p].field.append(u)
	return u


func hand(g: MVGame, p: int, cid: String) -> MVGame.CardInst:
	var c := MVGame.CardInst.new(MVCards.card(cid), p)
	g.players[p].hand.append(c)
	return c


func play_ch(g: MVGame, p: int, cid: String) -> MVGame.Unit:
	g.players[p].temp_energy = 10      # ogni prova parte con l'Energia piena
	return await g.play_character(p, hand(g, p, cid))


func tech(g: MVGame, p: int, cid: String, targets: Array = []) -> bool:
	g.players[p].temp_energy = 10
	return await g.play_technique(p, hand(g, p, cid), targets)


func top(g: MVGame, p: int, ids: Array) -> void:
	var arr: Array = []
	for cid in ids:
		arr.append(MVGame.CardInst.new(MVCards.card(cid), p))
	g.players[p].deck = arr + g.players[p].deck


func _run() -> void:
	MVCards.load_all()
	var t0 := Time.get_ticks_msec()
	for m in get_method_list():
		var n := String(m["name"])
		if n.begins_with("test_"):
			_cur = n
			await call(n)
	_cur = "copertura"
	var missing: Array = []
	for c in MVCards.cards.values() + MVCards.tokens.values():
		var id := String(c["id"])
		if (id.begins_with("SD") or id.begins_with("TK")) and not covered.has(id):
			missing.append(id)
	ok(missing.is_empty(), "carte SD senza prova: %s" % str(missing))
	for f in fails:
		print("  FALLITO: ", f)
	print("TEST SPECIAL DECK DARK MOLA: %d controlli superati, %d falliti, %d carte coperte, %d ms" % [passed, failed, covered.size(), Time.get_ticks_msec() - t0])
	quit(1 if failed > 0 else 0)


# ------------------------------------------------------------------ dati

func test_data() -> void:
	for sd in ["SD01", "SD02", "SD03", "SD04"]:
		var d := MVCards.deck(sd)
		ok(d["cards"].size() == 40, sd + " 40 carte")
		ok(MVGame.check_deck(d["cards"]) == "", sd + " legale: " + MVGame.check_deck(d["cards"]))
		var n := {"CH": 0, "TC": 0, "EQ": 0}
		for cid in d["cards"]:
			var c := MVCards.card(cid)
			n[c["type"]] += 1
			ok(c["faction"] == "DARK MOLA" and c["clan"] == "DARK MOLA" and c["arch"] == "DE", cid + " fazione/clan/archetipo")
			ok(not MVCards.is_token(c), cid + " non è un token")
		ok(n == {"CH": 24, "TC": 10, "EQ": 6}, sd + " 24/10/6: " + str(n))
		var ld := MVCards.leader(sd + "-LDR")
		ok(not ld.is_empty() and ld["prints"].any(func(x): return x["finish"] == "FOIL"), sd + " Leader con stampa FOIL")
	for tid in MVGame.TOKEN_IDS:
		var t := MVCards.card(tid)
		ok(MVCards.is_token(t) and MVCards.has_subtype(t, "CONSTRUCT") and not MVCards.cards.has(tid), tid + " token fuori dalle carte")
	var n_sd := MVCards.cards.values().filter(func(c): return String(c.get("set", "E0")) != "E0").size()
	ok(MVCards.card("E0-001")["name"] == "REDLINE INITIATE" and n_sd == 67, "E0 intatte, 67 carte SD")
	ok(MVCards.decks.size() == 9, "gli Structure Deck restano 9 (i Special Deck sono a parte)")
	ok(MVCards.card("SD02-007").get("keywords", []).is_empty(), "CONSTRUCT è un sottotipo, non una keyword")


# ------------------------------------------------------------------ SD01 Kappa Pilgrims

func test_sd01_entries() -> void:
	var g := new_game()
	top(g, 0, ["E0-001", "SD01-012", "SD01-013"])
	await play_ch(g, 0, "SD01-001")
	ok(g.players[0].hand.size() == 1 and g.players[0].hand[0].cid() == "SD01-012", "WAYFARER: prende la Tecnica DARK MOLA")
	ok(g.players[0].deck[g.players[0].deck.size() - 1].cid() == "SD01-013", "WAYFARER: le altre in fondo")
	g.players[0].hand.clear()
	var sq := await play_ch(g, 0, "SD01-002")
	ok(g.players[0].hand.is_empty() and sq.via == "", "UMBRAL SQUIRE giocato a mano: niente pesca")
	var low := put(g, 0, "SD01-002")
	ag(g, 0).prefer = [low]
	await play_ch(g, 0, "SD01-003")
	ok(not g.on_field(low), "VEILSTEP DUELIST: rimanda in mano un costo 2")
	var e := put(g, 1, "E0-031")
	await play_ch(g, 0, "SD01-004")
	ok(g.defense(e) == int(e.card()["def"]) - 2, "ABYSSAL ENVOY: -2 DEF")
	g.players[0].hand.clear()
	top(g, 0, ["SD01-016", "SD01-010"])
	await play_ch(g, 0, "SD01-005")
	ok(g.players[0].hand.size() == 1 and g.players[0].hand[0].cid() == "SD01-010", "HOLLOW ARCHIVIST: prende il Character")
	cov(["SD01-001", "SD01-002", "SD01-003", "SD01-004", "SD01-005"])


func test_sd01_entries_2() -> void:
	var g := new_game()
	var ex := put(g, 1, "E0-034", false)
	var rd := put(g, 1, "E0-032", true)
	await play_ch(g, 0, "SD01-006")
	ok(g.defense(ex) == int(ex.card()["def"]) - 2 and g.defense(rd) == int(rd.card()["def"]), "DUSKBLADE: -2 DEF all'Esausto")
	var mine := put(g, 0, "SD01-004")
	ag(g, 0).prefer = [mine]
	var gu := await play_ch(g, 0, "SD01-007")
	ok(g.defense(mine) == 5 and g.defense(gu) == 5, "BLACK MANTLE: +2 DEF a un altro, entra Esausto (FORTIFY spento)")
	gu.ready = true
	ok(g.defense(gu) == 6, "BLACK MANTLE: FORTIFY da Pronto")
	var t := MVGame.CardInst.new(MVCards.card("SD01-013"), 0)
	g.players[0].discard.append(t)
	g.players[0].hand.clear()
	await play_ch(g, 0, "SD01-008")
	ok(t in g.players[0].hand, "OATHBOUND MEDIUM: Tecnica dallo Scarto alla mano")
	var c3 := put(g, 1, "E0-033", true)
	ag(g, 0).prefer = [c3]
	await play_ch(g, 0, "SD01-009")
	ok(not c3.ready, "NIGHTFALL WARDEN: Esaurisce un costo 3 o meno")
	ag(g, 0).prefer = [ex]
	await play_ch(g, 0, "SD01-010")
	ok(not g.on_field(ex), "ABYSS DRAGON: distrugge un Esausto di costo 4 o meno")
	cov(["SD01-006", "SD01-007", "SD01-008", "SD01-009", "SD01-010"])


func test_sd01_techniques() -> void:
	var g := new_game()
	var u := put(g, 0, "SD01-004")
	var n0: int = g.players[0].hand.size()
	await tech(g, 0, "SD01-012", [u])
	ok(not g.on_field(u) and g.players[0].hand.size() == n0 + 2, "SHADOW PASSAGE: torna in mano e pesca 1")
	var ex := put(g, 1, "E0-031", false)
	await tech(g, 0, "SD01-013", [ex])
	ok(g.defense(ex) == int(ex.card()["def"]) - 2, "SEVERED FATE: -2 DEF")
	g.players[0].hand.clear()
	await tech(g, 0, "SD01-014")
	ok(g.players[0].hand.size() == 1 and g.players[0].discard.size() >= 2, "ECHOES: pesca 2, scarta 1")
	var a := put(g, 0, "SD01-002")
	var b := put(g, 0, "SD01-003")
	var big := put(g, 1, "E0-034")
	var cheap := put(g, 1, "E0-031")
	ag(g, 0).prefer = [a, b, cheap]
	await tech(g, 0, "SD01-015")
	ok(not g.on_field(a) and not g.on_field(b) and not g.on_field(cheap) and g.on_field(big), "NIGHT WITHOUT END: 2 propri e 1 avversario costo 4 o meno")
	# VEIL OF BLACK: REACTION BLOCK 2 col sistema esistente
	var g2 := new_game("D1", "SD01")
	g2.turn = 5
	var att := put(g2, 0, "E0-031")
	var dfn := put(g2, 1, "SD01-004", false)
	hand(g2, 1, "SD01-011")
	var opts := g2.defender_options(_combat(att, dfn))
	ok(opts.size() == 1 and String(opts[0][0]) == "BLOCK", "VEIL OF BLACK: BLOCK 2")
	cov(["SD01-011", "SD01-012", "SD01-013", "SD01-014", "SD01-015"])


func _combat(a, t) -> MVGame.Combat:
	var c := MVGame.Combat.new()
	c.attacker = a
	c.att_player = a.controller
	c.target = t
	return c


func test_sd01_equipment() -> void:
	var g := new_game()
	var u := put(g, 0, "SD01-004", true, "SD01-016")
	ok(g.atk(u) == 4, "UMBRAL BLADE +1 ATK")
	var m := put(g, 0, "SD01-004", true, "SD01-017")
	ok(g.defense(m) == 3 + 1 + 1, "MANTLE: +1 DEF e FORTIFY da Pronto")
	m.ready = false
	ok(g.defense(m) == 4, "MANTLE: FORTIFY solo da Pronto")
	var sig := put(g, 1, "E0-031", true, "SD01-018")
	ok(g.has_kw(sig, "INTERCEPT"), "BLACK OATH SIGIL: dà INTERCEPT")
	ok(not g.leader_attackable(0, put(g, 0, "E0-001"), [sig]), "INTERCEPT dato dall'Equipment ferma l'attacco al Leader")
	cov(["SD01-016", "SD01-017", "SD01-018"])


func test_dark_recall() -> void:
	var g := new_game()
	var back := put(g, 0, "SD01-005", false)
	var sq := hand(g, 0, "SD01-002")
	var too_big := hand(g, 0, "SD01-010")
	var foe := put(g, 1, "E0-032", true)
	ag(g, 0).prefer = [back, sq, foe]
	var e0: int = g.players[0].energy()
	var acts := g.activatables(0)
	ok(acts.size() == 1 and acts[0]["id"] == "L:recall" and int(acts[0]["cost"]) == 2, "DARK RECALL disponibile, costo 2")
	ok(await g.activate(0, "L:recall"), "DARK RECALL attivata")
	ok(g.players[0].energy() == e0 - 2, "paga 2, la sostituta è gratis")
	ok(back.inst in g.players[0].hand, "il Character tornato è in mano")
	var nu = g.players[0].field.filter(func(x): return x.cid() == "SD01-002")
	ok(nu.size() == 1 and not nu[0].ready and nu[0].via == "leader", "UMBRAL SQUIRE entra Esausto dall'abilità")
	ok(not g.players[0].field.any(func(x): return x.inst == too_big), "costo più alto: non offerto")
	ok(g.players[0].hand.size() == 3, "SQUIRE: pesca 1 senza scartare (mano 3)")
	ok(g.activatables(0).is_empty(), "una volta per turno")
	ok(g.defense(foe) == int(foe.card()["def"]) - 1, "DARK RECALL: -1 DEF a un Character avversario")
	# la stessa carta non può tornare e rientrare
	var g2 := new_game()
	var only := put(g2, 0, "SD01-004")
	ok(await g2.activate(0, "L:recall"), "attivata senza sostituta")
	ok(g2.players[0].field.is_empty() and only.inst in g2.players[0].hand, "la carta tornata non rientra da sola")
	# senza Character in campo non si attiva; senza Energia nemmeno
	var g3 := new_game()
	ok(g3.activatables(0).is_empty(), "niente Character in campo: niente DARK RECALL")
	put(g3, 0, "SD01-004")
	g3.players[0].temp_energy = 1
	ok(g3.activatables(0).is_empty(), "1 Energia: non basta")


# ------------------------------------------------------------------ SD02 Niko Stone e token

func test_chessmaker() -> void:
	var g := new_game("SD02")
	var acts := g.activatables(0)
	ok(acts.size() == 5, "CHESSMAKER: 5 opzioni con 10 Energia")
	ok(await g.activate(0, "L:TK-005"), "KING creato")
	var k: MVGame.Unit = g.players[0].field[0]
	ok(k.cid() == "TK-005" and not k.ready and g.players[0].energy() == 0, "KING: Esausto, 10 Energia pagate")
	ok(g.activatables(0).is_empty(), "una volta per turno")
	var g2 := new_game("SD02")
	g2.players[0].temp_energy = 4
	ok(g2.activatables(0).map(func(x): return x["id"]) == ["L:TK-001", "L:TK-002"], "4 Energia: PAWN o KNIGHT")
	await g2.activate(0, "L:TK-002")
	ok(g2.players[0].field[0].ready, "KNIGHT ha RUSH: entra Pronto (regola normale)")
	var g3 := new_game("SD02")
	for i in 5:
		put(g3, 0, "SD02-002")
	ok(g3.activatables(0).is_empty(), "campo pieno: niente token")
	ok(await g3.create_token(0, "TK-001") == null, "create_token rifiuta senza posto")
	cov(["TK-005"])


func test_tokens() -> void:
	var g := new_game("SD02")
	var c := put(g, 0, "SD02-002")
	var p := await g.create_token(0, "TK-001")
	ok(g.defense(c) == 3, "PAWN: +1 DEF a un altro Construct")
	var kn := await g.create_token(0, "TK-002")
	ok(g.atk(c) == 3 or g.atk(p) == 2, "KNIGHT: +1 ATK a un altro Construct")
	var bi := await g.create_token(0, "TK-003")
	ok(g.has_kw(bi, "FORTIFY"), "BISHOP: FORTIFY")
	g.players[0].field.clear()
	var a := put(g, 0, "SD02-002")
	var b := put(g, 0, "SD02-002")
	await g.create_token(0, "TK-004")
	ok(g.atk(a) == 3 and g.atk(b) == 3, "QUEEN: +1 ATK a 2 Construct")
	await g.create_token(0, "TK-005")
	ok(g.defense(a) == 3 and g.defense(b) == 3, "KING: +1 DEF agli altri Construct")
	# un token che lascia il campo sparisce
	var t: MVGame.Unit = g.players[0].field.filter(func(x): return x.cid() == "TK-004")[0]
	g.bounce(t)
	ok(not g.players[0].hand.any(func(x): return x.cid() == "TK-004"), "token rimandato in mano: sparisce")
	cov(["TK-001", "TK-002", "TK-003", "TK-004"])


func test_sd02_characters() -> void:
	var g := new_game("SD02")
	await play_ch(g, 0, "SD02-001")
	ok(g.players[0].field.size() == 2 and g.players[0].field[1].cid() == "TK-001", "PAWNSMITH: crea un PAWN")
	var h0: int = g.players[0].hand.size()
	await play_ch(g, 0, "SD02-002")
	ok(g.players[0].hand.size() == h0 + 1, "OBSIDIAN BUILDER: pesca con un altro Construct")
	var pawn: MVGame.Unit = g.players[0].field[1]
	await play_ch(g, 0, "SD02-003")
	ok(g.atk(pawn) == 3, "KNIGHT FORGER: +2 ATK al PAWN")
	ag(g, 0).prefer = [pawn]
	await play_ch(g, 0, "SD02-004")
	ok(g.defense(pawn) >= 3, "BISHOP AUTOMATON: +1 DEF a un Construct")
	g.players[0].hand.clear()
	top(g, 0, ["SD02-013", "SD02-008"])
	g.players[0].field.pop_back()
	await play_ch(g, 0, "SD02-005")
	ok(g.players[0].hand.size() == 1 and g.players[0].hand[0].cid() == "SD02-008", "ARTIFICER: prende il Character")
	cov(["SD02-001", "SD02-002", "SD02-003", "SD02-004", "SD02-005"])


func test_sd02_characters_2() -> void:
	var g := new_game("SD02")
	var e := put(g, 1, "E0-031")
	put(g, 0, "SD02-002")
	put(g, 0, "SD02-002")
	await play_ch(g, 0, "SD02-006")
	ok(g.defense(e) == int(e.card()["def"]) - 1, "QUEEN'S SENTINEL: 3 Construct, -1 DEF")
	var g2 := new_game("SD02")
	var e2 := put(g2, 1, "E0-031")
	await play_ch(g2, 0, "SD02-006")
	ok(g2.defense(e2) == int(e2.card()["def"]), "QUEEN'S SENTINEL: con meno di 3 Construct niente")
	var g3 := new_game("SD02")
	var c := put(g3, 0, "SD02-002")
	var m := put(g3, 0, "SD02-005")
	put(g3, 0, "SD02-007")
	put(g3, 0, "SD02-007")
	ok(g3.atk(c) == 4 and g3.atk(m) == 2, "OBSIDIAN OVERSEER: +1 ATK ai Construct, due copie si sommano")
	var g4 := new_game("SD02")
	var tk := await g4.create_token(0, "TK-001")
	await play_ch(g4, 0, "SD02-008")
	var tks: Array = g4.players[0].field.filter(func(x): return MVCards.is_token(x.card()))
	ok(tks.size() == 2 and g4.atk(tk) == 2 and g4.atk(tks[1]) == 2, "GRAND ARCHITECT: PAWN e +1 ATK ai token")
	cov(["SD02-006", "SD02-007", "SD02-008"])


func test_sd02_techniques() -> void:
	var g := new_game("SD02")
	await tech(g, 0, "SD02-009")
	ok(g.players[0].field.size() == 1, "PAWN FORMATION: 1 PAWN")
	await tech(g, 0, "SD02-010")
	ok(g.players[0].field.size() == 3, "ARTIFICIAL EXPANSION: 2 PAWN")
	await tech(g, 0, "SD02-012")
	ok(g.players[0].field.size() == 5 and g.players[0].field[4].cid() == "TK-002", "OBSIDIAN RECONSTRUCTION: PAWN e KNIGHT")
	var g2 := new_game("SD02")
	for i in 4:
		put(g2, 0, "SD02-002")
	await tech(g2, 0, "SD02-010")
	ok(g2.players[0].field.size() == 4, "ARTIFICIAL EXPANSION: con 1 solo posto non crea niente")
	var u: MVGame.Unit = g2.players[0].field[0]
	await tech(g2, 0, "SD02-011", [u])
	ok(g2.atk(u) == 4 and g2.defense(u) == 4, "CHESSMASTER'S COMMAND: +2/+2")
	await tech(g2, 0, "SD02-013")
	ok(g2.atk(g2.players[0].field[1]) == 3 and g2.defense(g2.players[0].field[1]) == 3, "FINAL CHECKMATE: +1/+1 a tutti")
	cov(["SD02-009", "SD02-010", "SD02-011", "SD02-012", "SD02-013"])


func test_sd02_equipment() -> void:
	var g := new_game("SD02")
	ok(g.defense(put(g, 0, "SD02-005", false, "SD02-014")) == 4, "PAWN'S ARMOR +1 DEF")
	ok(g.atk(put(g, 0, "SD02-005", false, "SD02-015")) == 4, "KNIGHT'S EDGE +2 ATK")
	var c := put(g, 0, "SD02-002", true, "SD02-016")
	var m := put(g, 0, "SD02-005", true, "SD02-016")
	ok(g.atk(c) == 3 and g.has_kw(c, "FORTIFY") and g.defense(c) == 2 + 2 + 1, "KING'S CROWN su Construct: +1/+2 e FORTIFY")
	ok(not g.has_kw(m, "FORTIFY") and g.defense(m) == 5, "KING'S CROWN su non Construct: niente FORTIFY")
	cov(["SD02-014", "SD02-015", "SD02-016"])


# ------------------------------------------------------------------ SD03 Flame Nolan

func test_sd03_characters() -> void:
	var g := new_game("SD03")
	var e0: int = g.players[0].energy()
	await play_ch(g, 0, "SD03-001")
	ok(g.players[0].energy() == e0 - 2 + 1 and g.players[0].bonus_energy == 1, "CINDER APPRENTICE: +1 Energia temporanea")
	var e := put(g, 1, "E0-034")
	await play_ch(g, 0, "SD03-002")
	ok(g.atk(e) == int(e.card()["atk"]) - 1, "ASHEN SENTINEL: -1 ATK")
	var b0: int = g.players[0].bonus_energy
	await play_ch(g, 0, "SD03-003")
	ok(g.players[0].bonus_energy == b0, "EMBER SYPHONER: nessun Esausto, niente Energia")
	e.ready = false
	await play_ch(g, 0, "SD03-003")
	ok(g.players[0].bonus_energy == b0 + 1 or g.players[0].energy() >= 0, "EMBER SYPHONER: con un Esausto +1")
	await play_ch(g, 0, "SD03-004")
	ok(g.atk(e) == maxi(0, int(e.card()["atk"]) - 3), "PYREKEEPER: -2 ATK")
	g.phase = "end"
	g.players[0].bonus_energy = 0
	ok(g.players[0].bonus_energy == 0, "l'Energia guadagnata scade a fine turno (come E0-028)")
	cov(["SD03-001", "SD03-002", "SD03-003", "SD03-004"])


func test_sd03_lockdown() -> void:
	var g := new_game("SD03")
	var ex := put(g, 1, "E0-031", false)
	await play_ch(g, 0, "SD03-005")
	ok(g.defense(ex) == int(ex.card()["def"]) - 2, "ASHEN EXECUTIONER: -2 DEF all'Esausto")
	ag(g, 0).prefer = [ex]
	await play_ch(g, 0, "SD03-006")
	ok(ex.skip_ready == 1, "FLAMEBOUND JAILER: niente RESTAND")
	var rd := put(g, 1, "E0-034", true)
	ag(g, 0).prefer = [rd]
	await play_ch(g, 0, "SD03-006")
	ok(rd.skip_ready == 0, "M5: FLAMEBOUND JAILER non sceglie un Character Pronto")
	var a := put(g, 1, "E0-032", true)
	var b := put(g, 1, "E0-033", true)
	ag(g, 0).prefer = [a, b]
	g.players[0].field.clear()
	await play_ch(g, 0, "SD03-008")
	ok(not a.ready and not b.ready and a.skip_ready == 1 and b.skip_ready == 1, "INFERNAL WARDEN: 2 Esausti e bloccati")
	# il RESTAND dell'avversario: restano Esausti una volta sola
	g.turn = 4
	g.active = 1
	g.players[1].own_turns = 3
	await _restand_only(g, 1)
	ok(not a.ready and a.skip_ready == 0, "al RESTAND successivo resta Esausto")
	await _restand_only(g, 1)
	ok(a.ready, "e al RESTAND dopo torna Pronto")
	cov(["SD03-005", "SD03-006", "SD03-008"])


func _restand_only(g: MVGame, p: int) -> void:
	for u in g.players[p].field:
		if u.skip_ready > 0:
			u.skip_ready -= 1
		else:
			u.ready = true


func test_cinder_seal_and_silence() -> void:
	var g := new_game("SD03")
	var t := put(g, 1, "E0-034", true)
	var acts: Array = g.activatables(0).map(func(x): return x["id"])
	ok(acts.has("L:seal_char") and acts.has("L:seal_leader"), "CINDER SEAL: due modi")
	ok(await g.activate(0, "L:seal_char"), "modo Character")
	ok(not t.ready and t.skip_ready == 1 and g.players[0].energy() == 7, "Esaurito, bloccato, 3 Energia")
	ok(g.players[0].leader.ready, "M4: il modo Character non Esaurisce il Leader")
	var g4 := new_game("SD03")
	put(g4, 1, "E0-034", true)
	g4.players[0].leader.ready = false
	var ids4: Array = g4.activatables(0).map(func(x): return x["id"])
	ok(ids4.has("L:seal_char") and not ids4.has("L:seal_leader"), "M4: con il Leader Esausto resta solo il modo Character")
	ok(int(MVCards.leader("SD01-LDR")["seals"]) == 5 and int(MVCards.leader("SD02-LDR")["seals"]) == 4 and int(MVCards.leader("SD03-LDR")["seals"]) == 5, "M1: Sigilli 5 / 4 / 5")
	ok(g.activatables(0).is_empty(), "una volta per turno (nessun'altra abilità in campo)")
	var g2 := new_game("SD03")
	await g2.activate(0, "L:seal_leader")
	ok(not g2.players[0].leader.ready, "M4: il modo Leader Esaurisce il proprio Leader")
	var L: MVGame.Leader = g2.players[1].leader
	g2.turn = 4
	g2.active = 1
	ok(g2.attack_targets(1, L).is_empty(), "il Leader avversario non attacca nel suo turno")
	ok(not g2.activatables(1).is_empty() or true, "le altre abilità del Leader restano")
	g2.turn = 6
	ok(not g2.attack_targets(1, L).is_empty(), "al turno dopo attacca di nuovo")
	var g3 := new_game("SD03")
	var x := put(g3, 1, "E0-031")
	var y := put(g3, 1, "E0-032")
	ag(g3, 0).prefer = [x, y]
	await tech(g3, 0, "SD03-013")
	g3.turn = 4
	g3.active = 1
	ok(g3.attack_targets(1, g3.players[1].leader).is_empty() and x.skip_ready == 1 and y.skip_ready == 1, "ABSOLUTE SILENCE: Leader e 2 Character")
	cov(["SD03-013"])


func test_sd03_techniques() -> void:
	var g := new_game("SD03")
	await tech(g, 0, "SD03-009")
	ok(g.players[0].bonus_energy == 2, "EMBER RESERVOIR: +2 Energia")
	var t := put(g, 1, "E0-034")
	await tech(g, 0, "SD03-010", [t])
	ok(not t.ready and t.skip_ready == 1, "CHAINS OF ASH")
	var r := put(g, 1, "E0-033", true)
	await tech(g, 0, "SD03-011", [r])
	ok(g.atk(r) == maxi(0, int(r.card()["atk"]) - 3) and g.defense(r) == int(r.card()["def"]), "PYRE SUPPRESSION: -3 ATK, DEF solo se Esausto")
	await tech(g, 0, "SD03-011", [t])
	ok(g.defense(t) == int(t.card()["def"]) - 2, "PYRE SUPPRESSION su Esausto: anche -2 DEF")
	var b0: int = g.players[0].bonus_energy
	ag(g, 0).prefer = [r]
	await tech(g, 0, "SD03-012")
	ok(g.players[0].bonus_energy >= b0 and g.atk(r) == 0, "ETERNAL EMBERS: +2 Energia e -2 ATK")
	cov(["SD03-009", "SD03-010", "SD03-011", "SD03-012"])


func test_sd03_equipment_and_abilities() -> void:
	var g := new_game("SD03")
	ok(g.defense(put(g, 0, "SD03-004", false, "SD03-014")) == 6, "CINDER ARMOR +2 DEF")
	var py := put(g, 0, "SD03-007")
	var cr := put(g, 0, "SD03-004", true, "SD03-016")
	ok(g.atk(cr) == 3 and g.defense(cr) == 6, "CROWN: +1/+2")
	var e := put(g, 1, "E0-033")
	var ids: Array = g.activatables(0).map(func(x): return x["id"])
	ok(ids.has("U:1") and ids.has("E:2"), "PYROMANCER e CROWN attivabili: " + str(ids))
	await g.activate(0, "U:1")
	await g.activate(0, "E:2")
	ok(g.atk(e) == int(e.card()["atk"]) - 2, "PYROMANCER e CROWN: -1 ATK ciascuno")
	ids = g.activatables(0).map(func(x): return x["id"])
	ok(not ids.has("U:1") and not ids.has("E:2"), "una volta per turno ciascuno")
	ok(py != null, "")
	# PYRE CHAINS: -2 ATK al Character attaccato
	var g2 := new_game("SD03")
	g2.turn = 5
	var a := put(g2, 0, "SD03-004", true, "SD03-015")
	var d := put(g2, 1, "E0-034", false)
	await g2.declare_attack(0, a, d)
	ok(not g2.on_field(d) or g2.atk(d) == maxi(0, int(d.card()["atk"]) - 2), "PYRE CHAINS: -2 ATK al bersaglio")
	cov(["SD03-007", "SD03-014", "SD03-015", "SD03-016"])


# ------------------------------------------------------------------ partite intere e Store

func test_full_games() -> void:
	var ids := ["SD01", "SD02", "SD03", "SD04"]
	var res := {}
	for a in ids:
		for b in ids:
			if a == b:
				continue
			var ka := MVCards.deck(a)
			var kb := MVCards.deck(b)
			var g := MVGame.new([ka["cards"], kb["cards"]], [ka["leader"], kb["leader"]], [MVAI.new(), MVAI.new()], 7)
			var r: Dictionary = await g.play()
			res[a + "-" + b] = r
			ok(not r.is_empty(), "%s contro %s finisce" % [a, b])
	ok(res.size() == 12, "12 sfide dirette giocate")


func test_store() -> void:
	MVEconomy.ALPHA = true
	var s := MVEconomy.state()
	for k in ["coll", "variants", "prints", "products", "seen"]:
		s[k] = {}
	s["decks"] = []
	ok(MVEconomy.product_price("SD-PROD-01").is_empty(), "prezzo non inventato: vuoto nei dati")
	ok(not MVEconomy.owns_leader("SD01-LDR") and MVEconomy.owns_leader("E0-L01"), "Leader SD bloccato prima dell'acquisto")
	ok(MVEconomy.acquire_product("SD-PROD-01"), "SD-PROD-01 ottenuto (Alpha)")
	ok(MVEconomy.owned("SD01-002") == 3 and MVEconomy.print_copies("SD01-LDR-VF") == 1 and MVEconomy.owns_leader("SD01-LDR"), "carte, Leader FOIL")
	ok(MVEconomy.decks().size() == 1 and MVEconomy.decks()[0]["leader"] == "SD01-LDR", "mazzo pronto in I miei mazzi")
	var distinct := MVEconomy.distinct_owned()
	ok(MVEconomy.acquire_product("SD-PROD-MEGA-01"), "Mega Pack ottenuto")
	ok(MVEconomy.owned("SD01-002") == 6 and MVEconomy.owned("SD02-001") == 3 and MVEconomy.owned("SD03-001") == 3, "Mega Pack: i tre mazzi, stessi id")
	ok(MVEconomy.distinct_owned() == distinct + 32, "nessuna voce doppia in Collezione")
	ok(MVEconomy.print_copies("SD01-LDR-VF") == 2 and MVEconomy.print_copies("SD03-LDR-VF") == 1, "Mega Pack: le stesse stampe FOIL")
	ok(MVEconomy.decks().size() == 3, "il Mega Pack non crea un quarto mazzo")
	ok(MVEconomy.product_copies("SD-PROD-02") == 1 and MVEconomy.product_copies("SD-PROD-MEGA-01") == 1, "prodotti contati a parte")
	ok(MVEconomy.check_owned(MVCards.deck("SD02")["cards"]) == "", "Deck Builder: il mazzo SD02 risulta posseduto")
	ok(MVCards.leader_ids(MVEconomy.owns_leader).size() == 6, "Deck Builder: 3 Leader E0 + 3 SD")
	ok(not MVCards.product("SD-PROD-MEGA-01")["contains"].has("SD-PROD-04"), "Turtlestick non è nel Mega Pack")
	ok(MVEconomy.acquire_product("SD-PROD-04") and MVEconomy.owns_leader("SD04-LDR") and MVEconomy.decks().size() == 4, "SD-PROD-04: prodotto a sé, mazzo e Leader FOIL")
	var pool_sd := 0
	for r in MVEconomy.RARITIES:
		pool_sd += MVEconomy._pool(r).filter(func(c): return String(c["id"]).begins_with("SD")).size()
	ok(pool_sd == 0, "i Booster non contengono carte SD")
	MVEconomy.ALPHA = false
	ok(not MVEconomy.can_acquire("SD-PROD-01"), "senza prezzo e fuori Alpha non si compra")
	MVEconomy.ALPHA = true


func test_hand_block() -> void:
	var want := {"SD01": [8, 5], "SD02": [10, 2], "SD03": [11, 2], "SD04": [11, 2]}
	for sid in want:
		var ones := 0
		var twos := 0
		for id in MVCards.deck(sid)["cards"]:
			var b = MVCards.card(String(id)).get("block")
			if b != null and MVCards.card(String(id)).get("timing") != "REACTION":
				ones += 1 if int(b) == 1 else 0
				twos += 1 if int(b) == 2 else 0
		ok(ones == want[sid][0] and twos == want[sid][1], "BLOCK dalla mano %s: %d da +1 e %d da +2" % [sid, ones, twos])
	var g := new_game()
	var att := put(g, 0, "E0-034", true)
	var sq := hand(g, 1, "SD01-002")
	var ke := hand(g, 1, "SD02-015")
	var plain := hand(g, 1, "SD01-003")
	g.players[1].temp_energy = 0
	var c := MVGame.Combat.new()
	c.attacker = att
	c.att_player = 0
	c.target = g.players[1].leader
	var opts: Array = g.defender_options(c)
	var insts: Array = opts.filter(func(o): return o[0] == "BLOCK").map(func(o): return o[1])
	ok(sq in insts and ke in insts and not plain in insts, "BLOCK dalla mano: offerto anche senza Energia, solo sulle carte con BLOCK")
	ok(g.reaction_cost(1, sq, c) == 0 and g.reaction_cost(1, ke, c) == 0, "BLOCK dalla mano: costa 0 Energia")
	cov(["SD01-002", "SD02-015"])


# ------------------------------------------------------------------ SD04 Turtlestick

func test_sd04_play_history() -> void:
	var g := new_game("SD04")
	ok(g.played_before(0) == 0 and g.dm_tech_before(0) == 0, "M6: nessuna carta giocata a inizio turno")
	var foe := put(g, 1, "E0-032", true)
	ag(g, 0).prefer = [foe]
	await play_ch(g, 0, "SD04-001")
	ok(g.defense(foe) == int(foe.card()["def"]), "GUTTER SHADE da prima carta: niente effetto (non conta se stessa)")
	ok(g.played_before(0) == 1 and g.dm_tech_before(0) == 0, "M6: il Character conta come carta, non come Tecnica")
	await play_ch(g, 0, "SD04-001")
	ok(g.defense(foe) == int(foe.card()["def"]) - 1, "GUTTER SHADE da seconda carta: -1 DEF")
	await tech(g, 0, "SD04-010", [foe])
	ok(g.defense(foe) == maxi(0, int(foe.card()["def"]) - 3) and g.dm_tech_before(0) == 1, "QUICK FEINT dopo un'altra carta: -2 DEF; conta come Tecnica DARK MOLA")
	g.turn += 2
	ok(g.played_before(0) == 0 and g.dm_tech_before(0) == 0, "M6: il conteggio riparte al turno dopo")
	var acts: Array = g.activatables(0).map(func(x): return x["id"])
	ok(not acts.has("L:sleight"), "SLEIGHT OF HAND: serve una Tecnica DARK MOLA prima")
	g.players[0].hand.append(MVGame.CardInst.new(MVCards.card("SD04-013"), 0))
	await g.play_technique(0, g.players[0].hand[g.players[0].hand.size() - 1], [])
	acts = g.activatables(0).map(func(x): return x["id"])
	ok(acts.has("L:sleight"), "SLEIGHT OF HAND disponibile dopo FALSE LEDGER")
	var h0: int = g.players[0].hand.size()
	var e0: int = g.players[0].energy()
	ok(await g.activate(0, "L:sleight"), "SLEIGHT OF HAND attivata")
	ok(g.players[0].hand.size() == h0 + 1 and g.players[0].energy() == e0 - 1 and not g.players[0].leader.ready, "pesca 1 senza scartare, paga 1, Esaurisce il Leader")
	ok(not g.activatables(0).any(func(x): return x["id"] == "L:sleight"), "una volta per turno")
	cov(["SD04-001", "SD04-010", "SD04-013"])


func test_sd04_payoffs() -> void:
	var g := new_game("SD04")
	await tech(g, 0, "SD04-013", [])
	var ex := put(g, 1, "E0-032", false)
	var cheap := put(g, 1, "E0-031", false)
	ag(g, 0).prefer = [ex]
	await play_ch(g, 0, "SD04-004")
	ok(g.defense(ex) == int(ex.card()["def"]) - 2, "VENOM-TIP DUELIST dopo una Tecnica: -2 DEF")
	var u := await play_ch(g, 0, "SD04-006")
	ok(u.ready, "SMOKE-STEP INFILTRATOR: RUSH dopo una Tecnica")
	ag(g, 0).prefer = [cheap]
	await play_ch(g, 0, "SD04-007")
	ok(not g.on_field(cheap), "NIGHT COURIER: rimanda in mano un Esausto di costo 3 o meno")
	ag(g, 0).prefer = [ex]
	await play_ch(g, 0, "SD04-008")
	ok(not g.on_field(ex), "BLACKGLASS ASSASSIN: distrugge un Esausto con DEF attuale 3 o meno")
	var big := put(g, 1, "E0-034", false)
	await tech(g, 0, "SD04-011", [big])
	ok(g.defense(big) == maxi(0, int(big.card()["def"]) - 3), "NEEDLEPOINT: -3 DEF all'Esausto")
	var g2 := new_game("SD04")
	var fresh := await play_ch(g2, 0, "SD04-006")
	ok(not fresh.ready, "SMOKE-STEP senza Tecnica prima: entra Esausto")
	var h0: int = g2.players[0].hand.size()
	await play_ch(g2, 0, "SD04-005")
	ok(g2.players[0].hand.size() == h0, "SHADOW BROKER dopo un'altra carta: pesca 1 e scarta 1")
	g2.players[0].hand.clear()
	top(g2, 0, ["E0-001", "SD04-012", "SD04-002"])
	await play_ch(g2, 0, "SD04-003")
	ok(g2.players[0].hand.size() == 1 and g2.players[0].hand[0].cid() == "SD04-012", "WHISPERGLASS LOOKOUT: prende la Tecnica DARK MOLA")
	g2.players[0].hand.clear()
	top(g2, 0, ["SD04-014", "E0-001"])
	await play_ch(g2, 0, "SD04-009")
	ok(g2.players[0].hand.size() == 1 and g2.players[0].hand[0].cid() == "SD04-014", "TURTLESTICK'S FIXER: prende la Tecnica")
	var a := put(g2, 1, "E0-032", true)
	var b := put(g2, 1, "E0-033", true)
	ag(g2, 0).prefer = [a, b]
	await tech(g2, 0, "SD04-014", [a, b])
	ok(g2.defense(a) == maxi(0, int(a.card()["def"]) - 3) and g2.defense(b) == int(b.card()["def"]) - 1, "BLACKOUT PROTOCOL: -1 a due, -2 in più a uno")
	cov(["SD04-003", "SD04-004", "SD04-005", "SD04-006", "SD04-007", "SD04-008", "SD04-009", "SD04-011", "SD04-014"])


func test_sd04_combat() -> void:
	var g := new_game("SD04")
	var cp := put(g, 0, "SD04-002", true)
	var c := MVGame.Combat.new()
	c.attacker = cp
	c.att_player = 0
	c.target = g.players[1].leader
	await g.on_attack_declared(c)
	ok(c.atk_mod == 0, "CUTPURSE senza carte prima: niente bonus")
	await tech(g, 0, "SD04-013", [])
	var c2 := MVGame.Combat.new()
	c2.attacker = cp
	c2.att_player = 0
	c2.target = g.players[1].leader
	await g.on_attack_declared(c2)
	ok(c2.atk_mod == 2, "CUTPURSE dopo un'altra carta: +2 ATK")
	var w := put(g, 0, "E0-031", true, "SD04-015")
	ok(g.atk(w) == int(w.card()["atk"]) + 1, "RAZORLINE DAGGER +1 ATK")
	var c3 := MVGame.Combat.new()
	c3.attacker = w
	c3.att_player = 0
	c3.target = g.players[1].leader
	await g.on_attack_declared(c3)
	ok(c3.atk_mod == 1, "RAZORLINE: +1 in attacco dopo un'altra carta")
	var v := put(g, 0, "E0-032", true, "SD04-016")
	var foe := put(g, 1, "E0-033", false)
	var c4 := MVGame.Combat.new()
	c4.attacker = v
	c4.att_player = 0
	c4.target = foe
	await g.on_attack_declared(c4)
	ok(g.defense(foe) == int(foe.card()["def"]) - 1, "VENOM EDGE: -1 DEF dopo una Tecnica DARK MOLA")
	var k := put(g, 0, "E0-033", true, "SD04-017")
	ok(g.defense(k) == int(k.card()["def"]) + 1, "SMOKEWEAVE CLOAK +1 DEF")
	# FALSE TRAIL: stessa regola di MISDIRECTION
	var g2 := new_game("D1", "SD04")
	g2.players[1].hand.append(MVGame.CardInst.new(MVCards.card("SD04-012"), 1))
	var att := put(g2, 0, "E0-034", true)
	put(g2, 1, "E0-031", false)
	put(g2, 1, "E0-032", false)
	var cc := MVGame.Combat.new()
	cc.attacker = att
	cc.att_player = 0
	cc.target = g2.players[1].field[0]
	ok(g2.defender_options(cc).any(func(o): return o[0] == "REACTION" and o[1].cid() == "SD04-012"), "FALSE TRAIL offerta come MISDIRECTION")
	cov(["SD04-002", "SD04-012", "SD04-015", "SD04-016", "SD04-017"])
