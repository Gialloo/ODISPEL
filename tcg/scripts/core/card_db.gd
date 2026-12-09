class_name CardDB
extends RefCounted
## Unica fonte dei dati delle carte: carica i JSON in data/ una volta sola.
## Card ID = identità della carta; Printing ID = versione (Standard, Variant, Alternative Art).

const CARDS_FILE := "res://data/cards/set01.json"
const LEADERS_FILE := "res://data/leaders/leaders.json"
const EXPANSION_FILE := "res://data/expansions/set01.json"
const STARTERS_FILE := "res://data/decks/starters.json"
const REWARDS_FILE := "res://data/rewards/rewards.json"

const RARITIES := ["C", "U", "R", "E", "L"]
const RARITY_NAMES := {"C": "Common", "U": "Uncommon", "R": "Rare", "E": "Epic", "L": "Legendary"}
const RARITY_COLORS := {"C": Color(0.72, 0.74, 0.78), "U": Color(0.35, 0.85, 0.55), "R": Color(0.3, 0.6, 1.0), "E": Color(0.72, 0.4, 1.0), "L": Color(1.0, 0.75, 0.2)}
const RARITY_SYMBOLS := {"C": "●", "U": "◆", "R": "★", "E": "✦", "L": "♛"}
const IDENTITIES := ["assalto", "guardia", "inganno", "neutrale"]
const IDENTITY_NAMES := {"assalto": "Assalto", "guardia": "Guardia", "inganno": "Inganno", "neutrale": "Neutrale"}
const IDENTITY_COLORS := {"assalto": Color(0.9, 0.3, 0.25), "guardia": Color(0.25, 0.6, 0.95), "inganno": Color(0.65, 0.35, 0.9), "neutrale": Color(0.45, 0.7, 0.72)}
const TYPE_NAMES := {"character": "Personaggio", "equipment": "Equipaggiamento", "tactic": "Tattica"}
const VARIANT_TYPES := ["standard", "variant", "alt_art"]

static var _loaded := false
static var cards := {}          # card_id -> Dictionary
static var card_order: Array = []
static var leaders := {}        # leader_id -> Dictionary
static var leader_order: Array = []
static var printings := {}      # printing_id -> {printing_id, card_id, variant, label, expansion, rarity}
static var expansion := {}
static var starters: Array = []
static var rewards := {}


static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var cd: Dictionary = _read_json(CARDS_FILE)
	for c in cd.get("cards", []):
		var card: Dictionary = c
		if not card.has("keywords"):
			card["keywords"] = []
		cards[card["id"]] = card
		card_order.append(card["id"])
	var ld: Dictionary = _read_json(LEADERS_FILE)
	for l in ld.get("leaders", []):
		leaders[l["id"]] = l
		leader_order.append(l["id"])
	expansion = _read_json(EXPANSION_FILE)
	starters = _read_json(STARTERS_FILE).get("decks", [])
	rewards = _read_json(REWARDS_FILE)
	_build_printings()


static func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("CardDB: file mancante " + path)
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_error("CardDB: JSON non valido " + path)
		return {}
	return data


static func _build_printings() -> void:
	var labels: Dictionary = expansion.get("variant_labels", {})
	var exp_id: String = expansion.get("id", "S01")
	for id in card_order:
		var c: Dictionary = cards[id]
		var r: String = c["rarity"]
		_add_printing(id, id, "standard", labels.get("standard", "Standard"), exp_id, r)
		var vlabel: String = labels.get("variant_high", "Special Variant") if r in ["E", "L"] else labels.get("variant", "Variant Foil")
		_add_printing(id + "-V", id, "variant", vlabel, exp_id, r)
		if c.get("alt_art", true):   # ogni carta del Set 01 ha anche un'Alternative Art
			var alabel: String = labels.get("alt_art_legendary", "Legendary Alternative Art") if r == "L" else labels.get("alt_art", "Alternative Art")
			_add_printing(id + "-A", id, "alt_art", alabel, exp_id, r)


static func _add_printing(pid: String, cid: String, variant: String, label: String, exp_id: String, rarity: String) -> void:
	printings[pid] = {"printing_id": pid, "card_id": cid, "variant": variant, "label": label, "expansion": exp_id, "rarity": rarity}


static func card(id: String) -> Dictionary:
	load_all()
	return cards.get(id, {})


static func leader(id: String) -> Dictionary:
	load_all()
	return leaders.get(id, {})


static func printing(pid: String) -> Dictionary:
	load_all()
	return printings.get(pid, {})


static func card_of_printing(pid: String) -> String:
	var p := printing(pid)
	return p.get("card_id", pid)


static func printings_of(card_id: String) -> Array:
	load_all()
	var out: Array = []
	for suffix in ["", "-V", "-A"]:
		if printings.has(card_id + suffix):
			out.append(card_id + suffix)
	return out


static func starter(id: String) -> Dictionary:
	load_all()
	for d in starters:
		if d["id"] == id:
			return d
	return {}


