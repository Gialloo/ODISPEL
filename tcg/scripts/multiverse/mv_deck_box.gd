class_name MVDeckBox
extends Control
## Scatola fisica di uno Structure Deck, come sullo scaffale di un negozio (richiesta dell'autore, 11/12/2026):
## fronte con la carta di rarità più alta in copertina, fianco e coperchio in prospettiva, nome del mazzo,
## linea (Starter / Tematico / Competitivo), Champion e «40 CARTE». Disegnata col codice, nessuna immagine esterna.

const DEPTH := 22.0              # spessore della scatola (fianco e coperchio)

var deck: Dictionary = {}
var cover_id := ""
var arch_col := Color.WHITE
var _hover := false


func setup(d: Dictionary) -> MVDeckBox:
	deck = d
	cover_id = MVDeckBox.top_card(d)
	if String(d.get("id", "")).begins_with("SD"):   # Special Deck: in copertina il suo Leader (stampa FOIL)
		cover_id = String(d["leader"])
	var ld := MVCards.leader(String(d["leader"]))
	arch_col = MVCardView.ARCH_COLORS.get(String(ld.get("arch", "")), UIKit.ACCENT)
	return self


## La carta di rarità più alta del mazzo (a pari rarità, quella con ATK più alto): va in copertina.
static func top_card(d: Dictionary) -> String:
	var best := ""
	var best_r := -1
	var best_a := -1
	for id in d.get("cards", []):
		var c := MVCards.card(String(id))
		var r := MVEconomy.RARITIES.find(String(c.get("rarity", "C")))
		var a := int(c.get("atk", 0)) if c.get("atk") != null else 0
		if r > best_r or (r == best_r and a > best_a):
			best = String(id)
			best_r = r
			best_a = a
	return best


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	resized.connect(_place_cover)
	if cover_id != "" and not MVCards.leader(cover_id).is_empty():
		var u := MVGame.Leader.new()
		u.card_data = MVCards.leader(cover_id)
		u.seals = int(u.card_data["seals"])
		var lv := MVCardView.new()
		lv.interactive = false
		lv.variant = true
		lv.setup_unit(null, u, Vector2(100, 140))
		lv.name = "Cover"
		add_child(lv)
	elif cover_id != "":
		var cv := MVCardView.new().setup_card(MVCards.card(cover_id), Vector2(100, 140))
		cv.interactive = false
		cv.name = "Cover"
		add_child(cv)
	_place_cover()


func _front() -> Rect2:
	return Rect2(Vector2(0, DEPTH), size - Vector2(DEPTH, DEPTH))


func _place_cover() -> void:
	var cv := get_node_or_null("Cover") as MVCardView
	if cv == null:
		return
	var f := _front()
	var ch := f.size.y * 0.62
	var cw := ch / 1.4
	cv.size = Vector2(cw, ch)
	cv.position = Vector2(f.position.x + (f.size.x - cw) * 0.5, f.position.y + f.size.y * 0.17)
	cv.rotation_degrees = 0.0
	queue_redraw()


