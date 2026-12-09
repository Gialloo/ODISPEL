class_name Collection
extends RefCounted
## Conti della collezione: carte possedute, mancanti, versioni speciali, completamento.

## owned: {printing_id: count}
static func count_card(owned: Dictionary, card_id: String) -> int:
	var n := 0
	for pid in CardDB.printings_of(card_id):
		n += int(owned.get(pid, 0))
	return n


static func summary(owned: Dictionary) -> Dictionary:
	CardDB.load_all()
	var have := 0
	var specials := 0
	var specials_total := 0
	var legendary := 0
	var variants := 0
	var alts := 0
	var total_cards := 0
	for id in CardDB.card_order:
		if count_card(owned, id) > 0:
			have += 1
	for pid in CardDB.printings:
		var pr: Dictionary = CardDB.printings[pid]
		var n := int(owned.get(pid, 0))
		total_cards += n
		if pr["variant"] != "standard":
			specials_total += 1
			if n > 0:
				specials += 1
				if pr["variant"] == "variant":
					variants += 1
				else:
					alts += 1
		if pr["rarity"] == "L" and n > 0:
			legendary += n
	var size := CardDB.card_order.size()
	return {"owned_unique": have, "missing": size - have, "set_size": size, "completion": 100.0 * have / maxf(1.0, size),
		"specials_owned": specials, "specials_total": specials_total, "variants": variants, "alt_arts": alts,
		"legendary": legendary, "total_cards": total_cards}
