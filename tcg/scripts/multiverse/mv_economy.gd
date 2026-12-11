class_name MVEconomy
extends RefCounted
## Multiverse TCG: economia offline (decisioni dell'autore dell'11/12/2026, ART_BIBLE_MULTIVERSE.md §10).
## Tre valute: GOLD (progressione gratuita), GEMS (premium), SHARDS (crafting). Collezione con copie illimitate,
## limite di 3 copie per nome solo nel mazzo. Tutti i numeri qui sono PROVVISORI: il bilanciamento economico
## è ancora da fare (si cambia solo questo file).
## Lo stato sta nel salvataggio del profilo, in data["mv"], così un solo file tiene tutto.

const START_GOLD := 600          # basta per uno Structure Deck e un paio di Booster: si parte giocando subito
const START_GEMS := 40
## Closed Alpha (decisione dell'autore, 11/12/2026): niente carte regalate, ma molti crediti di prova,
## così i tester sbloccano la collezione comprando pacchetti e Structure Deck e provano tutta l'economia.
## Un solo accredito per profilo (chiave "alpha_grant"). Da spegnere (false) nella versione commerciale.
static var ALPHA := true
const ALPHA_GOLD := 50000         # circa 500 Booster standard
const ALPHA_GEMS := 10000         # circa 500 Booster premium, oppure Structure Deck e Pass premium
const ALPHA_SHARDS := 5000        # per provare il crafting fin da subito
const BOOSTER_GOLD := 100        # Booster Standard (8 carte) con GOLD
const BOOSTER_GEMS := 20         # Booster Premium con GEMS: stesso valore competitivo, più varianti e presentazione
const STRUCTURE_GOLD := 400      # prima copia di ogni Structure Deck: GOLD (decisione «vale la più recente»)
const STRUCTURE_GEMS := 120      # seconda e terza copia: GEMS (le GEMS si comprano con denaro reale: non in questa build)
const STRUCTURE_MAX := 3
const DECK_LIMIT := 3            # copie per nome nel mazzo (MVGame.MAX_COPIES)

const RARITIES := ["C", "UC", "R", "SR", "SSR", "UR", "MR"]
const RARITY_NAME := {"C": "Common", "UC": "Uncommon", "R": "Rare", "SR": "Super Rare", "SSR": "Special Super Rare", "UR": "Ultra Rare", "MR": "Mythic Rare"}
const RARITY_COLOR := {"C": Color("AEB9C6"), "UC": Color("5FD49A"), "R": Color("4DA6FF"), "SR": Color("B07CFF"), "SSR": Color("FF7AC6"), "UR": Color("C6A15B"), "MR": Color("FF5A4E")}
## Crafting completo con costi per rarità; conversione delle copie in eccesso (facoltativa) a circa un quarto.
const CRAFT_COST := {"C": 40, "UC": 100, "R": 400, "SR": 800, "SSR": 1600, "UR": 3200, "MR": 3200}
const SHARD_VALUE := {"C": 10, "UC": 25, "R": 100, "SR": 200, "SSR": 400, "UR": 800, "MR": 800}

## Struttura del Booster (8 carte): 4 Common, 2 Uncommon, 1 Rare, 1 slot «Rare o superiore».
## Probabilità pubbliche dello slot 8, in percentuale.
const SLOTS := ["C", "C", "C", "C", "UC", "UC", "R", "R+"]
const TOP_SLOT_ODDS := {"R": 55.0, "SR": 27.0, "SSR": 11.0, "UR": 5.0, "MR": 2.0}
## Varianti premium: sostituiscono la carta standard (nessuna carta in più), stessa funzione, solo collezione.
const VARIANT_ODDS := {"standard": 4.0, "premium": 12.0}

## Linee degli Structure Deck (Starter, Thematic, Competitive) sui 9 mazzi di E0. Assegnazione provvisoria.
const LINE := {"A1": "Starter", "D1": "Starter", "X1": "Starter", "A2": "Thematic", "D2": "Thematic", "X2": "Thematic",
	"A3": "Competitive", "D3": "Competitive", "X3": "Competitive"}

