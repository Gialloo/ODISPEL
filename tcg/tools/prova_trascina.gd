extends SceneTree
## Prova del trascinamento nell'arena con eventi del mouse veri:
## 1) riordina la mano trascinando la prima carta in fondo, 2) trascina un Personaggio giocabile sul campo,
## 3) trascina un combattente pronto su un nemico. Stampa ESITO per ogni prova.
## xvfb-run -a godot --rendering-driver opengl3 -s tools/prova_trascina.gd

var b

func _init() -> void:
	_run.call_deferred()

func _mouse(type: String, pos: Vector2) -> void:
	var ev: InputEvent
	if type == "move":
		ev = InputEventMouseMotion.new()
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = type == "down"
	ev.position = pos
	ev.global_position = pos
	Input.warp_mouse(pos)
	root.push_input(ev)
	await process_frame

func _drag(from: Vector2, to: Vector2) -> void:
	await _mouse("down", from)
	for i in 8:
		await _mouse("move", from.lerp(to, (i + 1) / 8.0))
	await _mouse("up", to)
	for i in 4:
		await process_frame

func _run() -> void:
	root.get_node("Profile").match_config = {"deck": DeckValidator.starter_deck("starter_razor"), "difficulty": "easy", "opponent": DeckValidator.starter_deck("starter_varen")}
	root.get_node("Profile").pd.data["settings"]["fast_mode"] = true
	change_scene_to_file(UIKit.SCENES["battle"])
	await create_timer(1.0).timeout
	b = current_scene
	var helper := AIPlayer.new(0, "normal", 3)
	var done := {"order": false, "play": false, "attack": false}
	var n := 0
	while not b.eng.state.is_over() and n < 300 and done.values().has(false):
		await process_frame
		if b.animating or b.eng.acting_player() != 0:
			continue
		n += 1
		if b.eng.decision_kind() == "main":
			var me = b.eng.state.players[0]
			if not done["order"] and b.hand_views.size() >= 3:
				var first: int = b.hand_views[0].get_meta("uid")
				var c0: Vector2 = b.hand_views[0].get_global_rect().get_center()
				var last: Vector2 = b.hand_views[b.hand_views.size() - 1].get_global_rect().get_center() + Vector2(40, 0)
				await _drag(c0, last)
				done["order"] = b.hand_order[b.hand_order.size() - 1] == first
				print("ESITO riordino mano: ", "ok" if done["order"] else "NO")
				continue
			if not done["play"]:
				for cv in b.hand_views:
					var inst = b._hand_inst(cv.get_meta("uid"))
					if CardDB.card(inst["id"])["type"] == "character" and b.eng.can_play(0, inst):
						var before: int = me.field.size()
						await _drag(cv.get_global_rect().get_center(), b.table.get_global_rect().get_center() + Vector2(0, 90))
						await create_timer(1.5).timeout
						done["play"] = me.field.size() == before + 1
						print("ESITO gioca trascinando: ", "ok" if done["play"] else "NO")
						break
				if done["play"]:
					continue
			if not done["attack"]:
				for u in me.units():
					if b.eng.can_attack(0, u.uid) and not u.is_leader:
						var tgt = b.eng.state.players[1].leader
						var seals_before: int = b.eng.state.players[1].seals
						var att_before: bool = u.exhausted
						await _drag(b._center_of(u.uid), b._center_of(tgt.uid))
						await create_timer(2.5).timeout
						done["attack"] = u.exhausted and not att_before
						print("ESITO attacco trascinando: ", "ok" if done["attack"] else "NO", " (sigilli avversario ", seals_before, " -> ", b.eng.state.players[1].seals, ")")
						break
				if done["attack"]:
					continue
		var act := helper.decide(b.eng)
		if not b.eng.apply(act):
			b.eng.apply(helper.fallback(b.eng))
		b.refresh()
		await b._play_events()
		b.refresh()
	print("FINE prove: ", done)
	quit()
