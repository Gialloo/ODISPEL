class_name MVGame
extends RefCounted
## Multiverse TCG rules engine (Core Rules reconciliation 0.4, 11/12/2026).
## GDScript port of tcg/multiverse/engine.py + effects.py, now the reference engine (the Python twin is archived at rules 0.4, 13/12/2026).
## Every decision is asked to agents[p] with `await`: the AI answers at once (the game then runs
## synchronously, which is what tests and simulations use), the human agent waits for the UI.
## Rules choices and their sources: tcg/docs/CONTRADDIZIONI.md.

signal changed            # something visible changed: the UI redraws
signal game_over(result)

const FIELD_SLOTS := 5
const OPENING_HAND := 5
const NO_ATTACK_GLOBAL_TURNS := 2
const DECK_MIN := 40
const DECK_MAX := 40              # regole 0.7 (autore, 13/12/2026): mazzo a misura fissa, 40 carte
const FIRST_PLAYER_SEAL_MALUS := 1 # regole 0.7: chi inizia mette da parte un Sigillo in meno (simulato: dal 66% al 50%)
const GUARD_ENABLED := true
const DRAW_DP_CARDS := 3           # regole 0.8: col DP «2D» si pescano 3 carte e se ne mette 1 in fondo al mazzo        # regole 0.7: Guardia dalla mano, attiva nella Closed Alpha per misurarla
const MAX_COPIES := 3
const TURN_LIMIT := 80
const MAX_ENERGY := 10            # author, 11/12/2026: base Energy ramps 1..10
## Versione delle regole implementate (tcg/docs/CONTRADDIZIONI.md): i dispositivi in rete devono avere la stessa.
const RULES_VERSION := "1.3"            # 1.3: Energia assegnata alle carte ed EXALTED (autore, 13/12/2026)
const CHARGE_CHAMPION := true    # anche il Champion può ricevere Energia
const CHARGE_COST := 1           # regole 1.3: 1 Energia = +1 ATK fino alla fine del tuo turno            # 1.2: ritorno alle regole 0.8 su mulligan e 2D (autore, 13/12/2026)

static var _iid := 0


static func next_iid() -> int:
	_iid += 1
	return _iid


class CardInst extends RefCounted:
	var card: Dictionary
	var owner := 0
	var iid := 0

	func _init(c: Dictionary, o: int) -> void:
		card = c
		owner = o
		iid = MVGame.next_iid()

	func cid() -> String:
		return String(card["id"])


class Unit extends RefCounted:
	var is_leader := false
	var inst: CardInst
	var controller := 0
	var ready := false
	var equip: CardInst = null
	var mods: Array = []          # [stat, value, expires_after_global_turn]
	var breach_until := -1
	var skip_ready := 0
	var no_attack_until := -1
	var no_ability_until := -1
	var entered_turn := 0
	var via := ""                 # Special Deck: "leader" se è entrato con un'abilità del Leader (UMBRAL SQUIRE)
	var charged := 0              # regole 1.3: Energia assegnata (come One Piece), vale fino alla fine del turno
	var charged_turn := -1

	func card() -> Dictionary:
		return inst.card

	func cid() -> String:
		return String(inst.card["id"])

	func name() -> String:
		return String(inst.card["name"])


class Leader extends RefCounted:
	var is_leader := true
	var card_data: Dictionary
	var controller := 0
	var seals := 0
	var ready := true
	var defeated := false
	var no_attack_until := -1     # Special Deck (CINDER SEAL, ABSOLUTE SILENCE): non può attaccare fino a quel turno
	var charged := 0              # regole 1.3: anche il Champion può ricevere Energia
	var charged_turn := -1

	func card() -> Dictionary:
		return card_data

	func cid() -> String:
		return String(card_data["id"])

	func name() -> String:
		return String(card_data["name"])

	func base_atk() -> int:
		return maxi(0, int(card_data["atk"]))


class Player extends RefCounted:
	var idx := 0
	var leader: Leader
	var deck: Array = []          # CardInst, index 0 = top
	var hand: Array = []
	var discard: Array = []
	var exile: Array = []
	var seal_cards: Array = []
	var temp_energy := 0          # base Energy of the turn: refilled to max_energy at RECHARGE (author, 11/12/2026)
	var max_energy := 0           # 1 on your first turn, +1 each own turn, at most MAX_ENERGY
	var bonus_energy := 0         # "temporary Energy" from card text (E0-028): expires at END
	var field: Array = []         # Unit
	var own_turns := 0
	var hand_revealed_turn := -1
	var awakened := false         # Risveglio (regole 0.9): Champion a 2 Sigilli o meno, abilità due volte per turno
	var champ_shield_until := -1  # EMBER DECOY: il Champion non si può attaccare fino a questo turno compreso
	var mirrors_turn := -1        # HALL OF MIRRORS: turno in cui la REDIRECT gratis è già stata usata
	var last_dp := ""
	var played_turn := -1         # SD04 (M6): carte giocate dalla mano nel proprio turno
	var played_n := 0
	var dm_tech_n := 0

	func energy() -> int:
		return temp_energy + bonus_energy


class Combat extends RefCounted:
	var attacker               # Unit or Leader
	var att_player := 0
	var target                 # Unit or Leader
	var atk_mod := 0
	var def_mod := 0
	var redirected := false
	var defender_used := ""    # BLOCK | REACTION | PASS


var players: Array = []
var agents: Array = []
var rng := RandomNumberGenerator.new()
var turn := 0                  # global turn (1 = first turn of the game)
var active := 0
var first := 0
var max_turn := TURN_LIMIT      # le Sfide finiscono dopo un turno: oltre questo turno la partita è persa a tempo
var phase := "setup"           # setup, develop, main, combat, end, over
var once: Dictionary = {}      # "iid:key" -> global turn
var wraith_hit: Dictionary = {}
var result: Dictionary = {}    # {} running | {win: p} | {draw: reason} | {timeout: true}
var loser_flags := [false, false]
var combat: Combat = null
var log_lines: Array = []
var events: Array = []         # {t, ...} for the UI
var verbose := false
var stats := {"attacks": 0, "blocks": 0, "redirects": 0, "seals_broken": 0, "destroyed": 0,
	"counter_kills": 0, "techniques": 0}


# ------------------------------------------------------------------ setup

func _init(deck_ids: Array, leader_ids: Array, agent_list: Array, seed_value: int = 0) -> void:
	MVCards.load_all()
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	agents = agent_list
	for i in 2:
		var pl := Player.new()
		pl.idx = i
		var ld := Leader.new()
		ld.card_data = MVCards.leader(leader_ids[i])
		ld.controller = i
		ld.seals = int(ld.card_data.get("seals", 5))
		pl.leader = ld
		for cid in deck_ids[i]:
			pl.deck.append(CardInst.new(MVCards.card(cid), i))
		players.append(pl)


static func check_deck(ids: Array) -> String:
	if ids.size() < DECK_MIN or ids.size() > DECK_MAX:
		return "deck size %d (must be %d-%d)" % [ids.size(), DECK_MIN, DECK_MAX]
	var count := {}
	for c in ids:
		count[c] = int(count.get(c, 0)) + 1
		if count[c] > MAX_COPIES:
			return "more than %d copies of %s" % [MAX_COPIES, c]
		if MVCards.card(c).is_empty():
			return "unknown card " + c
	return ""


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


func glog(msg: String) -> void:
	log_lines.append(msg)
	if verbose:
		print(msg)


func ev(d: Dictionary) -> void:
	events.append(d)
	changed.emit()


func opp(p: int) -> int:
	return 1 - p


func all_units() -> Array:
	return players[0].field + players[1].field


func on_field(u) -> bool:
	if u == null or u.is_leader:
		return false
	return u in players[u.controller].field


## Plays a whole game. Returns the result dictionary.
func play(skip_setup := false) -> Dictionary:
	if not skip_setup:                # le Sfide preparano la posizione da sole (MVChallenges.apply)
		await setup()
	while result.is_empty():
		turn += 1
		if turn > TURN_LIMIT or turn > max_turn:
			result = {"timeout": true}
			break
		await take_turn(active)
		active = opp(active)
	phase = "over"
	ev({"t": "over", "result": result})
	game_over.emit(result)
	return result


func setup() -> void:
	first = rng.randi_range(0, 1)
	active = first
	for pl in players:
		_shuffle(pl.deck)
	for pl in players:
		draw(pl.idx, OPENING_HAND)
	ev({"t": "setup", "first": first})
	# regole 0.8: mulligan parziale, una volta e senza penalità: si rimettono nel mazzo le carte scelte
	# e se ne pescano altrettante (prima era tutto o niente, punto 14)
	for pl in players:
		var back: Array = await agents[pl.idx].choose_mulligan(self, pl.idx)
		back = back.filter(func(x): return x in pl.hand)
		if not back.is_empty():
			for x in back:
				pl.hand.erase(x)
			pl.deck.append_array(back)
			_shuffle(pl.deck)
			draw(pl.idx, back.size())
			glog(tr("P%d mulligans %d cards") % [pl.idx, back.size()])
			ev({"t": "mulligan", "p": pl.idx, "n": back.size()})
	# Seals are taken from the top of the Main Deck (System C §6.3)
	for pl in players:
		var n := int(pl.leader.card_data["seals"])
		if pl.idx == first:
			n = maxi(1, n - FIRST_PLAYER_SEAL_MALUS)
		for k in n:
			if not pl.deck.is_empty():
				pl.seal_cards.append(pl.deck.pop_front())
		pl.leader.seals = pl.seal_cards.size()
	changed.emit()


# ------------------------------------------------------------------ turn

