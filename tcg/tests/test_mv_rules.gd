extends SceneTree
## Closed Alpha M1/M9: le prove regola per regola sul motore Godot (MVGame), lo stesso che gira nel gioco.
## Nate come traduzione 1:1 di tcg/multiverse/tests/test_engine.py (motore gemello in Python, archiviato il 13/12/2026:
## da allora fanno testo questi test e il motore Godot). Stessi tavoli di partenza,
## stesse carte. Se una regola cambia, si aggiornano questi test (il gemello in Python non più).
## godot --headless -s tests/test_mv_rules.gd

var passed := 0
var failed := 0
var fails: Array = []
var _cur := ""


class Passive extends MVAI:
	## Non risponde mai agli attacchi, salvo BLOCK se richiesto.
	var block := false
	func defender_response(_g, _d, _c, options):
		if block:
			for o in options:
				if o is Array and String(o[0]) == "BLOCK":
					return o
		return null


class Picky extends MVAI:
	## Regole 0.8: rimette nel mazzo le prime 2 carte e mette in fondo la prima della mano.
	var put_back := 2
	var bottom_seen = null
	func choose_mulligan(g, p) -> Array:
		return g.players[p].hand.slice(0, put_back)
	func choose_bottom(g, p):
		bottom_seen = g.players[p].hand[0]
		return bottom_seen
	func main_phase(_g, _p) -> void:
		pass


class Scripted extends MVAI:
	## Sfide: esegue una soluzione scritta. ["tc", indice in mano, indici dei bersagli] o ["atk", indice in campo].
	var dp := "1E1D"
	var steps: Array = []
	func choose_dp(_g, _p) -> String:
		return dp
	func main_phase(g, p) -> void:
		for st in steps:
			var me = g.players[p]
			if st[0] == "tc":
				var inst = me.hand.filter(func(c): return c.card["type"] == "TC")[0]
				var tg: Array = []
				for i in st[1]:
					tg.append(me.field[i])
				await g.play_technique(p, inst, tg)
			elif st[0] == "atk":
				if g.result.is_empty():
					await g.declare_attack(p, me.field[st[1]], g.players[1 - p].leader)


class Fixed extends MVAI:
	## Sceglie sempre la stessa conversione dei DP e non fa nulla nella Main Phase.
	var dp := "2E"
	var mull := false
	var mull_calls := 0
	var main_energy := -1   # Energia vista nella Main Phase (base + temporanea)
	func choose_dp(_g, _p) -> String:
		return dp
	func main_phase(g, p) -> void:
		main_energy = g.players[p].energy()
	func want_mulligan(_g, _p) -> bool:
		mull_calls += 1
		return mull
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


func _passive(block := false) -> Passive:
	var a := Passive.new()
	a.block = block
	a.think_delay = 0.0
	return a


func _fixed(dp := "2E", mull := false) -> Fixed:
	var a := Fixed.new()
	a.dp = dp
	a.mull = mull
	a.think_delay = 0.0
	return a


func new_game(d0 := "A1", d1 := "D1", a0 = null, a1 = null) -> MVGame:
	var k0 := MVCards.deck(d0)
	var k1 := MVCards.deck(d1)
	var g := MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [a0 if a0 != null else _passive(), a1 if a1 != null else _passive()], 1)
	g.turn = 3                   # si può attaccare
	g.active = 0
	g.phase = "main"
	for pl in g.players:
		pl.leader.seals = 5
	return g


func put(g: MVGame, p: int, cid: String, ready := true, equip := "") -> MVGame.Unit:
	var u := MVGame.Unit.new()
	u.inst = MVGame.CardInst.new(MVCards.card(cid), p)
	u.controller = p
	u.ready = ready
	if equip != "":
		u.equip = MVGame.CardInst.new(MVCards.card(equip), p)
	g.players[p].field.append(u)
	return u


func ids(arr: Array) -> Array:
	return arr.map(func(c): return String(c.card["id"]))


func _run() -> void:
	MVCards.load_all()
	var t0 := Time.get_ticks_msec()
	for m in get_method_list():
		var n := String(m["name"])
		if n.begins_with("test_"):
			_cur = n
			await call(n)
	print("TEST REGOLE MULTIVERSE (motore Godot): %d controlli superati, %d falliti, %d ms" % [passed, failed, Time.get_ticks_msec() - t0])
	for f in fails:
		print("  FALLITO: ", f)
	quit(0 if failed == 0 else 1)


# ------------------------------------------------------------------ combattimento

func test_atk_equal_def_destroys() -> void:
	var g := new_game()
	var a := put(g, 0, "E0-003")                 # 2/2
	var t := put(g, 1, "E0-033", false)          # 2/3
	g.add_mod(a, "atk", 1)                       # 3 contro 3
	await g.declare_attack(0, a, t)
	ok(not t in g.players[1].field, "ATK = DEF distrugge")