func _draw() -> void:
	var f := _front()
	var dark := arch_col.darkened(0.72)
	var mid := arch_col.darkened(0.35)
	var lift := -4.0 if _hover else 0.0
	# ombra sul ripiano
	draw_colored_polygon(PackedVector2Array([Vector2(6, size.y), Vector2(size.x - DEPTH + 10, size.y), Vector2(size.x + 4, size.y - DEPTH * 0.6), Vector2(DEPTH + 6, size.y - DEPTH * 0.6)]), Color(0, 0, 0, 0.35))
	# coperchio (in prospettiva) e fianco destro
	var tl := f.position + Vector2(0, lift)
	var tr_ := Vector2(f.end.x, f.position.y + lift)
	draw_colored_polygon(PackedVector2Array([tl, tr_, tr_ + Vector2(DEPTH, -DEPTH), tl + Vector2(DEPTH, -DEPTH)]), mid.lightened(0.15))
	draw_colored_polygon(PackedVector2Array([tr_, Vector2(f.end.x, f.end.y + lift), Vector2(f.end.x + DEPTH, f.end.y - DEPTH + lift), tr_ + Vector2(DEPTH, -DEPTH)]), dark.darkened(0.2))
	# scritta verticale sul fianco
	var font := UIKit.font("bold")
	draw_set_transform(Vector2(f.end.x + DEPTH * 0.72, f.end.y - DEPTH - 8 + lift), -PI / 2.0 + 0.0, Vector2.ONE)
	draw_string(font, Vector2.ZERO, "MULTIVERSE TCG · " + String(deck.get("id", "")), HORIZONTAL_ALIGNMENT_LEFT, f.size.y - 30, 11, Color(arch_col.lightened(0.5), 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# fronte: fondo sfumato dell'archetipo, cornice dorata, fasce in alto e in basso
	var fr := Rect2(f.position + Vector2(0, lift), f.size)
	draw_rect(fr, dark)
	for i in 12:
		var t := float(i) / 12.0
		draw_rect(Rect2(fr.position + Vector2(0, fr.size.y * t), Vector2(fr.size.x, fr.size.y / 12.0 + 1)), Color(arch_col, 0.10 + 0.22 * (1.0 - absf(t - 0.45) * 1.6)))
	# raggi dietro la carta
	var c := fr.position + Vector2(fr.size.x * 0.5, fr.size.y * 0.48)
	for i in 16:
		var a := TAU * float(i) / 16.0
		var dir := Vector2(cos(a), sin(a))
		var lim := minf(absf((fr.size.x * 0.5 - 8) / dir.x) if absf(dir.x) > 0.01 else 1e9, absf((fr.size.y * 0.3) / dir.y) if absf(dir.y) > 0.01 else 1e9)
		draw_line(c, c + dir * lim, Color(arch_col.lightened(0.4), 0.12), 6.0)
	draw_rect(fr, Color(UIKit.GOLD, 0.95 if _hover else 0.7), false, 3.0)
	draw_rect(fr.grow(-6), Color(arch_col.lightened(0.3), 0.5), false, 1.0)
	var top_band := Rect2(fr.position + Vector2(6, 6), Vector2(fr.size.x - 12, fr.size.y * 0.11))
	draw_rect(top_band, Color(0, 0, 0, 0.55))
	var line := String(MVEconomy.LINE.get(String(deck.get("id", "")), ""))
	draw_string(font, top_band.position + Vector2(8, top_band.size.y * 0.72), tr("SPECIAL DECK" if String(deck.get("leader", "")).begins_with("SD") else "STRUCTURE DECK"), HORIZONTAL_ALIGNMENT_LEFT, top_band.size.x - 16, 13, UIKit.GOLD)
	draw_string(font, top_band.position + Vector2(8, top_band.size.y * 0.72), tr(line).to_upper(), HORIZONTAL_ALIGNMENT_RIGHT, top_band.size.x - 16, 12, arch_col.lightened(0.45))
	var bot := Rect2(Vector2(fr.position.x + 6, fr.end.y - fr.size.y * 0.21), Vector2(fr.size.x - 12, fr.size.y * 0.21 - 6))
	draw_rect(bot, Color(0, 0, 0, 0.62))
	var nm := MVCards.localize(String(deck.get("name", "")))
	var display := UIKit.font("display")
	var fs := 18
	while fs > 11 and display.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > bot.size.x - 14:
		fs -= 1
	draw_string(display, bot.position + Vector2(0, bot.size.y * 0.45), nm, HORIZONTAL_ALIGNMENT_CENTER, bot.size.x, fs, Color.WHITE)
	var ld := MVCards.leader(String(deck.get("leader", "")))
	var sub := tr("Champion: %s · 40 cards") % MVCards.name(ld)
	var sf := 11
	while sf > 8 and UIKit.font("text").get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sf).x > bot.size.x - 8:
		sf -= 1
	draw_string(UIKit.font("text"), bot.position + Vector2(0, bot.size.y * 0.85), sub, HORIZONTAL_ALIGNMENT_CENTER, bot.size.x, sf, arch_col.lightened(0.5))
