class_name MVAI
extends RefCounted
## Multiverse TCG heuristic player (port of GreedyAgent in tcg/multiverse/ai.py).
## Good enough to exercise every rule and card; not a strong player.
## econ: ADAPTIVE | ENERGY (2E) | DRAW (2D) | BALANCED (1E1D)

const MAIN_REMOVAL := ["E0-018", "E0-053", "E0-082"]
const MAIN_EXHAUST := ["E0-047", "E0-051", "E0-079", "E0-083"]
const MAIN_BUFF := ["E0-016", "E0-017", "E0-020", "E0-021", "E0-023", "E0-050"]

var econ := "ADAPTIVE"
var reserve_block := true
var think_delay := 0.0          # seconds between actions when a human is watching
var expert := false             # CPU Esperta (13/12/2026): guarda il turno dopo (colpo di grazia e minaccia avversaria)


func _init(e: String = "ADAPTIVE") -> void:
	econ = e


func _pause(g: MVGame) -> void:
	if think_delay > 0.0:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			await tree.create_timer(think_delay).timeout


func want_mulligan(g: MVGame, p: int) -> bool:
	for c in g.players[p].hand:
		if c.card["type"] == "CH" and int(c.card["cost"]) <= 3:
			return false
	return true


## Mulligan parziale (regole 0.8): se la mano non ha Character economici la rimette tutta,
## altrimenti rimette solo le carte da 6 in su.
func choose_mulligan(g: MVGame, p: int) -> Array:
	var hand: Array = g.players[p].hand
	if await want_mulligan(g, p):
		return hand.duplicate()
	return hand.filter(func(c): return int(c.card["cost"]) >= 6)


## DP «2D»: in fondo al mazzo va la carta più cara che non si giocherà a breve.
func choose_bottom(g: MVGame, p: int):
	var best = null
	for c in g.players[p].hand:
		if best == null or int(c.card["cost"]) > int(best.card["cost"]):
			best = c
	return best


func choose_dp(g: MVGame, p: int) -> String:
	match econ:
		"ENERGY": return "2E"
		"DRAW": return "2D"
		"BALANCED": return "1E1D"
	var pl: MVGame.Player = g.players[p]
	if pl.hand.size() <= 1:
		return "2D"
	var en := pl.energy()
	var castable := false
	for c in pl.hand:
		var cost := int(c.card["cost"])
		if cost <= en + 2 and cost > en:
			castable = true
	if pl.hand.size() >= 4 and castable:
		return "2E"
	return "1E1D"


func _reserve(g: MVGame, p: int) -> int:
	if not reserve_block:
		return 0
	var best := 99
	for c in g.players[p].hand:
		if c.card["type"] == "TC" and c.card["timing"] == "REACTION":
			best = mini(best, int(c.card["cost"]))
	return 0 if best == 99 else best


func _affordable(g: MVGame, p: int, cost: int) -> bool:
	var pl: MVGame.Player = g.players[p]
	return pl.bonus_energy + maxi(0, pl.temp_energy - _reserve(g, p)) >= cost


func _weakest(g: MVGame, p: int) -> int:
	var w := 99
	for u in g.players[p].field:
		w = mini(w, unit_value(u))
	return w


func unit_value(u) -> int:
	if u.is_leader:
		return 10
	return int(u.card()["cost"]) + (0 if u.equip == null else int(u.equip.card["cost"]))


func main_phase(g: MVGame, p: int) -> void:
	for k in 40:
		if not g.result.is_empty():
			return
		await _pause(g)
		if not await _one_action(g, p):
			return


