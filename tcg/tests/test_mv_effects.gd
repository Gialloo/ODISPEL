extends SceneTree
## Closed Alpha, Card Engine (audit punto 3): ogni carta con un testo fa quello che dice il testo.
## Per ogni carta un tavolo minimo, la carta giocata o il suo evento provocato, poi il controllo dell'effetto
## (statistiche, stato Pronto/Esausto, zona, Energia, mazzo). Carte con sole keyword: provate in test_mv_rules.gd.
## godot --headless -s tests/test_mv_effects.gd

var passed := 0
var failed := 0
var fails: Array = []
var _cur := ""
var covered := {}


class Yes extends MVAI:
	## Dice sì a ogni abilità facoltativa e sceglie i bersagli indicati in `prefer` (se ci sono).
	var prefer: Array = []
	var block := false
	var redirect_to = null
	var veil := true
	var bottom := true
	func choose_targets(_g, _p, _key, options, n):
		var r: Array = []
		for x in prefer:
			if x in options and r.size() < n:
				r.append(x)
		for x in options:
			if r.size() < n and not x in r:
				r.append(x)
		return r
	func want_bonus(_g, _p, _c, _src := ""): return true
	func want_def_bonus(_g, _p, _c, _src := ""): return true
	func want_veil(_g, _u): return veil
	func bottom_top(_g, _p, _i): return bottom
	func order_top(_g, _p, two): return two[1]
	func mirror_trap(_g, _t, alts): return alts[0]
	func mirror_sigil(_g, _t, alts): return alts[0]
	func choose_counter(_g, _d, _c): return "COUNTER"
	func choose_redirect(_g, _d, _c, opts, _forced):
		if redirect_to != null and redirect_to in opts:
			return redirect_to
		return null
	var quick := false
	func want_mask(_g, _m, _top): return true
	var burst := true
	func want_burst(_g, _p, _i): return burst
	func defender_response(_g, _d, _c, options):
		for o in options:
			if quick and String(o[0]) == "QUICK":
				return o
			if block and String(o[0]) == "BLOCK":
				return o
			if redirect_to != null and String(o[0]) == "REACTION":
				return o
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


func _agent() -> Yes:
	var a := Yes.new()
	a.think_delay = 0.0
	return a


func new_game(l0 := "A1", l1 := "D1") -> MVGame:
	var k0 := MVCards.deck(l0)
	var k1 := MVCards.deck(l1)
	var g := MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [_agent(), _agent()], 1)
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
	return await g.play_character(p, hand(g, p, cid))


func tech(g: MVGame, p: int, cid: String, targets: Array = []) -> bool:
	return await g.play_technique(p, hand(g, p, cid), targets)


func on(g: MVGame, u) -> bool:
	return g.on_field(u)


func _run() -> void:
	MVCards.load_all()
	var t0 := Time.get_ticks_msec()
	for m in get_method_list():
		var n := String(m["name"])
		if n.begins_with("test_"):
			_cur = n
			await call(n)
	# copertura: ogni carta di E0 con un testo deve comparire in almeno una prova
	var missing: Array = []
	for c in MVCards.cards.values():
		if String(c.get("set", "E0")) != "E0":   # le carte dei Special Deck hanno la loro prova: tests/test_mv_special.gd
			continue
		if String(c.get("text", "")) != "" and not covered.has(String(c["id"])):
			missing.append(String(c["id"]))
	_cur = "copertura"
	ok(missing.is_empty(), "carte con testo senza prova: %s" % str(missing))
	print("TEST EFFETTI CARTE (motore Godot): %d controlli superati, %d falliti, %d carte coperte, %d ms" % [passed, failed, covered.size(), Time.get_ticks_msec() - t0])
	for f in fails:
		print("  FALLITO: ", f)
	quit(0 if failed == 0 else 1)


# ================================================================== ASSAULT

func test_003_ash_hound() -> void:
	cov(["E0-003"])
	var g := new_game()
	var a := put(g, 0, "E0-003")                     # 2/2: +1 contro un Personaggio
	var t := put(g, 1, "E0-033", false)              # DEF 3
	await g.declare_attack(0, a, t)
	ok(not on(g, t), "+1 ATK contro un Personaggio: 3 distrugge DEF 3")
	var c := MVGame.Combat.new()
	var a2 := put(g, 0, "E0-003")
	c.attacker = a2
	c.att_player = 0
	c.target = g.players[1].leader
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	await g.on_attack_declared(c)
	ok(c.atk_mod == 0, "contro il Champion nessun bonus")


func test_007_breakneck() -> void:
	cov(["E0-007"])
	var g := new_game()
	var a := put(g, 0, "E0-007")                     # 2/2 +1
	var t := put(g, 1, "E0-033", false)              # DEF 3
	await g.declare_attack(0, a, t)
	ok(not on(g, t), "+1 ATK quando attacca")


func test_010_warpath() -> void:
	cov(["E0-010"])
	var g := new_game()
	var a := put(g, 0, "E0-010")
	var o := put(g, 0, "E0-001")
	var t := put(g, 1, "E0-033", false)
	ag(g, 0).prefer = [o]
	var base := g.atk(o)
	await g.declare_attack(0, a, t)
	ok(g.atk(o) == base + 1, "un altro Personaggio alleato +1 ATK fino a fine turno")


func test_013_inferno_charger() -> void:
	cov(["E0-013"])
	var g := new_game()
	var o := put(g, 0, "E0-001")
	var base := g.atk(o)
	var u := await play_ch(g, 0, "E0-013")
	ok(g.atk(o) == base + 1 and g.atk(u) == 4, "All'ingresso: un altro alleato +1 ATK")


