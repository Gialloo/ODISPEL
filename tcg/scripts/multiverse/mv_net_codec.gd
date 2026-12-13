class_name MVNetCodec
extends RefCounted
## Codifica le risposte dei giocatori per la rete. I due dispositivi fanno girare lo stesso motore
## con lo stesso seme, quindi ogni oggetto si indica con la sua posizione (zona, giocatore, indice)
## e l'altro dispositivo lo ritrova identico. Prima di applicare una mossa ricevuta la si controlla
## con le regole (validate): una mossa illegale o non riconosciuta ferma la partita (desync o trucco).

## Versioni che i due dispositivi confrontano prima di iniziare (Closed Alpha §4.4).
static func versions() -> Dictionary:
	return {
		"client": String(ProjectSettings.get_setting("application/config/version", "0")),
		"proto": MVNet.PROTOCOL,
		"rules": MVGame.RULES_VERSION,
		"cards": String(MVCards.version),
	}


static func ref(g: MVGame, o):
	if o == null:
		return null
	if o is MVGame.Leader:
		return {"L": o.controller}
	if o is MVGame.Unit:
		return {"U": o.controller, "k": g.players[o.controller].field.find(o)}
	if o is MVGame.CardInst:
		for pl in g.players:
			for z in ["hand", "deck", "discard", "exile", "seal_cards"]:
				var k: int = pl.get(z).find(o)
				if k >= 0:
					return {"C": z, "p": pl.idx, "k": k}
			for u in pl.field:
				if u.inst == o:
					return {"CF": pl.idx, "k": pl.field.find(u)}
				if u.equip == o:
					return {"CE": pl.idx, "k": pl.field.find(u)}
		return {"?": 1}
	if o is Array:
		return o.map(func(x): return ref(g, x))
	if o is Dictionary:
		var d := {}
		for k in o:
			d[k] = ref(g, o[k])
		return d
	return o


static func deref(g: MVGame, d):
	if d is Array:
		return d.map(func(x): return deref(g, x))
	if not (d is Dictionary):
		return d
	if d.has("?"):
		return null
	if d.has("L"):
		return g.players[int(d["L"])].leader
	if d.has("U"):
		return _at(g.players[int(d["U"])].field, int(d["k"]))
	if d.has("C"):
		return _at(g.players[int(d["p"])].get(String(d["C"])), int(d["k"]))
	if d.has("CF"):
		var u = _at(g.players[int(d["CF"])].field, int(d["k"]))
		return u.inst if u != null else null
	if d.has("CE"):
		var u2 = _at(g.players[int(d["CE"])].field, int(d["k"]))
		return u2.equip if u2 != null else null
	var out := {}
	for k in d:
		out[k] = deref(g, d[k])
	return out


static func _at(arr: Array, k: int):
	return arr[k] if k >= 0 and k < arr.size() else null


static func _in(x, options: Array) -> bool:
	for o in options:
		if _same(o, x):
			return true
	return false


## Stesso oggetto; per le opzioni composte (es. ["BLOCK", carta]) si confrontano gli elementi.
static func _same(a, b) -> bool:
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _same(a[i], b[i]):
				return false
		return true
	if a is Object or b is Object:
		return is_same(a, b)
	if (a is int or a is float) and (b is int or b is float):
		return float(a) == float(b)
	return typeof(a) == typeof(b) and a == b


## L'opzione offerta dal motore che corrisponde alla risposta ricevuta (la stessa istanza: il motore
## può confrontarla per identità). Se nessuna corrisponde, ritorna la risposta così com'è.
static func canonical(v, options: Array):
	for o in options:
		if _same(o, v):
			return o
	return v


## Controlla con le regole una risposta ricevuta per la richiesta `req` del giocatore `p`.
## Ritorna "" se è valida, altrimenti il motivo.
static func validate(g: MVGame, p: int, req: Dictionary, v) -> String:
	var k := String(req.get("kind", ""))
	match k:
		"mulligan", "bottom_top", "yes_no", "power":
			return "" if v is bool else "bool expected"
		"dp":
			return "" if String(v) in ["2E", "1E1D", "2D"] else "bad dp"
		"counter_choice":
			return "" if String(v) in ["COUNTER", "SPIKES"] else "bad counter"
		"order_top":
			return "" if _in(v, req.get("cards", [])) else "bad card"
		"card_pick":                                # Special Deck: carte fuori dal tavolo
			if v == null:
				return "" if bool(req.get("optional", true)) else "pick required"
			return "" if _in(v, req.get("cards", [])) else "bad card"
		"hand_pick":
			if not (v is Array):
				return "array expected"
			if v.size() > int(req.get("n", 1)) or v.size() < int(req.get("min", 0)):
				return "bad count"
			for x in v:
				if not _in(x, req.get("options", [])):
					return "card not offered"
			return ""
		"targets":
			if not (v is Array):
				return "array expected"
			if v.size() > int(req.get("n", 1)) or (v.is_empty() and not bool(req.get("optional", false)) and not req.get("options", []).is_empty()):
				return "bad count"
			for x in v:
				if not _in(x, req.get("options", [])):
					return "target not offered"
			return ""
		"redirect", "defend", "guard":
			if v == null:
				return "" if not bool(req.get("forced", false)) else "forced"
			return "" if _in(v, req.get("options", [])) else "option not offered"
		"main":
			if not (v is Dictionary):
				return "dict expected"
			match String(v.get("type", "")):
				"end":
					return ""
				"play":
					var c = v.get("card")
					return "" if c != null and _in(c, g.players[p].hand) and String(c.card["type"]) == "CH" and g.can_play(p, c) else "illegal play"
				"equip":
					var c2 = v.get("card")
					var u = v.get("unit")
					return "" if c2 != null and _in(c2, g.players[p].hand) and String(c2.card["type"]) == "EQ" and g.can_play(p, c2) and u != null and _in(u, g.players[p].field) else "illegal equip"
				"technique":
					var c3 = v.get("card")
					if c3 == null or not _in(c3, g.players[p].hand) or String(c3.card["type"]) != "TC" or not g.can_play(p, c3):
						return "illegal technique"
					var opts: Array = g.technique_options(p, c3.card)
					for t in v.get("targets", []):
						if not _in(t, opts):
							return "technique target not offered"
					return ""
				"attack":
					var a = v.get("attacker")
					if a == null or not (_in(a, g.players[p].field) or a == g.players[p].leader):
						return "attacker not yours"
					return "" if _in(v.get("target"), g.attack_targets(p, a)) else "illegal attack target"
				"charge":                               # regole 1.3: Energia assegnata
					return "" if g.can_charge(p, v.get("unit")) else "illegal charge"
				"ability":                              # Special Deck: abilità attivabili
					var aid := String(v.get("id", ""))
					return "" if g.activatables(p).any(func(x): return x["id"] == aid) else "illegal ability"
			return "unknown main action"
	return "unknown request"