func test_atk_below_def_survives() -> void:
	var g := new_game()
	var a := put(g, 0, "E0-001")                 # 2/1
	var t := put(g, 1, "E0-033", false)          # 2/3
	await g.declare_attack(0, a, t)
	ok(t in g.players[1].field, "ATK < DEF: il difensore resta")
	ok(not a in g.players[0].field, "ATK del difensore 2 >= DEF attaccante 1")


func test_ready_target_needs_breach() -> void:
	var g := new_game()
	var a := put(g, 0, "E0-001")
	var t := put(g, 1, "E0-033", true)
	ok(not t in g.attack_targets(0, a), "un Personaggio Pronto non si attacca senza BREACH")
	var b := put(g, 0, "E0-004")                 # BREACH
	ok(t in g.attack_targets(0, b), "con BREACH sì")


func test_no_attacks_first_two_global_turns() -> void:
	var g := new_game()
	var a := put(g, 0, "E0-001")
	g.turn = 2
	ok(g.attack_targets(0, a).is_empty(), "turno 2: niente attacchi")
	g.turn = 3
	ok(not g.attack_targets(0, a).is_empty(), "turno 3: attacchi possibili")


func test_block_reduces_atk() -> void:
	var g := new_game("A1", "D1", null, _passive(true))
	var a := put(g, 0, "E0-009")                 # 4/3
	var t := put(g, 1, "E0-033", false)          # DEF 3
	g.players[1].hand = [MVGame.CardInst.new(MVCards.card("E0-048"), 1)]   # BLOCK 3, costo 2
	g.players[1].temp_energy = 5
	await g.declare_attack(0, a, t)
	ok(t in g.players[1].field, "BLOCK riduce l'ATK e salva il difensore")


# COUNTER e SPIKES (regola dell'autore, 12/12/2026): contrattacca solo chi ha una delle due keyword.
func test_mutual_destruction() -> void:
	var g := new_game()
	var a := put(g, 0, "E0-009")                 # 4/3
	var t := put(g, 1, "E0-033", false)          # 2/3 SPIKES: DEF 3 >= DEF 3 dell'attaccante
	await g.declare_attack(0, a, t)
	ok(not a in g.players[0].field and not t in g.players[1].field, "distruzione simultanea")


func test_no_keyword_no_strike_back() -> void:
	var g := new_game()
	var a := put(g, 0, "E0-009")                 # 4/3
	var t := put(g, 1, "E0-037", false)          # 3/4 senza COUNTER né SPIKES
	await g.declare_attack(0, a, t)
	ok(a in g.players[0].field and not t in g.players[1].field, "senza keyword nessun contrattacco")


func test_counter_vs_spikes_author_example() -> void:
	# esempio dell'autore: difensore ATK 3 / DEF 5, attaccante con DEF 4
	var g := new_game()
	var a := put(g, 0, "E0-037")                 # 3/4: non distrugge la DEF 5
	var t := put(g, 1, "E0-040", false)          # 4/5 COUNTER
	t.inst.card = t.inst.card.duplicate()
	t.inst.card["atk"] = 3
	await g.declare_attack(0, a, t)
	ok(a in g.players[0].field, "COUNTER con ATK 3 non distrugge la DEF 4")
	var g2 := new_game()
	var a2 := put(g2, 0, "E0-037")
	var t2 := put(g2, 1, "E0-038", false)        # 2/5 SPIKES
	await g2.declare_attack(0, a2, t2)
	ok(not a2 in g2.players[0].field and t2 in g2.players[1].field, "SPIKES con DEF 5 distrugge la DEF 4")


func test_both_keywords_defender_chooses_not_summed() -> void:
	var g := new_game()
	var a := put(g, 0, "E0-037")                 # 3/4
	var t := put(g, 1, "E0-038", false)          # 2/5
	t.inst.card = t.inst.card.duplicate()
	t.inst.card["keywords"] = ["COUNTER", "SPIKES"]
	ok(g.counter_value(t, a, "COUNTER") == 2 and g.counter_value(t, a, "SPIKES") == 5, "valori separati, non sommati")
	await g.declare_attack(0, a, t)
	ok(not a in g.players[0].field, "l'IA difensore sceglie SPIKES (DEF 5) e distrugge")


# ------------------------------------------------------------------ Leader e Sigilli

