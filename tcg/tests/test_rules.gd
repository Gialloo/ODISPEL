extends SceneTree
## Test automatici delle regole. godot --headless --path . -s tests/test_rules.gd

var passed := 0
var failed := 0


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FALLITO: " + name)


func filler(id: String = "S01-049", n: int = 40) -> Array:
	var out: Array = []
	for i in n:
		out.append(id)
	return out


## Partita pronta: mulligan fatti, turno 1 del giocatore 0.
func ready_game(l0: String = "razor", l1: String = "varen", d0: Array = [], d1: Array = []) -> RulesEngine:
	var eng := RulesEngine.new()
	eng.setup(l0, d0 if not d0.is_empty() else filler(), l1, d1 if not d1.is_empty() else filler(), 42, 0)
	eng.apply({"type": "mulligan", "p": 0, "uids": []})
	eng.apply({"type": "mulligan", "p": 1, "uids": []})
	return eng


## Mette in mano al giocatore una carta (istanza nuova).
func give(eng: RulesEngine, p: int, id: String) -> int:
	var uid := eng.state.new_uid()
	eng.state.players[p].hand.append({"uid": uid, "id": id, "printing": id})
	return uid


## Mette in campo un Personaggio pronto.
func put(eng: RulesEngine, p: int, id: String, ready: bool = true) -> GameState.Unit:
	var c := CardDB.card(id)
	var u := GameState.Unit.new()
	u.uid = eng.state.new_uid()
	u.card_id = id
	u.printing = id
	u.owner = p
	u.base_atk = int(c["atk"])
	u.base_def = int(c["def"])
	u.keywords = c.get("keywords", [])
	u.exhausted = not ready
	eng.state.players[p].field.append(u)
	return u


