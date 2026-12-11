class_name MVStory
extends RefCounted
## Storia e personalità dei Leader: BOZZA DEMO (data/multiverse/story_demo.json), da sostituire con i testi
## dell'autore. Il gioco legge solo questo file: per cambiare i testi basta riscriverlo.

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open("res://data/multiverse/story_demo.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			_data = d if d is Dictionary else {}
	return _data


static func loc(d) -> String:
	if d is Dictionary:
		return String(d.get("it" if MVCards.italian() else "en", d.get("en", "")))
	return String(d)


static func leader(id: String) -> Dictionary:
	return data().get("leaders", {}).get(id, {})


## Battuta del Leader per un momento ("intro", "seal_lost", "win", "lose", "vs_<id>"); "" se non c'è.
static func line(id: String, key: String) -> String:
	return loc(leader(id).get("lines", {}).get(key, ""))


## La voce resta in inglese (doppiaggio originale), il sottotitolo segue la lingua dell'interfaccia.
static func line_en(id: String, key: String) -> String:
	return String(leader(id).get("lines", {}).get(key, {}).get("en", ""))