func test_08_partial_mulligan() -> void:
	var k0 := MVCards.deck("A1")
	var k1 := MVCards.deck("D1")
	var pk := Picky.new()
	pk.think_delay = 0.0
	var g := MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [pk, _fixed()], 3)
	g.first = 0
	for pl in g.players:
		g.draw(pl.idx, MVGame.OPENING_HAND)
	var kept: Array = g.players[0].hand.slice(2)
	var back: Array = await pk.choose_mulligan(g, 0)
	ok(back.size() == 2, "il giocatore sceglie 2 carte da rimettere")
	# stessa procedura di setup(): si rimettono le scelte e se ne pescano altrettante
	var g2 := MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [pk, _fixed()], 3)
	await g2.setup()
	var h: Array = g2.players[0].hand
	ok(h.size() == MVGame.OPENING_HAND, "dopo il mulligan parziale la mano ha ancora 5 carte")


func test_08_draw_dp_three_one_bottom() -> void:
	var k0 := MVCards.deck("A1")
	var k1 := MVCards.deck("D1")
	var pk := Picky.new()
	pk.think_delay = 0.0
	var fx := _fixed("2D")
	var g := MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [fx, pk], 5)
	g.first = 0
	g.turn = 1
	var h0: int = g.players[0].hand.size()
	var d0: int = g.players[0].deck.size()
	# il Fixed sceglie «2D» e (come l'IA) mette in fondo la carta più cara
	await g.take_turn(0)
	ok(g.players[0].hand.size() == h0 + 2, "2D: 3 carte pescate, 1 in fondo: +2 in mano")
	ok(g.players[0].deck.size() == d0 - 2, "il mazzo perde 2 carte in tutto")


func test_08_replace_when_field_full() -> void:
	var g := new_game()
	for i in MVGame.FIELD_SLOTS:
		put(g, 0, "E0-003")
	var before: Array = g.players[0].field.duplicate()
	var inst := MVGame.CardInst.new(MVCards.card("E0-001"), 0)
	g.players[0].hand.append(inst)
	g.players[0].bonus_energy = 10
	ok(g.can_play(0, inst), "col campo pieno il Character si può giocare")
	var u = await g.play_character(0, inst)
	ok(u != null and g.players[0].field.size() == MVGame.FIELD_SLOTS, "il nuovo entra, il campo resta a 5")
	var gone: Array = before.filter(func(x): return not x in g.players[0].field)
	ok(gone.size() == 1 and gone[0].inst in g.players[0].discard, "il sostituito va negli scarti")


func test_13_charge_energy() -> void:
	## Regole 1.3 (autore, 13/12/2026): 1 Energia assegnata = +1 ATK fino alla fine del tuo turno.
	var g := new_game()
	var u := put(g, 0, "E0-003")
	var base := g.atk(u)
	g.players[0].temp_energy = 2
	g.players[0].bonus_energy = 0
	ok(g.can_charge(0, u), "nella fase principale si può dare Energia a un proprio Personaggio")
	ok(g.charge(0, u) and g.charge(0, u), "due Energie assegnate")
	ok(g.atk(u) == base + 2, "ogni Energia dà +1 ATK")
	ok(g.players[0].energy() == 0, "l'Energia si paga")
	ok(not g.can_charge(0, u), "senza Energia non se ne assegna altra")
	var foe := put(g, 1, "E0-003")
	g.players[0].temp_energy = 5
	ok(not g.can_charge(0, foe), "non si dà Energia alle carte dell'avversario")
	ok(g.can_charge(0, g.players[0].leader), "si può dare Energia al proprio Champion")
	var la := g.atk(g.players[0].leader)
	g.charge(0, g.players[0].leader)
	ok(g.atk(g.players[0].leader) == la + 1, "anche il Champion guadagna +1 ATK")
	g.turn += 1
	ok(g.atk(u) == base, "al turno dopo l'Energia assegnata non vale più")
	g.phase = "combat"
	ok(not g.can_charge(0, u), "fuori dalla fase principale non si assegna")


func test_13_exalted() -> void:
	var g := new_game()
	g.players[0].temp_energy = 10
	# EXALTED +1 DEF fino al tuo prossimo turno (BASTION ACOLYTE)
	var ac := put(g, 0, "E0-034")
	var d0 := g.defense(ac)
	ok(not g.exalted_on(ac), "senza Energia EXALTED è spento")
	g.charge(0, ac)
	ok(g.exalted_on(ac) and g.defense(ac) == d0 + 1, "EXALTED: +1 DEF appena riceve l'Energia")
	# EXALTED X2 pesca all'attacco (FURNACE HOUND)
	var fh := put(g, 0, "E0-008")
	g.charge(0, fh)
	ok(not g.exalted_on(fh), "EXALTED X2 con una sola Energia resta spento")
	g.charge(0, fh)
	ok(g.exalted_on(fh), "EXALTED X2 con due Energie si accende")
	var h0: int = g.players[0].hand.size()
	var c := MVGame.Combat.new()
	c.attacker = fh
	c.att_player = 0
	c.target = g.players[1].leader
	await g.on_attack_declared(c)
	ok(g.players[0].hand.size() == h0 + 1, "EXALTED X2: quando attacca pesca 1 carta")
	# EXALTED +1 ATK in combattimento (REDLINE INITIATE)
	var ri := put(g, 0, "E0-001")
	g.charge(0, ri)
	var c2 := MVGame.Combat.new()
	c2.attacker = ri
	c2.att_player = 0
	c2.target = g.players[1].leader
	await g.on_attack_declared(c2)
	ok(c2.atk_mod >= 1, "EXALTED: +1 ATK per quel combattimento")
	# la DEF dell'Accolito resta durante il turno avversario e poi scade
	var end_turn := g.turn
	g.turn = end_turn + 1
	ok(g.defense(ac) == d0 + 1, "il +1 DEF resta durante il turno avversario")