func test_014_redline_commander() -> void:
	cov(["E0-014"])
	var g := new_game()
	put(g, 0, "E0-014")
	var a := put(g, 0, "E0-001")                     # 2/1
	var t := put(g, 1, "E0-033", false)              # DEF 3: 2 +1 (Comandante) = 3
	g.players[0].leader.card_data = MVCards.leader("E0-L02")   # niente bonus WARLORD
	g.players[1].leader.card_data = MVCards.leader("E0-L01")   # niente +1 DEF dell'ARBITER
	await g.declare_attack(0, a, t)
	ok(not on(g, t), "+1 ATK a un altro alleato che attacca")
	var a2 := put(g, 0, "E0-001")
	var t2 := put(g, 1, "E0-033", false)
	await g.declare_attack(0, a2, t2)
	ok(on(g, t2), "una volta per turno")


func test_014_commander_works_on_silenced_attacker() -> void:
	cov(["E0-049"])
	var g := new_game()
	put(g, 0, "E0-014")
	var a := put(g, 0, "E0-001")
	a.no_ability_until = g.turn                      # l'attaccante è silenziato, il Comandante no
	var t := put(g, 1, "E0-033", false)
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	await g.declare_attack(0, a, t)
	ok(not on(g, t), "il silenzio sull'attaccante non spegne il Comandante")


func test_015_crown_of_cinders() -> void:
	cov(["E0-015"])
	var g := new_game()
	var o1 := put(g, 0, "E0-001")
	var o2 := put(g, 0, "E0-003")
	var u := await play_ch(g, 0, "E0-015")
	ok(g.atk(o1) == 3 and g.atk(o2) == 3 and g.atk(u) == 6, "gli altri alleati +1 ATK")


func test_016_021_023_atk_techniques() -> void:
	cov(["E0-016", "E0-021", "E0-023", "E0-020"])
	var g := new_game()
	var u := put(g, 0, "E0-001")                     # 2
	var v := put(g, 0, "E0-003")                     # 2
	await tech(g, 0, "E0-016", [u])
	ok(g.atk(u) == 3, "IGNITION BURST +1")
	await tech(g, 0, "E0-021", [u])
	ok(g.atk(u) == 5, "RUSH OF ASH +2")
	await tech(g, 0, "E0-020", [u, v])
	ok(g.atk(u) == 6 and g.atk(v) == 3, "ALL-OUT STRIKE +1 a due")
	g.players[0].temp_energy = 10
	await tech(g, 0, "E0-023")
	ok(g.atk(u) == 8 and g.atk(v) == 5, "RED SUN +2 a tutti")
	g.phase = "end"
	for x in g.all_units():
		x.mods = x.mods.filter(func(m): return int(m[2]) > g.turn)
	ok(g.atk(u) == 2, "fino alla fine del turno")


func test_017_redline_command() -> void:
	cov(["E0-017"])
	var g := new_game()
	var u := put(g, 0, "E0-001")
	var r := put(g, 1, "E0-033", true)               # Pronto: di norma non attaccabile
	ok(not r in g.attack_targets(0, u), "senza la carta non attacca un Pronto")
	await tech(g, 0, "E0-017", [u])
	ok(g.atk(u) == 4 and r in g.attack_targets(0, u), "+2 ATK e può attaccare i Pronti")


func test_018_break_their_line() -> void:
	cov(["E0-018"])
	var g := new_game()
	var weak := put(g, 1, "E0-001")                  # DEF 1
	var strong := put(g, 1, "E0-033")                # DEF 3
	ok(not strong in g.technique_options(0, MVCards.card("E0-018")), "DEF 3 non è bersaglio")
	await tech(g, 0, "E0-018", [weak])
	ok(not on(g, weak), "distrugge DEF 2 o meno")


func test_block_reactions() -> void:
	cov(["E0-019", "E0-022", "E0-048", "E0-052", "E0-076"])
	for pair in [["E0-019", 2], ["E0-022", 4], ["E0-048", 3], ["E0-052", 5], ["E0-076", 2]]:
		var g := new_game()
		var a := put(g, 0, "E0-001")
		g.add_mod(a, "atk", 10)                      # 12
		var t := put(g, 1, "E0-033", false)          # DEF 3
		hand(g, 1, pair[0])
		ag(g, 1).block = true
		var before := g.atk(a)
		var c := MVGame.Combat.new()
		c.attacker = a
		c.att_player = 0
		c.target = t
		await g.defender_response(c)
		ok(c.atk_mod == -int(pair[1]) and c.defender_used == "BLOCK", "%s: BLOCK %d" % [pair[0], pair[1]])
		ok(g.atk(a, c) == before - int(pair[1]), "%s: ATK dell'attaccante ridotto" % pair[0])


func test_024_to_027_simple_equipment() -> void:
	cov(["E0-024", "E0-025", "E0-026", "E0-027", "E0-054", "E0-055", "E0-084", "E0-085", "E0-088"])
	var exp := {"E0-024": [3, 1], "E0-025": [3, 1], "E0-026": [3, 2], "E0-027": [4, 0], "E0-054": [2, 2],
		"E0-055": [2, 3], "E0-084": [2, 2], "E0-085": [3, 1], "E0-088": [3, 2]}
	for e in exp:
		var g := new_game()
		var u := put(g, 0, "E0-001")                 # 2/1
		var inst := hand(g, 0, e)
		await g.play_equipment(0, inst, u)
		ok(g.atk(u) == exp[e][0] and g.defense(u) == exp[e][1], "%s: ATK %d DEF %d (visti %d/%d)" % [e, exp[e][0], exp[e][1], g.atk(u), g.defense(u)])
	var g2 := new_game()
	var u2 := put(g2, 0, "E0-001", true, "E0-025")
	var r := put(g2, 1, "E0-033", true)
	ok(r in g2.attack_targets(0, u2), "SCORCH GREAVES dà BREACH")


func test_028_ember_engine() -> void:
	cov(["E0-028"])
	var g := new_game()
	var a := put(g, 0, "E0-001", true, "E0-028")
	var t := put(g, 1, "E0-001", false)
	var b0: int = g.players[0].bonus_energy
	await g.declare_attack(0, a, t)
	ok(g.players[0].bonus_energy == b0 + 1, "distruggendo in combattimento: +1 Energia temporanea")
	var a2 := put(g, 0, "E0-001", true, "E0-028")
	a2.equip = a.equip
	var t2 := put(g, 1, "E0-001", false)
	await g.declare_attack(0, a2, t2)
	ok(g.players[0].bonus_energy == b0 + 1, "una volta per turno")