func _init() -> void:
	CardDB.load_all()
	test_setup_and_mulligan()
	test_energy()
	test_first_player_no_draw()
	test_hand_limit()
	test_field_limit()
	test_exhaustion()
	test_attack_binary()
	test_intercept()
	test_block()
	test_reactions_priority_lifo()
	test_buffs()
	test_equipment()
	test_seals_and_victory()
	test_deck_out()
	test_deck_validation()
	test_passives_and_techniques()
	test_effects()
	print("TEST REGOLE: %d superati, %d falliti" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_setup_and_mulligan() -> void:
	var eng := RulesEngine.new()
	eng.setup("razor", filler(), "nyx", filler(), 7, 0)
	check(eng.state.players[0].hand.size() == 5 and eng.state.players[1].hand.size() == 5, "mano iniziale di 5")
	check(eng.state.players[0].deck.size() == 35, "mazzo a 35 dopo la mano iniziale")
	check(eng.decision_kind() == "mulligan" and eng.acting_player() == 0, "mulligan del giocatore 0")
	var two := [eng.state.players[0].hand[0]["uid"], eng.state.players[0].hand[1]["uid"]]
	check(eng.apply({"type": "mulligan", "p": 0, "uids": two}), "mulligan di 2 carte")
	check(eng.state.players[0].hand.size() == 5 and eng.state.players[0].deck.size() == 35, "dopo il mulligan la mano resta di 5")
	check(not eng.apply({"type": "mulligan", "p": 0, "uids": []}), "un solo mulligan")
	check(eng.apply({"type": "mulligan", "p": 1, "uids": []}), "mulligan del giocatore 1")
	check(eng.decision_kind() == "main" and eng.state.active == 0 and eng.state.turn == 1, "parte il turno 1")


func test_energy() -> void:
	var eng := ready_game()
	var exp := [2, 3, 4, 5, 6, 6, 6]
	var ok := true
	for i in exp.size():
		var p0: GameState.PlayerState = eng.state.players[0]
		if p0.energy_max != exp[i] or p0.energy != exp[i]:
			ok = false
		eng.state.players[0].hand.clear()
		eng.state.players[1].hand.clear()
		eng.apply({"type": "end_turn", "p": 0})
		eng.apply({"type": "end_turn", "p": 1})
	check(ok, "Energia 2,3,4,5,6 e poi 6")
	# Energia inutilizzata persa: al turno dopo si riparte dal limite, non si accumula
	check(eng.state.players[0].energy == 6, "l'Energia non si accumula oltre il limite")


func test_first_player_no_draw() -> void:
	var eng := ready_game()
	check(eng.state.players[0].hand.size() == 5, "il primo giocatore non pesca al primo turno")
	eng.apply({"type": "end_turn", "p": 0})
	check(eng.state.players[1].hand.size() == 6, "il secondo giocatore pesca al suo primo turno")


func test_hand_limit() -> void:
	var eng := ready_game()
	give(eng, 0, "S01-049")
	give(eng, 0, "S01-049")
	give(eng, 0, "S01-049")
	check(eng.state.players[0].hand.size() == 8, "mano di 8")
	check(eng.apply({"type": "end_turn", "p": 0}), "fine turno con troppe carte")
	check(eng.decision_kind() == "discard" and int(eng.state.choices[0]["n"]) == 2, "deve scartare 2 carte")
	check(not eng.apply({"type": "discard", "p": 0, "uids": [eng.state.players[0].hand[0]["uid"]]}), "scarto con numero sbagliato rifiutato")
	var h: Array = eng.state.players[0].hand
	check(eng.apply({"type": "discard", "p": 0, "uids": [h[0]["uid"], h[1]["uid"]]}), "scarto di 2")
	check(eng.state.players[0].hand.size() == 6 and eng.state.active == 1, "mano a 6 e turno passato")


func test_field_limit() -> void:
	var eng := ready_game()
	var p0: GameState.PlayerState = eng.state.players[0]
	p0.energy = 20
	p0.energy_max = 20
	for i in 3:
		check(eng.apply({"type": "play", "p": 0, "uid": give(eng, 0, "S01-049")}), "evoca personaggio %d" % (i + 1))
	var extra := give(eng, 0, "S01-049")
	check(not eng.apply({"type": "play", "p": 0, "uid": extra}), "massimo 3 Personaggi")
	check(p0.field.size() == 3, "3 Personaggi in campo")
	check(p0.energy == 20 - 6, "costo pagato in Energia")


func test_exhaustion() -> void:
	var eng := ready_game()
	var p0: GameState.PlayerState = eng.state.players[0]
	p0.energy = 10
	var uid := give(eng, 0, "S01-049")
	eng.apply({"type": "play", "p": 0, "uid": uid})
	var u := eng.state.find_unit(uid)
	check(u.exhausted, "il Personaggio entra esausto")
	var foe_leader: int = eng.state.players[1].leader.uid
	check(not eng.apply({"type": "attack", "p": 0, "attacker": uid, "target": foe_leader}), "non attacca nel turno in cui entra")
	var sc := give(eng, 0, "S01-003")
	eng.apply({"type": "play", "p": 0, "uid": sc})
	check(not eng.state.find_unit(sc).exhausted, "Scatto: entra pronto")
	eng.state.players[1].hand.clear()
	check(eng.apply({"type": "attack", "p": 0, "attacker": sc, "target": foe_leader}), "Scatto attacca subito")
	check(eng.state.find_unit(sc).exhausted, "l'attaccante si esaurisce alla dichiarazione")
	check(not eng.apply({"type": "attack", "p": 0, "attacker": sc, "target": foe_leader}), "un solo attacco per turno")
	var lead: int = p0.leader.uid
	check(eng.apply({"type": "attack", "p": 0, "attacker": lead, "target": foe_leader}), "il Leader attacca")
	check(not eng.apply({"type": "attack", "p": 0, "attacker": lead, "target": foe_leader}), "il Leader attacca una volta per turno")
	eng.apply({"type": "end_turn", "p": 0})
	eng.state.players[1].hand.clear()
	eng.apply({"type": "end_turn", "p": 1})
	check(not eng.state.find_unit(sc).exhausted and not p0.leader.exhausted, "a inizio turno i combattenti si preparano")


func test_attack_binary() -> void:
	var eng := ready_game()
	eng.state.players[1].hand.clear()
	var e1 := put(eng, 1, "S01-049", false)   # 3/3
	var a := put(eng, 0, "S01-049")           # 3 ATK
	eng.apply({"type": "attack", "p": 0, "attacker": a.uid, "target": e1.uid})
	check(eng.state.find_unit(e1.uid) != null, "ATK uguale alla DEF: il bersaglio sopravvive")
	var a2 := put(eng, 0, "S01-051")          # 5 ATK
	eng.apply({"type": "attack", "p": 0, "attacker": a2.uid, "target": e1.uid})
	check(eng.state.find_unit(e1.uid) == null, "ATK superiore alla DEF: eliminato")
	check(eng.state.players[1].discard.size() == 1, "l'eliminato va negli scarti")
	check(eng.state.combat.is_empty(), "il combattimento finisce prima del successivo")


func test_intercept() -> void:
	var eng := ready_game()
	eng.state.players[1].hand.clear()
	var guard := put(eng, 1, "S01-052")       # 6/6 pronto
	var tired := put(eng, 1, "S01-049", false)
	var a := put(eng, 0, "S01-051")           # 5 ATK
	var fl: int = eng.state.players[1].leader.uid
	eng.apply({"type": "attack", "p": 0, "attacker": a.uid, "target": fl})
	check(eng.decision_kind() == "intercept" and eng.acting_player() == 1, "il difensore può intercettare")
	check(not (tired.uid in eng.interceptors(1)), "un esausto non intercetta")
	check(not (fl in eng.interceptors(1)), "il Leader non intercetta")
	check(eng.apply({"type": "intercept", "p": 1, "uid": guard.uid}), "intercettazione")
	check(guard.exhausted, "l'intercettore si esaurisce")
	check(eng.state.combat.is_empty() and eng.state.players[1].seals == 2, "attacco intercettato: nessun Sigillo perso")
	check(eng.state.find_unit(guard.uid) != null, "l'intercettore sopravvive con DEF sufficiente")
	# intercettore eliminato: l'attacco termina
	var eng2 := ready_game()
	eng2.state.players[1].hand.clear()
	var weak := put(eng2, 1, "S01-050")       # 1/2
	var big := put(eng2, 0, "S01-052")
	eng2.apply({"type": "attack", "p": 0, "attacker": big.uid, "target": eng2.state.players[1].leader.uid})
	eng2.apply({"type": "intercept", "p": 1, "uid": weak.uid})
	check(eng2.state.find_unit(weak.uid) == null and eng2.state.players[1].seals == 2, "intercettore eliminato, il Leader non subisce")
	check(eng2.state.players[1].hand.size() == 1, "Drone eliminato: pesca 1 (effetto)")


func test_block() -> void:
	var eng := ready_game()
	var p1: GameState.PlayerState = eng.state.players[1]
	p1.hand.clear()
	var b1 := give(eng, 1, "S01-017")   # Block 2
	var b2 := give(eng, 1, "S01-050")   # Block 2
	var a := put(eng, 0, "S01-052")     # 6 ATK contro Varen DEF 5
	eng.state.players[0].hand.clear()
	eng.apply({"type": "attack", "p": 0, "attacker": a.uid, "target": p1.leader.uid})
	check(eng.decision_kind() == "block", "fase Block")
	var energy_before := p1.energy
	check(eng.apply({"type": "block", "p": 1, "uids": [b1]}), "Block con una carta")
	check(p1.energy == energy_before, "il Block non costa Energia")
	check(p1.seals == 2, "Block aggiunto alla DEF: 6 contro 5+2, nessun Sigillo perso")
	check(p1.discard.size() == 1 and p1.hand.size() == 1, "la carta Block va negli scarti")
	check(p1.stats["blocks"] == 1, "statistica Block")
	# Block insufficiente
	var a2 := put(eng, 0, "S01-007")    # 7 ATK
	eng.apply({"type": "attack", "p": 0, "attacker": a2.uid, "target": p1.leader.uid})
	eng.apply({"type": "block", "p": 1, "uids": []})
	check(p1.seals == 1, "senza Block il Leader perde un Sigillo")
	check(b2 > 0, "carta di riserva")


func test_reactions_priority_lifo() -> void:
	var eng := ready_game("razor", "nyx")
	var p0: GameState.PlayerState = eng.state.players[0]
	var p1: GameState.PlayerState = eng.state.players[1]
	p0.hand.clear()
	p1.hand.clear()
	p0.energy = 5
	p1.energy = 5
	var a := put(eng, 0, "S01-049")      # 3 ATK
	var target := put(eng, 1, "S01-049", false)  # 3 DEF
	var r0 := give(eng, 0, "S01-010")    # Carica Furiosa +3 ATK
	var r1 := give(eng, 1, "S01-041")    # Finta -2 ATK all'attaccante
	eng.apply({"type": "attack", "p": 0, "attacker": a.uid, "target": target.uid})
	check(eng.decision_kind() == "block", "fase Block prima delle Reazioni")
	eng.apply({"type": "block", "p": 1, "uids": []})
	check(eng.decision_kind() == "reaction" and eng.acting_player() == 1, "il difensore ha la priorità iniziale")
	check(not eng.apply({"type": "react", "p": 0, "uid": r0}), "l'attaccante non gioca senza priorità")
	check(eng.apply({"type": "react", "p": 1, "uid": r1}), "il difensore gioca una Reazione")
	check(p1.energy == 4, "la Reazione costa Energia")
	if eng.decision_kind() == "scry":
		eng.apply({"type": "scry", "p": 1, "bottom": false})   # passiva di Nyx
	check(eng.acting_player() == 0, "la priorità passa all'attaccante")
	check(eng.apply({"type": "react", "p": 0, "uid": r0}), "l'attaccante risponde")
	if not eng.state.combat.is_empty():
		eng.apply({"type": "pass", "p": 1})   # Nyx ha ancora la tecnica: passa
	# 3 +3 -2 = 4 > 3: eliminato (LIFO: +3 poi -2, il risultato finale non cambia ma l'ordine sì)
	var order: Array = []
	for e in eng.state.events:
		if e["t"] == "resolve":
			order.append(e["id"])
	check(order == ["S01-010", "S01-041"], "risoluzione LIFO: l'ultima giocata si risolve per prima")
	check(eng.state.find_unit(target.uid) == null, "ATK 4 contro DEF 3: eliminato")
	# due passaggi consecutivi chiudono la finestra
	var eng2 := ready_game("razor", "nyx")
	eng2.state.players[0].hand.clear()
	eng2.state.players[1].hand.clear()
	eng2.state.players[0].energy = 5
	eng2.state.players[1].energy = 5
	give(eng2, 0, "S01-010")
	give(eng2, 1, "S01-041")
	var a2 := put(eng2, 0, "S01-049")
	eng2.apply({"type": "attack", "p": 0, "attacker": a2.uid, "target": eng2.state.players[1].leader.uid})
	eng2.apply({"type": "block", "p": 1, "uids": []})
	check(eng2.apply({"type": "pass", "p": 1}), "il difensore passa")
	check(eng2.decision_kind() == "reaction" and eng2.acting_player() == 0, "un solo passaggio non chiude")
	check(eng2.apply({"type": "pass", "p": 0}), "l'attaccante passa")
	check(eng2.state.combat.is_empty(), "due passaggi consecutivi chiudono la finestra")
	# Block e Reazione: una carta usata come Block non è più in mano
	var eng3 := ready_game("razor", "nyx")
	eng3.state.players[1].hand.clear()
	eng3.state.players[1].energy = 5
	var only := give(eng3, 1, "S01-041")
	var a3 := put(eng3, 0, "S01-049")
	eng3.apply({"type": "attack", "p": 0, "attacker": a3.uid, "target": eng3.state.players[1].leader.uid})
	eng3.apply({"type": "block", "p": 1, "uids": [only]})
	check(eng3.state.combat.is_empty() or not eng3.apply({"type": "react", "p": 1, "uid": only}), "la carta usata come Block non si gioca come Reazione")


func test_buffs() -> void:
	var eng := ready_game()
	var p0: GameState.PlayerState = eng.state.players[0]
	p0.energy = 10
	var u := put(eng, 0, "S01-049")
	var fr := give(eng, 0, "S01-009")   # Frenesia +3 ATK fino a fine turno
	check(eng.apply({"type": "play", "p": 0, "uid": fr, "target": u.uid}), "tattica Main con bersaglio")
	check(u.atk() == 6, "bonus ATK applicato")
	eng.state.players[0].hand.clear()
	eng.apply({"type": "end_turn", "p": 0})
	check(u.atk() == 3, "il bonus fino a fine turno termina")
	var eng2 := ready_game("varen", "razor")
	var q0: GameState.PlayerState = eng2.state.players[0]
	q0.energy = 10
	var w := put(eng2, 0, "S01-049")
	var fo := give(eng2, 0, "S01-028")  # Fortificare +2 DEF fino al tuo prossimo turno
	eng2.apply({"type": "play", "p": 0, "uid": fo, "target": w.uid})
	q0.hand.clear()
	eng2.apply({"type": "end_turn", "p": 0})
	check(w.def() == 5, "il bonus resta durante il turno avversario")
	eng2.state.players[1].hand.clear()
	eng2.apply({"type": "end_turn", "p": 1})
	check(w.def() == 3, "il bonus termina all'inizio del tuo turno")
	var bad := give(eng2, 0, "S01-009")
	check(not eng2.apply({"type": "play", "p": 0, "uid": bad}), "carta di un'altra identità senza bersaglio rifiutata")


func test_equipment() -> void:
	var eng := ready_game()
	var p0: GameState.PlayerState = eng.state.players[0]
	p0.energy = 10
	var u := put(eng, 0, "S01-049")
	var e1 := give(eng, 0, "S01-013")    # Lama a Plasma +2 ATK, Leader ok
	check(eng.apply({"type": "play", "p": 0, "uid": e1, "target": u.uid}), "equipaggia un Personaggio")
	check(u.atk() == 5, "+2 ATK dall'equipaggiamento")
	var e2 := give(eng, 0, "S01-058")    # Lama Comune +1
	eng.apply({"type": "play", "p": 0, "uid": e2, "target": u.uid})
	check(u.atk() == 4 and u.equip["uid"] == e2, "il nuovo equipaggiamento sostituisce il precedente")
	check(p0.discard.size() == 1 and p0.discard[0]["uid"] == e1, "il precedente va negli scarti")
	var e3 := give(eng, 0, "S01-014")    # Guanti: non per il Leader
	check(not eng.apply({"type": "play", "p": 0, "uid": e3, "target": p0.leader.uid}), "Leader equipaggiabile solo se consentito")
	var e4 := give(eng, 0, "S01-013")
	check(eng.apply({"type": "play", "p": 0, "uid": e4, "target": p0.leader.uid}), "Lama a Plasma sul Leader")
	check(p0.leader.atk() == 8, "Leader 6+2 ATK")


func test_seals_and_victory() -> void:
	var eng := ready_game()
	var p1: GameState.PlayerState = eng.state.players[1]
	p1.hand.clear()
	eng.state.players[0].hand.clear()
	var lead: int = p1.leader.uid
	var hitters: Array = []
	for i in 3:
		hitters.append(put(eng, 0, "S01-007"))   # 7 ATK > 5
	eng.apply({"type": "attack", "p": 0, "attacker": hitters[0].uid, "target": lead})
	check(p1.seals == 1, "primo attacco riuscito: 1 Sigillo")
	eng.apply({"type": "attack", "p": 0, "attacker": hitters[1].uid, "target": lead})
	check(p1.seals == 0 and not eng.state.is_over(), "senza Sigilli il Leader resta in gioco")
	eng.apply({"type": "attack", "p": 0, "attacker": hitters[2].uid, "target": lead})
	check(eng.state.winner == 0, "terzo attacco riuscito: vittoria")
	check(not eng.apply({"type": "end_turn", "p": 0}), "nessuna azione a partita finita")


func test_deck_out() -> void:
	var eng := RulesEngine.new()
	eng.setup("razor", filler("S01-049", 6), "varen", filler("S01-049", 40), 3, 0)
	eng.apply({"type": "mulligan", "p": 0, "uids": []})
	eng.apply({"type": "mulligan", "p": 1, "uids": []})
	eng.state.players[0].hand.clear()
	eng.apply({"type": "end_turn", "p": 0})
	eng.state.players[1].hand.clear()
	eng.apply({"type": "end_turn", "p": 1})   # il giocatore 0 pesca l'ultima
	check(not eng.state.is_over(), "pesca l'ultima carta")
	eng.state.players[0].hand.clear()
	eng.apply({"type": "end_turn", "p": 0})
	eng.state.players[1].hand.clear()
	eng.apply({"type": "end_turn", "p": 1})
	check(eng.state.winner == 1, "pescare da mazzo vuoto fa perdere")
	# pareggio se due condizioni si verificano insieme
	var eng2 := ready_game()
	eng2.state.players[0].lost = true
	eng2.state.players[1].lost = true
	eng2.check_end()
	check(eng2.state.winner == 2, "due condizioni simultanee: pareggio")


func test_deck_validation() -> void:
	for id in ["starter_razor", "starter_varen", "starter_nyx"]:
		var d := DeckValidator.starter_deck(id)
		check(DeckValidator.validate(d).is_empty(), "mazzo iniziale valido: " + id)
	var bad := {"leader": "razor", "cards": {"S01-049": 3, "S01-049-V": 1}}
	var errs := DeckValidator.validate(bad)
	var has_copies := false
	for e in errs:
		if String(e).begins_with("Più di 3"):
			has_copies = true
	check(has_copies, "massimo 3 copie per Card ID, contando le versioni")
	var wrong := DeckValidator.starter_deck("starter_razor")
	wrong["cards"]["S01-017"] = 1
	wrong["cards"]["S01-001"] = 2
	check(not DeckValidator.validate(wrong).is_empty(), "carte di altre identità non utilizzabili")
	var short := {"leader": "razor", "cards": {"S01-001": 3}}
	check(not DeckValidator.validate(short).is_empty(), "servono esattamente 40 carte")
	var nolead := DeckValidator.starter_deck("starter_razor")
	nolead["leader"] = "nessuno"
	check(not DeckValidator.validate(nolead).is_empty(), "serve un Leader valido")
	var owned := {"S01-001": 1}
	check(not DeckValidator.validate(DeckValidator.starter_deck("starter_razor"), owned).is_empty(), "solo carte possedute")


func test_passives_and_techniques() -> void:
	# Razor: tecnica +2 al prossimo attacco, passiva +1 ATK dopo un'eliminazione
	var eng := ready_game("razor", "varen")
	var p0: GameState.PlayerState = eng.state.players[0]
	eng.state.players[1].hand.clear()
	p0.energy = 6
	check(eng.apply({"type": "technique", "p": 0}), "tecnica di Razor")
	check(p0.energy == 4, "la tecnica costa 2")
	check(not eng.apply({"type": "technique", "p": 0}), "tecnica una volta per turno")
	var a := put(eng, 0, "S01-049")
	var e := put(eng, 1, "S01-051", false)   # DEF 5
	eng.apply({"type": "attack", "p": 0, "attacker": a.uid, "target": e.uid})
	check(eng.state.find_unit(e.uid) != null, "+2: 5 contro 5, sopravvive")
	var e2 := put(eng, 1, "S01-050", false)
	var a2 := put(eng, 0, "S01-049")
	eng.apply({"type": "attack", "p": 0, "attacker": a2.uid, "target": e2.uid})
	check(p0.leader.atk() == 7, "passiva di Razor: +1 ATK dopo un'eliminazione")
	var a3 := put(eng, 0, "S01-049")
	var e3 := put(eng, 1, "S01-050", false)
	eng.apply({"type": "attack", "p": 0, "attacker": a3.uid, "target": e3.uid})
	check(p0.leader.atk() == 7, "passiva solo la prima volta per turno")
	# Varen: passiva Energia all'intercettazione, tecnica in combattimento
	var eng2 := ready_game("razor", "varen")
	var q1: GameState.PlayerState = eng2.state.players[1]
	q1.hand.clear()
	q1.energy = 1
	q1.energy_max = 3
	var g := put(eng2, 1, "S01-052")
	var at := put(eng2, 0, "S01-049")
	eng2.apply({"type": "attack", "p": 0, "attacker": at.uid, "target": q1.leader.uid})
	eng2.apply({"type": "intercept", "p": 1, "uid": g.uid})
	check(q1.energy == 2, "passiva di Varen: +1 Energia intercettando")
	var at2 := put(eng2, 0, "S01-007")   # 7 ATK
	var g2 := put(eng2, 1, "S01-052")    # DEF 6
	eng2.apply({"type": "attack", "p": 0, "attacker": at2.uid, "target": g2.uid})
	if eng2.decision_kind() == "intercept":
		eng2.apply({"type": "no_intercept", "p": 1})
	check(eng2.decision_kind() == "reaction" and eng2.acting_player() == 1, "Varen può usare la tecnica in combattimento")
	check(eng2.apply({"type": "technique", "p": 1, "target": g2.uid}), "tecnica di Varen")
	if not eng2.state.combat.is_empty():
		eng2.apply({"type": "pass", "p": eng2.acting_player()})
	check(eng2.state.find_unit(g2.uid) != null, "Varen +2 DEF: 7 contro 8, sopravvive")
	# Nyx: passiva scry giocando Reazione nel turno avversario, tecnica solo in combattimento
	var eng3 := ready_game("razor", "nyx")
	var n1: GameState.PlayerState = eng3.state.players[1]
	n1.hand.clear()
	n1.energy = 5
	var fin := give(eng3, 1, "S01-041")
	check(not eng3.technique_available(1, false), "tecnica di Nyx non usabile fuori dal combattimento")
	var at3 := put(eng3, 0, "S01-049")
	eng3.state.players[0].hand.clear()
	eng3.apply({"type": "attack", "p": 0, "attacker": at3.uid, "target": n1.leader.uid})
	eng3.apply({"type": "block", "p": 1, "uids": []})
	var top_before: int = n1.deck[0]["uid"]
	eng3.apply({"type": "react", "p": 1, "uid": fin})
	check(eng3.decision_kind() == "scry" and eng3.acting_player() == 1, "passiva di Nyx: guarda la prima carta")
	eng3.apply({"type": "scry", "p": 1, "bottom": true})
	check(n1.deck[-1]["uid"] == top_before, "carta messa in fondo")
	check(eng3.apply({"type": "technique", "p": 1, "mode": 1}), "tecnica di Nyx (+2 DEF)")


func test_effects() -> void:
	var eng := ready_game("nyx", "razor")
	var p0: GameState.PlayerState = eng.state.players[0]
	p0.energy = 10
	var foe := put(eng, 1, "S01-049")
	var mis := give(eng, 0, "S01-036")   # Mistificatrice: esaurisce un avversario
	check(eng.apply({"type": "play", "p": 0, "uid": mis, "target": foe.uid}), "Evocazione con bersaglio")
	check(foe.exhausted, "effetto esaurisci")
	var foe2 := put(eng, 1, "S01-050")
	var reg := give(eng, 0, "S01-039")   # Regina: riporta in mano costo <= 3
	var hand_before: int = eng.state.players[1].hand.size()
	eng.apply({"type": "play", "p": 0, "uid": reg, "target": foe2.uid})
	check(eng.state.find_unit(foe2.uid) == null and eng.state.players[1].hand.size() == hand_before + 1, "effetto riporta in mano")
	var fur := give(eng, 0, "S01-045")
	var h2: int = eng.state.players[1].hand.size()
	eng.apply({"type": "play", "p": 0, "uid": fur})
	check(eng.state.players[1].hand.size() == h2 - 1, "scarto casuale avversario")
	var eng2 := ready_game("razor", "varen")
	var r0: GameState.PlayerState = eng2.state.players[0]
	r0.energy = 10
	var weak := put(eng2, 1, "S01-050")
	var sf := give(eng2, 0, "S01-012")   # Sfondamento: elimina DEF <= 3
	var tough := put(eng2, 1, "S01-052")
	check(not (tough.uid in eng2.targets_for_card(0, "S01-012")), "filtro DEF massima del bersaglio")
	check(eng2.apply({"type": "play", "p": 0, "uid": sf, "target": weak.uid}), "elimina con tattica")
	check(eng2.state.find_unit(weak.uid) == null, "bersaglio eliminato")
	var hb := r0.hand.size()
	var ren := give(eng2, 0, "S01-056")
	eng2.apply({"type": "play", "p": 0, "uid": ren})
	check(r0.hand.size() == hb + 2, "pesca 2")
	# Muro di Luce annulla l'attacco
	var eng3 := ready_game("razor", "varen")
	var v1: GameState.PlayerState = eng3.state.players[1]
	v1.hand.clear()
	v1.energy = 5
	var muro := give(eng3, 1, "S01-026")
	eng3.state.players[0].hand.clear()
	var big := put(eng3, 0, "S01-007")
	eng3.apply({"type": "attack", "p": 0, "attacker": big.uid, "target": v1.leader.uid})
	eng3.apply({"type": "block", "p": 1, "uids": []})
	eng3.apply({"type": "react", "p": 1, "uid": muro})
	check(eng3.state.combat.is_empty() and v1.seals == 2, "annulla attacco: nessun Sigillo perso")
	# Testo generato dagli effetti
	check(CardDB.describe(CardDB.card("S01-026")).find("termina") >= 0, "testo carta generato dagli effetti")
