extends SceneTree
## Closed Alpha M2/M9: prova automatica di ciascuna delle 90 carte di Expansion 0 nel motore Multiverse (MVGame).
## Per ogni carta: tavolo preparato (Energia abbondante, Personaggi su entrambi i lati, turno con attacchi),
## la carta viene giocata come la gioca un giocatore (Personaggio, Equipaggiamento, Tecnica MAIN, REACTION in difesa),
## poi un attacco per far scattare le abilità d'attacco. Controlli dopo ogni carta: nessun errore, carte conservate
## (nessuna sparisce o si duplica), al massimo 5 Personaggi per lato, Energia mai negativa, carta uscita dalla mano.
## godot --headless -s tests/test_mv_cards.gd

const FILLER := "E0-001"       # Personaggio senza testo (2/1): riempie mazzi e campo
var passed := 0
var failed := 0
var fails: Array = []


class ReactAgent extends MVAI:
	## Difende sempre usando la carta da provare, se il motore la offre.
	var want = null
	func mirror_trap(g, target, alts):
		return alts[0] if want != null and want.card["id"] == "E0-081" else super.mirror_trap(g, target, alts)
	func defender_response(g, d, c, options):
		for o in options:
			if o is Array and o.size() > 1 and is_same(o[1], want):
				return o
		return super.defender_response(g, d, c, options)


func _init() -> void:
	_run.call_deferred()


func _total(g: MVGame) -> int:
	var n := 0
	for pl in g.players:
		n += pl.deck.size() + pl.hand.size() + pl.discard.size() + pl.exile.size() + pl.seal_cards.size()
		for u in pl.field:
			if not MVCards.is_token(u.card()):   # i token (Special Deck) non sono carte: nascono e spariscono in Campo
				n += 1
			if u.equip != null:
				n += 1
	return n


func _invariants(g: MVGame, id: String, n0: int, what: String) -> void:
	var ok := true
	var why := ""
	if _total(g) != n0:
		ok = false
		why = "carte totali %d invece di %d" % [_total(g), n0]
	for pl in g.players:
		if pl.field.size() > MVGame.FIELD_SLOTS:
			ok = false
			why = "più di 5 Personaggi"
		if pl.energy() < 0 or pl.temp_energy < 0:
			ok = false
			why = "Energia negativa"
		for u in pl.field:
			if u == null or u.inst == null:
				ok = false
				why = "Personaggio nullo"
	if ok:
		passed += 1
	else:
		failed += 1
		fails.append("%s %s: %s" % [id, what, why])


func _new_game(p0_agent, p1_agent) -> MVGame:
	var deck: Array = []
	for i in 40:
		deck.append(FILLER)
	var g := MVGame.new([deck, deck], ["E0-L01", "E0-L02"], [p0_agent, p1_agent], 1234)
	# stato pronto senza passare dal mulligan: Sigilli, mano vuota, turno 5 di P0 (si può attaccare)
	for pl in g.players:
		for k in 5:
			pl.seal_cards.append(pl.deck.pop_front())
		pl.leader.seals = 5
	g.turn = 5
	g.active = 0
	g.phase = "main"
	return g


func _put_units(g: MVGame, p: int, n: int) -> void:
	var save_active := g.active
	g.active = p
	g.players[p].temp_energy += 10 * n
	for k in n:
		var inst: MVGame.CardInst = g.players[p].deck.pop_front()
		g.players[p].hand.append(inst)
		await g.play_character(p, inst)
	for u in g.players[p].field:
		u.ready = true
	g.active = save_active


func _run() -> void:
	MVCards.load_all()
	var ids: Array = MVCards.cards.keys()
	ids.sort()
	var t0 := Time.get_ticks_msec()
	for id in ids:
		await _test_card(id)
	print("TEST CARTE MULTIVERSE: %d controlli superati, %d falliti, %d carte, %d ms" % [passed, failed, ids.size(), Time.get_ticks_msec() - t0])
	for f in fails.slice(0, 20):
		print("  FALLITO: ", f)
	quit(0 if failed == 0 else 1)