func test_029_battle_standard() -> void:
	cov(["E0-029"])
	var g := new_game()
	var s := put(g, 0, "E0-001", true, "E0-029")
	ok(g.atk(s) == 3, "l'equipaggiato +1 ATK")
	var a := put(g, 0, "E0-001")                     # 2, +1 in attacco
	var t := put(g, 1, "E0-033", false)              # DEF 3
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	ok(g.atk(a) == 2, "fuori dagli attacchi nessun bonus")
	await g.declare_attack(0, a, t)
	ok(not on(g, t), "gli altri alleati +1 ATK nei loro attacchi finché è Pronto")


func test_030_crown_of_ash() -> void:
	cov(["E0-030"])
	var g := new_game()
	var a := put(g, 0, "E0-001", true, "E0-030")
	ok(g.atk(a) == 4 and g.defense(a) == 2, "+2 ATK +1 DEF")
	var c := MVGame.Combat.new()
	c.attacker = a
	c.att_player = 0
	c.target = g.players[1].leader
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	await g.on_attack_declared(c)
	ok(c.atk_mod == 1, "contro il Champion +1 ATK in più")


# ================================================================== DOMINION

func test_036_038_044_exhaust_on_enter() -> void:
	cov(["E0-036", "E0-038", "E0-044"])
	var g := new_game()
	var small := put(g, 1, "E0-001")                 # ATK 2
	var big := put(g, 1, "E0-013")                   # ATK 4
	await play_ch(g, 0, "E0-036")
	ok(not small.ready and big.ready, "LAWKEEPER: esausto ATK 2 o meno")
	var g2 := new_game()
	var three := put(g2, 1, "E0-010")                # ATK 3
	await play_ch(g2, 0, "E0-038")
	ok(not three.ready, "EDICT BEARER: ATK 3 o meno")
	var g3 := new_game()
	var x := put(g3, 1, "E0-001")
	var y := put(g3, 1, "E0-010")
	var z := put(g3, 1, "E0-013")
	await play_ch(g3, 0, "E0-044")
	ok(not x.ready and not y.ready and z.ready, "ETERNAL MAGISTRATE: fino a due, ATK 3 o meno")


func test_039_dawn_wall() -> void:
	cov(["E0-039"])
	var g := new_game()
	var a := put(g, 0, "E0-001")                     # 2
	var t := put(g, 1, "E0-039", false)              # 3/4
	await g.declare_attack(0, a, t)
	ok(on(g, t) and g.atk(t) == 4, "sopravvive in difesa: +1 ATK")


func test_040_golden_marshal() -> void:
	cov(["E0-040"])
	var g := new_game()
	var a := put(g, 0, "E0-040")                     # 4/5
	var c := MVGame.Combat.new()
	c.attacker = a
	c.att_player = 0
	c.target = g.players[1].leader
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	await g.on_attack_declared(c)
	ok(c.atk_mod == 0, "DEF stampata: nessun bonus")
	g.add_mod(a, "def", 1)
	var c2 := MVGame.Combat.new()
	c2.attacker = a
	c2.att_player = 0
	c2.target = g.players[1].leader
	await g.on_attack_declared(c2)
	ok(c2.atk_mod == 1, "DEF sopra la stampata: +1 ATK")


func test_043_crown_arbiter() -> void:
	cov(["E0-043"])
	var g := new_game()
	put(g, 1, "E0-043")
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	var a := put(g, 0, "E0-001")
	var c := MVGame.Combat.new()
	c.attacker = a
	c.att_player = 0
	c.target = g.players[1].leader
	await g.on_attack_declared(c)
	ok(c.atk_mod == -1, "l'attaccante avversario -1 ATK")
	var c2 := MVGame.Combat.new()
	c2.attacker = a
	c2.att_player = 0
	c2.target = g.players[1].leader
	await g.on_attack_declared(c2)
	ok(c2.atk_mod == 0, "una volta per turno")


func test_045_last_bulwark() -> void:
	cov(["E0-045"])
	# versione A (autore, 13/12/2026): finché è Pronto, per togliere un Sigillo al suo Champion serve +1 ATK
	var g := new_game()
	var L = g.players[1].leader
	L.card_data = MVCards.leader("E0-L02")           # ATK 4
	var b := put(g, 1, "E0-045")
	ok(MVCards.has_kw(b.card(), "INTERCEPT"), "ha INTERCEPT")
	ok(g.seal_threshold(L) == 5, "soglia del Sigillo 4 + 1")
	var a := put(g, 0, "E0-001", true, "E0-025")     # BREACH: può attaccare il Pronto, che intercetta
	ok(not L in g.attack_targets(0, a), "INTERCEPT protegge il Champion dagli attacchi")
	b.ready = false                                  # Esausto: niente abilità e niente INTERCEPT
	ok(g.seal_threshold(L) == 4, "Esausto: soglia normale")
	b.ready = true
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	var four := put(g, 0, "E0-013")                  # ATK 4: con il Baluardo Pronto non basta
	b.ready = true
	var s0: int = L.seals
	g.players[1].field.erase(b)                      # si attacca il Champion direttamente: tolgo l'INTERCEPT dal tavolo...
	var b2 := put(g, 1, "E0-045", true)
	b2.no_ability_until = -1
	b2.inst.card = b2.inst.card.duplicate()
	b2.inst.card["keywords"] = []                    # ...tenendo l'abilità, per provare solo la soglia
	await g.declare_attack(0, four, L)
	ok(L.seals == s0, "ATK 4 non toglie il Sigillo con il Baluardo Pronto")
	var five := put(g, 0, "E0-015")                  # ATK 6
	await g.declare_attack(0, five, L)
	ok(L.seals == s0 - 1, "ATK 6 lo toglie")
	var g2 := new_game()
	var L2 = g2.players[1].leader
	L2.card_data = MVCards.leader("E0-L02")
	var b3 := put(g2, 1, "E0-045")
	b3.no_ability_until = g2.turn                    # silenziato: soglia normale
	ok(g2.seal_threshold(L2) == 4, "silenziato: nessun +1")


