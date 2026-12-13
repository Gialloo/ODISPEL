class_name MVDeckCode
## Codice del mazzo da copiare e incollare (Discord, tester): «MV1:E0:L01:001x3,007x2,...».
## Leggibile a occhio e corto; perché: condividere un mazzo senza file.

const PREFIX := "MV1"
## Curva a cui tende «Completa» (costo 0..6+, somma 40).
const TARGET_CURVE := [2, 6, 8, 8, 7, 5, 4]


static func encode(deck: Dictionary) -> String:
	var counts := {}
	for id in deck.get("cards", []):
		counts[id] = int(counts.get(id, 0)) + 1
	var ids: Array = counts.keys()
	ids.sort()
	var parts := []
	for id in ids:
		parts.append("%sx%d" % [String(id).get_slice("-", 1), counts[id]])
	var l := String(deck.get("leader", ""))
	return "%s:%s:%s:%s" % [PREFIX, l.get_slice("-", 0), l.get_slice("-", 1), ",".join(parts)]


## Ritorna {"deck": {...}} oppure {"error": "..."}.
static func decode(code: String) -> Dictionary:
	MVCards.load_all()
	var p := code.strip_edges().split(":")
	if p.size() != 4 or p[0] != PREFIX:
		return {"error": "This is not a Multiverse deck code."}
	var leader := "%s-%s" % [p[1], p[2]]
	if not MVCards.leaders.has(leader):
		return {"error": "Unknown Champion in the code."}
	var cards := []
	for part in String(p[3]).split(",", false):
		var q := part.split("x")
		var id := "%s-%s" % [p[1], q[0]]
		if q.size() != 2 or not MVCards.cards.has(id) or not q[1].is_valid_int():
			return {"error": "Unknown card in the code: %s" % part}
		for i in clampi(int(q[1]), 0, MVEconomy.DECK_LIMIT):
			cards.append(id)
	return {"deck": {"name": "", "leader": leader, "cards": cards}}


## Riempie il mazzo fino a 40 con carte possedute, prima dell'archetipo del Champion,
## seguendo la curva TARGET_CURVE e preferendo le rarità più alte.
static func complete(deck: Dictionary) -> int:
	var cards: Array = deck["cards"]
	var arch := String(MVCards.leader(String(deck["leader"])).get("arch", ""))
	var counts := [0, 0, 0, 0, 0, 0, 0]
	for id in cards:
		counts[mini(6, int(MVCards.card(id)["cost"]))] += 1
	var pool: Array = MVCards.cards.keys()
	pool.sort_custom(func(a, b):
		var ca: Dictionary = MVCards.cards[a]
		var cb: Dictionary = MVCards.cards[b]
		var ka := (1 if MVCards.in_arch(ca, arch) else 0) * 10 + MVEconomy.RARITIES.find(String(ca.get("rarity", "C")))
		var kb := (1 if MVCards.in_arch(cb, arch) else 0) * 10 + MVEconomy.RARITIES.find(String(cb.get("rarity", "C")))
		return ka > kb if ka != kb else String(a) < String(b))
	var added := 0
	for pass_i in 2:     # 1° giro: rispetta la curva; 2° giro: riempie quel che manca
		for id in pool:
			if cards.size() >= MVGame.DECK_MAX:
				return added
			var c: Dictionary = MVCards.cards[id]
			if pass_i == 0 and not MVCards.in_arch(c, arch):
				continue
			var b := mini(6, int(c["cost"]))
			while cards.count(id) < mini(MVEconomy.DECK_LIMIT, MVEconomy.owned(id)) and cards.size() < MVGame.DECK_MAX \
					and (pass_i == 1 or counts[b] < TARGET_CURVE[b]):
				cards.append(id)
				counts[b] += 1
				added += 1
	return added
