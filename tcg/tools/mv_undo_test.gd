extends SceneTree
## Prova dell'Annulla contro la CPU: rigiocare le risposte riporta la partita identica; Annulla toglie l'ultima mossa.
## xvfb-run -a godot --rendering-driver opengl3 -s tools/mv_undo_test.gd
var driver := MVAI.new("ADAPTIVE")

func _init() -> void:
	_run.call_deferred()

func sig(g) -> String:
	var s := "t%d a%d " % [g.turn, g.active]
	for p in 2:
		var pl = g.players[p]
		s += "|P%d h%s f%s d%d e%d L%d R%s " % [p, str(pl.hand.map(func(c): return c.card["id"])), str(pl.field.map(func(u): return "%s:%d:%s" % [u.card()["id"], g.atk(u), u.ready])), pl.deck.size(), g.energy(p) if g.has_method("energy") else 0, pl.leader.seals if "seals" in pl.leader else 0, pl.leader.ready]
	return s

func drive(b, stop_turn: int) -> void:
	var acted := false
	var n := 0
	while b.g.result.is_empty() and n < 20000:
		await process_frame
		n += 1
		var r: Dictionary = b.req
		if r.is_empty() or b._replaying:
			continue
		var g = b.g
		match String(r["kind"]):
			"hand_pick": b._answer([] if String(r.get("key", "")) == "mulligan" else [r["options"][0]])
			"mulligan": b._answer(false)
			"dp": b._answer(driver.choose_dp(g, 0))
			"main":
				if g.turn >= stop_turn and acted:
					return
				var done := false
				for inst in g.players[0].hand:
					if inst.card["type"] == "CH" and g.can_play(0, inst):
						b._answer({"type": "play", "card": inst}); done = true; break
				if not done:
					for u in g.players[0].field + [g.players[0].leader]:
						var ts = g.attack_targets(0, u)
						if not ts.is_empty():
							b._answer({"type": "attack", "attacker": u, "target": ts[0]}); done = true; break
				if done:
					acted = g.turn >= stop_turn
				else:
					acted = false
					b._answer({"type": "end"})
			"targets": b._answer(driver.choose_targets(g, 0, r["key"], r["options"], r["n"]))
			"redirect": b._answer(driver.choose_redirect(g, 0, g.combat, r["options"], r.get("forced", false)) if g.combat != null else driver.mirror_sigil(g, r["target"], r["options"]))
			"defend": b._answer(driver.defender_response(g, 0, r["combat"], r["options"]))
			"guard": b._answer(driver.choose_guard(g, 0, g.combat, r["options"], r["need"]))
			"order_top": b._answer(driver.order_top(g, 0, r["cards"]))
			"bottom_top": b._answer(driver.bottom_top(g, 0, r["card"]))
			_: b._answer(true)

func wait_ready():
	for i in 3000:
		await process_frame
		var b = current_scene
		if b != null and "req" in b and b.g != null and not b._replaying and String(b.req.get("kind", "")) == "main":
			return b
	return current_scene

func _run() -> void:
	await process_frame
	var prof = root.get_node("Profile")
	prof.match_config = {"mv_deck": "A1", "mv_cpu_deck": "D1", "difficulty": "normal"}
	prof.pd.data["settings"]["fast_mode"] = true
	change_scene_to_file(UIKit.SCENES["mv_battle"])
	await create_timer(1.0).timeout
	var b = current_scene
	b.ai.think_delay = 0.0
	await drive(b, 9)
	var s1 := sig(b.g)
	print("UNDO stato prima: ", s1.left(300), " log=", b._replay_log.size(), " can_undo=", b._can_undo())
	# 1) rigioca tutto: deve tornare identico
	prof.match_config["mv_seed"] = b._seed
	prof.match_config["mv_replay"] = b._replay_log.duplicate(true)
	prof.match_config["mv_replay_cpu"] = "D1"
	b.get_tree().reload_current_scene()
	await create_timer(0.5).timeout
	b = await wait_ready()
	var s2 := sig(b.g)
	print("UNDO rigioco identico: ", s1 == s2)
	if s1 != s2: print(" A ", s1, "\n B ", s2)
	# 2) annulla: una mossa in meno
	var hand_before: int = b.g.players[0].hand.size()
	b._undo()
	await create_timer(0.5).timeout
	b = await wait_ready()
	print("UNDO log dopo ", b._replay_log.size(), " ", sig(b.g).left(300))
	print("UNDO annulla: mano ", hand_before, " -> ", b.g.players[0].hand.size(), " turno ", b.g.turn, " stato ", sig(b.g) != s1)
	quit()