func take_turn(p: int) -> void:
	var pl: Player = players[p]
	pl.own_turns += 1
	glog(tr("--- turn %d: P%d ---") % [turn, p])
	ev({"t": "turn", "p": p, "turn": turn})
	# START PHASE (point 02): A. DEVELOP -> B. RECHARGE -> C. RESTAND
	phase = "develop"
	var choice: String = await agents[p].choose_dp(self, p)
	if not choice in ["2E", "1E1D", "2D"]:
		choice = "1E1D"
	pl.last_dp = choice
	var e := {"2E": 2, "1E1D": 1, "2D": 0}[choice] as int
	var d := 2 - e
	ev({"t": "develop", "p": p, "choice": choice})
	draw(p, d)
	if check_end():
		return
	if choice == "2D" and DRAW_DP_CARDS > 2:
		draw(p, DRAW_DP_CARDS - 2)
		if check_end():
			return
		var bot = await agents[p].choose_bottom(self, p)
		if bot == null or not bot in pl.hand:
			bot = pl.hand[pl.hand.size() - 1] if not pl.hand.is_empty() else null
		if bot != null:
			pl.hand.erase(bot)
			pl.deck.append(bot)          # in fondo: si pesca dalla cima (pop_front)
			ev({"t": "bottom", "p": p})
	# B. RECHARGE (author's rule, 11/12/2026): max Energy grows by 1 each own turn up to
	# MAX_ENERGY and refills; the DP Energy (1 or 2) is extra and lasts only this turn.
	pl.max_energy = mini(pl.own_turns, MAX_ENERGY)
	pl.temp_energy = pl.max_energy
	pl.bonus_energy += e
	for u in pl.field:                        # C. RESTAND
		if u.skip_ready > 0:
			u.skip_ready -= 1
		else:
			u.ready = true
	pl.leader.ready = true
	changed.emit()
	# MAIN PHASE
	phase = "main"
	await agents[p].main_phase(self, p)
	if not result.is_empty():
		return
	# END PHASE: temporary Energy (DP and cards) expires; base Energy refills next turn
	phase = "end"
	pl.bonus_energy = 0
	for u in all_units():
		u.mods = u.mods.filter(func(m): return int(m[2]) > turn)
	check_end()
	changed.emit()


func check_end() -> bool:
	if not result.is_empty():
		return true
	var lost := [loser_flags[0] or players[0].leader.defeated, loser_flags[1] or players[1].leader.defeated]
	if lost[0] and lost[1]:
		result = {"draw": "simultaneous"}
	elif lost[0] or lost[1]:
		result = {"win": 1 if lost[0] else 0}
	return not result.is_empty()


func draw(p: int, n: int) -> void:
	var pl: Player = players[p]
	for k in n:
		if pl.deck.is_empty():
			loser_flags[p] = true          # Deck-Out
			glog(tr("P%d cannot complete a draw: Deck-Out") % p)
			ev({"t": "deckout", "p": p})
			return
		pl.hand.append(pl.deck.pop_front())
	if n > 0:
		ev({"t": "draw", "p": p, "n": n})


# ------------------------------------------------------------------ once per turn (New Object Rule)

func once_used(inst: CardInst, key: String) -> bool:
	return once.get("%d:%s" % [inst.iid, key], -99) == turn


func use_once(inst: CardInst, key: String) -> void:
	once["%d:%s" % [inst.iid, key]] = turn


func once_used_leader(p: int, key: String) -> bool:
	var k := "L%d:%s" % [p, key]
	if once.get(k, -99) != turn:
		return false
	return int(once.get(k + "#", 1)) >= leader_uses(p)


func use_leader_once(p: int, key: String) -> void:
	var k := "L%d:%s" % [p, key]
	if once.get(k, -99) == turn:
		once[k + "#"] = int(once.get(k + "#", 1)) + 1
	else:
		once[k] = turn
		once[k + "#"] = 1


## Risveglio (regole 0.9, approvato dall'autore il 13/12/2026): dalla prima volta che il Champion
## scende a AWAKEN_SEALS Sigilli o meno, la sua abilità «una volta per turno» vale due volte per turno.
const AWAKEN_SEALS := 2
func leader_uses(p: int) -> int:
	return 2 if players[p].awakened else 1


func _check_awaken(p: int) -> void:
	var pl: Player = players[p]
	if not pl.awakened and pl.leader.seals <= AWAKEN_SEALS:
		pl.awakened = true
		glog(tr("%s awakens!") % pl.leader.name())
		ev({"t": "awaken", "p": p})


# ------------------------------------------------------------------ stats

const EQUIP_STATS := {
	"E0-024": [1, 0], "E0-025": [1, 0], "E0-026": [1, 1], "E0-027": [2, -1],
	"E0-029": [1, 0], "E0-030": [2, 1],
	"E0-054": [0, 1], "E0-055": [0, 2], "E0-056": [0, 1], "E0-057": [0, 1], "E0-058": [0, 1],
	"E0-060": [1, 2],
	"E0-084": [0, 1], "E0-085": [1, 0], "E0-088": [1, 1],
	# Special Deck DARK MOLA (Handover 12-15)
	"SD01-016": [1, 0], "SD01-017": [0, 1], "SD02-014": [0, 1], "SD02-015": [2, 0], "SD02-016": [1, 2],
	"SD03-014": [0, 2], "SD03-016": [1, 2],
	"SD04-015": [1, 0], "SD04-016": [1, 0], "SD04-017": [0, 1],
}


## Valore del contrattacco di `t` contro `a` con la keyword `kw` (COUNTER usa l'ATK, SPIKES la DEF);
## -1 se `t` non ha quella keyword o se `a` è un Champion (un Champion non subisce contrattacchi).
func counter_value(t, a, kw: String, c = null) -> int:
	if a == null or a.is_leader:
		return -1
	if t.is_leader:
		return t.base_atk() if (kw == "COUNTER" and MVCards.has_kw(t.card(), "COUNTER")) else -1
	if not has_kw(t, kw):
		return -1
	return atk(t) if kw == "COUNTER" else defense(t, c)


## Anteprima di un attacco per l'interfaccia (QoL 13/12/2026): cosa succede se `a` attacca `t` adesso,
## senza Tecniche o reazioni di mezzo. hit = l'attacco riesce (distrugge o toglie un Sigillo),
## win = toglie l'ultimo Sigillo, dies = l'attaccante muore per COUNTER/SPIKES o per il Champion.
func attack_preview(a, t) -> Dictionary:
	var av := atk(a)
	var out := {"hit": false, "win": false, "dies": counter_kills(t, a), "zero": av <= 0}
	if av <= 0:
		return out
	if t.is_leader:
		out["hit"] = av >= seal_threshold(t)
		out["win"] = out["hit"] and t.seals <= 0
	else:
		out["hit"] = av >= defense(t)
	return out


## Il contrattacco di `t` distruggerebbe `a`? (per l'IA: con due keyword prende la migliore)
func counter_kills(t, a, c = null) -> bool:
	if a.is_leader or (t.is_leader and not t.ready):
		return false
	var best := maxi(counter_value(t, a, "COUNTER", c), counter_value(t, a, "SPIKES", c))
	return best >= 0 and best >= defense(a)


## ATK che serve a un attacco per togliere un Sigillo al Champion `L`: il suo ATK, +1 se il suo controllore ha
## THE LAST BULWARK (E0-045) Pronto e con le abilità attive (versione A scelta dall'autore, 13/12/2026).
func seal_threshold(L) -> int:
	var v: int = L.base_atk()
	for o in players[L.controller].field:
		if o.cid() == "E0-045" and o.ready and abilities_on(o):
			v += 1
			break
	return v


func has_kw(u, kw: String) -> bool:
	if u.is_leader:
		return false
	if MVCards.has_kw(u.card(), kw):
		return true
	if kw == "FORTIFY" and players[u.controller].leader.cid() == "E0-L05" and int(u.card()["def"]) >= 5:
		return true     # IRON CHANCELLOR (DEF stampata: niente giri viziosi con FORTIFY stesso)
	if kw == "BREACH":
		if u.breach_until >= turn:
			return true
		if u.equip != null and u.equip.cid() == "E0-025":
			return true
	if u.equip != null:                           # Special Deck: Equipment che danno una keyword esistente
		var e: String = u.equip.cid()
		if kw == "FORTIFY" and (e == "SD01-017" or (e == "SD02-016" and is_dm_construct(u))):
			return true
		if kw == "INTERCEPT" and e == "SD01-018":
			return true
	return false


## Special Deck: un Construct DARK MOLA (sottotipo, non keyword).
func is_dm_construct(u) -> bool:
	if u == null or u.is_leader:
		return false
	var c: Dictionary = u.card()
	return String(c.get("faction", "")) == "DARK MOLA" and MVCards.has_subtype(c, "CONSTRUCT")


func atk(u, c: Combat = null) -> int:
	if u.is_leader:
		var lv: int = u.base_atk() + charge_of(u)
		if c != null and c.attacker == u:
			lv += c.atk_mod
		return maxi(0, lv)
	var v := int(u.card()["atk"]) + charge_of(u)
	for m in u.mods:
		if m[0] == "atk":
			v += int(m[1])
	if u.equip != null:
		v += int(EQUIP_STATS.get(u.equip.cid(), [0, 0])[0])
		if u.equip.cid() == "E0-093":     # SIEGE BANNER: +1 ATK per ogni tuo Character con DEF stampata 4+
			for o in players[u.controller].field:
				if int(o.card()["def"]) >= 4:
					v += 1
	if is_dm_construct(u):                        # OBSIDIAN OVERSEER: continuo, ogni copia conta
		for o in players[u.controller].field:
			if o != u and o.cid() == "SD02-007" and abilities_on(o):
				v += 1
	if c != null and c.attacker == u:
		v += c.atk_mod
		for o in players[u.controller].field:     # BATTLE STANDARD
			if o != u and o.ready and o.equip != null and o.equip.cid() == "E0-029":
				v += 1
	return maxi(0, v)


