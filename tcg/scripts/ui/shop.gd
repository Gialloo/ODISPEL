extends Control
## Shop: Booster Pack — Set 01 (500 crediti, 5 carte, almeno una Rare o superiore).

var P


func _ready() -> void:
	P = UIKit.profile()
	theme = UIKit.theme()
	UIKit.background(self, Color(1.0, 0.75, 0.3), false)
	UIKit.top_bar(self, "SHOP", func(): UIKit.go(get_tree(), "menu"))
	var vs := get_viewport_rect().size
	var pack := PackArt.new()
	pack.size = Vector2(240, 340)
	pack.position = Vector2(vs.x * 0.5 - 420, vs.y * 0.5 - 150)
	add_child(pack)
	var pk: Dictionary = CardDB.expansion["pack"]
	var vr: Dictionary = CardDB.expansion["variant_rates"]
	var vb := VBoxContainer.new()
	vb.position = Vector2(vs.x * 0.5 - 130, vs.y * 0.5 - 170)
	vb.custom_minimum_size = Vector2(540, 0)
	add_child(vb)
	vb.add_child(UIKit.label(pk["name"], 32, UIKit.GOLD))
	vb.add_child(UIKit.label(tr("Prezzo: %d crediti · %d carte") % [int(pk["price"]), _count()], 22, UIKit.TEXT))
	var s1: Dictionary = pk["slots"][0]["rates"]
	var s2: Dictionary = pk["slots"][1]["rates"]
	var odds := tr("Carte 1-3: Common %d%% · Uncommon %d%%\nCarte 4-5: Rare %d%% · Epic %d%% · Legendary %d%%\nVersioni: Standard %d%% · Variant %d%% · Alternative Art %d%%\nAlmeno una Rare o superiore in ogni pacchetto.\nLa rarità è collezionistica: non rende una carta più forte.") % [
		int(s1.get("C", 0)), int(s1.get("U", 0)), int(s2.get("R", 0)), int(s2.get("E", 0)), int(s2.get("L", 0)),
		int(vr["standard"]), int(vr["variant"]), int(vr["alt_art"])]
	var ol := UIKit.label(odds, 17, UIKit.MUTED)
	vb.add_child(ol)
	var buy := UIKit.button(tr("ACQUISTA E APRI (%d)") % int(pk["price"]), _buy, Vector2(340, 70), 24)
	buy.disabled = P.pd.credits() < int(pk["price"])
	buy.add_theme_stylebox_override("normal", UIKit.box(Color(0.35, 0.22, 0.05), UIKit.GOLD, 14, 3))
	vb.add_child(buy)
	if buy.disabled:
		vb.add_child(UIKit.label("Crediti insufficienti: gioca contro la CPU per guadagnarne (anche perdendo).", 17, UIKit.DANGER))
	vb.add_child(UIKit.label("Nessun acquisto con denaro reale: i crediti si ottengono solo giocando.", 15, UIKit.MUTED))


func _count() -> int:
	var n := 0
	for s in CardDB.expansion["pack"]["slots"]:
		n += int(s["count"])
	return n


func _buy() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cards: Array = P.pd.buy_pack(rng)
	if cards.is_empty():
		UIKit.sfx("error")
		return
	UIKit.sfx("coins")
	P.last_pack = cards
	UIKit.go(get_tree(), "pack_opening")