func _one_action(g: MVGame, p: int) -> bool:
	var pl: MVGame.Player = g.players[p]
	var o := g.opp(p)
	var hand: Array = pl.hand.duplicate()
	for inst in hand:                                   # 1. removal and exhaust
		var c: Dictionary = inst.card
		if c["type"] == "TC" and (c["id"] in MAIN_REMOVAL or c["id"] in MAIN_EXHAUST) and g.can_play(p, inst) and _affordable(g, p, int(c["cost"])):
			var opts := g.technique_options(p, c)
			if c["id"] in MAIN_EXHAUST and not c["id"] in ["E0-079", "E0-083"]:
				opts = opts.filter(func(u): return u.ready)
			if opts.is_empty():
				continue
			opts.sort_custom(func(a, b): return unit_value(a) > unit_value(b))
			return await g.play_technique(p, inst, opts.slice(0, 2))
	var chars := hand.filter(func(i): return i.card["type"] == "CH")
	chars.sort_custom(func(a, b): return int(a.card["cost"]) > int(b.card["cost"]))
	for inst in chars:                                  # 2. Characters, most expensive first
		if g.players[p].field.size() >= MVGame.FIELD_SLOTS and int(inst.card["cost"]) <= _weakest(g, p):
			continue                                    # sostituisce solo con qualcosa di meglio
		if g.can_play(p, inst) and _affordable(g, p, int(inst.card["cost"])):
			return await g.play_character(p, inst) != null
	var eqs := hand.filter(func(i): return i.card["type"] == "EQ")
	eqs.sort_custom(func(a, b): return int(a.card["cost"]) > int(b.card["cost"]))
	for inst in eqs:                                    # 3. Equipment
		if g.can_play(p, inst) and _affordable(g, p, int(inst.card["cost"])):
			var free := pl.field.filter(func(u): return u.equip == null)
			if not free.is_empty():
				free.sort_custom(func(a, b): return g.atk(a) * 10 + g.defense(a) > g.atk(b) * 10 + g.defense(b))
				return g.play_equipment(p, inst, free[0])
	if await _special(g, p, hand):                      # 3b. Special Deck DARK MOLA: Tecniche e abilità
		return true
	for inst in hand:                                   # 4. Hand of Smoke
		if inst.card["id"] == "E0-080" and not g.players[o].hand.is_empty() and g.can_play(p, inst) and _affordable(g, p, int(inst.card["cost"])):
			return await g.play_technique(p, inst, [])
	return await _attack(g, p)                          # 5. attacks


func _est_bonus(g: MVGame, a, t) -> int:
	if a.is_leader:
		return 0
	var b := 0
	if a.cid() == "E0-007":
		b += 1
	if a.cid() == "E0-003" and not t.is_leader:
		b += 1
	if a.equip != null and a.equip.cid() == "E0-030" and t.is_leader:
		b += 1
	return b


## Champion «in guardia»: con COUNTER resta pronto se l'avversario ha Character che il contrattacco distruggerebbe,
## a meno che l'attacco del Champion non chiuda la partita.
func guard_stance(g: MVGame, p: int) -> bool:
	var L = g.players[p].leader
	if not MVCards.has_kw(L.card_data, "COUNTER"):
		return false
	var o := g.opp(p)
	if g.players[o].leader.seals == 0:
		return false
	for u in g.players[o].field:
		if g.defense(u) <= L.base_atk() and g.atk(u) >= g.seal_threshold(L):
			return true
	return false


## Quanti colpi al Champion di `p` può portare l'avversario nel suo prossimo turno (tutti i suoi Character tornano Pronti).
func threat(g: MVGame, p: int) -> int:
	var n := 0
	var th := g.seal_threshold(g.players[p].leader)
	for u in g.players[g.opp(p)].field:
		if g.atk(u) >= th and u.skip_ready == 0:
			n += 1
	if g.players[g.opp(p)].leader.base_atk() >= th:
		n += 1
	return n


## Quanti dei miei attaccanti Pronti possono rompere un Sigillo adesso.
func my_hits(g: MVGame, p: int) -> int:
	var L = g.players[g.opp(p)].leader
	var n := 0
	for a in g.players[p].field:
		if a.ready and L in g.attack_targets(p, a) and g.atk(a) + _est_bonus(g, a, L) >= g.seal_threshold(L):
			n += 1
	return n


func best_attack(g: MVGame, p: int) -> Array:
	var pl: MVGame.Player = g.players[p]
	var best: Array = []
	var attackers: Array = pl.field.filter(func(u): return u.ready)
	if pl.leader.ready and not guard_stance(g, p):
		attackers.append(pl.leader)
	var lethal := false
	var danger := false
	if expert:
		var oL = g.players[g.opp(p)].leader
		lethal = my_hits(g, p) + (1 if pl.leader.ready else 0) > oL.seals
		danger = not lethal and threat(g, p) > pl.leader.seals
		if danger:      # in pericolo: chi protegge il Champion resta Pronto
			attackers = attackers.filter(func(u): return u.is_leader or not g.has_kw(u, "INTERCEPT"))
	for a in attackers:
		for t in g.attack_targets(p, a):
			var est := g.atk(a) + _est_bonus(g, a, t)
			var v := 0.0
			if t.is_leader:
				if est < g.seal_threshold(t):
					continue
				v = 106.0 if t.seals == 0 else 4.0
				if lethal:
					v += 60.0
				elif danger:
					v = 1.0 if t.seals > 0 else v
				if g.counter_kills(t, a):
					v -= unit_value(a) * 0.7
			else:
				if est < g.defense(t):
					continue
				v = unit_value(t) + 1
				if danger and g.atk(t) >= g.seal_threshold(pl.leader):
					v += 6.0      # togli di mezzo chi minaccia il tuo Champion
				if g.counter_kills(t, a):
					v -= unit_value(a) * 0.9
			if best.is_empty() or v > best[0]:
				best = [v, a, t]
	return best