func test_challenges_solvable() -> void:
	var sol := {
		"c1": ["1E1D", [["atk", 0]]],
		"c2": ["1E1D", [["tc", [0]], ["atk", 0]]],
		"c3": ["2E", [["tc", []], ["atk", 0], ["atk", 1], ["atk", 2]]],
		"c4": ["1E1D", [["atk", 0], ["atk", 1]]],
		"c5": ["1E1D", [["tc", [0]], ["atk", 0]]],
	}
	for c in MVChallenges.LIST:
		for solve in [true, false]:
			var ds: Array = MVChallenges.decks(c["id"])
			var sc := Scripted.new()
			sc.think_delay = 0.0
			sc.dp = sol[c["id"]][0]
			sc.steps = sol[c["id"]][1] if solve else [["atk", 0]]
			var g := MVGame.new([ds[0]["cards"], ds[1]["cards"]], [ds[0]["leader"], ds[1]["leader"]], [sc, MVAI.new("ADAPTIVE")], 9)
			MVChallenges.apply(g, c["id"])
			await g.play(true)
			var won := g.result.has("win") and int(g.result["win"]) == 0
			if solve:
				ok(won, "sfida %s: la soluzione vince" % c["id"])
			elif c["id"] != "c1":
				ok(not won, "sfida %s: senza la soluzione non si vince" % c["id"])


func test_07_first_player_one_seal_less() -> void:
	# regole 0.7: chi inizia mette da parte un Sigillo in meno
	var k0 := MVCards.deck("A1")
	var k1 := MVCards.deck("D1")
	var g := MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [_fixed(), _fixed()], 7)
	await g.setup()
	var f := g.first
	var base_f := int(g.players[f].leader.card_data["seals"])
	var base_o := int(g.players[1 - f].leader.card_data["seals"])
	ok(g.players[f].leader.seals == base_f - 1, "chi inizia: un Sigillo in meno")
	ok(g.players[1 - f].leader.seals == base_o, "chi gioca per secondo: tutti i Sigilli")
	ok(g.players[f].seal_cards.size() == base_f - 1, "le carte Sigillo sono una in meno")


func test_07_deck_fixed_40() -> void:
	ok(MVGame.DECK_MIN == 40 and MVGame.DECK_MAX == 40, "mazzo da 40 carte fisse")
	for dk in MVCards.decks:
		ok(dk["cards"].size() == 40, "lista %s da 40 carte" % dk["id"])


func test_07_guard() -> void:
	# Guardia: un Character da costo 1 in mano dà +2 DEF e ferma l'attacco sul Champion
	var g := new_game()
	var lead: MVGame.Leader = g.players[1].leader    # Arbiter, soglia 4
	lead.ready = false
	var guard := MVGame.CardInst.new(MVCards.card("E0-031"), 1)   # costo 1: Guardia +2
	g.players[1].hand.append(guard)
	var strong := put(g, 0, "E0-009")                 # ATK 4: colpirebbe
	await g.declare_attack(0, strong, lead)
	ok(lead.seals == 5, "la Guardia ferma il colpo sul Champion")
	ok(not guard in g.players[1].hand and guard in g.players[1].discard, "la carta della Guardia va negli scarti")
	ok(MVGame.guard_value(MVGame.CardInst.new(MVCards.card("E0-033"), 1)) == 1, "costo 2: Guardia +1")
	ok(MVGame.guard_value(MVGame.CardInst.new(MVCards.card("E0-037"), 1)) == 0, "costo 4: niente Guardia")
	# senza carte adatte il colpo passa
	var strong2 := put(g, 0, "E0-009")
	await g.declare_attack(0, strong2, lead)
	ok(lead.seals == 4, "senza Guardia il Sigillo cade")


