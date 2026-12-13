extends Control
## Tutorial di Multiverse (regole 0.8, 13/12/2026): 8 pagine brevi con carte d'esempio e, alla fine,
## una partita guidata contro la CPU con un consiglio alla prima occasione di ogni mossa.
## Il vecchio Tutorial spiegava il Digital TCG 1.x (Block, 2 Sigilli): è nella storia git.

const PAGES := [
	["Lo scopo", "Ognuno guida un Champion protetto dai Sigilli (4 o 5, li vedi accanto a lui).\n\nOgni attacco riuscito contro il Champion spezza un Sigillo. Quando non ne ha più, il colpo successivo vince la partita.\n\nChi inizia ha un Sigillo in meno: così nessuno parte avvantaggiato.", ["E0-L01", "E0-L02", "E0-L03"]],
	["Il turno e il DP", "A inizio turno scegli come usare i 2 Punti Sviluppo (DP):\n• 2 Energia;\n• 1 Energia e 1 carta;\n• pesca 3 carte e mettine 1 in fondo al mazzo.\n\nL'Energia base cresce da sola di 1 a turno, fino a 10, e si ricarica ogni turno. Quella dei DP vale solo per il turno in cui la prendi.", []],
	["Le carte", "Personaggi: costo, ATK e DEF. Entrano esausti (salvo RUSH) e attaccano una volta per turno. Il campo ha 5 posti: se è pieno, il nuovo Personaggio prende il posto di uno dei tuoi.\n\nTecniche: MAIN si giocano nel tuo turno, REACTION quando ti attaccano.\n\nEquipaggiamenti: uno per Personaggio, restano finché resta lui.", ["E0-002", "E0-016", "E0-054"]],
	["Attaccare", "Si attacca dal terzo turno di gioco. Tocca un tuo Personaggio pronto, poi il bersaglio.\n\nIl combattimento è a soglia: se l'ATK raggiunge la DEF, il bersaglio è distrutto. Contro il Champion serve un'ATK almeno pari alla sua. Non ci sono danni da contare.\n\nSul bersaglio una scritta ti dice prima come andrà: Distrugge, Sopravvive, −1 Sigillo, Non basta.", ["E0-009", "E0-037"]],
	["Il contrattacco", "Chi viene attaccato risponde solo con COUNTER (usa la sua ATK) o SPIKES (usa la sua DEF): se basta contro la DEF di chi attacca, lo distrugge.\n\nAnche il Champion con COUNTER contrattacca, ma solo se è pronto: se nel tuo turno non attacca con lui, resta in guardia.", ["E0-006", "E0-033"]],
	["Difendersi dalla mano", "Quando ti attaccano puoi usare le carte in mano:\n• BLOCK aggiunge DEF;\n• REACTION ha il suo effetto;\n• la Guardia: scarti un Personaggio da costo 1 (+2 DEF) o da costo 2 (+1 DEF) per fermare l'attacco.\n\nTenere qualche carta in mano non è tempo perso.", ["E0-048", "E0-001"]],
	["I tre archetipi", "ASSAULT attacca forte e presto.\nDOMINION costruisce muri e risponde.\nDECEPTION sposta gli attacchi e disturba.\n\nOgnuno ne batte uno e soffre l'altro: DOMINION batte ASSAULT, ASSAULT batte DECEPTION, DECEPTION batte DOMINION.", ["E0-L01", "E0-L02", "E0-L03"]],
	["Prima partita", "All'inizio puoi rimettere nel mazzo le carte che non vuoi e pescarne altrettante, una volta.\n\nContro la CPU puoi annullare l'ultima mossa del turno. Su PC: Spazio finisce il turno, 1-9 scelgono le carte, Tab gli attaccanti, Ctrl+Z annulla.\n\nPronto? Prova la partita guidata: ti do un consiglio alla prima occasione di ogni mossa.", []],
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
	var t := UIKit.title("%d / %d · %s" % [page + 1, PAGES.size(), tr(p[0])], 36)
	t.size = Vector2(vs.x, 50)
	t.position = Vector2(0, 84)
	holder.add_child(t)
	var body := UIKit.label(tr(p[1]), 20, UIKit.TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.position = Vector2(60, 150)
	body.size = Vector2(vs.x * 0.5 - 40, vs.y - 260)
	holder.add_child(body)
	var x := vs.x * 0.5 + 40
	for pid in p[2]:
		var cd: Dictionary = MVCards.leader(pid) if String(pid).contains("-L") else MVCards.card(pid)
		var cv := MVCardView.new().setup_card(cd, Vector2(170, 238))
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.position = Vector2(x, 160)
		holder.add_child(cv)
		x += 186
	var nav := HBoxContainer.new()
	nav.position = Vector2(vs.x * 0.5 - 230, vs.y - 90)
	var prev := UIKit.button(tr("Indietro"), func():
		page = maxi(0, page - 1)
		_show(), Vector2(200, 60))
	prev.disabled = page == 0
	nav.add_child(prev)
	var last := page == PAGES.size() - 1
	nav.add_child(UIKit.button(tr("Guided match") if last else tr("Avanti"), func():
		if last:
			_guided_match()
		else:
			page += 1
			_show(), Vector2(260, 60)))
	holder.add_child(nav)
	var tut: Dictionary = UIKit.profile().pd.data["tutorial"]
	tut["pages_seen"] = maxi(int(tut.get("pages_seen", 0)), page + 1)
	if page == PAGES.size() - 1:
		tut["done"] = true
	UIKit.profile().pd.save()


## Partita guidata: il tuo mazzo ASSAULT contro DOMINION, CPU facile, consigli attivi (mv_battle: mv_tutorial).
func _guided_match() -> void:
	UIKit.profile().match_config = {"mv_deck": "A1", "mv_cpu_deck": "D1", "difficulty": "easy", "mv_tutorial": true}
	UIKit.go(get_tree(), "mv_battle")