func _attack(g: MVGame, p: int) -> bool:
	if _charge_step(g, p):                              # regole 1.3: Energia avanzata su chi attacca
		return true
	var best := best_attack(g, p)
	if best.is_empty():
		for inst in g.players[p].hand.duplicate():      # a buff that enables a hit
			var c: Dictionary = inst.card
			if c["id"] in MAIN_BUFF and g.can_play(p, inst) and _affordable(g, p, int(c["cost"])):
				if c["id"] == "E0-023":
					if g.players[p].field.filter(func(u): return u.ready).size() >= 2:
						return await g.play_technique(p, inst, [])
					continue
				var ready := g.technique_options(p, c).filter(func(u): return u.ready)
				var x := 2 if c["id"] in ["E0-017", "E0-021"] else 1
				if not ready.is_empty() and _buff_helps(g, p, ready[0], x):
					ready.sort_custom(func(a, b): return g.atk(a) > g.atk(b))
					return await g.play_technique(p, inst, ready.slice(0, 2))
		return false
	if best[0] <= 0:
		return false
	return await g.declare_attack(p, best[1], best[2])


## Regole 1.3: con l'Energia che avanza dà +1 ATK a chi può così vincere un combattimento o rompere un Sigillo,
## oppure accende un EXALTED. Un'Energia alla volta: il ciclo delle azioni ricalcola dopo ogni passo.
func _charge_step(g: MVGame, p: int) -> bool:
	var pl: MVGame.Player = g.players[p]
	var avail := pl.bonus_energy + maxi(0, pl.temp_energy - _reserve(g, p))
	if avail < MVGame.CHARGE_COST or g.phase != "main":
		return false
	var attackers: Array = pl.field.filter(func(u): return u.ready)
	if pl.leader.ready and not guard_stance(g, p) and g.can_charge(p, pl.leader):
		attackers.append(pl.leader)
	var pick = null
	var pick_v := 0.0
	for a in attackers:
		var need_x := MVGame.exalted_need(a.card())
		if need_x > 0 and g.charge_of(a) < need_x and need_x - g.charge_of(a) <= avail and g.abilities_on(a):
			var v0 := 30.0
			if v0 > pick_v:
				pick = a
				pick_v = v0
		for t in g.attack_targets(p, a):
			var need: int = g.seal_threshold(t) if t.is_leader else g.defense(t)
			var gap := need - (g.atk(a) + _est_bonus(g, a, t))
			if gap < 1 or gap > avail:
				continue
			var v := (60.0 if t.is_leader else 20.0 + unit_value(t)) - gap * 5.0
			if v > pick_v:
				pick = a
				pick_v = v
	if pick == null:
		return false
	return g.charge(p, pick)


func _buff_helps(g: MVGame, p: int, u, x: int) -> bool:
	for t in g.attack_targets(p, u):
		var need: int = g.seal_threshold(t) if t.is_leader else g.defense(t)
		if g.atk(u) < need and need <= g.atk(u) + x:
			return true
	return false


func choose_targets(g: MVGame, p: int, key: String, options: Array, n: int) -> Array:
	var o := options.duplicate()
	match key:
		"buff_atk", "warpath", "exhaust":
			o.sort_custom(func(a, b): return (1 if a.ready else 0) * 100 + g.atk(a) > (1 if b.ready else 0) * 100 + g.atk(b))
		"bounce":
			o.sort_custom(func(a, b): return unit_value(a) > unit_value(b))
		"replace":
			o.sort_custom(func(a, b): return unit_value(a) < unit_value(b))
		"debuff_atk", "lock", "destroy":
			o.sort_custom(func(a, b): return g.atk(a) * 10 + unit_value(a) > g.atk(b) * 10 + unit_value(b))
		"debuff_def":
			o.sort_custom(func(a, b): return (0 if a.ready else 100) + unit_value(a) > (0 if b.ready else 100) + unit_value(b))
		"buff_def":
			o.sort_custom(func(a, b): return unit_value(a) > unit_value(b))
		"bounce_own":
			# Special Deck: rimanda in mano solo chi ha già attaccato (Esausto) e ha un ingresso utile; mai i token
			o = o.filter(func(u): return not u.ready and not MVCards.is_token(u.card()) and int(u.card()["cost"]) <= g.players[p].energy())
			if key == "bounce_own" and n > 1:
				o = []                                  # NIGHT WITHOUT END: l'IA tiene i suoi in campo
		"recall_return":
			o.sort_custom(func(a, b): return _recall_score(g, p, a) > _recall_score(g, p, b))
	return o.slice(0, n)