func test_threshold_and_seals() -> void:
	var g := new_game()
	var lead: MVGame.Leader = g.players[1].leader    # Arbiter ATK 4
	lead.ready = false                                # niente contrattacco: si prova solo la soglia
	var weak := put(g, 0, "E0-003")                   # ATK 2 < 4
	await g.declare_attack(0, weak, lead)
	ok(lead.seals == 5, "ATK sotto la soglia: nessun Sigillo")
	var strong := put(g, 0, "E0-009")                 # ATK 4 >= 4
	await g.declare_attack(0, strong, lead)
	ok(lead.seals == 4, "ATK alla soglia: un Sigillo")


func test_defeat_after_last_seal() -> void:
	var g := new_game()
	var lead: MVGame.Leader = g.players[1].leader
	lead.ready = false
	lead.seals = 0
	var a := put(g, 0, "E0-009")
	await g.declare_attack(0, a, lead)
	ok(lead.defeated, "colpito senza Sigilli: sconfitto")
	ok(g.result.get("win", -1) == 0, "vince il giocatore 0")


func test_counterattack_kills_low_def_attacker() -> void:
	var g := new_game("D1", "A1")                # Champion avversario: WARLORD (COUNTER, ATK 4 dalla v1.3)
	var a := put(g, 0, "E0-042")                 # 5/6: non attacca, resta
	var b := put(g, 0, "E0-040")                 # 4/5 portato a DEF 4: DEF 4 <= 4, distrutto
	b.inst.card = b.inst.card.duplicate()
	b.inst.card["def"] = 4
	await g.declare_attack(0, b, g.players[1].leader)
	ok(not b in g.players[0].field, "il Champion con COUNTER distrugge")
	ok(a in g.players[0].field, "chi non attacca resta")
	var g2 := new_game()                         # Champion avversario: ARBITER, senza COUNTER
	var c := put(g2, 0, "E0-009")
	await g2.declare_attack(0, c, g2.players[1].leader)
	ok(c in g2.players[0].field, "un Champion senza COUNTER non contrattacca")


func test_intercept_protects_leader_from_breach() -> void:
	var g := new_game()
	put(g, 1, "E0-035", true)                    # INTERCEPT, Pronto
	var b := put(g, 0, "E0-012")                 # BREACH 4/3
	ok(not g.players[1].leader in g.attack_targets(0, b), "INTERCEPT protegge il Leader da BREACH")


func test_04_intercept_without_breach() -> void:
	var g := new_game()
	put(g, 1, "E0-035", true)                    # Pronto INTERCEPT: non è bersaglio legale
	var a := put(g, 0, "E0-009")                 # senza BREACH
	ok(g.players[1].leader in g.attack_targets(0, a), "senza BREACH l'INTERCEPT Pronto non blocca")


func test_04_intercept_exhausted_does_not_protect() -> void:
	var g := new_game()
	put(g, 1, "E0-035", false)
	var b := put(g, 0, "E0-012")
	ok(g.players[1].leader in g.attack_targets(0, b), "INTERCEPT Esausto non protegge")


func test_07_counterattack_scenarios() -> void:
	var g := new_game("D1", "A1")
	var lo := put(g, 0, "E0-009")                # DEF 3 <= 5
	await g.declare_attack(0, lo, g.players[1].leader)
	ok(not lo in g.players[0].field, "DEF bassa: distrutto dal contrattacco")
	var hi := put(g, 0, "E0-042")                # 5/6
	await g.declare_attack(0, hi, g.players[1].leader)
	ok(hi in g.players[0].field, "DEF 6 > 5: sopravvive")


func test_07_leader_attacking_character_takes_no_counter() -> void:
	var g := new_game()
	var t := put(g, 1, "E0-042", false)
	var lead: MVGame.Leader = g.players[0].leader
	await g.declare_attack(0, lead, t)
	ok(not lead.defeated and lead.seals == 5, "il Leader che attacca non subisce contrattacco")
	ok(not lead.ready, "il Leader che attacca si esaurisce")


func test_leader_attack_takes_no_strike_back() -> void:
	var g := new_game()
	var t := put(g, 1, "E0-044", false)          # 5/7
	var lead: MVGame.Leader = g.players[0].leader
	await g.declare_attack(0, lead, t)
	ok(not lead.defeated and lead.seals == 5, "nessun colpo di ritorno sul Leader")


func test_07_exhausted_leader_cannot_counter() -> void:
	var g := new_game()
	g.players[1].leader.ready = false
	var a := put(g, 0, "E0-009")
	await g.declare_attack(0, a, g.players[1].leader)
	ok(a in g.players[0].field, "Leader Esausto: niente contrattacco")
	ok(g.players[1].leader.seals == 4, "il Sigillo cade lo stesso")


func test_07_counter_and_seal_are_independent() -> void:
	var g := new_game("D1", "A1")                # difende Warlord ATK 4, Pronto
	var a := put(g, 0, "E0-042")                 # 5/6
	g.add_mod(a, "atk", 1)
	await g.declare_attack(0, a, g.players[1].leader)
	ok(g.players[1].leader.seals == 4, "Sigillo rimosso")
	ok(g.players[1].leader.ready, "il contrattacco non esaurisce il Leader")


