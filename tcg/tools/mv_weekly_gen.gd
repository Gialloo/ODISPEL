extends SceneTree
## Genera le Sfide della settimana (13/12/2026): posizioni casuali da vincere in un turno, tenute solo se
## (1) esiste una soluzione e (2) attaccare con tutti senza pensare non basta. Ogni soluzione è salvata e
## ricontrollata da tests/test_mv_rules.gd. Uso: godot --headless -s tools/mv_weekly_gen.gd -- 26
const ATTACKERS := ["E0-001", "E0-003", "E0-004", "E0-005", "E0-006", "E0-007", "E0-009", "E0-010", "E0-033", "E0-039"]
const BUFFS := ["E0-016", "E0-017", "E0-020", "E0-021", "E0-023"]
const GUARDS := ["E0-031", "E0-033", "E0-001", "E0-034"]
const DPS := ["1E1D", "2E", "2D"]


class Scripted extends MVAI:
	var dp := "1E1D"
	var steps: Array = []
	func choose_dp(_g, _p) -> String:
		return dp
	func main_phase(g, p) -> void:
		for st in steps:
			var me = g.players[p]
			if not g.result.is_empty():
				return
			if st[0] == "tc":
				var tcs: Array = me.hand.filter(func(c): return c.card["type"] == "TC")
				if tcs.is_empty() or not g.can_play(p, tcs[0]):
					return
				var tg: Array = []
				for i in st[1]:
					if i < me.field.size():
						tg.append(me.field[i])
				await g.play_technique(p, tcs[0], tg)
			elif st[0] == "atk":
				if st[1] < me.field.size() and g.players[1 - p].leader in g.attack_targets(p, me.field[st[1]]):
					await g.declare_attack(p, me.field[st[1]], g.players[1 - p].leader)


static func run(c: Dictionary, dp: String, steps: Array) -> bool:
	var ds: Array = MVChallenges.decks("")
	var sc := Scripted.new()
	sc.dp = dp
	sc.steps = steps
	var g := MVGame.new([ds[0]["cards"], ds[1]["cards"]], [ds[0]["leader"], ds[1]["leader"]], [sc, MVAI.new("ADAPTIVE")], 9)
	MVChallenges.apply_def(g, c)
	await g.play(true)
	return g.result.has("win") and int(g.result["win"]) == 0


static func _perms(a: Array) -> Array:
	if a.size() <= 1:
		return [a]
	var out := []
	for i in a.size():
		var rest := a.duplicate()
		rest.remove_at(i)
		for p in _perms(rest):
			out.append([a[i]] + p)
	return out


## Cerca la soluzione più corta: [dp, steps] oppure [].
func solve(c: Dictionary) -> Array:
	var n: int = c["field"].size()
	var idx := range(n)
	var tcs := [[]]
	if not c["hand"].is_empty():
		tcs = [[], [["tc", []]]]
		for i in n:
			tcs.append([["tc", [i]]])
	for dp in DPS:
		for t in tcs:
			for order in _perms(idx):
				var steps: Array = t.duplicate(true)
				for i in order:
					steps.append(["atk", i])
				if await run(c, dp, steps):
					return [dp, steps]
	return []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	MVCards.load_all()
	var weeks := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 26
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214
	var out := []
	var tries := 0
	while out.size() < weeks * 3 and tries < 5000:
		tries += 1
		var c := {"seals": rng.randi_range(0, 2), "field": [], "hand": [], "opp_hand": [], "own_turns": rng.randi_range(1, 4)}
		for i in rng.randi_range(1, 3):
			c["field"].append(ATTACKERS[rng.randi() % ATTACKERS.size()])
		if rng.randf() < 0.8:
			c["hand"].append(BUFFS[rng.randi() % BUFFS.size()])
		if rng.randf() < 0.5:
			c["opp_hand"].append(GUARDS[rng.randi() % GUARDS.size()])
		var naive := []
		for i in c["field"].size():
			naive.append(["atk", i])
		if await run(c, "1E1D", naive):
			continue
		var sol := await solve(c)
		if sol.is_empty() or sol[1].size() < 2:
			continue
		c["dp"] = sol[0]
		c["solution"] = sol[1]
		out.append(c)
	var f := FileAccess.open("res://data/multiverse/weekly_challenges.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"generated": "13/12/2026", "seed": 20261214, "per_week": 3, "list": out}, " "))
	print("MVWEEKLY %d sfide generate su %d tentativi" % [out.size(), tries])
	quit()