static func legal_for_leader(card_id: String, leader_id: String) -> bool:
	var c := card(card_id)
	var l := leader(leader_id)
	if c.is_empty() or l.is_empty():
		return false
	return c["identity"] == "neutrale" or c["identity"] == l["identity"]


# ---------------------------------------------------------------- testo carte

static func describe(c: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in c.get("keywords", []):
		if k == "scatto":
			parts.append("Scatto (può attaccare nel turno in cui entra).")
	if c.get("type", "") == "equipment":
		var st: Dictionary = c.get("static", {})
		var s := ""
		if st.get("atk", 0) != 0:
			s += "%+d ATK " % st["atk"]
		if st.get("def", 0) != 0:
			s += "%+d DEF" % st["def"]
		parts.append("Il Personaggio equipaggiato ottiene " + s.strip_edges() + ".")
		if c.get("leader_ok", false):
			parts.append("Può equipaggiare il Leader.")
	if c.get("type", "") == "tactic":
		var pre := "Reazione: " if c.get("speed", "main") == "reaction" else ""
		parts.append(pre + describe_ops(c.get("ops", []), c.get("target", null)))
	var trig: Dictionary = c.get("triggers", {})
	var names := {"on_play": "Evocazione", "on_attack": "Quando attacca", "on_intercept": "Quando intercetta", "on_eliminated": "Quando viene eliminato", "on_eliminate_enemy": "Quando elimina un Personaggio attaccando"}
	for t in ["on_play", "on_attack", "on_intercept", "on_eliminate_enemy", "on_eliminated"]:
		if trig.has(t):
			var who := "il Personaggio equipaggiato" if c.get("type", "") == "equipment" else ""
			var label: String = names[t]
			if who != "" and t != "on_play":
				label = label.replace("Quando ", "Quando " + who + " ")
			parts.append(label + ": " + describe_ops(trig[t].get("ops", []), trig[t].get("target", null)))
	return " ".join(parts)


static func target_text(spec) -> String:
	var d := normalize_target(spec)
	var base := {"ally_character": "un tuo Personaggio", "enemy_character": "un Personaggio avversario", "ally_combatant": "un tuo combattente",
		"enemy_combatant": "un combattente avversario", "other_ally_combatant": "un altro tuo combattente", "any_character": "un Personaggio"}
	var s: String = base.get(d.get("who", ""), "un bersaglio")
	if d.has("max_def"):
		s += " con DEF %d o meno" % d["max_def"]
	if d.has("max_cost"):
		s += " di costo %d o meno" % d["max_cost"]
	return s


static func normalize_target(spec) -> Dictionary:
	if spec == null:
		return {}
	if typeof(spec) == TYPE_STRING:
		return {"who": spec}
	return spec


static func describe_ops(ops: Array, target_spec) -> String:
	var out: PackedStringArray = []
	for o in ops:
		out.append(_op_text(o, target_spec))
	var s := "; ".join(out)
	if s.length() > 0:
		s = s[0].to_upper() + s.substr(1)
	return s + "."


static func _sel_text(sel: String, target_spec) -> String:
	match sel:
		"target":
			return target_text(target_spec)
		"self":
			return "questo Personaggio"
		"equipped":
			return "il Personaggio equipaggiato"
		"my_fighter":
			return "il tuo combattente"
		"foe_fighter":
			return "il combattente avversario"
		"own_leader":
			return "il tuo Leader"
		"all_allies":
			return "tutti i tuoi Personaggi"
		"all_enemies":
			return "tutti i Personaggi avversari"
	return sel


static func _until_text(u: String) -> String:
	match u:
		"combat":
			return " in questo combattimento"
		"turn":
			return " fino alla fine del turno"
		"next_turn":
			return " fino al tuo prossimo turno"
	return ""


static func _op_text(o: Dictionary, target_spec) -> String:
	var sel := _sel_text(o.get("to", "target"), target_spec)
	match o.get("op", ""):
		"buff":
			var bits: PackedStringArray = []
			if o.get("atk", 0) != 0:
				bits.append("%+d ATK" % o["atk"])
			if o.get("def", 0) != 0:
				bits.append("%+d DEF" % o["def"])
			var verb := "ottengono" if o.get("to", "") in ["all_allies", "all_enemies"] else "ottiene"
			return "%s %s %s%s" % [sel, verb, " e ".join(bits), _until_text(o.get("until", "turn"))]
		"draw":
			var n: int = o.get("n", 1)
			return "pesca %d carta" % n if n == 1 else "pesca %d carte" % n
		"energy":
			return "recupera %d Energia" % o.get("n", 1)
		"exhaust":
			return "esaurisci " + sel
		"ready":
			return "prepara " + sel
		"destroy":
			return "elimina " + sel
		"bounce":
			return "riporta " + sel + " nella mano del proprietario"
		"scry":
			return "guarda la prima carta del tuo mazzo: lasciala in cima o mettila in fondo"
		"cancel_attack":
			return "l'attacco termina senza effetto"
		"discard_random":
			return "l'avversario scarta una carta a caso"
		"next_attack":
			return "il prossimo attacco di un tuo combattente ottiene +%d ATK" % o.get("atk", 0)
	return o.get("op", "?")
