extends SceneTree
## Prova dell'economia Multiverse (GOLD, GEMS, SHARDS, Booster, Structure Deck, crafting, mazzi).
## Uso: godot --headless -s tools/mv_economy_test.gd   ->  stampa «MVECO OK» oppure gli errori.

var fails := 0


func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("MVECO FAIL ", what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var pd = UIKit.profile().pd
	var backup = pd.data.get("mv", null)
	MVEconomy.ALPHA = false   # i conti partono dai valori commerciali
	pd.data["mv"] = {}
	ok(MVEconomy.gold() == MVEconomy.START_GOLD and MVEconomy.gems() == MVEconomy.START_GEMS and MVEconomy.shards() == 0, "start")
	ok(MVEconomy.buy_structure("A1"), "structure 1")
	ok(MVEconomy.gold() == MVEconomy.START_GOLD - MVEconomy.STRUCTURE_GOLD and MVEconomy.total_owned() == 40, "structure gold")
	ok(MVEconomy.structure_price("A1") == ["gems", MVEconomy.STRUCTURE_GEMS], "2nd copy in gems")
	ok(not MVEconomy.buy_structure("A1"), "not enough gems")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var r := MVEconomy.buy_booster("standard", rng)
	ok(r.has("cards") and r["cards"].size() == 8, "booster 8")
	ok(MVEconomy.total_owned() == 48, "booster added")
	# probabilità dello slot 8 e struttura degli slot su 20000 buste
	var top := {}
	var var_n := 0
	for i in 20000:
		var cs := MVEconomy.roll_booster("standard", rng)
		for j in 7:
			ok(cs[j]["rarity"] == MVEconomy.SLOTS[j], "slot %d" % j) if cs[j]["rarity"] != MVEconomy.SLOTS[j] else null
		top[cs[7]["rarity"]] = int(top.get(cs[7]["rarity"], 0)) + 1
		for c in cs:
			var_n += int(c["variant"])
	for k in MVEconomy.TOP_SLOT_ODDS:
		var pct := 100.0 * int(top.get(k, 0)) / 20000.0
		ok(absf(pct - MVEconomy.TOP_SLOT_ODDS[k]) < 1.2, "odds %s %.1f" % [k, pct])
	ok(absf(100.0 * var_n / 160000.0 - MVEconomy.VARIANT_ODDS["standard"]) < 0.4, "variant odds")
	# duplicati e crafting
	var s := MVEconomy.state()
	s["coll"]["E0-001"] = 6
	var before := MVEconomy.shards()
	var gain := MVEconomy.convert_excess("E0-001")
	ok(MVEconomy.owned("E0-001") == 3 and gain == 3 * MVEconomy.SHARD_VALUE[MVCards.card("E0-001")["rarity"]] and MVEconomy.shards() == before + gain, "convert")
	ok(MVEconomy.convert_excess("E0-001") == 0, "convert idempotent")
	s["shards"] = 5000
	var ur := ""
	for id in MVCards.cards:
		if MVCards.cards[id]["rarity"] == "UR":
			ur = id
			break
	var o := MVEconomy.owned(ur)
	ok(MVEconomy.craft(ur) and MVEconomy.owned(ur) == o + 1 and MVEconomy.shards() == 5000 - MVEconomy.CRAFT_COST["UR"], "craft UR")
	# mazzi
	var a1: Array = MVCards.deck("A1")["cards"]
	ok(MVEconomy.save_deck({"name": "t", "leader": "E0-L01", "cards": a1.duplicate()}) == "", "save owned deck")
	var bad := a1.duplicate()
	bad[0] = MVCards.deck("D1")["cards"][39]
	var e2 := MVEconomy.save_deck({"name": "u", "leader": "E0-L02", "cards": bad})
	ok(e2 != "" or MVEconomy.owned(bad[0]) > 0, "unowned rejected")
	ok(MVEconomy.save_deck({"name": "v", "leader": "E0-L01", "cards": a1.slice(0, 20)}) != "", "short deck rejected")
	var g0 := MVEconomy.gold()
	MVEconomy.reward("win")
	ok(MVEconomy.gold() == g0 + MVEconomy.REWARD_GOLD["win"], "reward")
	# Stagione: XP, livelli, missioni, Pass Premium
	var z := MVSeasonData.state()
	ok(int(z["number"]) >= 1 and MVSeasonData.days_left() == MVSeasonData.DAYS, "season start")
	MVSeasonData.on_match("win", {"seals": 5, "destroyed": 6})
	MVSeasonData.on_match("loss", {"seals": 1, "destroyed": 0})
	ok(int(z["xp"]) == MVSeasonData.XP["win"] + MVSeasonData.XP["loss"], "season xp")
	ok(MVSeasonData.claim_mission("d_win1") and not MVSeasonData.claim_mission("d_win1"), "mission claim once")
	ok(MVSeasonData.tier() >= 1, "tier")
	var g1 := MVEconomy.gold()
	ok(MVSeasonData.claim(1, false, rng).is_empty() and MVEconomy.gold() == g1 + 50, "claim tier 1 free")
	ok(MVSeasonData.claim(1, true, rng).is_empty() and not z["prem"].has(1), "premium locked")
	s["gems"] = 1000
	ok(MVSeasonData.buy_premium() and MVEconomy.gems() == 1000 - MVSeasonData.PREMIUM_GEMS, "buy premium")
	print("MVECO top-slot ", top, " variants ", var_n)
	# Closed Alpha: accredito unico di crediti di prova
	MVEconomy.ALPHA = true
	pd.data["mv"] = {}
	ok(MVEconomy.gold() == MVEconomy.START_GOLD + MVEconomy.ALPHA_GOLD and MVEconomy.gems() == MVEconomy.START_GEMS + MVEconomy.ALPHA_GEMS, "alpha grant")
	ok(MVEconomy.gold() == MVEconomy.START_GOLD + MVEconomy.ALPHA_GOLD, "alpha grant once")
	MVEconomy.ALPHA = false
	if backup == null:
		pd.data.erase("mv")
	else:
		pd.data["mv"] = backup
	pd.save()
	print("MVECO OK" if fails == 0 else "MVECO FAILS %d" % fails)
	quit()