func test_046_hold_the_line() -> void:
	cov(["E0-046"])
	var g := new_game()
	var u := put(g, 0, "E0-001")
	await tech(g, 0, "E0-046", [u])
	ok(g.defense(u) == 3, "+2 DEF")


func test_047_051_exhaust_techniques() -> void:
	cov(["E0-047", "E0-051"])
	var g := new_game()
	var s := put(g, 1, "E0-001")
	var b := put(g, 1, "E0-010")                     # ATK 3
	ok(not b in g.technique_options(0, MVCards.card("E0-047")), "RESTRAINING ORDER: ATK 3 non è bersaglio")
	await tech(g, 0, "E0-047", [s])
	ok(not s.ready, "RESTRAINING ORDER esaurisce")
	var g2 := new_game()
	var x := put(g2, 1, "E0-001")
	var y := put(g2, 1, "E0-010")
	await tech(g2, 0, "E0-051", [x, y])
	ok(not x.ready and not y.ready, "DOUBLE BIND: due bersagli")


func test_049_silence_decree() -> void:
	cov(["E0-049"])
	var g := new_game()
	var t := put(g, 1, "E0-039", false)              # sopravvive: +1 ATK
	await tech(g, 0, "E0-049", [t])
	var a := put(g, 0, "E0-001")
	await g.declare_attack(0, a, t)
	ok(g.atk(t) == 3, "abilità senza effetto fino a fine turno")
	ok(g.abilities_on(t) == false, "silenziato in questo turno")
	g.turn += 1
	ok(g.abilities_on(t), "il turno dopo torna normale")


func test_050_aegis_advance() -> void:
	cov(["E0-050"])
	var g := new_game()
	var u := put(g, 0, "E0-001")
	var v := put(g, 0, "E0-003")
	var w := put(g, 0, "E0-003")
	for x in [u, v, w]:
		g.add_mod(x, "def", 1)                       # tre alleati sopra la DEF stampata
	await tech(g, 0, "E0-050", [u])
	ok(g.atk(u) == 4, "+1 per alleato con DEF aumentata, massimo +2")


func test_053_final_verdict() -> void:
	cov(["E0-053"])
	var g := new_game()
	var ex := put(g, 1, "E0-010", false)             # costo 4, Esausto
	var rd := put(g, 1, "E0-010", true)
	ok(not rd in g.technique_options(0, MVCards.card("E0-053")), "un Pronto non è bersaglio")
	await tech(g, 0, "E0-053", [ex])
	ok(not on(g, ex), "distrugge un Esausto con costo 4 o meno")


func test_056_087_untargetable() -> void:
	cov(["E0-056", "E0-087"])
	var g := new_game()
	var s := put(g, 1, "E0-001", true, "E0-056")
	ok(g.defense(s) == 2, "MAGISTRATE'S SEAL +1 DEF")
	ok(not s in g.technique_options(0, MVCards.card("E0-047")), "non bersagliabile da Tecniche avversarie")
	var f := put(g, 1, "E0-001", true, "E0-087")
	ok(not f in g.technique_options(0, MVCards.card("E0-047")), "FALSE IDENTITY: non bersagliabile se Pronto")
	f.ready = false
	ok(f in g.technique_options(0, MVCards.card("E0-079")), "FALSE IDENTITY: Esausto sì")


func test_057_oathkeeper() -> void:
	cov(["E0-057"])
	var g := new_game()
	var t := put(g, 1, "E0-033", false, "E0-057")    # 2/4
	var a := put(g, 0, "E0-001")
	await g.declare_attack(0, a, t)
	ok(on(g, t) and g.atk(t) == 3, "sopravvive in difesa: +1 ATK")


func test_058_citadel() -> void:
	cov(["E0-058"])
	var g := new_game()
	var s := put(g, 0, "E0-001", true, "E0-058")
	var o := put(g, 0, "E0-001")
	ok(g.defense(s) == 2 and g.defense(o) == 2, "+1 DEF all'equipaggiato e agli altri finché è Pronto")
	s.ready = false
	ok(g.defense(o) == 1, "Esausto: niente bonus agli altri")


func test_059_aegis_engine() -> void:
	cov(["E0-059"])
	var g := new_game()
	var t := put(g, 1, "E0-033", false, "E0-059")    # DEF 3
	var a := put(g, 0, "E0-010")                     # 3: con -1 non distrugge
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	await g.declare_attack(0, a, t)
	ok(on(g, t), "l'attaccante -1 ATK")


func test_060_sovereign_bulwark() -> void:
	cov(["E0-060"])
	var g := new_game()
	var t := put(g, 1, "E0-001", false, "E0-060")    # 3/3
	ok(g.atk(t) == 3 and g.defense(t) == 3, "+1 ATK +2 DEF")
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	var a := put(g, 0, "E0-015")                     # 6
	await g.declare_attack(0, a, t)
	ok(on(g, t), "la prima distruzione in combattimento è evitata")
	var a2 := put(g, 0, "E0-015")
	await g.declare_attack(0, a2, t)
	ok(not on(g, t), "la seconda no")


# ================================================================== DECEPTION

func test_062_086_look_top() -> void:
	cov(["E0-062", "E0-086"])
	var g := new_game()
	var a := put(g, 0, "E0-062")
	var top = g.players[0].deck[0]
	var c := MVGame.Combat.new()
	c.attacker = a
	c.att_player = 0
	c.target = g.players[1].leader
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	await g.on_attack_declared(c)
	ok(g.players[0].deck[-1] == top, "MIRAGE COURIER: la prima carta va in fondo")
	var a2 := put(g, 0, "E0-001", true, "E0-086")
	var top2 = g.players[0].deck[0]
	var c2 := MVGame.Combat.new()
	c2.attacker = a2
	c2.att_player = 0
	c2.target = g.players[1].leader
	await g.on_attack_declared(c2)
	ok(g.players[0].deck[-1] == top2, "TRICKSTER'S TOKEN: la prima carta va in fondo")