func test_12_leader_vs_leader() -> void:
	var g := new_game()                          # Warlord 4 contro Arbiter 4 (v1.3)
	await g.declare_attack(0, g.players[0].leader, g.players[1].leader)
	ok(g.players[1].leader.seals == 4 and not g.players[0].leader.defeated, "4 >= 4: Sigillo")
	var g2 := new_game("D1", "A1")               # 4 contro un Champion portato a 5
	g2.players[1].leader.card_data = g2.players[1].leader.card_data.duplicate()
	g2.players[1].leader.card_data["atk"] = 5
	await g2.declare_attack(0, g2.players[0].leader, g2.players[1].leader)
	ok(g2.players[1].leader.seals == 5, "4 < 5: niente")


# ------------------------------------------------------------------ sostituzioni ed Equipaggiamenti

func test_bulwark_prevents_first_combat_destruction() -> void:
	var g := new_game()
	var t := put(g, 1, "E0-031", false, "E0-060")
	var a := put(g, 0, "E0-012")
	g.add_mod(a, "atk", 2)
	await g.declare_attack(0, a, t)
	ok(t in g.players[1].field, "BULWARK evita la prima distruzione in combattimento")


func test_veil_returns_to_hand_and_discards_equip() -> void:
	var g := new_game("A1", "X1")
	var t := put(g, 1, "E0-061", false, "E0-090")
	var a := put(g, 0, "E0-009")
	await g.declare_attack(0, a, t)
	ok(not t in g.players[1].field, "lascia il campo")
	ok(t.inst in g.players[1].hand, "torna in mano")
	ok("E0-090" in ids(g.players[1].discard), "l'Equipaggiamento va negli scarti")


func test_equipment_discarded_when_character_destroyed() -> void:
	var g := new_game()
	var t := put(g, 1, "E0-031", false, "E0-054")
	var a := put(g, 0, "E0-009")
	await g.declare_attack(0, a, t)
	var d := ids(g.players[1].discard)
	ok("E0-031" in d and "E0-054" in d, "Personaggio ed Equipaggiamento negli scarti")


# ------------------------------------------------------------------ risorse e mazzo

func test_deck_out() -> void:
	var g := new_game()
	g.players[0].deck = []
	g.draw(0, 1)
	ok(g.loser_flags[0], "pescare da mazzo vuoto fa perdere")


func test_temp_energy_paid_first() -> void:
	var g := new_game()
	var pl: MVGame.Player = g.players[0]
	pl.temp_energy = 2
	ok(g.pay(0, 1), "si paga 1")
	ok(pl.temp_energy == 1, "resta 1 Energia")
	ok(not g.pay(0, 99), "non si paga più di quanto si ha")


func test_deck_rules() -> void:
	var four: Array = []
	for i in 4: four.append("E0-001")
	for i in 36: four.append("E0-002")
	ok(MVGame.check_deck(four) != "", "4 copie: mazzo illegale")
	ok(MVGame.check_deck(["E0-001", "E0-001", "E0-001", "E0-002", "E0-002", "E0-002"]) != "", "6 carte: mazzo illegale")


func _turn(g: MVGame, p: int, dp: String) -> void:
	g.agents[p] = _fixed(dp)
	g.turn += 1
	await g.take_turn(p)


func test_01_energy_refills_not_accumulates() -> void:
	# il punto 01 (Energia che si accumula) è sostituito dalla regola dell'autore dell'11/12/2026
	var g := new_game()
	await _turn(g, 0, "2E")
	await _turn(g, 0, "2E")
	ok(g.players[0].energy() == 2, "dopo 2 turni la base è 2, l'Energia dei DP non si accumula")


func test_dp_conversions() -> void:
	var want := {"2E": [2, 0], "1E1D": [1, 1], "2D": [0, 2]}
	for dp in want:
		var g := new_game()
		var pl: MVGame.Player = g.players[0]
		var h := pl.hand.size()
		await _turn(g, 0, dp)
		var a: Fixed = g.agents[0]
		# nella Main Phase: base 1 (primo turno) + Energia dei DP
		ok(a.main_energy == 1 + want[dp][0] and pl.hand.size() - h == want[dp][1], "conversione " + dp)


func test_03_no_automatic_energy() -> void:
	var g := new_game()
	var pl: MVGame.Player = g.players[0]
	var deck := pl.deck.size()
	for i in 4:
		await _turn(g, 0, "2D")
	ok(pl.energy() == 4 and pl.bonus_energy == 0, "solo la base (4 al quarto turno), nessuna Energia in più senza DP")
	ok(pl.deck.size() == deck - 8, "solo le 8 pescate lasciano il mazzo (niente pescata automatica)")


