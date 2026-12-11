extends SceneTree
## Server autoritativo: lo snapshot per giocatore, passato da JSON come in rete, ricostruisce sulla copia
## locale lo stesso tavolo (zone, Personaggi, ATK/DEF, Sigilli, Energia) e non contiene le carte nascoste.
## godot --headless -s tools/mv_state_test.gd

var checks := 0
var fails: Array = []
var mirrors: Array = []
var g: MVGame
var seen := [0, 0]


func _init() -> void:
	_run.call_deferred()


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c and fails.size() < 30:
		fails.append("t%d %s" % [g.turn, what])


func _check() -> void:
	for v in 2:
		var snap := MVStateCodec.snapshot(g, v)
		var wire = JSON.parse_string(JSON.stringify(snap))
		var m: MVStateCodec.Mirror = mirrors[v]
		m.apply(wire)
		m.add_events(JSON.parse_string(JSON.stringify(MVStateCodec.events(g, v, seen[v]))))
		seen[v] = g.events.size()
		var mg: MVGame = m.g
		ok(mg.events.size() == g.events.size(), "eventi")
		for p in 2:
			for z in MVStateCodec.ZONES:
				var a: Array = g.players[p].get(z)
				var b: Array = mg.players[p].get(z)
				ok(a.size() == b.size(), "zona %s P%d" % [z, p])
				var show := MVStateCodec.visible(g, v, z, p)
				for k in mini(a.size(), b.size()):
					var want := String(a[k].card["id"]) if show else "HIDDEN"
					ok(String(b[k].card["id"]) == want, "carta %s P%d[%d] vista da %d" % [z, p, k, v])
			ok(g.players[p].field.size() == mg.players[p].field.size(), "campo P%d" % p)
			for k in mini(g.players[p].field.size(), mg.players[p].field.size()):
				var u = g.players[p].field[k]
				var w = mg.players[p].field[k]
				ok(u.cid() == w.cid() and g.atk(u) == mg.atk(w) and g.defense(u) == mg.defense(w) and u.ready == w.ready, "Personaggio P%d[%d]" % [p, k])
			ok(g.players[p].leader.seals == mg.players[p].leader.seals, "Sigilli")
			ok(g.players[p].energy() == mg.players[p].energy(), "Energia")
		# niente carte nascoste nello snapshot: la mano avversaria e i mazzi non hanno id
		var o := 1 - v
		if g.players[o].hand_revealed_turn != g.turn:
			for d in snap["p"][o]["z"]["hand"]:
				ok(d.has("h") and not d.has("id") and not d.has("i"), "mano avversaria nascosta")
		for p in 2:
			for d in snap["p"][p]["z"]["deck"]:
				ok(d.has("h") and not d.has("i"), "mazzo nascosto")
		# mosse legali uguali per le proprie carte in mano (la UI le usa sulla copia locale)
		if g.phase == "main" and g.active == v:
			for k in g.players[v].hand.size():
				ok(g.can_play(v, g.players[v].hand[k]) == mg.can_play(v, mg.players[v].hand[k]), "giocabile [%d]" % k)


func _run() -> void:
	MVCards.load_all()
	var pairs := [["A1", "X3"], ["D2", "A2"], ["X1", "D3"]]
	for pr in pairs:
		var k0 := MVCards.deck(pr[0])
		var k1 := MVCards.deck(pr[1])
		var a0 := MVAI.new("ADAPTIVE")
		var a1 := MVAI.new("ADAPTIVE")
		a0.think_delay = 0.0
		a1.think_delay = 0.0
		g = MVGame.new([k0["cards"], k1["cards"]], [k0["leader"], k1["leader"]], [a0, a1], 11)
		mirrors = [MVStateCodec.Mirror.new([k0["leader"], k1["leader"]]), MVStateCodec.Mirror.new([k0["leader"], k1["leader"]])]
		seen = [0, 0]
		g.changed.connect(_check)
		var r: Dictionary = await g.play()
		_check()
		print("partita ", pr, " ", r, " turni ", g.turn)
	print("MVSTATE controlli=%d falliti=%d" % [checks, fails.size()])
	for f in fails:
		print("  FALLITO: ", f)
	quit(0 if fails.is_empty() else 1)
