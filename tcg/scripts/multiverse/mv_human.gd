class_name MVHuman
extends RefCounted
## Human player for MVGame: every decision becomes a request that the battle screen shows;
## the screen calls answer() and the engine continues.
##
## Request kinds (req["kind"]):
##   mulligan                     -> bool
##   dp                           -> "2E" | "1E1D" | "2D"
##   main                         -> {type: play|equip|technique|attack|end, ...}
##   targets {options, n, key, optional}  -> Array (may be empty when optional)
##   order_top {cards}            -> one of cards (kept on top)
##   bottom_top {card}            -> bool (true = to the bottom)
##   yes_no {text, key}           -> bool
##   redirect {options, forced}   -> unit/leader or null
##   defend {options, combat}     -> one of options or null (PASS)

signal request(req: Dictionary)
signal answered(value)

var pending: Dictionary = {}


func ask(req: Dictionary):
	pending = req
	request.emit(req)
	var v = await answered
	pending = {}
	return v


func answer(v) -> void:
	if pending.is_empty():
		return
	answered.emit(v)


func want_mulligan(g: MVGame, p: int) -> bool:
	return bool(await ask({"kind": "mulligan"}))


func choose_mulligan(g: MVGame, p: int) -> Array:
	var r = await ask({"kind": "hand_pick", "key": "mulligan", "options": g.players[p].hand.duplicate(), "n": g.players[p].hand.size(), "min": 0})
	return r if r is Array else []


func choose_bottom(g: MVGame, p: int):
	var r = await ask({"kind": "hand_pick", "key": "dp_bottom", "options": g.players[p].hand.duplicate(), "n": 1, "min": 1})
	return r[0] if r is Array and not r.is_empty() else null


func choose_dp(g: MVGame, p: int) -> String:
	return String(await ask({"kind": "dp"}))


func main_phase(g: MVGame, p: int) -> void:
	while g.result.is_empty():
		var a: Dictionary = await ask({"kind": "main"})
		match String(a.get("type", "")):
			"end":
				return
			"play":
				await g.play_character(p, a["card"])
			"equip":
				g.play_equipment(p, a["card"], a["unit"])
			"technique":
				await g.play_technique(p, a["card"], a.get("targets", []))
			"attack":
				await g.declare_attack(p, a["attacker"], a["target"])
			"ability":                                  # Special Deck: abilità attivabili (Leader, Character, Equipment)
				await g.activate(p, String(a.get("id", "")))
			"charge":                                   # regole 1.3: Energia assegnata
				g.charge(p, a.get("unit"))


func choose_targets(g: MVGame, p: int, key: String, options: Array, n: int) -> Array:
	var r = await ask({"kind": "targets", "options": options, "n": n, "key": key, "optional": true})
	return r if r is Array else []


## Special Deck: sceglie fra carte che non sono sul tavolo (cima del mazzo, Scarto, mano).
func choose_cards(g: MVGame, p: int, key: String, cards: Array, n: int) -> Array:
	var r = await ask({"kind": "card_pick", "key": key, "cards": cards, "n": n, "optional": key != "discard"})
	if r == null:
		return []
	return [r] if not (r is Array) else r


func order_top(g: MVGame, p: int, two: Array):
	return await ask({"kind": "order_top", "cards": two})


func bottom_top(g: MVGame, p: int, inst) -> bool:
	return bool(await ask({"kind": "bottom_top", "card": inst}))


func mirror_trap(g: MVGame, target, alts: Array):
	var r = await ask({"kind": "redirect", "options": alts, "forced": false, "source": "MIRROR TRAP", "target": target})
	return r


func mirror_sigil(g: MVGame, target, alts: Array):
	return await ask({"kind": "redirect", "options": alts, "forced": false, "source": "MIRROR SIGIL", "target": target})


func want_veil(g: MVGame, u) -> bool:
	return bool(await ask({"kind": "yes_no", "key": "veil", "unit": u}))


func want_burst(g: MVGame, p: int, inst) -> bool:
	return bool(await ask({"kind": "yes_no", "key": "burst", "name": String(inst.card["name"])}))


func want_mask(g: MVGame, m: int, top) -> bool:
	return bool(await ask({"kind": "yes_no", "key": "mask", "card": top}))


## Abilità facoltative (Champion e REDLINE COMMANDER): il gioco chiede conferma, alla One Piece TCG
## (richiesta dell'autore, 11/12/2026: prima si attivavano da sole e il giocatore non se ne accorgeva).
## QoL 13/12/2026: non si chiede quando il +1 non può cambiare niente (l'abilità resta da usare più avanti).
## +1 ATK: inutile se anche con +1 l'attacco non arriva (una reazione può solo alzare la DEF).
## +1 DEF: inutile se l'attacco già non basta e il difensore non ha SPIKES (lì la DEF è il contrattacco).
func want_bonus(g: MVGame, p: int, c, src := "") -> bool:
	var need: int = g.seal_threshold(c.target) if c.target.is_leader else g.defense(c.target, c)
	if g.atk(c.attacker, c) + 1 < need:
		return false
	return bool(await ask({"kind": "power", "src": src, "stat": "ATK", "unit": c.attacker}))


func want_def_bonus(g: MVGame, p: int, c, src := "") -> bool:
	if not c.target.is_leader and g.atk(c.attacker, c) < g.defense(c.target, c) and not g.has_kw(c.target, "SPIKES"):
		return false
	return bool(await ask({"kind": "power", "src": src, "stat": "DEF", "unit": c.target}))


func choose_guard(g: MVGame, d: int, c, options: Array, need: int):
	return await ask({"kind": "guard", "options": options, "unit": c.target, "attacker": c.attacker, "need": need})


func choose_counter(g: MVGame, d: int, c) -> String:
	return String(await ask({"kind": "counter_choice", "unit": c.target, "attacker": c.attacker,
		"atk": g.counter_value(c.target, c.attacker, "COUNTER", c), "def": g.counter_value(c.target, c.attacker, "SPIKES", c)}))


func choose_redirect(g: MVGame, d: int, c, opts: Array, forced: bool):
	return await ask({"kind": "redirect", "options": opts, "forced": forced, "source": "REDIRECT", "target": c.target})


func defender_response(g: MVGame, d: int, c, options: Array):
	return await ask({"kind": "defend", "options": options, "combat": c})
