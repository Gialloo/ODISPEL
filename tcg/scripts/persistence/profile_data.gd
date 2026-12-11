class_name ProfileData
extends RefCounted
## Salvataggio locale (offline): crediti, collezione, versioni speciali, mazzi, statistiche,
## impostazioni, tutorial, bonus riscossi. JSON in user://, con copia di riserva.

const VERSION := 1

var path := "user://profile.json"
var data := {}


func _init(file_path: String = "user://profile.json") -> void:
	path = file_path


func defaults() -> Dictionary:
	CardDB.load_all()
	var coll := {}
	var decks: Array = []
	for st in CardDB.starters:
		var d := DeckValidator.starter_deck(st["id"])
		for pid in d["cards"]:
			coll[pid] = int(coll.get(pid, 0)) + int(d["cards"][pid])
		decks.append(d)
	var seen := {}
	for pid in coll:
		seen[pid] = true
	return {
		"version": VERSION,
		"credits": Rewards.starting_credits(),
		"collection": coll,
		"seen": seen,
		"viewed": seen.duplicate(),
		"decks": decks,
		"stats": {"played": 0, "wins": 0, "losses": 0, "draws": 0, "abandoned": 0, "packs_opened": 0, "credits_earned": 0, "per_leader": {}},
		"first_wins": {},
		"match_in_progress": false,
		"tutorial": {"done": false, "pages_seen": 0},
		"settings": {"master_volume": 0.8, "sfx_volume": 0.8, "music_volume": 0.6, "audio": true, "anim_speed": 1.0, "fast_mode": false, "default_difficulty": "normal", "resolution": "1280x720", "fullscreen": false, "fps": "auto"},
	}


func load_or_create() -> void:
	var d := _read(path)
	if d.is_empty():
		d = _read(path + ".bak")
	if d.is_empty():
		data = defaults()
		save()
		return
	var base := defaults()
	for k in base:
		if not d.has(k):
			d[k] = base[k]
	for k in base["settings"]:
		if not d["settings"].has(k):
			d["settings"][k] = base["settings"][k]
	data = d
	# partita lasciata a metà (chiusura o riavvio): nessuna ricompensa, conta come abbandonata
	if data.get("match_in_progress", false):
		data["match_in_progress"] = false
		data["stats"]["abandoned"] = int(data["stats"].get("abandoned", 0)) + 1
		save()


func _read(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var v = JSON.parse_string(f.get_as_text())
	return v if typeof(v) == TYPE_DICTIONARY else {}


func save() -> bool:
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bak"))
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK


# ------------------------------------------------------------------ crediti e collezione

func credits() -> int:
	return int(data.get("credits", 0))


func spend(n: int) -> bool:
	if credits() < n:
		return false
	data["credits"] = credits() - n
	return true


func earn(n: int) -> void:
	data["credits"] = credits() + n
	data["stats"]["credits_earned"] = int(data["stats"].get("credits_earned", 0)) + n


func owned() -> Dictionary:
	return data["collection"]


## Aggiunge le carte; restituisce per ciascuna se è NEW (versione mai vista).
func add_cards(printing_ids: Array) -> Array:
	var news: Array = []
	for pid in printing_ids:
		var is_new: bool = not data["seen"].has(pid)
		data["collection"][pid] = int(data["collection"].get(pid, 0)) + 1
		data["seen"][pid] = true
		news.append(is_new)
	return news


## Acquisto e apertura: restituisce le carte, o vuoto se i crediti non bastano.
func buy_pack(rng: RandomNumberGenerator) -> Array:
	if not spend(BoosterGenerator.price()):
		return []
	var cards := BoosterGenerator.open_pack(rng)
	var pids: Array = []
	for c in cards:
		pids.append(c["printing_id"])
	var news := add_cards(pids)
	for i in cards.size():
		cards[i]["new"] = news[i]
	data["stats"]["packs_opened"] = int(data["stats"].get("packs_opened", 0)) + 1
	save()
	return cards


# ------------------------------------------------------------------ partite

func begin_match() -> void:
	data["match_in_progress"] = true
	save()


## Ricompense solo per partite concluse regolarmente. result: win/loss/draw.
func finish_match(result: String, difficulty: String, leader_id: String) -> Dictionary:
	data["match_in_progress"] = false
	var st: Dictionary = data["stats"]
	st["played"] = int(st["played"]) + 1
	var key: String = {"win": "wins", "loss": "losses", "draw": "draws"}[result]
	st[key] = int(st[key]) + 1
	var pl: Dictionary = st["per_leader"].get(leader_id, {"played": 0, "wins": 0})
	pl["played"] = int(pl["played"]) + 1
	if result == "win":
		pl["wins"] = int(pl["wins"]) + 1
	st["per_leader"][leader_id] = pl
	var base := Rewards.for_result(result, difficulty)
	var bonus := 0
	if result == "win" and not data["first_wins"].get(difficulty, false):
		bonus = Rewards.first_win_bonus(difficulty)
		data["first_wins"][difficulty] = true
	earn(base + bonus)
	save()
	return {"credits": base, "bonus": bonus, "balance": credits()}


## Abbandono volontario: nessun credito.
func abandon_match(leader_id: String) -> void:
	data["match_in_progress"] = false
	data["stats"]["abandoned"] = int(data["stats"].get("abandoned", 0)) + 1
	var pl: Dictionary = data["stats"]["per_leader"].get(leader_id, {"played": 0, "wins": 0})
	data["stats"]["per_leader"][leader_id] = pl
	save()


# ------------------------------------------------------------------ mazzi

func decks() -> Array:
	return data["decks"]


func save_deck(deck: Dictionary) -> Array:
	var errs := DeckValidator.validate(deck, owned())
	if not errs.is_empty():
		return errs
	var list: Array = data["decks"]
	for i in list.size():
		if list[i].get("id", "") == deck.get("id", ""):
			list[i] = deck
			save()
			return []
	list.append(deck)
	save()
	return []


func delete_deck(id: String) -> void:
	data["decks"] = data["decks"].filter(func(d): return d.get("id", "") != id)
	save()