func defense(u, c: Combat = null) -> int:
	var v := int(u.card()["def"])
	for m in u.mods:
		if m[0] == "def":
			v += int(m[1])
	if u.equip != null:
		v += int(EQUIP_STATS.get(u.equip.cid(), [0, 0])[1])
	if has_kw(u, "FORTIFY") and u.ready:
		v += 1
	for o in players[u.controller].field:         # CITADEL STANDARD
		if o != u and o.ready and o.equip != null and o.equip.cid() == "E0-058":
			v += 1
		if o != u and o.cid() == "E0-097" and family_of(u.card()) == "BASTION" and abilities_on(o):
			v += 1                                # BASTION ARCHITECT
	if c != null and c.target == u:
		v += c.def_mod
	return maxi(0, v)


# ------------------------------------------------------------------ Energia assegnata ed EXALTED (regole 1.3)
## Come One Piece: nella tua fase principale paghi 1 Energia e la dai a un tuo Personaggio o al Champion.
## Ogni Energia assegnata dà +1 ATK fino alla fine del tuo turno. EXALTED Xn si attiva con almeno n Energie.

func charge_of(u) -> int:
	return int(u.charged) if u.charged_turn == turn else 0


func can_charge(p: int, u) -> bool:
	if phase != "main" or p != active or u == null:
		return false
	var pl: Player = players[p]
	if not ((u == pl.leader and CHARGE_CHAMPION) or u in pl.field):
		return false
	return pl.energy() >= CHARGE_COST


func charge(p: int, u) -> bool:
	if not can_charge(p, u) or not pay(p, CHARGE_COST):
		return false
	if u.charged_turn != turn:
		u.charged = 0
		u.charged_turn = turn
	u.charged += 1
	glog(tr("P%d gives Energy to %s (%d)") % [p, u.name(), u.charged])
	ev({"t": "charge", "p": p, "unit": u, "n": u.charged})
	if u.charged == exalted_need(u.card()) and exalted_on(u):
		_exalted_now(p, u)
	return true


## EXALTED con effetto immediato (scatta quando la carta raggiunge le Energie richieste).
## «Fino al tuo prossimo turno»: il modificatore scade alla fine del turno avversario (turn + 1).
func _exalted_now(p: int, u) -> void:
	var c: Dictionary = u.card()
	var v := int(c.get("exalted_v", 1))
	match String(c.get("exalted_fx", "")):
		"def_self":
			if u.is_leader:          # i Champion non hanno DEF: per loro EXALTED userà altri effetti
				return
			u.mods.append(["def", v, turn + 1])
			ev({"t": "mod", "unit": u, "stat": "def", "v": v})
		"def_others":
			for o in players[p].field:
				if o != u:
					o.mods.append(["def", v, turn + 1])
					ev({"t": "mod", "unit": o, "stat": "def", "v": v})
		_:
			return
	glog(tr("EXALTED: %s") % u.name())
	ev({"t": "exalted", "p": p, "unit": u})


## EXALTED «quando attacca».
func _exalted_attack(c: Combat) -> void:
	var a = c.attacker
	var p := c.att_player
	var d := opp(p)
	var card: Dictionary = a.card()
	var v := int(card.get("exalted_v", 1))
	var fx := String(card.get("exalted_fx", ""))
	match fx:
		"atk":
			c.atk_mod += v
		"draw":
			draw(p, v)
		"breach":
			if a.is_leader:
				return
			a.breach_until = turn
		"pierce":
			c.def_mod -= v
		"discard":
			for i in v:
				random_discard(d)
		"exhaust":
			for t in await _target_opposing(p, "ability", "exhaust", func(x): return x.ready and atk(x) <= v, 1, a.name()):
				exhaust(t)
		_:
			return
	glog(tr("EXALTED: %s") % a.name())
	ev({"t": "exalted", "p": p, "unit": a})


## Quante Energie servono per l'EXALTED della carta (0 = la carta non ha EXALTED).
static func exalted_need(card: Dictionary) -> int:
	return int(card.get("exalted", 0))


func exalted_on(u) -> bool:
	var need := exalted_need(u.card())
	return need > 0 and charge_of(u) >= need and abilities_on(u)


func add_mod(u, stat: String, value: int) -> void:
	u.mods.append([stat, value, turn])
	ev({"t": "mod", "unit": u, "stat": stat, "v": value})


func abilities_on(u) -> bool:
	if u.is_leader:
		return true
	return u.no_ability_until < turn          # Silence Decree / Perfect Deception (v1.0.2)


# ------------------------------------------------------------------ zones

func leave_field(u: Unit, dest: String) -> void:
	var pl: Player = players[u.controller]
	if not u in pl.field:
		return
	pl.field.erase(u)
	var owner: Player = players[u.inst.owner]
	u.inst.iid = next_iid()                   # New Object Rule (point 11)
	if u.equip != null:
		u.equip.iid = next_iid()
		players[u.equip.owner].discard.append(u.equip)
		u.equip = null
	if MVCards.is_token(u.inst.card):             # Special Deck: un token che lascia il Campo smette di esistere
		ev({"t": "token_gone", "unit": u})
		return
	match dest:
		"hand":
			owner.hand.append(u.inst)
		"exile":
			owner.exile.append(u.inst)
		_:
			owner.discard.append(u.inst)


func destroy(u: Unit, cause: String) -> bool:
	if not on_field(u):
		return false
	var e := "" if u.equip == null else u.equip.cid()
	if cause == "combat" and e == "E0-090" and not once_used(u.equip, "veil"):
		if await agents[u.controller].want_veil(self, u):
			use_once(u.equip, "veil")
			glog(tr("VEIL OF THE UNSEEN: %s returns to hand") % u.name())
			ev({"t": "veil", "unit": u})
			leave_field(u, "hand")
			return false
	if cause == "combat" and e == "E0-060" and not once_used(u.equip, "bulwark"):
		use_once(u.equip, "bulwark")
		glog(tr("SOVEREIGN BULWARK prevents the destruction of ") + u.name())
		ev({"t": "prevent", "unit": u})
		return false
	glog(tr("%s is destroyed (%s)") % [u.name(), tr(cause)])
	stats["destroyed"] += 1
	ev({"t": "destroy", "unit": u, "cause": cause})
	leave_field(u, "discard")
	var mp := u.controller
	if cause == "combat" and players[mp].leader.cid() == "E0-L04" and not once_used_leader(mp, "matriarch"):
		use_leader_once(mp, "matriarch")      # CINDER MATRIARCH
		glog(tr("CINDER MATRIARCH: draw 1"))
		ev({"t": "leader_power", "p": mp})
		draw(mp, 1)
	return true


func bounce(u: Unit) -> void:
	glog(tr("%s returns to its owner's hand") % u.name())
	ev({"t": "bounce", "unit": u})
	leave_field(u, "hand")


func exhaust(u: Unit) -> void:
	u.ready = false
	ev({"t": "exhaust", "unit": u})


func pay(p: int, n: int) -> bool:
	var pl: Player = players[p]
	if n > pl.energy():
		return false
	var b := mini(pl.bonus_energy, n)         # temporary Energy first: it expires at END
	pl.bonus_energy -= b
	pl.temp_energy -= n - b
	return true


func random_discard(p: int) -> void:
	var pl: Player = players[p]
	if pl.hand.is_empty():
		return
	var c = pl.hand[rng.randi_range(0, pl.hand.size() - 1)]
	pl.hand.erase(c)
	pl.discard.append(c)
	glog(tr("P%d discards %s at random") % [p, c.card["name"]])
	ev({"t": "discard", "p": p, "card": c})


# ------------------------------------------------------------------ targeting

func protected_from(u: Unit, by_player: int, kind: String) -> bool:
	if u.controller == by_player:
		return false
	var e := "" if u.equip == null else u.equip.cid()
	if kind == "technique" and e == "E0-056":
		return true
	if kind == "technique" and e == "E0-087" and u.ready:
		return true
	return false


func legal_targets(by_player: int, kind: String, side: String, cond: Callable) -> Array:
	var sp := by_player if side == "friendly" else opp(by_player)
	var res: Array = []
	for u in players[sp].field:
		if protected_from(u, by_player, kind):
			continue
		if cond.is_valid() and not cond.call(u):
			continue
		res.append(u)
	return res


func find_hand(p: int, cid: String) -> CardInst:
	for c in players[p].hand:
		if c.cid() == cid:
			return c
	return null


## Target-change and negation responses of the targeted player. Returns the final targets,
## or null if the whole effect is negated (Mirror Wraith).
func apply_targeting(by_player: int, kind: String, targets: Array, cond: Callable, effect_name: String):
	var o := opp(by_player)
	targets = targets.duplicate()
	var mine := targets.filter(func(t): return t.controller == o)
	if kind == "technique" and mine.size() == 1:          # MIRROR TRAP (REACTION)
		var alts := legal_targets(by_player, kind, "opponent", cond).filter(func(u): return not u in targets)
		var trap := find_hand(o, "E0-081")
		if trap != null and not alts.is_empty() and players[o].energy() >= int(trap.card["cost"]):
			var nw = await agents[o].mirror_trap(self, mine[0], alts)
			if nw != null:
				pay(o, int(trap.card["cost"]))
				players[o].hand.erase(trap)
				players[o].discard.append(trap)
				glog(tr("P%d MIRROR TRAP: %s now targets %s") % [o, effect_name, nw.name()])
				ev({"t": "reaction", "p": o, "card": trap})
				targets[targets.find(mine[0])] = nw
				mine = [nw]
	for t in mine.duplicate():                            # MIRROR SIGIL
		if t.equip != null and t.equip.cid() == "E0-089" and not once_used(t.equip, "sigil"):
			var alts2 := legal_targets(by_player, kind, "opponent", cond).filter(func(u): return not u in targets)
			if not alts2.is_empty():
				var nw2 = await agents[o].mirror_sigil(self, t, alts2)
				if nw2 != null:
					use_once(t.equip, "sigil")
					glog(tr("MIRROR SIGIL: target changes to ") + nw2.name())
					targets[targets.find(t)] = nw2
	for t in targets:                                     # MIRROR WRAITH
		if t.controller == o and t.cid() == "E0-072" and wraith_hit.get(t.inst.iid, -99) != turn and abilities_on(t):
			wraith_hit[t.inst.iid] = turn
			glog(tr("MIRROR WRAITH negates ") + effect_name)
			ev({"t": "negate", "unit": t})
			return null
	return targets