func test_02_restand_after_develop() -> void:
	var g := new_game()
	var u := put(g, 0, "E0-001", false)
	await _turn(g, 0, "1E1D")
	ok(u.ready, "RESTAND rialza i Personaggi")
	ok(g.players[0].leader.ready, "e il Leader")


func test_ember_energy_expires_dp_energy_stays() -> void:
	var g := new_game()
	var pl: MVGame.Player = g.players[0]
	pl.bonus_energy = 1
	await _turn(g, 0, "2E")
	ok(pl.bonus_energy == 0 and pl.temp_energy == 1, "l'Energia temporanea (carte e DP) scade, la base si ricarica")


func test_energy_ramp_and_dp_extra() -> void:
	# regola dell'autore (11/12/2026): base 1, +1 ogni proprio turno fino a 10; i DP danno 1 o 2 in più solo per il turno
	var g := new_game()
	var pl: MVGame.Player = g.players[0]
	var seen := []
	for k in 12:
		await _turn(g, 0, "2E")
		seen.append(pl.max_energy)
	ok(seen.slice(0, 3) == [1, 2, 3], "la base sale di 1 a turno")
	ok(seen[11] == 10 and seen[9] == 10, "la base si ferma a 10")
	ok(pl.temp_energy == 10 and pl.bonus_energy == 0, "a fine turno resta la base, i 2 dei DP scadono")


func test_14_single_full_mulligan() -> void:
	var k0 := MVCards.deck("A1")
	var k1 := MVCards.deck("D1")
	var a0 := _fixed("2E", true)
	var a1 := _fixed()
	var g := MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [a0, a1], 3)
	await g.setup()
	ok(a0.mull_calls == 1, "mulligan chiesto una volta")
	ok(g.players[0].hand.size() == 5, "5 carte dopo il mulligan")
	ok(g.players[0].hand.size() + g.players[0].deck.size() + g.players[0].seal_cards.size() == 40, "nessuna carta persa")


# ------------------------------------------------------------------ parole chiave e bersagli

func test_05_fortify_counts_against_breach() -> void:
	var g := new_game()
	var t := put(g, 1, "E0-034", true)           # 1/3 FORTIFY -> DEF 4 da Pronto
	ok(g.defense(t) == 4, "FORTIFY +1 DEF da Pronto")
	var b := put(g, 0, "E0-012")                 # BREACH 4/3
	await g.declare_attack(0, b, t)
	ok(not t in g.players[1].field, "4 >= 4: distrutto")
	var t2 := put(g, 1, "E0-034", true)
	var b2 := put(g, 0, "E0-008")                # BREACH 2/1
	await g.declare_attack(0, b2, t2)
	ok(t2 in g.players[1].field, "2 < 4: resta")


func test_06_redirect_only_to_legal_targets() -> void:
	var g := new_game()
	var t := put(g, 1, "E0-061", false)
	var ready := put(g, 1, "E0-063", true)       # Pronto, l'attaccante non ha BREACH: illegale
	var a := put(g, 0, "E0-009")
	var c := MVGame.Combat.new()
	c.attacker = a
	c.att_player = 0
	c.target = t
	var opts := g.redirect_options(c, true)
	ok(not ready in opts, "REDIRECT non sceglie bersagli illegali")
	ok(opts.is_empty(), "nessuna alternativa legale: l'attacco resta")


func test_10_implicit_target_and_magistrates_seal() -> void:
	var g := new_game()
	var u := put(g, 1, "E0-031", true, "E0-056")
	ok(g.protected_from(u, 0, "technique"), "bersaglio implicito protetto da MAGISTRATE'S SEAL")


func test_11_new_object_after_zone_change() -> void:
	var g := new_game()
	var u := put(g, 1, "E0-067", false, "E0-057")
	g.use_once(u.inst, "misdirect")
	g.use_once(u.equip, "mantle")
	g.bounce(u)
	ok(not g.once_used(u.inst, "misdirect"), "cambio di zona: nuovo oggetto, Once per Turn azzerato")


func test_11_once_per_turn_same_object() -> void:
	var g := new_game()
	var u := put(g, 1, "E0-067", false)
	g.use_once(u.inst, "misdirect")
	ok(g.once_used(u.inst, "misdirect"), "stesso oggetto: Once per Turn usato")


func test_rush_cannot_attack_in_first_two_turns() -> void:
	var g := new_game()
	g.turn = 1
	g.players[0].temp_energy = 5
	var inst := MVGame.CardInst.new(MVCards.card("E0-002"), 0)
	g.players[0].hand.append(inst)
	await g.play_character(0, inst)
	var u: MVGame.Unit = g.players[0].field[-1]
	ok(u.ready, "RUSH entra Pronto")
	ok(g.attack_targets(0, u).is_empty(), "turno 1: niente attacchi")
	g.turn = 2
	ok(g.attack_targets(0, u).is_empty(), "turno 2: niente attacchi")