## Ricompense di fine partita: GOLD sempre, poche GEMS alle vittorie (GEMS «in quantità limitate» col gioco).
const REWARD_GOLD := {"win": 60, "loss": 25, "draw": 35}
const REWARD_GEMS := {"win": 2, "loss": 0, "draw": 0}


static func state() -> Dictionary:
	var pd = UIKit.profile().pd
	if not pd.data.has("mv") or not (pd.data["mv"] is Dictionary):
		pd.data["mv"] = {}
	var s: Dictionary = pd.data["mv"]
	for k in ["gold", "gems", "shards"]:
		if not s.has(k):
			s[k] = {"gold": START_GOLD, "gems": START_GEMS, "shards": 0}[k]
	for k in ["coll", "variants", "structure", "decks", "seen"]:
		if not s.has(k):
			s[k] = [] if k == "decks" else {}
	if ALPHA and not s.has("alpha_grant"):
		s["alpha_grant"] = Time.get_datetime_string_from_system()
		s["gold"] = int(s["gold"]) + ALPHA_GOLD
		s["gems"] = int(s["gems"]) + ALPHA_GEMS
		s["shards"] = int(s["shards"]) + ALPHA_SHARDS
	return s


static func save() -> void:
	UIKit.profile().pd.save()


static func gold() -> int: return int(state()["gold"])
static func gems() -> int: return int(state()["gems"])
static func shards() -> int: return int(state()["shards"])


static func _pay(cur: String, n: int) -> bool:
	var s := state()
	if int(s[cur]) < n:
		return false
	s[cur] = int(s[cur]) - n
	return true


static func owned(id: String) -> int:
	return int(state()["coll"].get(id, 0))


static func variants(id: String) -> int:
	return int(state()["variants"].get(id, 0))


static func total_owned() -> int:
	var n := 0
	for v in state()["coll"].values():
		n += int(v)
	return n


static func distinct_owned() -> int:
	return state()["coll"].size()


## Aggiunge carte alla Collezione. Restituisce gli id visti per la prima volta.
static func add_cards(items: Array) -> Array:
	var s := state()
	var news: Array = []
	for it in items:
		var id: String = it["id"]
		s["coll"][id] = int(s["coll"].get(id, 0)) + 1
		if bool(it.get("variant", false)):
			s["variants"][id] = int(s["variants"].get(id, 0)) + 1
		if not s["seen"].has(id):
			s["seen"][id] = true
			news.append(id)
	return news


static func _pool(rarity: String) -> Array:
	MVCards.load_all()
	return MVCards.cards.values().filter(func(c): return String(c["rarity"]) == rarity)


static func _roll_top(rng: RandomNumberGenerator) -> String:
	var r := rng.randf() * 100.0
	var acc := 0.0
	for k in TOP_SLOT_ODDS:
		acc += TOP_SLOT_ODDS[k]
		if r < acc:
			return k
	return "R"