func _choose(p: int, key: String, options: Array, n: int = 1) -> Array:
	if options.is_empty():
		return []
	var r: Array = await agents[p].choose_targets(self, p, key, options, n)
	return r.slice(0, n)


func _target_opposing(p: int, kind: String, key: String, cond: Callable, n: int = 1, name := "") -> Array:
	var legal := legal_targets(p, kind, "opponent", cond)
	var picked := await _choose(p, key, legal, n)
	if picked.is_empty():
		return []
	var final = await apply_targeting(p, kind, picked, cond, name)
	if final == null:
		return []
	return final.filter(func(u): return u in players[opp(p)].field and cond.call(u))


# ------------------------------------------------------------------ playing cards

func can_play(p: int, inst: CardInst) -> bool:
	var pl: Player = players[p]
	var c := inst.card
	if phase != "main" or p != active or not inst in pl.hand or int(c["cost"]) > pl.energy():
		return false
	match String(c["type"]):
		"CH":
			return true                       # regole 0.8: col campo pieno si sostituisce un proprio Character
		"EQ":
			return not pl.field.is_empty()
		"TC":
			if c["timing"] != "MAIN":
				return false
			return technique_has_targets(p, c)
	return false


func play_character(p: int, inst: CardInst) -> Unit:
	if not can_play(p, inst) or inst.card["type"] != "CH":
		return null
	var pl: Player = players[p]
	if pl.field.size() >= FIELD_SLOTS:
		var r: Array = await agents[p].choose_targets(self, p, "replace", pl.field.duplicate(), 1)
		if r.is_empty() or not r[0] in pl.field:
			return null
		glog(tr("P%d replaces %s") % [p, r[0].name()])
		ev({"t": "replace", "p": p, "unit": r[0]})
		leave_field(r[0], "discard")
	pay(p, int(inst.card["cost"]))
	pl.hand.erase(inst)
	var nu := await _enter(p, inst, "")
	_count_play(p, inst)
	return nu


## SD04 (M6, autore 13/12/2026): conta le carte giocate dalla mano nel proprio turno (Character,
## Equipment, Tecniche MAIN). Non contano BURST, giocate da Leader o effetti, token, REACTION.
func _count_play(p: int, inst: CardInst) -> void:
	if p != active:
		return
	var pl: Player = players[p]
	if pl.played_turn != turn:
		pl.played_turn = turn
		pl.played_n = 0
		pl.dm_tech_n = 0
	pl.played_n += 1
	if _dm(inst.card, "TC"):
		pl.dm_tech_n += 1


## Carte giocate prima in questo turno (quella che si risolve non conta: si aggiorna dopo).
func played_before(p: int) -> int:
	var pl: Player = players[p]
	return pl.played_n if pl.played_turn == turn else 0


func dm_tech_before(p: int) -> int:
	var pl: Player = players[p]
	return pl.dm_tech_n if pl.played_turn == turn else 0


## Mette in Campo un Character (dalla mano già tolto, o un token) e risolve l'ingresso.
func _enter(p: int, inst: CardInst, via: String) -> Unit:
	var u := Unit.new()
	u.inst = inst
	u.controller = p
	u.ready = MVCards.has_kw(inst.card, "RUSH")
	u.entered_turn = turn
	u.via = via
	players[p].field.append(u)
	glog(tr("P%d plays %s") % [p, inst.card["name"]])
	ev({"t": "play", "p": p, "card": inst, "unit": u})
	await on_enter(p, u)
	check_end()
	return u


func play_equipment(p: int, inst: CardInst, u: Unit) -> bool:
	if not can_play(p, inst) or inst.card["type"] != "EQ" or not u in players[p].field:
		return false
	pay(p, int(inst.card["cost"]))
	players[p].hand.erase(inst)
	if u.equip != null:                        # one Equipment per Character
		players[u.equip.owner].discard.append(u.equip)
	u.equip = inst
	glog(tr("P%d equips %s to %s") % [p, inst.card["name"], u.name()])
	ev({"t": "equip", "p": p, "card": inst, "unit": u})
	_count_play(p, inst)
	return true


## BURST (regole 1.0, autore 13/12/2026): quando un tuo Sigillo si rompe, se la sua carta ha BURST
## puoi usarla gratis. Personaggio: entra in campo Esausto (serve uno spazio libero). Tecnica: risolve
## il suo effetto PRINCIPALE. Ritorna true se la carta non va negli scarti (Personaggio in campo).
func _burst(p: int, inst: CardInst) -> bool:
	if not MVCards.has_kw(inst.card, "BURST"):
		return false
	var pl: Player = players[p]
	var ty := String(inst.card["type"])
	if ty == "CH" and pl.field.size() >= FIELD_SLOTS:
		return false
	var opts: Array = technique_options(p, inst.card) if ty == "TC" else []
	if ty == "TC" and not technique_has_targets(p, inst.card):
		return false
	if not await agents[p].want_burst(self, p, inst):
		return false
	stats["bursts"] = int(stats.get("bursts", 0)) + 1
	glog(tr("BURST: %s") % inst.card["name"])
	ev({"t": "burst", "p": p, "card": inst})
	if ty == "CH":
		var u := Unit.new()
		u.inst = inst
		u.controller = p
		u.ready = false
		u.entered_turn = turn
		pl.field.append(u)
		ev({"t": "play", "p": p, "card": inst, "unit": u})
		await on_enter(p, u)
		return true
	var choice: Array = []
	if not opts.is_empty():
		choice = await agents[p].choose_targets(self, p, "burst", opts, technique_max_targets(inst.card))
	await resolve_technique(p, inst, choice)
	return false


## Famiglie (regole 1.0): campo "family" nei dati delle carte.
static func family_of(card: Dictionary) -> String:
	return String(card.get("family", ""))


func family_count(p: int, fam: String, except = null) -> int:
	var n := 0
	for o in players[p].field:
		if o != except and family_of(o.card()) == fam:
			n += 1
	return n


## Costo di una Reazione: HALL OF MIRRORS rende gratis la prima REDIRECT del turno
## in difesa di un Personaggio degli Specchi che la porta.
func reaction_cost(d: int, inst: CardInst, c: Combat) -> int:
	var cost := int(inst.card["cost"])
	if inst.card.get("timing") != "REACTION" and inst.card.get("block") != null and int(inst.card["block"]) > 0:
		return 0   # BLOCK dalla mano: si scarta, non si paga
	if inst.cid() == "E0-077" and not c.target.is_leader and c.target.equip != null \
			and c.target.equip.cid() == "E0-098" and family_of(c.target.card()) == "MIRROR" \
			and players[d].mirrors_turn != turn:
		return 0
	return cost


## MASK OF A THOUSAND: una volta per turno, quando l'avversario gioca una Tecnica,
## guardi la prima carta del suo mazzo e puoi metterla in fondo.
func _mask_trigger(m: int) -> void:
	var pl: Player = players[m]
	var od: Array = players[opp(m)].deck
	if pl.leader.cid() != "E0-L06" or od.is_empty() or once_used_leader(m, "mask"):
		return
	use_leader_once(m, "mask")
	ev({"t": "leader_power", "p": m})
	if await agents[m].want_mask(self, m, od[0]):
		od.append(od.pop_front())
		glog(tr("MASK OF A THOUSAND puts the top card of the deck at the bottom"))


func play_technique(p: int, inst: CardInst, choice: Array) -> bool:
	if not can_play(p, inst) or inst.card["type"] != "TC":
		return false
	pay(p, int(inst.card["cost"]))
	players[p].hand.erase(inst)
	stats["techniques"] += 1
	glog(tr("P%d uses %s") % [p, inst.card["name"]])
	ev({"t": "technique", "p": p, "card": inst, "targets": choice})
	await _mask_trigger(opp(p))
	await resolve_technique(p, inst, choice)
	players[p].discard.append(inst)
	_count_play(p, inst)
	check_end()
	return true


# ------------------------------------------------------------------ attacks

func attack_targets(p: int, attacker) -> Array:
	if turn <= NO_ATTACK_GLOBAL_TURNS or p != active or phase != "main":
		return []
	if not attacker.ready:
		return []
	if attacker.no_attack_until >= turn:          # Unit (E0-083) e, coi Special Deck, anche il Leader
		return []
	return attack_targets_ignoring_turn(p, attacker)


func attack_targets_ignoring_turn(p: int, attacker) -> Array:
	var breach: bool = (not attacker.is_leader) and has_kw(attacker, "BREACH")
	var res: Array = []
	for u in players[opp(p)].field:
		if not u.ready or breach:
			res.append(u)
	if leader_attackable(p, attacker, res) and players[opp(p)].champ_shield_until < turn:
		res.append(players[opp(p)].leader)
	return res


## INTERCEPT (approved): a Ready INTERCEPT Character that is a legal target for this attack
## stops direct attacks on its Leader. Leaders are not stopped.
func leader_attackable(p: int, attacker, legal_units: Array) -> bool:
	if attacker.is_leader:
		return true
	for u in players[opp(p)].field:
		if u.ready and has_kw(u, "INTERCEPT") and u in legal_units:
			return false
	return true


func declare_attack(p: int, attacker, target) -> bool:
	if not target in attack_targets(p, attacker):
		return false
	attacker.ready = false
	var c := Combat.new()
	c.attacker = attacker
	c.att_player = p
	c.target = target
	combat = c
	phase = "combat"
	stats["attacks"] += 1
	glog(tr("P%d attacks %s with %s") % [p, target.name(), attacker.name()])
	ev({"t": "attack", "p": p, "attacker": attacker, "target": target})
	await on_attack_declared(c)
	await defender_response(c)
	await resolve_attack(c)
	combat = null
	phase = "main"
	check_end()
	changed.emit()
	return true


# ================================================================== card behaviour (effects.py)

