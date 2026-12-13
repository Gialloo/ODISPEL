class_name MVArena
## Arena (draft): scegli un Champion fra 3, poi 20 scelte da 3 carte del suo archetipo (2 copie ciascuna, 40 carte).
## La corsa finisce a 7 vittorie o 3 sconfitte; il premio cresce con le vittorie.
## Perché: dà un modo di giocare tutte le carte senza averle in collezione, utile ai tester dell'Alpha.

const DECK_SIZE := 40
const MAX_WINS := 7
const MAX_LOSSES := 3
const GOLD_PER_WIN := 60
const GEMS_FULL_RUN := 10


static func state() -> Dictionary:
	var pd = UIKit.profile().pd
	if not (pd.data.get("mv_arena", null) is Dictionary):
		pd.data["mv_arena"] = {"stage": "none"}
	return pd.data["mv_arena"]


static func _save() -> void:
	UIKit.profile().pd.save()


static func start() -> void:
	MVCards.load_all()
	var ids: Array = MVCards.leaders.keys()
	ids.shuffle()
	var s := state()
	s.clear()
	s.merge({"stage": "leader", "leader_opts": ids.slice(0, 3), "leader": "", "arch": "",
		"cards": [], "offers": [], "wins": 0, "losses": 0, "prize": {}})
	_save()


static func pick_leader(id: String) -> void:
	var s := state()
	if s.get("stage") != "leader" or not (id in s["leader_opts"]):
		return
	s["leader"] = id
	s["arch"] = String(MVCards.leader(id).get("arch", ""))
	s["stage"] = "draft"
	_new_offers(s)
	_save()


static func pool(arch: String) -> Array:
	var out := []
	for id in MVCards.cards:
		if String(MVCards.cards[id].get("arch", "")) == arch:
			out.append(id)
	return out


static func _new_offers(s: Dictionary) -> void:
	var left := []
	for id in pool(String(s["arch"])):
		if not (id in s["cards"]):
			left.append(id)
	left.shuffle()
	s["offers"] = left.slice(0, 3)


static func pick(id: String) -> void:
	var s := state()
	if s.get("stage") != "draft" or not (id in s["offers"]):
		return
	s["cards"].append(id)
	s["cards"].append(id)
	if s["cards"].size() >= DECK_SIZE:
		s["stage"] = "play"
		s["offers"] = []
	else:
		_new_offers(s)
		if (s["offers"] as Array).is_empty():
			s["stage"] = "play"
	_save()


static func deck() -> Dictionary:
	var s := state()
	return {"id": "arena", "name": "Arena", "leader": String(s.get("leader", "")), "cards": (s.get("cards", []) as Array).duplicate()}


static func record(res: String) -> void:
	var s := state()
	if s.get("stage") != "play":
		return
	if res == "win":
		s["wins"] = int(s["wins"]) + 1
	elif res == "loss":
		s["losses"] = int(s["losses"]) + 1
	if int(s["wins"]) >= MAX_WINS or int(s["losses"]) >= MAX_LOSSES:
		s["stage"] = "done"
		var prize := {"gold": GOLD_PER_WIN * int(s["wins"]), "gems": GEMS_FULL_RUN if int(s["wins"]) >= MAX_WINS else 0}
		s["prize"] = prize
		var e := MVEconomy.state()
		e["gold"] = int(e["gold"]) + int(prize["gold"])
		e["gems"] = int(e["gems"]) + int(prize["gems"])
	_save()