## Genera le 8 carte di un Booster ("standard" o "premium"). Non tocca la Collezione.
static func roll_booster(kind: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for slot in SLOTS:
		var rar: String = _roll_top(rng) if slot == "R+" else slot
		var pool := _pool(rar)
		var c: Dictionary = pool[rng.randi() % pool.size()]
		out.append({"id": c["id"], "rarity": rar, "variant": rng.randf() * 100.0 < float(VARIANT_ODDS.get(kind, 4.0))})
	return out


## Compra e apre un Booster. Restituisce {} se la valuta non basta.
static func buy_booster(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var ok := _pay("gems", BOOSTER_GEMS) if kind == "premium" else _pay("gold", BOOSTER_GOLD)
	if not ok:
		return {}
	var cards := roll_booster(kind, rng)
	var news := add_cards(cards)
	save()
	return {"cards": cards, "new": news}


static func structure_copies(deck_id: String) -> int:
	return int(state()["structure"].get(deck_id, 0))


## Prezzo della prossima copia: [valuta, importo], oppure [] se ha già 3 copie.
static func structure_price(deck_id: String) -> Array:
	var n := structure_copies(deck_id)
	if n >= STRUCTURE_MAX:
		return []
	return ["gold", STRUCTURE_GOLD] if n == 0 else ["gems", STRUCTURE_GEMS]


static func buy_structure(deck_id: String) -> bool:
	var p := structure_price(deck_id)
	if p.is_empty() or not _pay(p[0], p[1]):
		return false
	var d := MVCards.deck(deck_id)
	var items: Array = []
	for cid in d["cards"]:
		items.append({"id": cid})
	add_cards(items)
	state()["structure"][deck_id] = structure_copies(deck_id) + 1
	save()
	return true


## Copie oltre il limite del mazzo: si possono convertire in Shards (mai obbligatorio).
static func excess(id: String) -> int:
	return maxi(0, owned(id) - DECK_LIMIT)


static func convert_excess(id: String) -> int:
	var n := excess(id)
	if n == 0:
		return 0
	var s := state()
	s["coll"][id] = owned(id) - n
	s["variants"][id] = mini(variants(id), int(s["coll"][id]))   # le varianti restano finché ci sono copie
	var gain: int = n * int(SHARD_VALUE[String(MVCards.card(id)["rarity"])])
	s["shards"] = shards() + gain
	save()
	return gain


static func convert_all_excess() -> int:
	var gain := 0
	for id in state()["coll"].keys():
		gain += convert_excess(id)
	return gain


static func excess_value() -> int:
	var v := 0
	for id in state()["coll"].keys():
		v += excess(id) * int(SHARD_VALUE[String(MVCards.card(id)["rarity"])])
	return v


static func craft_cost(id: String) -> int:
	return int(CRAFT_COST[String(MVCards.card(id)["rarity"])])


static func craft(id: String) -> bool:
	if not _pay("shards", craft_cost(id)):
		return false
	add_cards([{"id": id}])
	save()
	return true


## Mazzi del giocatore: [{name, leader, cards}]. Validi con le regole del motore e con le copie possedute.
static func decks() -> Array:
	return state()["decks"]


static func check_owned(cards: Array) -> String:
	var need := {}
	for c in cards:
		need[c] = int(need.get(c, 0)) + 1
	for c in need:
		if owned(c) < int(need[c]):
			return TranslationServer.translate("Missing copies of %s") % MVCards.name(MVCards.card(c))
	return ""


static func save_deck(deck: Dictionary, index: int = -1) -> String:
	var err := MVGame.check_deck(deck["cards"])
	if err == "":
		err = check_owned(deck["cards"])
	if err != "":
		return err
	var list: Array = decks()
	if index >= 0 and index < list.size():
		list[index] = deck
	else:
		list.append(deck)
	save()
	return ""


static func delete_deck(index: int) -> void:
	var list: Array = decks()
	if index >= 0 and index < list.size():
		list.remove_at(index)
		save()


static func reward(result: String) -> Dictionary:
	var s := state()
	var g := int(REWARD_GOLD.get(result, 0))
	var m := int(REWARD_GEMS.get(result, 0))
	s["gold"] = gold() + g
	s["gems"] = gems() + m
	save()
	return {"gold": g, "gems": m}


## Riga delle tre valute, sempre con le stesse icone e gli stessi colori (regola: valute distinguibili a colpo d'occhio).
static func wallet_text() -> String:
	return "GOLD %d  ·  GEMS %d  ·  SHARDS %d" % [gold(), gems(), shards()]


const GOLD_COL := Color("C6A15B")
const GEMS_COL := Color("4DB8FF")
const SHARDS_COL := Color("B07CFF")


static func wallet_bar() -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	for it in [["GOLD", gold(), GOLD_COL], ["GEMS", gems(), GEMS_COL], ["SHARDS", shards(), SHARDS_COL]]:
		var l := UIKit.label("%s %d" % [it[0], it[1]], 20, it[2])
		hb.add_child(l)
	hb.name = "Wallet"
	return hb
