class_name MVStateCodec
extends RefCounted
## Server autoritativo (Closed Alpha §4.2, Technical Architecture §7): il server fa girare il motore
## e manda a ciascun giocatore SOLO quello che può vedere. Qui si scrive lo stato della partita visto
## da un giocatore (snapshot) e lo si applica a una copia locale del motore (mirror) che la
## battaglia disegna come al solito.
## - Carte nascoste (mano avversaria, mazzi, Sigilli): niente id e niente iid, solo il segnaposto.
##   Senza iid non si può nemmeno seguire una carta nel mazzo: l'ordine resta segreto.
## - Carte visibili: iid stabile, così la copia locale riusa gli stessi oggetti e le animazioni
##   ritrovano le carte giuste.
## Le posizioni delle carte nelle zone sono le stesse del server: i riferimenti di MVNetCodec
## (zona, giocatore, indice) valgono identici sulla copia locale.

const ZONES := ["hand", "deck", "discard", "exile", "seal_cards"]
const HIDDEN_CARD := {"id": "HIDDEN", "name": "?", "name_it": "?", "type": "CH", "cost": 0, "atk": 0, "def": 0,
	"arch": "", "rarity": "C", "text": "", "text_it": "", "keywords": []}


# ------------------------------------------------------------------ server: stato visto da un giocatore

static func visible(g: MVGame, viewer: int, zone: String, owner: int) -> bool:
	match zone:
		"hand":
			return owner == viewer or g.players[owner].hand_revealed_turn == g.turn
		"deck", "seal_cards":
			return false
	return true      # scarti, esilio, campo: pubblici


static func card(inst: MVGame.CardInst, show: bool):
	if inst == null:
		return null
	if not show:
		return {"h": 1, "o": inst.owner}
	return {"i": inst.iid, "id": String(inst.card["id"]), "o": inst.owner}


static func snapshot(g: MVGame, viewer: int) -> Dictionary:
	var ps: Array = []
	for pl in g.players:
		var z := {}
		for zone in ZONES:
			var show := visible(g, viewer, zone, pl.idx)
			z[zone] = (pl.get(zone) as Array).map(func(c): return card(c, show))
		var field: Array = []
		for u in pl.field:
			field.append({"c": card(u.inst, true), "e": card(u.equip, true), "r": u.ready, "m": u.mods.duplicate(true),
				"b": u.breach_until, "s": u.skip_ready, "na": u.no_attack_until, "nb": u.no_ability_until, "t": u.entered_turn})
		var ld: MVGame.Leader = pl.leader
		ps.append({"z": z, "f": field, "te": pl.temp_energy, "me": pl.max_energy, "be": pl.bonus_energy, "ot": pl.own_turns, "hr": pl.hand_revealed_turn, "aw": pl.awakened, "cs": pl.champ_shield_until,
			"dp": pl.last_dp, "L": {"id": String(ld.card_data["id"]), "s": ld.seals, "r": ld.ready, "d": ld.defeated}})
	var once := {}
	for k in g.once:
		var iid := int(String(k).get_slice(":", 0))
		if _iid_public(g, viewer, iid) or String(k).begins_with("L"):
			once[k] = g.once[k]
	return {"p": ps, "turn": g.turn, "active": g.active, "first": g.first, "phase": g.phase, "result": g.result,
		"lf": g.loser_flags.duplicate(), "once": once, "stats": g.stats.duplicate(),
		"cb": _combat(g, viewer), "wh": g.wraith_hit.duplicate()}


static func _iid_public(g: MVGame, viewer: int, iid: int) -> bool:
	for pl in g.players:
		for u in pl.field:
			if u.inst.iid == iid or (u.equip != null and u.equip.iid == iid):
				return true
		for zone in ZONES:
			if visible(g, viewer, zone, pl.idx):
				for c in pl.get(zone):
					if c.iid == iid:
						return true
	return false