func test_064_masked_informant() -> void:
	cov(["E0-064"])
	var g := new_game()
	await play_ch(g, 0, "E0-064")
	ok(g.players[1].hand_revealed_turn == g.turn, "l'avversario rivela la mano")


func test_066_echo_thief() -> void:
	cov(["E0-066"])
	var g := new_game()
	var d0 = g.players[0].deck[0]
	var d1 = g.players[0].deck[1]
	await play_ch(g, 0, "E0-066")
	ok(g.players[0].deck[0] == d1 and g.players[0].deck[-1] == d0, "una in cima, l'altra in fondo")


func test_067_misdirector() -> void:
	cov(["E0-067"])
	var g := new_game()
	var t := put(g, 1, "E0-067", false)
	var o := put(g, 1, "E0-033", false)
	ag(g, 1).redirect_to = o
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	var a := put(g, 0, "E0-013")                     # 4
	await g.declare_attack(0, a, t)
	ok(on(g, t) and not on(g, o), "attacco deviato su un altro Personaggio")


func test_071_080_random_discard() -> void:
	cov(["E0-071", "E0-080"])
	var g := new_game()
	hand(g, 1, "E0-001")
	hand(g, 1, "E0-003")
	await play_ch(g, 0, "E0-071")
	ok(g.players[1].hand.size() == 1 and g.players[1].discard.size() == 1, "DOUBLE AGENT: scarta una carta a caso")
	await tech(g, 0, "E0-080")
	ok(g.players[1].hand.is_empty(), "HAND OF SMOKE: scarta una carta a caso")


func test_072_mirror_wraith() -> void:
	cov(["E0-072"])
	var g := new_game()
	var w := put(g, 1, "E0-072")                     # ATK 3
	await tech(g, 0, "E0-051", [w])
	ok(w.ready, "il primo effetto avversario che la bersaglia è annullato")
	await tech(g, 0, "E0-051", [w])
	ok(not w.ready, "il secondo no")


func test_073_075_082_bounce() -> void:
	cov(["E0-073", "E0-075", "E0-082"])
	var g := new_game()
	var ex := put(g, 1, "E0-003", false)             # costo 2, Esausto
	await play_ch(g, 0, "E0-073")
	ok(not on(g, ex) and g.players[1].hand.size() == 1, "PARADOX HUNTER: Esausto costo 3 o meno in mano")
	var g2 := new_game()
	var five := put(g2, 1, "E0-013")                 # costo 5
	await play_ch(g2, 0, "E0-075")
	ok(not on(g2, five), "NULL SOVEREIGN: costo 5 o meno in mano")
	var g3 := new_game()
	var f := put(g3, 1, "E0-010", false)             # costo 4 Esausto
	await tech(g3, 0, "E0-082", [f])
	ok(not on(g3, f), "FRACTURED TIMELINE")


func test_074_grand_illusionist() -> void:
	cov(["E0-074"])
	var g := new_game()
	put(g, 1, "E0-074")
	var t := put(g, 1, "E0-001", false)
	var o := put(g, 1, "E0-033", false)
	ag(g, 1).redirect_to = o
	var a := put(g, 0, "E0-001")
	var c := MVGame.Combat.new()
	c.attacker = a
	c.att_player = 0
	c.target = t
	g.players[0].leader.card_data = MVCards.leader("E0-L02")
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	await g.on_attack_declared(c)
	ok(c.target == o and c.redirected, "attacco deviato")


func test_077_misdirection() -> void:
	cov(["E0-077"])
	var g := new_game()
	var t := put(g, 1, "E0-001", false)
	var o := put(g, 1, "E0-033", false)
	hand(g, 1, "E0-077")
	ag(g, 1).redirect_to = o
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	var a := put(g, 0, "E0-013")
	await g.declare_attack(0, a, t)
	ok(on(g, t) and not on(g, o), "REACTION: attacco deviato")


func test_078_vanishing_act() -> void:
	cov(["E0-078"])
	var g := new_game()
	var u := put(g, 0, "E0-001")
	await tech(g, 0, "E0-078", [u])
	ok(not on(g, u) and g.players[0].hand.size() == 1, "un alleato torna in mano")


func test_079_stolen_moment() -> void:
	cov(["E0-079"])
	var g := new_game()
	var t := put(g, 1, "E0-001", false)
	await tech(g, 0, "E0-079", [t])
	ok(t.skip_ready == 1, "non torna Pronto alla prossima Start Phase")


func test_081_mirror_trap() -> void:
	cov(["E0-081"])
	var g := new_game()
	var t := put(g, 1, "E0-001")
	var o := put(g, 1, "E0-003")
	hand(g, 1, "E0-081")
	await tech(g, 0, "E0-047", [t])
	ok(t.ready and not o.ready, "la Tecnica cambia bersaglio")


func test_083_perfect_deception() -> void:
	cov(["E0-083"])
	var g := new_game()
	var t := put(g, 1, "E0-039")
	await tech(g, 0, "E0-083", [t])
	ok(not g.abilities_on(t), "abilità spente subito")
	g.turn += 1
	g.active = 1
	ok(g.attack_targets(1, t).is_empty() and not g.abilities_on(t), "nel turno dell'avversario non attacca")
	g.turn += 1
	ok(g.abilities_on(t), "poi torna normale")


func test_089_mirror_sigil() -> void:
	cov(["E0-089"])
	var g := new_game()
	var t := put(g, 1, "E0-001", true, "E0-089")
	var o := put(g, 1, "E0-003")
	await tech(g, 0, "E0-047", [t])
	ok(t.ready and not o.ready, "il bersaglio cambia")