func on_enter(p: int, u: Unit) -> void:
	var cid := u.cid()
	var me: Player = players[p]
	var op: Player = players[opp(p)]
	match cid:
		"E0-099":     # VEILMASTER: guarda le prime 3, prendi un Personaggio dei Veli, il resto in fondo
			var top: Array = me.deck.slice(0, 3)
			var pick: CardInst = null
			for k in top:
				if k.card["type"] == "CH" and family_of(k.card) == "VEIL" and (pick == null or int(k.card["cost"]) > int(pick.card["cost"])):
					pick = k
			for k in top:
				me.deck.erase(k)
				if k == pick:
					me.hand.append(k)
				else:
					me.deck.append(k)
			if pick != null:
				glog(tr("%s takes %s") % [u.name(), pick.card["name"]])
		"E0-091":     # EMBER DECOY: il tuo Champion non si può attaccare fino al tuo prossimo turno
			me.champ_shield_until = turn + 1
			ev({"t": "shield", "p": p})
		"E0-013":
			for t in await _choose(p, "buff_atk", me.field.filter(func(x): return x != u)):
				add_mod(t, "atk", 1)
		"E0-015":
			for t in me.field:
				if t != u:
					add_mod(t, "atk", 1)
		"E0-036", "E0-038":
			var lim := 2 if cid == "E0-036" else 3
			for t in await _target_opposing(p, "ability", "exhaust", func(x): return atk(x) <= lim, 1, u.name()):
				exhaust(t)
		"E0-044":
			for t in await _target_opposing(p, "ability", "exhaust", func(x): return atk(x) <= 3, 2, u.name()):
				exhaust(t)
		"E0-064":
			op.hand_revealed_turn = turn
			ev({"t": "reveal", "p": op.idx})
		"E0-066":
			if me.deck.size() >= 2:
				var top := [me.deck[0], me.deck[1]]
				var keep = await agents[p].order_top(self, p, top)
				var other = top[1] if keep == top[0] else top[0]
				me.deck = [keep] + me.deck.slice(2) + [other]
		"E0-071":
			random_discard(opp(p))
		"E0-073":
			for t in await _target_opposing(p, "ability", "bounce", func(x): return not x.ready and int(x.card()["cost"]) <= 3, 1, u.name()):
				bounce(t)
		"E0-075":
			for t in await _target_opposing(p, "ability", "bounce", func(x): return int(x.card()["cost"]) <= 5, 1, u.name()):
				bounce(t)
	if cid.begins_with("SD") or cid.begins_with("TK"):
		await _sd_enter(p, u)
	if MVCards.has_kw(u.card(), "DISRUPT"):
		for t in await _target_opposing(p, "ability", "debuff_atk", func(_x): return true, 1, u.name()):
			add_mod(t, "atk", -1)


## [side, condition, max targets] for targeted MAIN Techniques; empty for untargeted ones.
func tech_spec(cid: String) -> Array:
	match cid:
		"E0-016", "E0-017", "E0-021", "E0-046", "E0-050", "E0-078":
			return ["friendly", func(_x): return true, 1]
		"E0-020":
			return ["friendly", func(_x): return true, 2]
		"E0-018":
			return ["opponent", func(x): return defense(x) <= 2, 1]
		"E0-047":
			return ["opponent", func(x): return atk(x) <= 2, 1]
		"E0-049", "E0-083":
			return ["opponent", func(_x): return true, 1]
		"E0-051":
			return ["opponent", func(x): return atk(x) <= 3, 2]
		"E0-053", "E0-082":
			return ["opponent", func(x): return not x.ready and int(x.card()["cost"]) <= 4, 1]
		"E0-079", "E0-092":
			return ["opponent", func(x): return not x.ready, 1]
		"E0-096":     # HIGH EDICT: ATK <= numero dei tuoi Personaggi della Corte
			return ["opponent", func(x): return atk(x) <= family_count(opp(x.controller), "COURT"), 1]
		"SD01-012":
			return ["friendly", func(_x): return true, 1]
		"SD01-013":
			return ["opponent", func(x): return not x.ready, 1]
		"SD02-011":
			return ["friendly", func(x): return is_dm_construct(x), 1]
		"SD03-010", "SD03-011", "SD04-010":
			return ["opponent", func(_x): return true, 1]
		"SD04-011":
			return ["opponent", func(x): return not x.ready, 1]
		"SD04-014":
			return ["opponent", func(_x): return true, 2]
	return []


func technique_has_targets(p: int, c: Dictionary) -> bool:
	var spec := tech_spec(String(c["id"]))
	if spec.is_empty():
		return true
	return not legal_targets(p, "technique", spec[0], spec[1]).is_empty()


func technique_options(p: int, c: Dictionary) -> Array:
	var spec := tech_spec(String(c["id"]))
	if spec.is_empty():
		return []
	return legal_targets(p, "technique", spec[0], spec[1])


func technique_max_targets(c: Dictionary) -> int:
	var spec := tech_spec(String(c["id"]))
	return 0 if spec.is_empty() else int(spec[2])


func resolve_technique(p: int, inst: CardInst, choice: Array) -> void:
	var cid := inst.cid()
	var me: Player = players[p]
	var spec := tech_spec(cid)
	var targets: Array = []
	if not spec.is_empty():
		var legal := legal_targets(p, "technique", spec[0], spec[1])
		targets = choice.filter(func(t): return t in legal).slice(0, int(spec[2]))
		if targets.is_empty():
			glog(tr("%s: no legal target, no effect") % inst.card["name"])
			return
		if spec[0] == "opponent":
			var fin = await apply_targeting(p, "technique", targets, spec[1], String(inst.card["name"]))
			if fin == null:
				return
			targets = fin
		var cond: Callable = spec[1]
		targets = targets.filter(func(t): return on_field(t) and cond.call(t))
	match cid:
		"E0-016", "E0-020":
			for t in targets: add_mod(t, "atk", 1)
		"E0-017":
			for t in targets:
				add_mod(t, "atk", 2)
				t.breach_until = turn
		"E0-018", "E0-053":
			for t in targets: await destroy(t, "effect")
		"E0-021":
			for t in targets: add_mod(t, "atk", 2)
		"E0-023":
			for t in me.field: add_mod(t, "atk", 2)
		"E0-046":
			for t in targets: add_mod(t, "def", 2)
		"E0-047", "E0-051", "E0-096":
			for t in targets: exhaust(t)
		"E0-095":     # ASHFALL CALLER: rimetti in mano il Personaggio Brace più costoso dagli scarti
			var best: CardInst = null
			for k in me.discard:
				if k.card["type"] == "CH" and family_of(k.card) == "EMBER" and (best == null or int(k.card["cost"]) > int(best.card["cost"])):
					best = k
			if best != null:
				me.discard.erase(best)
				me.hand.append(best)
				glog(tr("%s returns to hand") % best.card["name"])
		"E0-049":
			for t in targets: t.no_ability_until = maxi(t.no_ability_until, turn)
		"E0-050":
			var k := 0
			for x in me.field:
				if defense(x) > int(x.card()["def"]):
					k += 1
			for t in targets: add_mod(t, "atk", mini(2, k))
		"E0-078", "E0-082":
			for t in targets: bounce(t)
		"E0-079", "E0-092":
			for t in targets: t.skip_ready += 1
		"E0-080":
			random_discard(opp(p))
		"E0-083":
			for t in targets:
				t.no_attack_until = turn + 1
				t.no_ability_until = turn + 1
		_:
			if cid.begins_with("SD"):
				await _sd_technique(p, cid, targets)


func _look_top(p: int) -> void:
	var pl: Player = players[p]
	if not pl.deck.is_empty() and await agents[p].bottom_top(self, p, pl.deck[0]):
		pl.deck.append(pl.deck.pop_front())
		glog(tr("P%d puts the top card on the bottom") % p)


func redirect_options(c: Combat, only_characters: bool) -> Array:
	var opts := attack_targets_ignoring_turn(c.att_player, c.attacker).filter(func(x): return x != c.target)
	if only_characters:
		opts = opts.filter(func(x): return not x.is_leader)
	return opts


func _do_redirect(c: Combat, nw, source: String) -> void:
	glog(tr("%s: the attack is redirected to %s") % [source, nw.name()])
	c.target = nw
	c.redirected = true
	stats["redirects"] += 1
	ev({"t": "redirect", "target": nw, "source": source})