static func _combat(g: MVGame, _viewer: int):
	var c: MVGame.Combat = g.combat
	if c == null:
		return null
	return {"a": MVNetCodec.ref(g, c.attacker), "ap": c.att_player, "t": MVNetCodec.ref(g, c.target),
		"am": c.atk_mod, "dm": c.def_mod, "rd": c.redirected, "du": c.defender_used}


## Eventi per un giocatore: gli oggetti diventano iid (carte e Personaggi visibili) o indici dei Leader.
static func events(g: MVGame, viewer: int, from: int) -> Array:
	var out: Array = []
	for k in range(from, g.events.size()):
		out.append(_ev_value(g, viewer, g.events[k]))
	return out


static func _ev_value(g: MVGame, viewer: int, v):
	if v is MVGame.Leader:
		return {"$L": v.controller}
	if v is MVGame.Unit:
		return {"$U": v.inst.iid, "o": v.controller, "id": v.cid()}
	if v is MVGame.CardInst:
		# una carta che compare in un evento è stata giocata o rivelata (giocata, REACTION, scarto)
		return {"$C": v.iid, "id": String(v.card["id"]), "o": v.owner}
	if v is Array:
		return v.map(func(x): return _ev_value(g, viewer, x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _ev_value(g, viewer, v[k])
		return d
	return v


## Richiesta di decisione per il giocatore p: oggetti per posizione (MVNetCodec) e, per le carte che
## solo lui può vedere in una zona nascosta (es. le prime carte del suo mazzo), la loro identità.
static func encode_req(g: MVGame, p: int, req: Dictionary) -> Dictionary:
	var r := {}
	var found: Array = []
	for k in req:
		if k == "combat":
			continue           # la copia locale ha già il combattimento nello snapshot
		_collect(req[k], found)
		r[k] = MVNetCodec.ref(g, req[k])
	var rv: Array = []
	for c in found:
		var at = MVNetCodec.ref(g, c)
		if at is Dictionary and at.has("C") and not visible(g, p, String(at["C"]), int(at["p"])) and int(at["p"]) == p:
			rv.append({"z": at["C"], "p": at["p"], "k": at["k"], "i": c.iid, "id": String(c.card["id"])})
	r["rv"] = rv
	return r


static func _collect(v, out: Array) -> void:
	if v is MVGame.CardInst:
		out.append(v)
	elif v is Array:
		for x in v:
			_collect(x, out)
	elif v is Dictionary:
		for k in v:
			_collect(v[k], out)


# ------------------------------------------------------------------ client: copia locale

## Copia locale: un MVGame senza partita in corso, riempito dagli snapshot del server.
class Mirror extends RefCounted:
	var g: MVGame
	var cards := {}      # iid -> CardInst (anche le carte uscite: gli eventi possono citarle)
	var units := {}      # iid della carta -> Unit

	func _init(leaders: Array) -> void:
		g = MVGame.new([[], []], leaders, [null, null], 1)

	func _card(d):
		if d == null:
			return null
		var c: MVGame.CardInst
		if d.has("h"):
			c = MVGame.CardInst.new(MVStateCodec.HIDDEN_CARD, int(d["o"]))
			return c
		var iid := int(d["i"])
		if cards.has(iid):
			c = cards[iid]
		else:
			c = MVGame.CardInst.new(MVCards.card(String(d["id"])), int(d["o"]))
			c.iid = iid
			cards[iid] = c
		return c

	func apply(s: Dictionary) -> void:
		for i in 2:
			var ps: Dictionary = s["p"][i]
			var pl: MVGame.Player = g.players[i]
			for zone in MVStateCodec.ZONES:
				var old: Array = pl.get(zone)
				var arr: Array = []
				var src: Array = ps["z"][zone]
				for k in src.size():
					var d = src[k]
					# segnaposto: si riusa quello già in quella posizione, così le viste non si rifanno a ogni mossa
					if d is Dictionary and d.has("h") and k < old.size() and String(old[k].card["id"]) == "HIDDEN":
						arr.append(old[k])
					else:
						arr.append(_card(d))
				pl.set(zone, arr)
			var field: Array = []
			for fd in ps["f"]:
				var inst: MVGame.CardInst = _card(fd["c"])
				var u: MVGame.Unit = units.get(inst.iid)
				if u == null:
					u = MVGame.Unit.new()
					u.inst = inst
					units[inst.iid] = u
				u.controller = i
				u.equip = _card(fd["e"])
				u.ready = bool(fd["r"])
				u.mods = (fd["m"] as Array).duplicate(true)
				u.breach_until = int(fd["b"])
				u.skip_ready = int(fd["s"])
				u.no_attack_until = int(fd["na"])
				u.no_ability_until = int(fd["nb"])
				u.entered_turn = int(fd["t"])
				field.append(u)
			pl.field = field
			pl.temp_energy = int(ps["te"])
			pl.max_energy = int(ps.get("me", 0))
			pl.bonus_energy = int(ps["be"])
			pl.own_turns = int(ps["ot"])
			pl.hand_revealed_turn = int(ps["hr"])
			pl.awakened = bool(ps.get("aw", false))            # regole 0.9: Risveglio
			pl.champ_shield_until = int(ps.get("cs", -1))       # EMBER DECOY
			pl.last_dp = String(ps["dp"])
			var L: Dictionary = ps["L"]
			pl.leader.seals = int(L["s"])
			pl.leader.ready = bool(L["r"])
			pl.leader.defeated = bool(L["d"])
		g.turn = int(s["turn"])
		g.active = int(s["active"])
		g.first = int(s["first"])
		g.phase = String(s["phase"])
		g.result = s["result"]
		g.loser_flags = s["lf"]
		g.once = s["once"]
		g.stats = s["stats"]
		g.wraith_hit = {}
		for k in s["wh"]:
			g.wraith_hit[int(k)] = s["wh"][k]
		var cb = s["cb"]
		if cb == null:
			g.combat = null
		else:
			var c := MVGame.Combat.new()
			c.attacker = MVNetCodec.deref(g, cb["a"])
			c.att_player = int(cb["ap"])
			c.target = MVNetCodec.deref(g, cb["t"])
			c.atk_mod = int(cb["am"])
			c.def_mod = int(cb["dm"])
			c.redirected = bool(cb["rd"])
			c.defender_used = String(cb["du"])
			g.combat = c

	## Richiesta del server -> richiesta sulla copia locale, come quella che MVHuman darebbe alla battaglia.
	func decode_req(d: Dictionary) -> Dictionary:
		for x in d.get("rv", []):
			var arr: Array = g.players[int(x["p"])].get(String(x["z"]))
			var k := int(x["k"])
			if k >= 0 and k < arr.size():
				arr[k] = _card({"i": int(x["i"]), "id": x["id"], "o": int(x["p"])})
		var r := {}
		for k in d:
			if k == "rv" or k == "rid":
				continue
			r[k] = MVNetCodec.deref(g, d[k])
		if String(r.get("kind", "")) == "defend":
			r["combat"] = g.combat
		return r

	## Eventi del server -> eventi sulla copia locale (con gli oggetti locali), accodati a g.events.
	func add_events(evs: Array) -> void:
		for e in evs:
			g.events.append(_ev(e))

	func _ev(v):
		if v is Array:
			return v.map(func(x): return _ev(x))
		if not (v is Dictionary):
			return v
		if v.has("$L"):
			return g.players[int(v["$L"])].leader
		if v.has("$U"):
			var iid := int(v["$U"])
			if units.has(iid):
				return units[iid]
			var u := MVGame.Unit.new()      # Personaggio mai visto in campo (entrato e uscito nella stessa mossa)
			u.inst = _card({"i": iid, "id": v["id"], "o": v["o"]})
			u.controller = int(v["o"])
			units[iid] = u
			return u
		if v.has("$C"):
			return _card({"i": int(v["$C"]), "id": v["id"], "o": v["o"]})
		var d := {}
		for k in v:
			d[k] = _ev(v[k])
		return d
