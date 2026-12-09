extends Control
## Tutorial: le regole in 7 pagine brevi, con carte d'esempio.

const PAGES := [
	["Energia", "Non ci sono carte Energia. L'Energia cresce da sola: 2 al tuo primo turno, poi 3, 4, 5 e 6 dal quinto turno in poi.\n\nA inizio turno l'Energia torna al massimo. Quella che non usi resta disponibile durante il turno avversario per le Reazioni, poi al tuo turno si riparte dal limite: non si accumula.", ["S01-001", "S01-051"]],
	["Carte", "Personaggi: costo, ATK, DEF e Block. Entrano esausti (salvo Scatto) e possono attaccare una volta per turno. Massimo 3 in campo.\n\nEquipaggiamenti: uno per Personaggio, il nuovo sostituisce il vecchio. Alcuni possono andare sul Leader.\n\nTattiche: Main nella tua fase principale, Reazioni durante i combattimenti.\n\nOgni carta ha un valore Block. Mazzo da 40, massimo 3 copie, mano massima 6 a fine turno.", ["S01-002", "S01-013", "S01-009"]],
	["Attacchi", "Il combattimento è binario: se l'ATK supera la DEF totale, il bersaglio è eliminato; se è uguale o inferiore, sopravvive. Non ci sono danni accumulati.\n\nChi attacca si esaurisce. Il Leader combatte di persona: attacca una volta per turno e non occupa uno dei tre posti Personaggio.", ["S01-005", "S01-052"]],
	["Intercettazioni", "Quando l'avversario attacca, puoi far intercettare un tuo Personaggio pronto: diventa lui il bersaglio e si esaurisce. Il bersaglio originale non subisce l'attacco.\n\nUn combattente esausto non attacca e non intercetta, ma si difende. Il Leader non può intercettare.", ["S01-019", "S01-022"]],
	["Block", "Quando difendi puoi impegnare carte dalla mano, coperte e senza pagare Energia: il loro valore Block si somma alla DEF.\n\nI Block si rivelano dopo la finestra Reazioni e poi vanno negli scarti. Una carta usata come Block non si può giocare in quel combattimento.", ["S01-017", "S01-050"]],
	["Reazioni", "Dopo i Block si apre la finestra Reazioni: inizia il difensore, poi si alterna. Giocare costa Energia; quando entrambi passano di fila la finestra si chiude.\n\nLe Reazioni si risolvono al contrario (LIFO): l'ultima giocata si risolve per prima. Poi si confrontano ATK e DEF.", ["S01-025", "S01-041", "S01-010"]],
	["Sigilli e vittoria", "Ogni Leader ha 2 Sigilli. Ogni attacco riuscito contro il Leader ne spezza uno; senza Sigilli il Leader resta in gioco, ma il prossimo attacco riuscito lo sconfigge: servono 3 attacchi riusciti.\n\nUn attacco intercettato non toglie Sigilli. Se devi pescare da un mazzo vuoto perdi. Due vittorie simultanee: pareggio.", ["S01-007", "S01-024"]],
]

var page := 0
var holder: Control


func _ready() -> void:
	theme = UIKit.theme()
	UIKit.background(self, Color(0.4, 0.7, 1.0), false)
	UIKit.top_bar(self, "TUTORIAL", func(): UIKit.go(get_tree(), "menu"))
	holder = Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	page = clampi(int(UIKit.profile().pd.data["tutorial"].get("pages_seen", 0)), 0, PAGES.size() - 1) if not UIKit.profile().pd.data["tutorial"].get("done", false) else 0
	_show()


func _show() -> void:
	for ch in holder.get_children():
		ch.queue_free()
	var vs := get_viewport_rect().size
	var p: Array = PAGES[page]
	var t := UIKit.title("%d / %d · %s" % [page + 1, PAGES.size(), p[0]], 36)
	t.size = Vector2(vs.x, 50)
	t.position = Vector2(0, 84)
	holder.add_child(t)
	var body := UIKit.label(p[1], 20, UIKit.TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.position = Vector2(60, 150)
	body.size = Vector2(vs.x * 0.5 - 40, vs.y - 260)
	holder.add_child(body)
	var x := vs.x * 0.5 + 40
	for pid in p[2]:
		var cv := CardView.new()
		cv.interactive = false
		cv.setup(pid, Vector2(170, 238))
		cv.position = Vector2(x, 160)
		holder.add_child(cv)
		x += 186
	var nav := HBoxContainer.new()
	nav.position = Vector2(vs.x * 0.5 - 230, vs.y - 90)
	var prev := UIKit.button("Indietro", func():
		page = maxi(0, page - 1)
		_show(), Vector2(200, 60))
	prev.disabled = page == 0
	nav.add_child(prev)
	var last := page == PAGES.size() - 1
	nav.add_child(UIKit.button("Fine" if last else "Avanti", func():
		if last:
			UIKit.go(get_tree(), "menu")
		else:
			page += 1
			_show(), Vector2(260, 60)))
	holder.add_child(nav)
	var tut: Dictionary = UIKit.profile().pd.data["tutorial"]
	tut["pages_seen"] = maxi(int(tut.get("pages_seen", 0)), page + 1)
	if page == PAGES.size() - 1:
		tut["done"] = true
	UIKit.profile().pd.save()