func on_attack_declared(c: Combat) -> void:
	var a = c.attacker
	var p := c.att_player
	var d := opp(p)
	if exalted_on(a):
		await _exalted_attack(c)
	if not a.is_leader and abilities_on(a):
		var cid: String = a.cid()
		if cid == "E0-003" and not c.target.is_leader:
			c.atk_mod += 1
		if cid == "E0-007":
			c.atk_mod += 1
		if cid == "E0-094":                   # REDLINE BANNERMAN: +1 ATK per ogni altro tuo Personaggio Linea Rossa
			c.atk_mod += family_count(p, "REDLINE", a)
		if cid == "E0-010":                   # v1.0.2: +1 ATK until end of turn to another
			var opts: Array = players[p].field.filter(func(x): return x != a)
			for t in await _choose(p, "warpath", opts):
				add_mod(t, "atk", 1)
		if cid == "E0-040" and defense(a) > int(a.card()["def"]):
			c.atk_mod += 1
		if cid == "E0-062":
			await _look_top(p)
		if a.equip != null and a.equip.cid() == "E0-086" and not once_used(a.equip, "token"):
			use_once(a.equip, "token")
			await _look_top(p)
		if a.equip != null and a.equip.cid() == "E0-030" and c.target.is_leader:
			c.atk_mod += 1
		if a.equip != null and a.equip.cid() == "SD03-015" and not c.target.is_leader:   # PYRE CHAINS
			add_mod(c.target, "atk", -2)
		if cid == "SD04-002" and played_before(p) > 0:          # CUTPURSE
			c.atk_mod += 2
		if a.equip != null and a.equip.cid() == "SD04-015" and played_before(p) > 0:   # RAZORLINE DAGGER
			c.atk_mod += 1
		if a.equip != null and a.equip.cid() == "SD04-016" and not c.target.is_leader and dm_tech_before(p) > 0:   # VENOM EDGE
			add_mod(c.target, "def", -1)
	# REDLINE COMMANDER e WARLORD sono abilità di altre carte: valgono anche se l'attaccante è silenziato
	if not a.is_leader:
		for o in players[p].field:            # REDLINE COMMANDER
			if o != a and o.cid() == "E0-014" and abilities_on(o) and not once_used(o.inst, "cmd"):
				if await agents[p].want_bonus(self, p, c, "E0-014"):
					use_once(o.inst, "cmd")
					c.atk_mod += 1
		var L: Leader = players[p].leader      # WARLORD OF THE REDLINE
		if L.cid() == "E0-L01" and not once_used_leader(p, "warlord"):
			if await agents[p].want_bonus(self, p, c, "E0-L01"):
				use_leader_once(p, "warlord")
				c.atk_mod += 1
				ev({"t": "leader_power", "p": p})
	if not a.is_leader:
		for o in players[d].field:            # CROWN ARBITER (mandatory)
			if o.cid() == "E0-043" and abilities_on(o) and not once_used(o.inst, "arbiter"):
				use_once(o.inst, "arbiter")
				c.atk_mod -= 1
		for o in players[d].field:            # GRAND ILLUSIONIST
			if o.cid() == "E0-074" and abilities_on(o) and not c.redirected and not once_used(o.inst, "illus"):
				var opts2 := redirect_options(c, true)
				if not opts2.is_empty():
					var nw = await agents[d].choose_redirect(self, d, c, opts2, false)
					if nw != null:
						use_once(o.inst, "illus")
						_do_redirect(c, nw, "GRAND ILLUSIONIST")
		var LD: Leader = players[d].leader     # THE VEILED REGENT
		if LD.cid() == "E0-L03" and not c.redirected and not once_used_leader(d, "regent"):
			var opts3 := redirect_options(c, false)
			if not opts3.is_empty():
				var nw3 = await agents[d].choose_redirect(self, d, c, opts3, false)
				if nw3 != null:
					use_leader_once(d, "regent")
					_do_redirect(c, nw3, "THE VEILED REGENT")


func _is_attacked_triggers(c: Combat) -> void:
	var d := opp(c.att_player)
	var t = c.target
	if t.is_leader:
		return
	if t.cid() == "E0-067" and abilities_on(t) and not c.redirected and not once_used(t.inst, "misdir"):
		var opts := redirect_options(c, true)
		if not opts.is_empty():
			var nw = await agents[d].choose_redirect(self, d, c, opts, false)
			if nw != null:
				use_once(t.inst, "misdir")
				_do_redirect(c, nw, "MISDIRECTOR")
				t = c.target
	if t.is_leader:
		return
	if t.equip != null and t.equip.cid() == "E0-059" and not once_used(t.equip, "aegis"):
		use_once(t.equip, "aegis")
		c.atk_mod -= 1
	# SPIKES non toglie più 1 ATK: ora è il contrattacco basato sulla DEF (regola dell'autore, 12/12/2026)
	var L: Leader = players[d].leader          # THE GOLDEN ARBITER
	if L.cid() == "E0-L02" and not once_used_leader(d, "arbiter"):
		if await agents[d].want_def_bonus(self, d, c, "E0-L02"):
			use_leader_once(d, "arbiter")
			c.def_mod += 1
			ev({"t": "leader_power", "p": d})


## Defender options: [["BLOCK", inst], ["REACTION", inst]].
func defender_options(c: Combat) -> Array:
	var d := opp(c.att_player)
	var pl: Player = players[d]
	var options: Array = []
	for inst in pl.hand:
		var k: Dictionary = inst.card
		if k["type"] == "TC" and k["timing"] == "REACTION" and reaction_cost(d, inst, c) <= pl.energy():
			if int(k["block"]) > 0:
				options.append(["BLOCK", inst])
			elif k["id"] in ["E0-077", "SD04-012"] and not c.attacker.is_leader and not c.redirected:   # FALSE TRAIL = MISDIRECTION
				if not redirect_options(c, false).is_empty():
					options.append(["REACTION", inst])
		elif k["timing"] != "REACTION" and int(k.get("block", 0) if k.get("block") != null else 0) > 0:
			options.append(["BLOCK", inst])   # BLOCK dalla mano (Special Deck): si scarta senza pagare
		elif k["type"] == "TC" and MVCards.has_kw(k, "QUICK") and not c.target.is_leader and int(k["cost"]) <= pl.energy():
			options.append(["QUICK", inst])   # RAPIDA (regole 0.9): la Tecnica MAIN si gioca sul Character attaccato
	return options


func defender_response(c: Combat) -> void:
	await _is_attacked_triggers(c)
	var d := opp(c.att_player)
	var pl: Player = players[d]
	var options := defender_options(c)
	var pick = null
	if not options.is_empty():
		pick = await agents[d].defender_response(self, d, c, options)
	if pick == null or not pick in options:
		c.defender_used = "PASS"
		return
	var inst: CardInst = pick[1]
	var rc := reaction_cost(d, inst, c)
	if rc < int(inst.card["cost"]):
		pl.mirrors_turn = turn
	pay(d, rc)
	pl.hand.erase(inst)
	pl.discard.append(inst)
	c.defender_used = pick[0]
	ev({"t": "reaction", "p": d, "card": inst})
	if pick[0] == "BLOCK":
		c.atk_mod -= int(inst.card["block"])
		stats["blocks"] += 1
	elif pick[0] == "QUICK":
		var t = c.target
		match inst.cid():
			"E0-016":
				add_mod(t, "atk", 1)
			"E0-046":
				add_mod(t, "def", 2)
			"E0-078":
				bounce(t)
	else:
		var opts := redirect_options(c, false)
		if not opts.is_empty():
			var nw = await agents[d].choose_redirect(self, d, c, opts, true)
			if nw == null:
				nw = opts[0]
			_do_redirect(c, nw, "MISDIRECTION")


func resolve_attack(c: Combat) -> void:
	var a = c.attacker
	var t = c.target
	var p := c.att_player
	var d := opp(p)
	if not a.is_leader and not on_field(a):
		return
	if not t.is_leader and not on_field(t):
		return
	var av := atk(a, c)
	if av <= 0:
		# ATK 0: l'attacco non fa niente; contrattacca solo chi ha COUNTER o SPIKES (regole 0.6), come sotto
		if not t.is_leader:
			await _strike_back(c, a, t, d)
		await _survived(c)
		ev({"t": "fail", "attacker": a, "target": t})
		return
	av -= await _guard(c, a, t, d, av)
	if t.is_leader:
		var hit: bool = av >= seal_threshold(t)
		# counterattack (point 07, author 12/12/2026): only a Champion with COUNTER, Ready, ATK >= attacker DEF
		var dies: bool = counter_value(t, a, "COUNTER") >= 0 and t.ready and t.base_atk() >= defense(a)
		if hit:
			if t.seals > 0:
				t.seals -= 1
				var sc: CardInst = null
				if not players[d].seal_cards.is_empty():
					sc = players[d].seal_cards.pop_back()
				stats["seals_broken"] += 1
				ev({"t": "seal", "p": d, "left": t.seals})
				if sc != null and not await _burst(d, sc):
					players[d].discard.append(sc)
				_check_awaken(d)
			else:
				t.defeated = true
				ev({"t": "leader_defeated", "p": d})
		else:
			ev({"t": "fail", "attacker": a, "target": t})
		if dies:
			stats["counter_kills"] += 1
			ev({"t": "counter", "p": d, "unit": a})
			await destroy(a, "combat")
		return
	var df := defense(t, c)
	await _strike_back(c, a, t, d)
	if av >= df:
		if await destroy(t, "combat"):
			if not a.is_leader and on_field(a):
				if MVCards.has_kw(a.card(), "MOMENTUM"):
					add_mod(a, "atk", 1)
				if a.equip != null and a.equip.cid() == "E0-028" and not once_used(a.equip, "ember"):
					use_once(a.equip, "ember")
					players[p].bonus_energy += 1
				if a.equip != null and a.equip.cid() == "SD04-017" and not once_used(a.equip, "cloak"):   # SMOKEWEAVE CLOAK
					use_once(a.equip, "cloak")
					draw(p, 1)
					await _discard_one(p)
		else:
			await _survived(c)
	else:
		ev({"t": "fail", "attacker": a, "target": t})
		await _survived(c)


## Guardia (regole 0.7): un Character da costo 1 dà +2 DEF, da costo 2 dà +1 DEF.
static func guard_value(inst) -> int:
	if inst == null or String(inst.card.get("type", "")) != "CH":
		return 0
	var cc := int(inst.card.get("cost", 0))
	return 2 if cc <= 1 else (1 if cc == 2 else 0)


## Quanto manca all'attacco per fallire (0 = fallisce già), e le carte in mano che bastano a fermarlo.
func guard_options(d: int, need: int) -> Array:
	var out: Array = []
	if need <= 0:
		return out
	for inst in players[d].hand:
		if guard_value(inst) >= need:
			out.append(inst)
	return out


## Il difensore può scartare un Character dalla mano per fermare l'attacco. Ritorna quanto ATK toglie.
func _guard(c: Combat, a, t, d: int, av: int) -> int:
	if not GUARD_ENABLED:
		return 0
	var need: int = (av - seal_threshold(t) + 1) if t.is_leader else (av - defense(t, c) + 1)
	var opts := guard_options(d, need)
	if opts.is_empty():
		return 0
	var pick = await agents[d].choose_guard(self, d, c, opts, need)
	if pick == null or not pick in opts or not pick in players[d].hand:
		return 0
	players[d].hand.erase(pick)
	players[d].discard.append(pick)
	stats["guards"] = int(stats.get("guards", 0)) + 1
	glog(tr("P%d guards with %s") % [d, pick.card["name"]])
	ev({"t": "guard", "p": d, "card": pick, "unit": t, "value": guard_value(pick)})
	return guard_value(pick)