func test_090_veil() -> void:
	cov(["E0-090"])
	var g := new_game()
	var t := put(g, 1, "E0-001", false, "E0-090")
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	var a := put(g, 0, "E0-013")
	await g.declare_attack(0, a, t)
	ok(not on(g, t) and g.players[1].hand.size() == 1 and g.players[1].discard.size() == 1, "torna in mano invece di essere distrutto")


func test_zero_atk_attacker_no_free_strike_back() -> void:
	# regole 0.6: senza COUNTER o SPIKES nessun contrattacco, neanche se l'attaccante ha ATK 0
	var g := new_game()
	var a := put(g, 0, "E0-001")                     # 2/1
	g.add_mod(a, "atk", -5)
	var t := put(g, 1, "E0-003", false)              # 2/2 senza keyword
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	await g.declare_attack(0, a, t)
	ok(on(g, a), "ATK 0: il difensore senza keyword non contrattacca")
	var g2 := new_game()
	var a2 := put(g2, 0, "E0-001")
	g2.add_mod(a2, "atk", -5)
	var t2 := put(g2, 1, "E0-038", false)            # SPIKES DEF 5
	g2.players[1].leader.card_data = MVCards.leader("E0-L01")
	await g2.declare_attack(0, a2, t2)
	ok(not on(g2, a2), "ATK 0: SPIKES contrattacca")


# ================================================================== Champion

func test_champion_powers() -> void:
	cov(["E0-L01", "E0-L02", "E0-L03"])
	var g := new_game()
	var a := put(g, 0, "E0-001")                     # 2 +1 WARLORD
	var t := put(g, 1, "E0-033", false)              # DEF 3
	g.players[0].leader.card_data = MVCards.leader("E0-L01")
	g.players[1].leader.card_data = MVCards.leader("E0-L01")
	await g.declare_attack(0, a, t)
	ok(not on(g, t), "WARLORD: +1 ATK al Personaggio che attacca")
	var g2 := new_game()
	var a2 := put(g2, 0, "E0-010")                   # 3
	var t2 := put(g2, 1, "E0-033", false)            # DEF 3 +1 ARBITER
	g2.players[0].leader.card_data = MVCards.leader("E0-L02")
	g2.players[1].leader.card_data = MVCards.leader("E0-L02")
	await g2.declare_attack(0, a2, t2)
	ok(on(g2, t2), "GOLDEN ARBITER: +1 DEF al Personaggio attaccato")
	var g3 := new_game()
	var a3 := put(g3, 0, "E0-013")
	var t3 := put(g3, 1, "E0-001", false)
	var o3 := put(g3, 1, "E0-033", false)
	g3.players[0].leader.card_data = MVCards.leader("E0-L02")
	g3.players[1].leader.card_data = MVCards.leader("E0-L03")
	ag(g3, 1).redirect_to = o3
	await g3.declare_attack(0, a3, t3)
	ok(on(g3, t3) and not on(g3, o3), "VEILED REGENT: REDIRECT")


func test_champion_values_v1_3() -> void:
	# v1.3 (autore, 13/12/2026): WARLORD ATK 4, GOLDEN ARBITER 4 Sigilli, REGENT invariato
	ok(int(MVCards.leader("E0-L01")["atk"]) == 4, "WARLORD ATK 4")
	ok(int(MVCards.leader("E0-L02")["seals"]) == 4, "ARBITER 4 Sigilli")
	ok(int(MVCards.leader("E0-L03")["atk"]) == 4 and int(MVCards.leader("E0-L03")["seals"]) == 5, "REGENT 4 ATK, 5 Sigilli")
	var k := MVCards.deck("D1")
	var k2 := MVCards.deck("A1")
	var g := MVGame.new([k["cards"], k2["cards"]], [k["leader"], k2["leader"]], [_agent(), _agent()], 7)
	ok(g.players[0].leader.seals == 4 and g.players[1].leader.seals == 5, "a inizio partita i Sigilli vengono dai dati")


func _leader(g: MVGame, p: int, lid: String) -> void:
	g.players[p].leader.card_data = MVCards.leader(lid)


func _combat(a, p: int, t) -> MVGame.Combat:
	var c := MVGame.Combat.new()
	c.attacker = a
	c.att_player = p
	c.target = t
	return c


func test_091_ember_decoy() -> void:
	cov(["E0-091"])
	var g := new_game()
	await play_ch(g, 0, "E0-091")
	var a := put(g, 1, "E0-001")
	g.turn = 4
	g.active = 1
	ok(not g.players[0].leader in g.attack_targets(1, a), "il Champion non si può attaccare nel turno avversario")
	g.turn = 6
	ok(g.players[0].leader in g.attack_targets(1, a), "dal turno avversario successivo si può di nuovo")


func test_092_oath_of_shadows() -> void:
	cov(["E0-092"])
	var g := new_game()
	var t := put(g, 1, "E0-001", false)
	var r := put(g, 1, "E0-003", true)
	ok(g.technique_options(0, MVCards.card("E0-092")) == [t], "solo i Personaggi Esausti sono bersagli")
	await tech(g, 0, "E0-092", [t])
	ok(t.skip_ready == 1 and r.skip_ready == 0, "non torna Pronto alla prossima Start Phase")


func _break_seal_with(g: MVGame, sealcid: String) -> void:
	g.players[1].seal_cards.append(MVGame.CardInst.new(MVCards.card(sealcid), 1))
	var a := put(g, 0, "E0-012")
	a.mods.append(["atk", 10, 99])
	await g.declare_attack(0, a, g.players[1].leader)


