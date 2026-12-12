class_name MVTheme
extends RefCounted
## Identità visiva di MULTIVERSE TCG (HANDOVER 11, 12/12/2026): DARK FANTASY FUTURISTICO, 2.5D.
## Un solo posto per palette e materiali: chi disegna il campo e le carte legge da qui (H03 §4.4).
## Valori di partenza dell'H11, «da verificare su screenshot reali»: si cambiano qui, non negli script.
## Per ora la usano campo e carte della vertical slice; il resto dell'interfaccia passerà qui nella fase F.

# Palette primaria dell'H11
const OBSIDIAN := Color("11131B")        # fondo
const GRAPHITE := Color("292B38")        # superfici, metallo scuro
const COLD_SILVER := Color("77758D")     # bordi, incisioni (contrasto ~4,3:1 su Obsidian: non per testi piccoli)
const ARCANE := Color("3F4AA8")          # indaco arcano (scelta dell'autore 12/12/2026, al posto del viola): accento strutturale: incisioni, vetro energetico
const GOLD := Color("B58B55")            # oro antico: Champion, rarità, prestigio

# Derivati (stessa famiglia, per leggibilità)
const STONE := Color("1A1C27")           # pietra tecnologica del pavimento
const SILVER_TEXT := Color("C9C7D6")     # testi secondari: Cold Silver schiarito, contrasto > 9:1
const GOLD_LIGHT := Color("E2C28E")      # oro dei testi e dei filetti accesi
const ARCANE_LIGHT := Color("8592E8")    # luce indaco (bagliori brevi, mai testi lunghi)

# Funzionali (mai da soli: sempre con icona o testo). Restano quelli di mv_battle (Emerald, Crimson,
# Azure per l'Energy) e la modalità daltonici: l'H11 vuole accenti «funzionali».
const ENERGY := Color(0.3, 0.72, 1.0)

# Fazioni: tinta del lato del campo, sempre attenuata (l'H11 chiede accenti, non pareti colorate).
# DECEPTION tiene il suo viola di Fazione; l'interfaccia ora è indaco (12/12/2026), così non si confondono più.
const FACTION := {"AS": Color("D2492F"), "DO": Color("D8B25A"), "DE": Color("A35BE0")}


static func faction(arch: String) -> Color:
	return FACTION.get(arch, COLD_SILVER)


static var _battle_theme: Theme = null


## Tema della schermata di battaglia (vertical slice H11): parte dal tema comune di UIKit e cambia solo
## pulsanti e pannelli in metallo scuro con filetti d'argento freddo e d'oro antico. Gli stati restano tutti
## distinguibili anche senza colore: hover schiarisce e accende il filetto, pressed affonda, focus ha il
## bordo doppio (controller e tastiera), disabled perde contrasto.
static func battle_theme() -> Theme:
	if _battle_theme != null:
		return _battle_theme
	var t: Theme = UIKit.theme().duplicate(true)
	t.set_stylebox("normal", "Button", metal_box(Color("232532"), Color(COLD_SILVER, 0.75), 1))
	t.set_stylebox("hover", "Button", metal_box(Color("2E3142"), Color(GOLD_LIGHT, 0.9), 1))
	t.set_stylebox("pressed", "Button", metal_box(Color("15161F"), GOLD, 2))
	t.set_stylebox("disabled", "Button", metal_box(Color("1A1B24", 0.8), Color(COLD_SILVER, 0.3), 1))
	t.set_stylebox("focus", "Button", metal_box(Color(0, 0, 0, 0), GOLD_LIGHT, 2))
	t.set_color("font_color", "Button", Color("ECEAF4"))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", GOLD_LIGHT)
	t.set_color("font_disabled_color", "Button", Color(SILVER_TEXT, 0.45))
	_battle_theme = t
	return t


## Superficie di metallo brunito: angoli poco arrotondati (forgiato, non «app»), ombra corta sotto.
static func metal_box(bg: Color, border: Color, bw: int, radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(8)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	s.anti_aliasing = true
	return s


## Pannello della battaglia: vetro scuro su ossidiana, filetto d'argento freddo.
static func panel_box(alpha := 0.86) -> StyleBoxFlat:
	var s := metal_box(Color("161821", alpha), Color(COLD_SILVER, 0.35), 1, 8)
	s.shadow_size = 8
	return s