## Special Deck: carte da mazzo, Scarto o mano. Prende la più costosa che può pagare presto; scarta la più cara.
func choose_cards(g: MVGame, p: int, key: String, cards: Array, n: int) -> Array:
	var o := cards.duplicate()
	if key == "discard":
		o.sort_custom(func(a, b): return int(a.card["cost"]) > int(b.card["cost"]))
		return o.slice(0, n)
	o.sort_custom(func(a, b): return int(a.card["cost"]) > int(b.card["cost"]))
	return o.slice(0, n)


## Quanto conviene ripescare un Character con DARK RECALL: Esausto (ha già attaccato), costo alto (sblocca di più).
func _recall_score(g: MVGame, p: int, u) -> int:
	return (100 if not u.ready else 0) + int(u.card()["cost"]) * 10 - (1000 if MVCards.is_token(u.card()) else 0)


const SD_OPP_TECH := ["SD01-013", "SD03-010", "SD03-011", "SD04-010", "SD04-011", "SD04-014"]


## Special Deck DARK MOLA: usa Tecniche, abilità del Leader e dei Character. Euristica semplice, da rifinire.
func _special(g: MVGame, p: int, hand: Array) -> bool:
	var pl: MVGame.Player = g.players[p]
	var o := g.opp(p)
	for inst in hand:
		var c: Dictionary = inst.card
		var cid := String(c["id"])
		if c["type"] != "TC" or not cid.begins_with("SD") or not g.can_play(p, inst) or not _affordable(g, p, int(c["cost"])):
			continue
		if cid in SD_OPP_TECH:
			var opts := g.technique_options(p, c)
			if cid == "SD03-010":
				opts = opts.filter(func(u): return u.ready or u.skip_ready == 0)
			if opts.is_empty():
				continue
			opts.sort_custom(func(a, b): return g.atk(a) * 10 + unit_value(a) > g.atk(b) * 10 + unit_value(b))
			return await g.play_technique(p, inst, opts.slice(0, 2) if cid == "SD04-014" else [opts[0]])
		match cid:
			"SD02-009":
				if g.free_slots(p) >= 1:
					return await g.play_technique(p, inst, [])
			"SD02-010", "SD02-012":
				if g.free_slots(p) >= 2:
					return await g.play_technique(p, inst, [])
			"SD01-014", "SD04-013":
				return await g.play_technique(p, inst, [])
			"SD03-009", "SD03-012":
				var en := pl.energy()
				for x in pl.hand:
					if x != inst and int(x.card["cost"]) > en - int(c["cost"]) and int(x.card["cost"]) <= en - int(c["cost"]) + 2:
						return await g.play_technique(p, inst, [])
			"SD03-013":
				if g.players[o].field.size() >= 2:
					return await g.play_technique(p, inst, [])
			"SD01-015":
				if g.players[o].field.any(func(u): return int(u.card()["cost"]) <= 4):
					return await g.play_technique(p, inst, [])
	var acts := g.activatables(p)
	if acts.is_empty():
		return false
	acts.sort_custom(func(a, b): return int(a["cost"]) > int(b["cost"]))
	for a in acts:
		var aid := String(a["id"])
		if not _affordable(g, p, int(a["cost"])):
			continue
		if aid == "L:recall":
			var best = null
			for u in pl.field:
				if MVCards.is_token(u.card()):
					continue
				var lim := int(u.card()["cost"])
				# Esausto: basta una sostituta; Pronto: solo se la sostituta costa uguale (nuovo On Entry senza perdere campo)
				var need := 0 if not u.ready else lim
				if pl.hand.any(func(x): return x.card["type"] == "CH" and int(x.card["cost"]) <= lim and int(x.card["cost"]) >= need):
					if best == null or _recall_score(g, p, u) > _recall_score(g, p, best):
						best = u
			if best == null:
				continue
		if aid == "L:seal_char" and not g.players[o].field.any(func(u): return u.ready and g.atk(u) >= 3):
			continue
		if aid == "L:seal_leader" and g.activatables(p).any(func(x): return x["id"] == "L:seal_char") and g.players[o].field.any(func(u): return u.ready and g.atk(u) >= 3):
			continue
		if await g.activate(p, aid):
			return true
	return false