func test_burst_character() -> void:
	cov(["E0-001", "E0-002", "E0-004", "E0-005", "E0-031", "E0-032", "E0-033", "E0-061", "E0-063"])
	for cid in ["E0-001", "E0-002", "E0-004", "E0-005", "E0-031", "E0-032", "E0-033", "E0-061", "E0-063"]:
		var g := new_game()
		var s0: int = g.players[1].leader.seals
		await _break_seal_with(g, cid)
		var u = g.players[1].field.filter(func(x): return x.cid() == cid)
		ok(g.players[1].leader.seals == s0 - 1, "%s: il Sigillo si rompe" % cid)
		ok(u.size() == 1 and not u[0].ready, "%s: BURST lo mette in campo Esausto" % cid)
		ok(g.players[1].discard.filter(func(x): return x.cid() == cid).is_empty(), "%s: non va negli scarti" % cid)
	var g2 := new_game()
	ag(g2, 1).burst = false
	await _break_seal_with(g2, "E0-001")
	ok(g2.players[1].field.is_empty() and g2.players[1].discard.size() == 1, "chi rinuncia al BURST scarta la carta")
	var g3 := new_game()
	await _break_seal_with(g3, "E0-019")
	ok(g3.players[1].field.is_empty(), "una carta senza BURST va negli scarti")


func test_burst_technique() -> void:
	var g := new_game()
	await _break_seal_with(g, "E0-080")
	ok(g.stats.get("bursts", 0) == 1, "HAND OF SMOKE in BURST si risolve")
	var g2 := new_game()
	var t := put(g2, 0, "E0-031")
	await _break_seal_with(g2, "E0-047")
	ok(not t.ready, "RESTRAINING ORDER in BURST esaurisce un Personaggio avversario")
	ok(g2.players[1].discard.size() == 1, "la Tecnica in BURST va poi negli scarti")


func test_094_redline_bannerman() -> void:
	cov(["E0-094"])
	var mods: Array = []
	for att in ["E0-094", "E0-005"]:
		var g := new_game()
		var b := put(g, 0, att)
		put(g, 0, "E0-001")
		put(g, 0, "E0-014")
		put(g, 0, "E0-002")
		var c := MVGame.Combat.new()
		c.attacker = b
		c.att_player = 0
		c.target = g.players[1].leader
		await g.on_attack_declared(c)
		mods.append(c.atk_mod)
	ok(mods[0] - mods[1] == 2, "+1 ATK per ognuno dei 2 altri Linea Rossa (Brace non conta), era %d" % (mods[0] - mods[1]))


func test_095_ashfall_caller() -> void:
	cov(["E0-095"])
	var g := new_game()
	for cid in ["E0-002", "E0-011", "E0-012"]:
		g.players[0].discard.append(MVGame.CardInst.new(MVCards.card(cid), 0))
	await tech(g, 0, "E0-095")
	ok(g.players[0].hand.size() == 1 and g.players[0].hand[0].cid() == "E0-011", "torna in mano il Brace più costoso")


func test_096_high_edict() -> void:
	cov(["E0-096"])
	var g := new_game()
	var t2 := put(g, 1, "E0-005")
	ok(g.technique_options(0, MVCards.card("E0-096")).is_empty(), "senza Corte nessun bersaglio")
	put(g, 0, "E0-035")
	put(g, 0, "E0-036")
	ok(t2 in g.technique_options(0, MVCards.card("E0-096")), "con 2 Corte bersaglia ATK 2 o meno")
	await tech(g, 0, "E0-096", [t2])
	ok(not t2.ready, "il bersaglio viene esaurito")


func test_097_bastion_architect() -> void:
	cov(["E0-097"])
	var g := new_game()
	var b := put(g, 0, "E0-034")
	var o := put(g, 0, "E0-031")
	var d0 := g.defense(b)
	var o0 := g.defense(o)
	var arch := put(g, 0, "E0-097")
	ok(g.defense(b) == d0 + 1 and g.defense(o) == o0, "+1 DEF solo al Bastione")
	ok(g.defense(arch) == 5 + (1 if arch.ready and g.has_kw(arch, "FORTIFY") else 0), "non si dà il bonus da solo")


func test_098_hall_of_mirrors() -> void:
	cov(["E0-098"])
	var g := new_game()
	var m := put(g, 1, "E0-072", true, "E0-098")
	var c := MVGame.Combat.new()
	c.att_player = 0
	c.attacker = put(g, 0, "E0-001")
	c.target = m
	var mis := MVGame.CardInst.new(MVCards.card("E0-077"), 1)
	ok(g.reaction_cost(1, mis, c) == 0, "prima REDIRECT del turno gratis")
	g.players[1].mirrors_turn = g.turn
	ok(g.reaction_cost(1, mis, c) == int(mis.card["cost"]), "la seconda costa normale")
	var n := put(g, 1, "E0-061", true, "E0-098")
	c.target = n
	g.players[1].mirrors_turn = -1
	ok(g.reaction_cost(1, mis, c) == int(mis.card["cost"]), "non vale fuori dagli Specchi")


func test_099_veilmaster() -> void:
	cov(["E0-099"])
	var g := new_game()
	var dk: Array = g.players[0].deck
	dk.push_front(MVGame.CardInst.new(MVCards.card("E0-002"), 0))
	dk.push_front(MVGame.CardInst.new(MVCards.card("E0-070"), 0))
	dk.push_front(MVGame.CardInst.new(MVCards.card("E0-061"), 0))
	var n0 := dk.size()
	await play_ch(g, 0, "E0-099")
	ok(g.players[0].hand.size() == 1 and g.players[0].hand[0].cid() == "E0-070", "prende il Velo più costoso")
	ok(dk.size() == n0 - 1 and dk[-1].cid() == "E0-002", "le altre in fondo")


func test_093_siege_banner() -> void:
	cov(["E0-093"])
	var g := new_game()
	var u := put(g, 0, "E0-001", true, "E0-093")
	put(g, 0, "E0-039")
	put(g, 0, "E0-041")
	put(g, 0, "E0-003")
	var n := 0
	for o in g.players[0].field:
		if int(o.card()["def"]) >= 4:
			n += 1
	ok(n == 2 and g.atk(u) == 2 + n, "+1 ATK per ogni tuo Personaggio con DEF stampata 4 o più (%d)" % g.atk(u))