func _test_card(id: String) -> void:
	var c := MVCards.card(id)
	var a0 := ReactAgent.new()
	var a1 := MVAI.new()
	a0.think_delay = 0.0
	a1.think_delay = 0.0
	var g := _new_game(a0, a1)
	await _put_units(g, 0, 2)
	await _put_units(g, 1, 2)
	var n0 := _total(g)
	var inst := MVGame.CardInst.new(c, 0)
	g.players[0].deck.erase(g.players[0].deck[0])   # la carta da provare prende il posto di una del mazzo
	g.players[0].hand.append(inst)
	g.players[0].temp_energy = 20
	var t := String(c["type"])
	if t == "CH":
		var u = await g.play_character(0, inst)
		if u == null:
			failed += 1
			fails.append("%s: Personaggio non giocabile" % id)
			return
		_invariants(g, id, n0, "giocata")
		u.ready = true
		var tg: Array = g.attack_targets(0, u)
		if not tg.is_empty():
			await g.declare_attack(0, u, tg[0])
			_invariants(g, id, n0, "attacco")
		# subisce un attacco (abilità «quando viene attaccato», INTERCEPT, FORTIFY...)
		if g.result.is_empty() and u in g.players[0].field and not g.players[1].field.is_empty():
			g.active = 1
			var att = g.players[1].field[0]
			att.ready = true
			var tg2: Array = g.attack_targets(1, att)
			if not tg2.is_empty():
				await g.declare_attack(1, att, u if u in tg2 else tg2[0])
				_invariants(g, id, n0, "difesa")
	elif t == "EQ":
		var ok := g.play_equipment(0, inst, g.players[0].field[0])
		if not ok:
			failed += 1
			fails.append("%s: Equipaggiamento non giocabile" % id)
			return
		_invariants(g, id, n0, "equipaggiato")
		var u2 = g.players[0].field[0]
		u2.ready = true
		var tg3: Array = g.attack_targets(0, u2)
		if not tg3.is_empty():
			await g.declare_attack(0, u2, tg3[0])
			_invariants(g, id, n0, "attacco equipaggiato")
	elif String(c.get("timing", "")) == "MAIN":
		if not g.can_play(0, inst):
			for u3 in g.players[1].field:      # alcune Tecniche colpiscono solo Personaggi Esausti
				u3.ready = false
		if not g.can_play(0, inst):            # HIGH EDICT conta i tuoi Personaggi della Corte
			for u4 in g.players[0].field:
				u4.inst.card = u4.inst.card.duplicate()
				u4.inst.card["family"] = "COURT"
		if not g.can_play(0, inst) and id == "SD02-011":   # vuole un Construct DARK MOLA alleato: ne crea uno
			g.leave_field(g.players[0].field.back(), "discard")
			await g.create_token(0, "TK-001")
		if not g.can_play(0, inst):
			failed += 1
			fails.append("%s: Tecnica MAIN senza bersagli su un tavolo pieno" % id)
			return
		var opts: Array = g.technique_options(0, c)
		var choice: Array = opts.slice(0, g.technique_max_targets(c))
		await g.play_technique(0, inst, choice)
		_invariants(g, id, n0, "tecnica")
		if inst in g.players[0].hand:
			failed += 1
			fails.append("%s: la Tecnica è rimasta in mano" % id)
	elif id == "E0-081":
		# MIRROR TRAP: P1 usa una Tecnica su un solo Personaggio di P0, P0 cambia il bersaglio
		a0.want = inst
		for u5 in g.players[0].field:
			u5.ready = false
		g.active = 1
		var tc := MVGame.CardInst.new(MVCards.card("E0-079"), 1)
		g.players[1].deck.erase(g.players[1].deck[0])
		g.players[1].hand.append(tc)
		g.players[1].temp_energy = 10
		await g.play_technique(1, tc, [g.players[0].field[0]])
		_invariants(g, id, n0, "mirror trap")
		if inst in g.players[0].hand:
			failed += 1
			fails.append("%s: MIRROR TRAP non usata" % id)
	else:
		# REACTION: la carta resta in mano a P0 e P1 attacca; il difensore la usa se il motore la offre.
		# Si attaccano solo Personaggi Esausti (o il Leader): i Personaggi di P0 si esauriscono.
		for u4 in g.players[0].field:
			u4.ready = false
		a0.want = inst
		g.active = 1
		var att2 = g.players[1].field[0]
		att2.ready = true
		var tg4: Array = g.attack_targets(1, att2)
		var target = g.players[0].field[0] if g.players[0].field[0] in tg4 else (tg4[0] if not tg4.is_empty() else null)
		if target == null:
			failed += 1
			fails.append("%s: nessun attacco possibile per provare la REACTION" % id)
			return
		await g.declare_attack(1, att2, target)
		_invariants(g, id, n0, "reaction")
		if inst in g.players[0].hand and g.result.is_empty():
			failed += 1
			fails.append("%s: REACTION non offerta in difesa" % id)
