extends SceneTree
func _init() -> void:
	var d0 := DeckValidator.starter_deck("starter_razor")
	var d1 := DeckValidator.starter_deck("starter_varen")
	var eng := GameManager.new_match(d0["leader"], DeckValidator.to_list(d0), d1["leader"], DeckValidator.to_list(d1), 77, 0)
	var ais := [AIPlayer.new(0, "normal", 5), AIPlayer.new(1, "normal", 9)]
	var n := 0
	while not eng.state.is_over() and n < 400:
		var who := eng.acting_player()
		var a := GameManager.ai_step(eng, ais[who])
		var line := "P%d %s" % [who, JSON.stringify(a)]
		for e in eng.state.events:
			if e["t"] in ["attack","clash","seal","eliminate","play","reaction","intercept","block","reveal_blocks","turn_start","technique","passive","game_over"]:
				var ee: Dictionary = e.duplicate()
				if ee.has("id"): ee["id"] = CardDB.card(ee["id"]).get("name", ee["id"])
				line += "\n     " + JSON.stringify(ee)
		print(line)
		eng.state.events.clear()
		n += 1
	quit()
