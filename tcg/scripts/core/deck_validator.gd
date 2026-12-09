class_name DeckValidator
extends RefCounted
## Regole di costruzione: 40 carte esatte, massimo 3 copie per Card ID (qualsiasi versione),
## solo carte dell'identità del Leader o neutrali, Leader valido, carte possedute.


## deck: {leader, cards: {printing_id: count}}. owned: {printing_id: count} oppure null per non controllare.
static func validate(deck: Dictionary, owned = null) -> Array:
	CardDB.load_all()
	var errors: Array = []
	var leader_id := String(deck.get("leader", ""))
	if CardDB.leader(leader_id).is_empty():
		errors.append("Leader non valido")
	var per_card := {}
	var total := 0
	var cards: Dictionary = deck.get("cards", {})
	for pid in cards:
		var n := int(cards[pid])
		if n <= 0:
			continue
		var pr := CardDB.printing(pid)
		if pr.is_empty():
			errors.append("Versione sconosciuta: %s" % pid)
			continue
		var cid: String = pr["card_id"]
		total += n
		per_card[cid] = int(per_card.get(cid, 0)) + n
		if not leader_id.is_empty() and not CardDB.leader(leader_id).is_empty() and not CardDB.legal_for_leader(cid, leader_id):
			errors.append("%s non è utilizzabile con questo Leader" % CardDB.card(cid)["name"])
		if owned != null and int(owned.get(pid, 0)) < n:
			errors.append("Copie non possedute: %s" % CardDB.card(cid)["name"])
	for cid in per_card:
		if per_card[cid] > GameState.MAX_COPIES:
			errors.append("Più di %d copie di %s" % [GameState.MAX_COPIES, CardDB.card(cid)["name"]])
	if total != GameState.DECK_SIZE:
		errors.append("Il mazzo ha %d carte (servono %d)" % [total, GameState.DECK_SIZE])
	return errors


## Espande {printing: count} in una lista di Printing ID per il motore.
static func to_list(deck: Dictionary) -> Array:
	var out: Array = []
	var cards: Dictionary = deck.get("cards", {})
	for pid in cards:
		for i in int(cards[pid]):
			out.append(pid)
	return out


## Mazzo iniziale come {leader, cards: {printing: count}} con versioni Standard.
static func starter_deck(starter_id: String) -> Dictionary:
	var st := CardDB.starter(starter_id)
	return {"id": starter_id, "name": st.get("name", starter_id), "leader": st.get("leader", ""), "cards": st.get("cards", {}).duplicate()}
