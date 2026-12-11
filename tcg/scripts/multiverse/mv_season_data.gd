class_name MVSeasonData
extends RefCounted
## Stagione di MULTIVERSE (Art Bible §10): 2 mesi, Pass gratuito e Premium, missioni giornaliere e settimanali
## senza obbligo quotidiano (le giornaliere non scadono: si rinnovano solo dopo il ritiro). Offline, numeri
## provvisori. Il Pass Premium si compra con GEMS e dà risorse e velocità, mai carte esclusive.

const DAYS := 60
const TIERS := 30
const XP_PER_TIER := 200
const PREMIUM_GEMS := 300
const XP := {"win": 120, "loss": 60, "draw": 70}

const DAILY := [
	{"id": "d_play2", "text": "Play 2 matches", "stat": "matches", "goal": 2, "gold": 40, "xp": 60},
	{"id": "d_win1", "text": "Win 1 match", "stat": "wins", "goal": 1, "gold": 60, "xp": 80},
	{"id": "d_seal5", "text": "Break 5 Seals", "stat": "seals", "goal": 5, "gold": 40, "xp": 60},
	{"id": "d_kill6", "text": "Destroy 6 Characters", "stat": "destroyed", "goal": 6, "gold": 40, "xp": 60},
]
const WEEKLY := [
	{"id": "w_win7", "text": "Win 7 matches", "stat": "wins", "goal": 7, "gold": 300, "gems": 5, "xp": 300},
	{"id": "w_play15", "text": "Play 15 matches", "stat": "matches", "goal": 15, "gold": 250, "xp": 300},
	{"id": "w_seal30", "text": "Break 30 Seals", "stat": "seals", "goal": 30, "gold": 200, "xp": 250},
]


static func now() -> int:
	return int(Time.get_unix_time_from_system())


static func state() -> Dictionary:
	var s := MVEconomy.state()
	if not s.has("season") or not (s["season"] is Dictionary):
		s["season"] = {}
	var z: Dictionary = s["season"]
	if not z.has("start") or now() - int(z["start"]) >= DAYS * 86400:
		var n := int(z.get("number", 0)) + 1
		z.clear()
		z.merge({"number": n, "start": now(), "xp": 0, "premium": false, "free": [], "prem": [], "missions": {}})
	_refresh_missions(z)
	return z


static func _day() -> int:
	return int(now() / 86400)


static func _refresh_missions(z: Dictionary) -> void:
	var m: Dictionary = z["missions"]
	var day := _day()
	var week := int(day / 7)
	# giornaliere: ne restano 3 attive; quelle ritirate si rinnovano dal giorno dopo
	var daily: Array = m.get("daily", [])
	daily = daily.filter(func(x): return not (bool(x["claimed"]) and int(x["day"]) < day))
	var used := daily.map(func(x): return x["id"])
	for d in DAILY:
		if daily.size() >= 3:
			break
		if not used.has(d["id"]):
			daily.append({"id": d["id"], "p": 0, "claimed": false, "day": day})
	m["daily"] = daily
	if int(m.get("week", -1)) != week:
		m["week"] = week
		m["weekly"] = WEEKLY.map(func(w): return {"id": w["id"], "p": 0, "claimed": false})


static func def(id: String) -> Dictionary:
	for d in DAILY + WEEKLY:
		if d["id"] == id:
			return d
	return {}


static func days_left() -> int:
	return maxi(0, DAYS - int((now() - int(state()["start"])) / 86400))


static func tier() -> int:
	return mini(TIERS, int(state()["xp"]) / XP_PER_TIER)


## Ricompensa di un livello: gratuito risorse e Booster ogni 5; Premium più risorse e Booster Premium ogni 5.
static func reward_of(t: int, premium: bool) -> Dictionary:
	if premium:
		return {"premium_booster": 1} if t % 5 == 0 else ({"gems": 4} if t % 2 == 0 else {"shards": 60})
	return {"booster": 1} if t % 5 == 0 else {"gold": 50}


static func reward_text(r: Dictionary) -> String:
	if r.has("booster"):
		return TranslationServer.translate("Standard Booster")
	if r.has("premium_booster"):
		return TranslationServer.translate("Premium Booster")
	for k in ["gold", "gems", "shards"]:
		if r.has(k):
			return "%d %s" % [r[k], k.to_upper()]
	return ""


static func claim(t: int, premium: bool, rng: RandomNumberGenerator) -> Array:
	var z := state()
	var key := "prem" if premium else "free"
	if t > tier() or z[key].has(t) or (premium and not bool(z["premium"])):
		return []
	z[key].append(t)
	var r := reward_of(t, premium)
	var s := MVEconomy.state()
	var cards: Array = []
	for k in ["gold", "gems", "shards"]:
		if r.has(k):
			s[k] = int(s[k]) + int(r[k])
	if r.has("booster") or r.has("premium_booster"):
		cards = MVEconomy.roll_booster("premium" if r.has("premium_booster") else "standard", rng)
		MVEconomy.add_cards(cards)
	MVEconomy.save()
	return cards


static func buy_premium() -> bool:
	var z := state()
	if bool(z["premium"]) or MVEconomy.gems() < PREMIUM_GEMS:
		return false
	MVEconomy.state()["gems"] = MVEconomy.gems() - PREMIUM_GEMS
	z["premium"] = true
	MVEconomy.save()
	return true


## Fine partita: XP della Stagione e avanzamento delle missioni.
static func on_match(result: String, stats: Dictionary) -> int:
	var z := state()
	var xp := int(XP.get(result, 0))
	z["xp"] = int(z["xp"]) + xp
	var add := {"matches": 1, "wins": 1 if result == "win" else 0, "seals": int(stats.get("seals", 0)), "destroyed": int(stats.get("destroyed", 0))}
	for lst in [z["missions"]["daily"], z["missions"]["weekly"]]:
		for m in lst:
			var d := def(m["id"])
			if not bool(m["claimed"]):
				m["p"] = mini(int(d["goal"]), int(m["p"]) + int(add.get(d["stat"], 0)))
	MVEconomy.save()
	return xp


static func claim_mission(id: String) -> bool:
	var z := state()
	for lst in [z["missions"]["daily"], z["missions"]["weekly"]]:
		for m in lst:
			if m["id"] == id and not bool(m["claimed"]):
				var d := def(id)
				if int(m["p"]) < int(d["goal"]):
					return false
				m["claimed"] = true
				m["day"] = _day()
				var s := MVEconomy.state()
				s["gold"] = int(s["gold"]) + int(d.get("gold", 0))
				s["gems"] = int(s["gems"]) + int(d.get("gems", 0))
				z["xp"] = int(z["xp"]) + int(d.get("xp", 0))
				MVEconomy.save()
				return true
	return false