## Character vs Character (author 12/12/2026): only COUNTER (ATK) or SPIKES (DEF) strike back; with both the
## defender picks one, never summed. Simultaneous check (handoff v1.1 §5); a Champion takes no strike back.
func _strike_back(c: Combat, a, t, d: int) -> void:
	var kinds: Array = []
	for kk in ["COUNTER", "SPIKES"]:
		if counter_value(t, a, kk, c) >= 0:
			kinds.append(kk)
	var kind := ""
	if kinds.size() == 1:
		kind = kinds[0]
	elif kinds.size() == 2:
		kind = String(await agents[d].choose_counter(self, d, c))
		if not kind in kinds:
			kind = "COUNTER" if counter_value(t, a, "COUNTER", c) >= counter_value(t, a, "SPIKES", c) else "SPIKES"
	if kind != "" and counter_value(t, a, kind, c) >= defense(a):
		ev({"t": "strike_back", "unit": t, "attacker": a, "kw": kind})
		await destroy(a, "combat")


func _survived(c: Combat) -> void:
	var t = c.target
	if t.is_leader or not on_field(t):
		return
	if t.cid() == "E0-039" and abilities_on(t):
		add_mod(t, "atk", 1)
	if t.equip != null and t.equip.cid() == "E0-057" and not once_used(t.equip, "mantle"):
		use_once(t.equip, "mantle")
		add_mod(t, "atk", 1)


# ================================================================== Special Deck DARK MOLA (Handover 12-15)
# Estensioni approvate dall'autore il 13/12/2026 («Sì, in modo aggiuntivo»): valgono solo per le carte
# SD01-SD03 e i token TK. Nessuna keyword nuova; le carte E0 e le regole 0.8 non cambiano.
# Scelte di regola e dubbi: tcg/docs/SPECIAL_DECK_DARK_MOLA.md.

const TOKEN_IDS := ["TK-001", "TK-002", "TK-003", "TK-004", "TK-005"]


func dm_constructs(p: int, except = null) -> Array:
	return players[p].field.filter(func(x): return x != except and is_dm_construct(x))


func free_slots(p: int) -> int:
	return FIELD_SLOTS - players[p].field.size()


## «Gain N Energy»: Energia temporanea come E0-028 (scade alla fase END). Non esiste una riserva persistente.
func gain_energy(p: int, n: int) -> void:
	players[p].bonus_energy += n
	glog(tr("P%d gains %d Energy") % [p, n])
	ev({"t": "energy", "p": p, "n": n})


## «It cannot become Ready during its controller's next RESTAND Phase»: usa skip_ready (come E0-079), ma non
## si somma: due blocchi sullo stesso Character valgono un solo RESTAND (scelta da confermare, vedi doc).
func lock_ready(u: Unit) -> void:
	u.skip_ready = maxi(u.skip_ready, 1)
	ev({"t": "lock", "unit": u})


## Crea un token sul Campo: niente posto, niente token (non sostituisce un Character). Entra come un Character
## normale (Esausto, Pronto se ha RUSH) e risolve il suo ingresso.
func create_token(p: int, tid: String, via := "") -> Unit:
	if free_slots(p) <= 0 or not tid in TOKEN_IDS:
		return null
	var inst := CardInst.new(MVCards.card(tid), p)
	stats["tokens"] = int(stats.get("tokens", 0)) + 1
	return await _enter(p, inst, via)


## Gioca dalla mano senza pagare il costo (DARK RECALL): stesse regole di play_character tranne l'Energia.
func play_character_free(p: int, inst: CardInst, via: String) -> Unit:
	var pl: Player = players[p]
	if phase != "main" or p != active or not inst in pl.hand or inst.card["type"] != "CH" or free_slots(p) <= 0:
		return null
	pl.hand.erase(inst)
	return await _enter(p, inst, via)


func _pick_cards(p: int, key: String, cards: Array, n: int = 1) -> Array:
	if cards.is_empty():
		return []
	var r = await agents[p].choose_cards(self, p, key, cards, n)
	return (r as Array).filter(func(x): return x in cards).slice(0, n) if r is Array else []


func _discard_one(p: int) -> void:
	var pl: Player = players[p]
	if pl.hand.is_empty():
		return
	var r: Array = await _pick_cards(p, "discard", pl.hand.duplicate(), 1)
	var c = r[0] if not r.is_empty() else pl.hand[pl.hand.size() - 1]
	pl.hand.erase(c)
	pl.discard.append(c)
	glog(tr("P%d discards %s") % [p, c.card["name"]])
	ev({"t": "discard", "p": p, "card": c})


## Guarda le prime n carte, ne prende fino a 1 che soddisfa cond, le altre vanno in fondo (nell'ordine attuale).
func _look_take(p: int, n: int, cond: Callable) -> void:
	var pl: Player = players[p]
	var top: Array = pl.deck.slice(0, n)
	if top.is_empty():
		return
	var ok := top.filter(cond)
	var got: Array = await _pick_cards(p, "search", ok, 1)
	for x in top:
		pl.deck.erase(x)
	for x in top:
		if x in got:
			pl.hand.append(x)
			glog(tr("P%d reveals %s and adds it to the hand") % [p, x.card["name"]])
			ev({"t": "reveal_card", "p": p, "card": x})
		else:
			pl.deck.append(x)


func _dm(c: Dictionary, typ: String) -> bool:
	return String(c.get("faction", "")) == "DARK MOLA" and String(c["type"]) == typ


func _sd_enter(p: int, u: Unit) -> void:
	var cid := u.cid()
	var me: Player = players[p]
	match cid:
		"SD04-001":
			if played_before(p) > 0:
				for t in await _target_opposing(p, "ability", "debuff_def", func(_x): return true, 1, u.name()):
					add_mod(t, "def", -1)
		"SD04-003", "SD04-009":
			await _look_take(p, 3, func(x): return _dm(x.card, "TC"))
		"SD04-004":
			var n := -2 if dm_tech_before(p) > 0 else -1
			for t in await _target_opposing(p, "ability", "debuff_def", func(_x): return true, 1, u.name()):
				add_mod(t, "def", n)
		"SD04-005":
			if played_before(p) > 0:
				draw(p, 1)
				await _discard_one(p)
		"SD04-006":
			if dm_tech_before(p) > 0:
				u.ready = true      # RUSH fino a fine turno: può attaccare subito
				glog(tr("%s gains RUSH") % u.name())
		"SD04-007":
			if dm_tech_before(p) > 0:
				for t in await _target_opposing(p, "ability", "bounce", func(x): return not x.ready and int(x.card()["cost"]) <= 3, 1, u.name()):
					bounce(t)
		"SD04-008":
			if dm_tech_before(p) > 0:
				for t in await _target_opposing(p, "ability", "destroy", func(x): return not x.ready and defense(x) <= 3, 1, u.name()):
					await destroy(t, "effect")
		"SD01-001":
			await _look_take(p, 3, func(x): return _dm(x.card, "TC"))
		"SD01-002":
			if u.via == "leader":
				draw(p, 1)   # 13/12: niente scarto (Kappa potenziato)
		"SD01-003":
			for t in await _choose(p, "bounce_own", me.field.filter(func(x): return x != u and int(x.card()["cost"]) <= 2)):
				bounce(t)
		"SD01-004":
			for t in await _target_opposing(p, "ability", "debuff_def", func(_x): return true, 1, u.name()):
				add_mod(t, "def", -2)
		"SD01-005":
			await _look_take(p, 3, func(x): return _dm(x.card, "CH"))
		"SD01-006", "SD03-005":
			for t in await _target_opposing(p, "ability", "debuff_def", func(x): return not x.ready, 1, u.name()):
				add_mod(t, "def", -2)
		"SD01-007":
			for t in await _choose(p, "buff_def", me.field.filter(func(x): return x != u)):
				add_mod(t, "def", 2)
		"SD01-008":
			var techs: Array = me.discard.filter(func(x): return _dm(x.card, "TC"))
			for x in await _pick_cards(p, "recover", techs, 1):
				me.discard.erase(x)
				me.hand.append(x)
				glog(tr("P%d returns %s from the Discard to the hand") % [p, x.card["name"]])
		"SD01-009":
			for t in await _target_opposing(p, "ability", "exhaust", func(x): return int(x.card()["cost"]) <= 3, 1, u.name()):
				exhaust(t)
		"SD01-010":
			for t in await _target_opposing(p, "ability", "destroy", func(x): return not x.ready and int(x.card()["cost"]) <= 4, 1, u.name()):
				await destroy(t, "effect")
		"SD02-001":
			await create_token(p, "TK-001")
		"SD02-002":
			if not dm_constructs(p, u).is_empty():
				draw(p, 1)
		"SD02-003":
			for t in await _choose(p, "buff_atk", me.field.filter(func(x): return x.cid() == "TK-001")):
				add_mod(t, "atk", 2)
		"SD02-004":
			for t in await _choose(p, "buff_def", dm_constructs(p)):
				add_mod(t, "def", 1)
		"SD02-005":
			await _look_take(p, 3, func(x): return _dm(x.card, "CH"))
		"SD02-006":
			if dm_constructs(p).size() >= 3:
				for t in await _target_opposing(p, "ability", "debuff_def", func(_x): return true, 1, u.name()):
					add_mod(t, "def", -1)
		"SD02-008":
			await create_token(p, "TK-001")
			for t in me.field:
				if is_dm_construct(t) and MVCards.is_token(t.card()):
					add_mod(t, "atk", 1)
		"SD03-001":
			gain_energy(p, 1)
		"SD03-002":
			for t in await _target_opposing(p, "ability", "debuff_atk", func(_x): return true, 1, u.name()):
				add_mod(t, "atk", -1)
		"SD03-003":
			if players[opp(p)].field.any(func(x): return not x.ready):
				gain_energy(p, 1)
		"SD03-004":
			for t in await _target_opposing(p, "ability", "debuff_atk", func(_x): return true, 1, u.name()):
				add_mod(t, "atk", -2)
		"SD03-006":   # M5: solo un Character Esausto
			for t in await _target_opposing(p, "ability", "lock", func(x): return not x.ready, 1, u.name()):
				lock_ready(t)
		"SD03-008":
			for t in await _target_opposing(p, "ability", "lock", func(_x): return true, 2, u.name()):
				exhaust(t)
				lock_ready(t)
		"TK-001":
			for t in await _choose(p, "buff_def", dm_constructs(p, u)):
				add_mod(t, "def", 1)
		"TK-002":
			for t in await _choose(p, "buff_atk", dm_constructs(p, u)):
				add_mod(t, "atk", 1)
		"TK-003":
			for t in await _choose(p, "buff_def", dm_constructs(p, u)):
				add_mod(t, "def", 1)
		"TK-004":
			for t in await _choose(p, "buff_atk", dm_constructs(p, u), 2):
				add_mod(t, "atk", 1)
		"TK-005":
			for t in dm_constructs(p, u):
				add_mod(t, "def", 1)