func test_quick_techniques() -> void:
	for cid in ["E0-016", "E0-046", "E0-078"]:
		var g := new_game()
		var a := put(g, 0, "E0-001")
		var t := put(g, 1, "E0-039")
		hand(g, 1, cid)
		ag(g, 1).quick = true
		var atk0 := g.atk(t)
		var def0 := g.defense(t)
		var c := _combat(a, 0, t)
		await g.defender_response(c)
		ok(c.defender_used == "QUICK", "%s: si gioca come RAPIDA quando un Personaggio è attaccato" % cid)
		match cid:
			"E0-016": ok(g.atk(t) == atk0 + 1, "E0-016 RAPIDA: +1 ATK al Personaggio attaccato")
			"E0-046": ok(g.defense(t) == def0 + 2, "E0-046 RAPIDA: +2 DEF al Personaggio attaccato")
			"E0-078": ok(not on(g, t) and t.inst in g.players[1].hand, "E0-078 RAPIDA: il Personaggio attaccato torna in mano")
	var g2 := new_game()
	hand(g2, 1, "E0-046")
	ag(g2, 1).quick = true
	var c2 := _combat(put(g2, 0, "E0-001"), 0, g2.players[1].leader)
	ok(g2.defender_options(c2).is_empty(), "RAPIDA non si usa quando è attaccato il Champion")


func test_awaken_twice_per_turn() -> void:
	var g := new_game()
	g.players[1].leader.seals = 3
	var a := put(g, 0, "E0-015")
	g.add_mod(a, "atk", 10)
	await g.declare_attack(0, a, g.players[1].leader)
	ok(g.players[1].leader.seals == 2 and g.players[1].awakened, "a 2 Sigilli il Champion si risveglia")
	ok(g.leader_uses(1) == 2 and g.leader_uses(0) == 1, "abilità due volte per turno solo per chi si è risvegliato")
	g.use_leader_once(1, "x")
	ok(not g.once_used_leader(1, "x"), "dopo un uso ne resta un altro")
	g.use_leader_once(1, "x")
	ok(g.once_used_leader(1, "x"), "dopo due usi è finita per il turno")
	g.turn += 1
	ok(not g.once_used_leader(1, "x"), "il turno dopo riparte")


func test_leader_cinder_matriarch() -> void:
	var g := new_game()
	_leader(g, 1, "E0-L04")
	var h0: int = g.players[1].hand.size()
	var t := put(g, 1, "E0-001", false)
	var t2 := put(g, 1, "E0-002", false)
	await g.destroy(t, "combat")
	await g.destroy(t2, "combat")
	ok(g.players[1].hand.size() == h0 + 1, "pesca 1 carta, una volta per turno")
	var t3 := put(g, 1, "E0-001", false)
	await g.destroy(t3, "effect")
	ok(g.players[1].hand.size() == h0 + 1, "non pesca se la distruzione non è in combattimento")


func test_leader_iron_chancellor() -> void:
	var g := new_game()
	_leader(g, 0, "E0-L05")
	var big := put(g, 0, "E0-038")       # DEF 5
	var small := put(g, 0, "E0-039")     # DEF 4
	ok(g.has_kw(big, "FORTIFY") and not g.has_kw(small, "FORTIFY"), "FORTIFY ai Personaggi con DEF stampata 5 o più")
	ok(g.defense(big) == 6, "FORTIFY dà +1 DEF finché è Pronto")


func test_leader_mask_of_a_thousand() -> void:
	var g := new_game()
	_leader(g, 1, "E0-L06")
	var top: MVGame.CardInst = g.players[0].deck[0]
	await tech(g, 0, "E0-016", [put(g, 0, "E0-001")])
	ok(g.players[0].deck[-1] == top and g.players[0].deck[0] != top, "la prima carta del mazzo avversario va in fondo")
	var top2: MVGame.CardInst = g.players[0].deck[0]
	await tech(g, 0, "E0-016", [g.players[0].field[0]])
	ok(g.players[0].deck[0] == top2, "una volta per turno")


func test_exalted_all() -> void:
	## Regole 1.3: ogni carta E0 con EXALTED fa quello che dice, e solo con le Energie richieste.
	for c in MVCards.cards.values():
		if String(c.get("set", "E0")) != "E0" or int(c.get("exalted", 0)) <= 0:
			continue
		var cid := String(c["id"])
		cov([cid])
		var g := new_game()
		g.players[0].temp_energy = 10
		var u := put(g, 0, cid)
		var foe := put(g, 1, "E0-031")                  # 1/2, Pronto
		var other := put(g, 0, "E0-031")
		var need := int(c["exalted"])
		for i in need - 1:
			g.charge(0, u)
		ok(not g.exalted_on(u), "%s: spento sotto le Energie richieste" % cid)
		var d_other := g.defense(other)
		var d_self := g.defense(u)
		g.charge(0, u)
		ok(g.exalted_on(u), "%s: acceso con %d Energie" % [cid, need])
		var v := int(c.get("exalted_v", 1))
		var fx := String(c["exalted_fx"])
		if fx == "def_self":
			ok(g.defense(u) == d_self + v, "%s: +%d DEF" % [cid, v])
			continue
		if fx == "def_others":
			ok(g.defense(other) == d_other + v, "%s: gli altri +%d DEF" % [cid, v])
			continue
		var h0: int = g.players[0].hand.size()
		var oh: int = g.players[1].hand.size()
		var cb := MVGame.Combat.new()
		cb.attacker = u
		cb.att_player = 0
		cb.target = foe
		await g.on_attack_declared(cb)
		match fx:
			"atk":
				ok(cb.atk_mod >= v, "%s: +%d ATK in combattimento" % [cid, v])
			"draw":
				ok(g.players[0].hand.size() >= h0 + v, "%s: pesca %d" % [cid, v])
			"breach":
				ok(u.breach_until == g.turn, "%s: BREACH" % cid)
			"pierce":
				ok(cb.def_mod <= -v, "%s: bersaglio -%d DEF" % [cid, v])
			"discard":
				ok(g.players[1].hand.size() == maxi(0, oh - v), "%s: l'avversario scarta" % cid)
			"exhaust":
				ok(not foe.ready, "%s: rende Esausto" % cid)