func order_top(g: MVGame, p: int, two: Array):
	for c in two:
		if int(c.card["cost"]) <= g.players[p].energy() + 2:
			return c
	return two[0]


func bottom_top(g: MVGame, p: int, inst) -> bool:
	return int(inst.card["cost"]) > g.players[p].energy() + 2


func _cheapest(alts: Array):
	var best = alts[0]
	for u in alts:
		if unit_value(u) < unit_value(best):
			best = u
	return best


func mirror_trap(g: MVGame, target, alts: Array):
	return _cheapest(alts) if unit_value(target) >= 3 else null


func mirror_sigil(g: MVGame, target, alts: Array):
	return _cheapest(alts)


func want_veil(g: MVGame, u) -> bool:
	return true


## MASK OF A THOUSAND: manda in fondo le carte care dell'avversario.
func want_burst(g: MVGame, p: int, inst) -> bool:
	return true


func want_mask(g: MVGame, m: int, top) -> bool:
	return int(top.card["cost"]) >= 3


func want_bonus(g: MVGame, p: int, c, _src := "") -> bool:
	return true


func want_def_bonus(g: MVGame, p: int, c, _src := "") -> bool:
	return true


func fails_against(g: MVGame, c, t) -> bool:
	var a := g.atk(c.attacker, c)
	if t.is_leader:
		return a < g.seal_threshold(t)
	return a < g.defense(t)


## Guardia (regole 0.7): l'IA difende sempre il Champion e i Character da costo 2 in su, con la carta più economica.
func choose_guard(g: MVGame, d: int, c, options: Array, need: int):
	if not c.target.is_leader and int(c.target.card().get("cost", 0)) < 2:
		return null
	var best = null
	for o in options:
		if best == null or int(o.card.get("cost", 0)) < int(best.card.get("cost", 0)):
			best = o
	return best


## Con COUNTER e SPIKES insieme il difensore ne sceglie una: l'IA prende quella col valore più alto.
func choose_counter(g: MVGame, d: int, c) -> String:
	return "COUNTER" if g.counter_value(c.target, c.attacker, "COUNTER", c) >= g.counter_value(c.target, c.attacker, "SPIKES", c) else "SPIKES"


func choose_redirect(g: MVGame, d: int, c, opts: Array, forced: bool):
	if opts.is_empty():
		return null
	if fails_against(g, c, c.target):
		return opts[0] if forced else null
	for t in opts:
		if fails_against(g, c, t):
			return t
	var units := opts.filter(func(x): return not x.is_leader)
	if c.target.is_leader and c.target.seals == 0 and not units.is_empty():
		return _cheapest(units)
	if forced:
		return _cheapest(units) if not units.is_empty() else null
	return null


func defender_response(g: MVGame, d: int, c, options: Array):
	if options.is_empty() or fails_against(g, c, c.target):
		return null
	var a := g.atk(c.attacker, c)
	var t = c.target
	var need: int = (a - g.seal_threshold(t) + 1) if t.is_leader else (a - g.defense(t, c) + 1)
	if not t.is_leader and unit_value(t) < 2:
		return null
	var blocks := options.filter(func(o): return o[0] == "BLOCK")
	blocks.sort_custom(func(x, y): return int(x[1].card["block"]) < int(y[1].card["block"]))
	for o in blocks:
		if int(o[1].card["block"]) >= need:
			return o
	for o in options:                 # RAPIDA (0.9): salva il Character attaccato
		if o[0] == "QUICK":
			match o[1].cid():
				"E0-046":
					if g.defense(t, c) + 2 > a and g.defense(t, c) <= a:
						return o
				"E0-078":
					if g.defense(t, c) <= a and unit_value(t) >= 3:
						return o
				"E0-016":
					if g.counter_value(t, c.attacker, "COUNTER") >= 0 and g.atk(t) + 1 >= g.defense(c.attacker):
						return o
	for o in options:
		if o[0] == "REACTION":
			for x in g.attack_targets_ignoring_turn(c.att_player, c.attacker):
				if x != t and fails_against(g, c, x):
					return o
	return null