func _sd_technique(p: int, cid: String, targets: Array) -> void:
	var me: Player = players[p]
	match cid:
		"SD04-010":
			for t in targets: add_mod(t, "def", -2 if played_before(p) > 0 else -1)
		"SD04-011":
			for t in targets: add_mod(t, "def", -3)
			if dm_tech_before(p) > 0:
				draw(p, 1)
		"SD04-013":
			draw(p, 2)
			await _discard_one(p)
		"SD04-014":
			for t in targets: add_mod(t, "def", -1)
			if played_before(p) > 0 and not targets.is_empty():
				var one: Array = targets if targets.size() == 1 else await _choose(p, "debuff_def", targets.duplicate(), 1)
				for t in one: add_mod(t, "def", -2)
		"SD01-012":
			for t in targets:
				bounce(t)
			draw(p, 1)
		"SD01-013":
			for t in targets: add_mod(t, "def", -2)
		"SD01-014":
			draw(p, 2)
			await _discard_one(p)
		"SD01-015":
			for t in await _choose(p, "bounce_own", me.field.duplicate(), 2):
				if on_field(t):
					bounce(t)
			for t in await _target_opposing(p, "technique", "bounce", func(x): return int(x.card()["cost"]) <= 4, 1, "NIGHT WITHOUT END"):
				bounce(t)
		"SD02-009":
			await create_token(p, "TK-001")
		"SD02-010":
			if free_slots(p) >= 2:
				await create_token(p, "TK-001")
				await create_token(p, "TK-001")
		"SD02-011":
			for t in targets:
				add_mod(t, "atk", 2)
				add_mod(t, "def", 2)
		"SD02-012":
			if free_slots(p) >= 2:
				await create_token(p, "TK-001")
				await create_token(p, "TK-002")
		"SD02-013":
			for t in dm_constructs(p):
				add_mod(t, "atk", 1)
				add_mod(t, "def", 1)
		"SD03-009":
			gain_energy(p, 2)
		"SD03-010":
			for t in targets:
				exhaust(t)
				lock_ready(t)
		"SD03-011":
			for t in targets:
				add_mod(t, "atk", -3)
				if not t.ready:
					add_mod(t, "def", -2)
		"SD03-012":
			gain_energy(p, 2)
			for t in await _target_opposing(p, "technique", "debuff_atk", func(_x): return true, 1, "ETERNAL EMBERS"):
				add_mod(t, "atk", -2)
		"SD03-013":
			silence_leader(opp(p))
			for t in await _target_opposing(p, "technique", "lock", func(_x): return true, 2, "ABSOLUTE SILENCE"):
				lock_ready(t)


## «It cannot attack during its controller's next turn»: vale per il prossimo turno del Leader avversario.
## Le altre abilità del Leader restano attive.
func silence_leader(o: int) -> void:
	var L: Leader = players[o].leader
	var next_turn := turn + (1 if active != o else 2)
	L.no_attack_until = maxi(L.no_attack_until, next_turn)
	glog(tr("%s cannot attack during its next turn") % L.name())
	ev({"t": "leader_lock", "p": o})


# ------------------------------------------------------------------ abilità attivabili (Main Phase)

## Abilità che `p` può usare adesso: [{id, label, cost}]. id: "L:..." Leader, "U:k" Character k, "E:k" Equipment
## del Character k (indici di campo: uguali sui due dispositivi in rete).
func activatables(p: int) -> Array:
	var out: Array = []
	if phase != "main" or p != active or combat != null or not result.is_empty():
		return out
	var pl: Player = players[p]
	var L: Leader = pl.leader
	var ld := L.card()
	var en := pl.energy()
	var has_opp := not legal_targets(p, "ability", "opponent", func(_x): return true).is_empty()
	match L.cid():
		"SD01-LDR":
			var c := int(ld.get("ability_cost", 2))
			if not once_used_leader(p, "ability") and en >= c and not pl.field.is_empty():
				out.append({"id": "L:recall", "label": "DARK RECALL", "cost": c})
		"SD02-LDR":
			if not once_used_leader(p, "ability") and free_slots(p) > 0:
				for o in ld.get("ability_options", []):
					if en >= int(o[1]):
						out.append({"id": "L:" + String(o[0]), "label": "CHESSMAKER: " + String(MVCards.card(String(o[0]))["name"]), "cost": int(o[1])})
		"SD03-LDR":
			var c3 := int(ld.get("ability_cost", 3))
			if not once_used_leader(p, "ability") and en >= c3:
				if has_opp:
					out.append({"id": "L:seal_char", "label": "CINDER SEAL: Character", "cost": c3})
				if pl.leader.ready:
					out.append({"id": "L:seal_leader", "label": "CINDER SEAL: Leader", "cost": c3})
	if L.cid() == "SD04-LDR" and not once_used_leader(p, "ability") and en >= int(ld.get("ability_cost", 1)) \
			and pl.leader.ready and dm_tech_before(p) > 0:
		out.append({"id": "L:sleight", "label": "SLEIGHT OF HAND", "cost": int(ld.get("ability_cost", 1))})
	if en >= 1 and has_opp:
		for k in pl.field.size():
			var u: Unit = pl.field[k]
			if u.cid() == "SD03-007" and abilities_on(u) and not once_used(u.inst, "pyro"):
				out.append({"id": "U:%d" % k, "label": "OBSIDIAN PYROMANCER", "cost": 1})
			if u.equip != null and u.equip.cid() == "SD03-016" and not once_used(u.equip, "crown"):
				out.append({"id": "E:%d" % k, "label": "CROWN OF THE ETERNAL FLAME", "cost": 1})
	return out


## Usa un'abilità. Prima si sceglie il bersaglio (si può rinunciare senza pagare), poi si paga, poi si risolve.
func activate(p: int, aid: String) -> bool:
	var item: Dictionary = {}
	for a in activatables(p):
		if a["id"] == aid:
			item = a
	if item.is_empty():
		return false
	var pl: Player = players[p]
	var cost := int(item["cost"])
	ev({"t": "ability", "p": p, "id": aid, "label": item["label"]})
	if aid == "L:recall":
		var r := await _choose(p, "recall_return", pl.field.duplicate())
		if r.is_empty() or not on_field(r[0]):
			return false
		pay(p, cost)
		use_leader_once(p, "ability")
		stats["leader_abilities"] = int(stats.get("leader_abilities", 0)) + 1
		var back: Unit = r[0]
		var limit := int(back.card()["cost"])
		var back_inst := back.inst
		glog(tr("DARK RECALL: %s returns to the hand") % back.name())
		bounce(back)
		var opts: Array = pl.hand.filter(func(x): return x != back_inst and x.card["type"] == "CH" and int(x.card["cost"]) <= limit)
		var pick: Array = await _pick_cards(p, "recall_play", opts, 1)
		if not pick.is_empty():
			await play_character_free(p, pick[0], "leader")
		# 13/12 (autore): poi -1 DEF a un Character avversario
		for t in await _target_opposing(p, "ability", "debuff_def", func(_x): return true, 1, "DARK RECALL"):
			add_mod(t, "def", -1)
		check_end()
		return true
	if aid.begins_with("L:TK-"):
		pay(p, cost)
		use_leader_once(p, "ability")
		stats["leader_abilities"] = int(stats.get("leader_abilities", 0)) + 1
		await create_token(p, aid.substr(2), "leader")
		return true
	if aid == "L:sleight":
		pay(p, cost)
		use_leader_once(p, "ability")
		pl.leader.ready = false
		stats["leader_abilities"] = int(stats.get("leader_abilities", 0)) + 1
		draw(p, 1)
		check_end()
		return true
	if aid == "L:seal_leader":
		pay(p, cost)
		use_leader_once(p, "ability")
		stats["leader_abilities"] = int(stats.get("leader_abilities", 0)) + 1
		players[p].leader.ready = false   # M4 rivista (13/12): solo il modo Leader Esaurisce il Leader
		silence_leader(opp(p))
		return true
	# bersaglio avversario: L:seal_char, U:k, E:k
	var cond := func(_x): return true
	var legal := legal_targets(p, "ability", "opponent", cond)
	var picked := await _choose(p, "lock" if aid == "L:seal_char" else "debuff_atk", legal, 1)
	if picked.is_empty():
		return false
	pay(p, cost)
	if aid == "L:seal_char":
		use_leader_once(p, "ability")
		stats["leader_abilities"] = int(stats.get("leader_abilities", 0)) + 1
	else:
		var u: Unit = pl.field[int(aid.substr(2))]
		if aid.begins_with("U:"):
			use_once(u.inst, "pyro")
		else:
			use_once(u.equip, "crown")
	var fin = await apply_targeting(p, "ability", picked, cond, String(item["label"]))
	if fin == null:
		return true
	for t in fin:
		if not on_field(t):
			continue
		if aid == "L:seal_char":
			exhaust(t)
			lock_ready(t)
		else:
			add_mod(t, "atk", -1)
	check_end()
	return true
