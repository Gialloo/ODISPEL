class_name BoosterGenerator
extends RefCounted
## Genera i pacchetti rispettando carte e rarità realmente presenti nell'espansione.
## Rarità per slot e versione cosmetica (Standard / Variant / Alternative Art) sono estratte
## separatamente, con le probabilità di data/expansions/set01.json.

static var _pool := {}   # rarità -> Array di card_id


static func _build_pool() -> void:
	if not _pool.is_empty():
		return
	CardDB.load_all()
	for r in CardDB.RARITIES:
		_pool[r] = []
	for id in CardDB.card_order:
		_pool[CardDB.cards[id]["rarity"]].append(id)


static func _weighted(rates: Dictionary, rng: RandomNumberGenerator, allowed: Array = []) -> String:
	var total := 0.0
	for k in rates:
		if allowed.is_empty() or k in allowed:
			total += float(rates[k])
	var x := rng.randf() * total
	for k in rates:
		if not allowed.is_empty() and not (k in allowed):
			continue
		x -= float(rates[k])
		if x < 0.0:
			return k
	for k in rates:
		if allowed.is_empty() or k in allowed:
			return k
	return ""


## Restituisce un Array di {printing_id, card_id, rarity, variant}.
static func open_pack(rng: RandomNumberGenerator) -> Array:
	_build_pool()
	var pack: Dictionary = CardDB.expansion.get("pack", {})
	var vrates: Dictionary = CardDB.expansion.get("variant_rates", {"standard": 94, "variant": 5, "alt_art": 1})
	var out: Array = []
	for slot in pack.get("slots", []):
		var rates: Dictionary = slot["rates"]
		var present: Array = []
		for r in rates:
			if not _pool.get(r, []).is_empty():
				present.append(r)
		for i in int(slot["count"]):
			var r := _weighted(rates, rng, present)
			var cands: Array = _pool[r]
			var variant := _weighted(vrates, rng)
			var with_variant: Array = cands.filter(func(id): return CardDB.printings.has(id + _suffix(variant)))
			if with_variant.is_empty():
				variant = "variant" if variant == "alt_art" else "standard"
				with_variant = cands.filter(func(id): return CardDB.printings.has(id + _suffix(variant)))
			if with_variant.is_empty():
				variant = "standard"
				with_variant = cands
			var cid: String = with_variant[rng.randi_range(0, with_variant.size() - 1)]
			out.append({"printing_id": cid + _suffix(variant), "card_id": cid, "rarity": r, "variant": variant})
	return out


static func _suffix(variant: String) -> String:
	match variant:
		"variant":
			return "-V"
		"alt_art":
			return "-A"
	return ""


static func price() -> int:
	CardDB.load_all()
	return int(CardDB.expansion.get("pack", {}).get("price", 500))
