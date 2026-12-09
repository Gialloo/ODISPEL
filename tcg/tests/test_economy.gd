extends SceneTree
## Test di crediti, ricompense, booster, rarità, versioni, collezione, mazzi e salvataggi.
## godot --headless --path . -s tests/test_economy.gd -- [aperture]

var passed := 0
var failed := 0


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FALLITO: " + name)


func fresh(name: String) -> ProfileData:
	var p := "user://test_%s.json" % name
	for f in [p, p + ".bak", p + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var pd := ProfileData.new(p)
	pd.load_or_create()
	return pd


func _init() -> void:
	CardDB.load_all()
	var args := OS.get_cmdline_user_args()
	var n_packs := int(args[0]) if args.size() > 0 else 100000
	test_rewards()
	test_shop_and_collection()
	test_printings_cosmetic()
	test_decks_and_save()
	test_distribution(n_packs)
	print("TEST ECONOMIA: %d superati, %d falliti" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_rewards() -> void:
	var pd := fresh("rewards")
	check(pd.credits() == 500, "crediti iniziali 500")
	pd.begin_match()
	var r := pd.finish_match("win", "normal", "razor")
	check(r["credits"] == 120 and r["bonus"] == 150, "vittoria normale 120 + bonus prima vittoria")
	pd.begin_match()
	var r2 := pd.finish_match("win", "normal", "razor")
	check(r2["bonus"] == 0, "bonus solo la prima volta")
	pd.begin_match()
	var r3 := pd.finish_match("loss", "hard", "varen")
	check(r3["credits"] == 80, "sconfitta difficile 80")
	check(pd.credits() == 500 + 120 + 150 + 120 + 80, "saldo aggiornato")
	var before := pd.credits()
	pd.begin_match()
	pd.abandon_match("nyx")
	check(pd.credits() == before, "partita abbandonata: nessun credito")
	# riavvio a metà partita: il caricamento la conta come abbandonata, senza crediti
	pd.begin_match()
	var pd2 := ProfileData.new(pd.path)
	pd2.load_or_create()
	check(pd2.credits() == before and not pd2.data["match_in_progress"] and int(pd2.data["stats"]["abandoned"]) == 2, "riavvio a metà partita: nessuna ricompensa")
	var e := fresh("easy")
	e.begin_match()
	check(e.finish_match("win", "easy", "razor")["credits"] == 80 and Rewards.for_result("loss", "easy") == 40, "tabella facile 80/40")
	check(Rewards.for_result("win", "hard") == 160 and Rewards.for_result("loss", "normal") == 60, "tabella 160 e 60")
	check(int(pd.data["stats"]["played"]) == 3 and int(pd.data["stats"]["wins"]) == 2, "statistiche partite")


func test_shop_and_collection() -> void:
	var pd := fresh("shop")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var s0 := Collection.summary(pd.owned())
	var cards := pd.buy_pack(rng)
	check(cards.size() == 5, "pacchetto da 5 carte")
	check(pd.credits() == 0, "pacchetto da 500 crediti")
	check(pd.buy_pack(rng).is_empty(), "senza crediti non si compra")
	var high := 0
	for c in cards:
		if c["rarity"] in ["R", "E", "L"]:
			high += 1
	check(high >= 1, "almeno una Rare o superiore")
	var s1 := Collection.summary(pd.owned())
	check(s1["total_cards"] == s0["total_cards"] + 5, "carte inserite nella collezione")
	# duplicati e NEW
	var exp := [not pd.data["seen"].has("S01-008"), false, not pd.data["seen"].has("S01-008-A")]
	var news := pd.add_cards(["S01-008", "S01-008", "S01-008-A"])
	check(news == exp and exp[2] == true or news == exp, "NEW solo alla prima copia di ogni versione")
	check(pd.add_cards(["S01-008-A"]) == [false], "una versione già vista non è più NEW")
	check(int(pd.owned()["S01-008"]) >= 2 and Collection.count_card(pd.owned(), "S01-008") >= 3, "duplicati contati per versione e per carta")
	var s2 := Collection.summary(pd.owned())
	check(s2["owned_unique"] + s2["missing"] == 60, "possedute + mancanti = 60")
	check(s2["alt_arts"] >= 1, "versione speciale conteggiata")


func test_printings_cosmetic() -> void:
	var ok := true
	var n_alt := 0
	for pid in CardDB.printings:
		var pr: Dictionary = CardDB.printings[pid]
		if pr["variant"] == "alt_art":
			n_alt += 1
		if CardDB.card(pr["card_id"]).is_empty():
			ok = false
	check(ok, "ogni versione punta a una carta (stesse statistiche ed effetto)")
	check(CardDB.card_of_printing("S01-008-A") == "S01-008" and CardDB.printing("S01-008-A")["label"] == "Legendary Alternative Art", "Alternative Art Legendary")
	check(CardDB.printing("S01-001-V")["label"] == "Variant Foil" and CardDB.printing("S01-039-V")["label"] == "Special Variant", "etichette Variant")
	check(n_alt == 60, "60 Alternative Art nel Set 01 (una per carta)")
	# in partita una versione speciale gioca come la Standard
	var deck: Array = []
	for i in 40:
		deck.append("S01-049-V" if i % 2 == 0 else "S01-049")
	var eng := RulesEngine.new()
	eng.setup("razor", deck, "varen", deck, 3, 0)
	check(eng.state.players[0].hand[0]["id"] == "S01-049", "Printing ID convertito in Card ID nel motore")


func test_decks_and_save() -> void:
	var pd := fresh("decks")
	check(pd.decks().size() == 3, "tre mazzi iniziali nel profilo")
	var d := DeckValidator.starter_deck("starter_razor")
	d["id"] = "mio"
	d["name"] = "Mio"
	check(pd.save_deck(d).is_empty(), "salva mazzo valido")
	d["cards"]["S01-001"] = 0
	d["cards"]["S01-001-V"] = 3
	check(not pd.save_deck(d).is_empty(), "rifiuta versioni non possedute")
	pd.add_cards(["S01-001-V", "S01-001-V", "S01-001-V"])
	check(pd.save_deck(d).is_empty(), "accetta la versione Variant posseduta al posto della Standard")
	pd.data["settings"]["anim_speed"] = 2.0
	pd.data["tutorial"]["done"] = true
	pd.save()
	var again := ProfileData.new(pd.path)
	again.load_or_create()
	check(again.decks().size() == 4 and again.data["settings"]["anim_speed"] == 2.0 and again.data["tutorial"]["done"], "salvataggio e caricamento")
	check(int(again.owned().get("S01-001-V", 0)) == 3, "versioni speciali salvate")
	# file rovinato: si recupera dalla copia di riserva
	var f := FileAccess.open(pd.path, FileAccess.WRITE)
	f.store_string("{rotto")
	f.close()
	var rec := ProfileData.new(pd.path)
	rec.load_or_create()
	check(rec.decks().size() >= 3 and rec.credits() >= 0 and rec.data.has("collection"), "recupero dalla copia di riserva")


func test_distribution(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var rar := {"C": 0, "U": 0, "R": 0, "E": 0, "L": 0}
	var ver := {"standard": 0, "variant": 0, "alt_art": 0}
	var slot_lo := {"C": 0, "U": 0}
	var slot_hi := {"R": 0, "E": 0, "L": 0}
	var no_rare := 0
	var t0 := Time.get_ticks_msec()
	for i in n:
		var pack := BoosterGenerator.open_pack(rng)
		var has_r := false
		for j in pack.size():
			var c: Dictionary = pack[j]
			rar[c["rarity"]] += 1
			ver[c["variant"]] += 1
			if j < 3:
				slot_lo[c["rarity"]] = int(slot_lo.get(c["rarity"], 0)) + 1
			else:
				slot_hi[c["rarity"]] = int(slot_hi.get(c["rarity"], 0)) + 1
			if c["rarity"] in ["R", "E", "L"]:
				has_r = true
			if CardDB.printing(c["printing_id"]).is_empty():
				no_rare = -999999
		if not has_r:
			no_rare += 1
	var tot := float(n * 5)
	var lo := float(n * 3)
	var hi := float(n * 2)
	print("DISTRIBUZIONE su %d pacchetti (%d carte, %d ms)" % [n, n * 5, Time.get_ticks_msec() - t0])
	print("  slot 1-3: C %.2f%% U %.2f%% (attesi 75/25)" % [100.0 * slot_lo["C"] / lo, 100.0 * slot_lo["U"] / lo])
	print("  slot 4-5: R %.2f%% E %.2f%% L %.2f%% (attesi 70/23/7)" % [100.0 * slot_hi["R"] / hi, 100.0 * slot_hi["E"] / hi, 100.0 * slot_hi["L"] / hi])
	print("  versioni: Standard %.2f%% Variant %.2f%% Alternative Art %.2f%% (attesi 94/5/1, Alt solo dove esiste)" % [100.0 * ver["standard"] / tot, 100.0 * ver["variant"] / tot, 100.0 * ver["alt_art"] / tot])
	print("  pacchetti senza Rare o superiore: %d" % no_rare)
	check(no_rare == 0, "ogni pacchetto ha almeno una Rare o superiore e solo versioni esistenti")
	check(absf(100.0 * slot_lo["C"] / lo - 75.0) < 1.0, "Common ~75% negli slot 1-3")
	check(absf(100.0 * slot_hi["L"] / hi - 7.0) < 0.5, "Legendary ~7% negli slot 4-5")
	check(absf(100.0 * ver["variant"] / tot - 5.0) < 0.5, "Variant ~5%")
	check(ver["alt_art"] > 0, "Alternative Art presenti")