func test_warpath_gives_eot_bonus_to_another() -> void:
	var g := new_game()
	var cap := put(g, 0, "E0-010")
	var mate := put(g, 0, "E0-001")
	var t := put(g, 1, "E0-061", false)
	var before := g.atk(mate)
	await g.declare_attack(0, cap, t)
	ok(g.atk(mate) == before + 1, "WARPATH CAPTAIN dà +1 ATK a un altro")


func test_silence_stops_triggered_abilities() -> void:
	var g := new_game("A1", "X1")
	var m := put(g, 1, "E0-067", false)
	m.no_ability_until = g.turn
	ok(not g.abilities_on(m), "Silenzio: niente abilità")


# ------------------------------------------------------------------ partite intere

func test_all_nine_decks_are_legal() -> void:
	for d in MVCards.decks:
		ok(d["cards"].size() == 40 and MVGame.check_deck(d["cards"]) == "", "mazzo " + String(d["id"]))


func _full(seed_value: int) -> Array:
	var k0 := MVCards.deck("A1")
	var k1 := MVCards.deck("X3")
	var a0 := MVAI.new("ADAPTIVE")
	var a1 := MVAI.new("ADAPTIVE")
	a0.think_delay = 0.0
	a1.think_delay = 0.0
	var g := MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [a0, a1], seed_value)
	var r: Dictionary = await g.play()
	return [r, g.turn]


func test_games_finish_and_are_deterministic() -> void:
	var r1: Array = await _full(7)
	var r2: Array = await _full(7)
	print("  partita intera: ", r1, " / ", r2)
	ok(str(r1) == str(r2), "stessa partita con lo stesso seme")
	ok(not r1[0].has("timeout"), "la partita finisce")


func test_deck_code_roundtrip() -> void:
	var dk: Dictionary = MVCards.decks[0]
	var deck := {"leader": dk["leader"], "cards": dk["cards"].duplicate()}
	var code := MVDeckCode.encode(deck)
	var r := MVDeckCode.decode(code)
	ok(r.has("deck"), "codice del mazzo: si rilegge")
	var a: Array = deck["cards"].duplicate(); a.sort()
	var b: Array = r["deck"]["cards"].duplicate(); b.sort()
	ok(a == b and r["deck"]["leader"] == deck["leader"], "codice del mazzo: stesse carte e stesso Champion")
	ok(MVDeckCode.decode("ciao").has("error") and MVDeckCode.decode("MV1:E0:L01:999x3").has("error"), "codice del mazzo: codici sbagliati rifiutati")
	var part := {"leader": dk["leader"], "cards": dk["cards"].slice(0, 10)}
	MVDeckCode.complete(part)
	var bad := 0
	for id in part["cards"]:
		if part["cards"].count(id) > mini(3, MVEconomy.owned(id)) and not dk["cards"].slice(0, 10).has(id):
			bad += 1
	ok(part["cards"].size() <= MVGame.DECK_MAX and bad == 0, "Completa: al massimo 40 carte, solo copie possedute")



func test_weekly_challenges_solvable() -> void:
	var f := FileAccess.open("res://data/multiverse/weekly_challenges.json", FileAccess.READ)
	var all: Array = JSON.parse_string(f.get_as_text())["list"]
	ok(all.size() >= 78, "sfide della settimana: almeno 26 settimane da 3 (%d)" % all.size())
	var bad := 0
	var naive_wins := 0
	for c in all:
		for solve in [true, false]:
			var ds: Array = MVChallenges.decks("")
			var sc := Scripted.new()
			sc.think_delay = 0.0
			sc.dp = String(c["dp"]) if solve else "1E1D"
			var naive: Array = []
			for i in c["field"].size():
				naive.append(["atk", i])
			sc.steps = c["solution"] if solve else naive
			var g := MVGame.new([ds[0]["cards"], ds[1]["cards"]], [ds[0]["leader"], ds[1]["leader"]], [sc, MVAI.new("ADAPTIVE")], 9)
			MVChallenges.apply_def(g, c)
			await g.play(true)
			var won := g.result.has("win") and int(g.result["win"]) == 0
			if solve and not won:
				bad += 1
			if not solve and won:
				naive_wins += 1
	ok(bad == 0, "sfide della settimana: ogni soluzione salvata vince (%d sbagliate)" % bad)
	ok(naive_wins == 0, "sfide della settimana: attaccare con tutti senza pensare non basta (%d)" % naive_wins)
	ok(MVChallenges.weekly().size() == 3, "ogni settimana ci sono 3 sfide")
