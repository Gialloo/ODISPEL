# Novità

## 0.67.0 · Il quartiere ha un suono

- **Musica del quartiere**: il titolo, la strada, le scene e il finale non sono più muti. Un lo-fi notturno che cambia dosaggio con la schermata (tema al titolo, batteria in strada, solo tappeto sotto le scene) senza mai ripartire da capo.
- **Mentre si legge** una battuta la batteria e il tema si fanno da parte.
- **Voci nei dialoghi**: ognuno ha il suo tic mentre compaiono le lettere (Saul basso, Rio alto, Echo digitale). Si spegne nelle Impostazioni, «Voci nei dialoghi».
- **Pulsanti e strada**: ogni pulsante risponde con un suono, e avvicinarsi a qualcosa da guardare si sente.
- Tutto sintetizzato da `tools/gen_suoni.py` (CC0), circa 1 MB in più.

## 0.66.3 · Più fluido

- Niente più scatti a ogni cambio di turno: i ritratti di chi gioca dopo si caricano in anticipo.
- L'ingresso in battaglia (anche con l'attacco a sorpresa) e i cut-in ULTIMATE e del colpo finale sono molto più rapidi.

## 0.66.2 · Fumetti più grandi

- I fumetti del combattimento sono più grandi e il testo resta sempre dentro.

## 0.66.1 · Correzione

- Sui telefoni con notch il fumetto di Echo ora resta allineato al testo.

## 0.66.0 · Regia in stile Persona 5

- **Regia** in stile Persona 5 nei combattimenti.
- **Saul**: le sue skill si vedono con il visore notturno.
- **Lance**: le sue skill si vedono su un monitor di sorveglianza.
- **COMBO** compare solo quando il colpo va a segno; le sinergie compaiono solo nel turno giusto.
- Lo schermo intero ora rispetta la zona sicura, e il numero del turno è più grande.

## 0.65.0 · Ritocchi dell'8/11 (HUD, modelli 3D, regia)

- **HUD**: i comandi sono disposti a croce, con ULTIMATE speculare a SKILL e GUARDIA speculare ad ATTACCO. RAPIDO compare accanto al nome. SINERGIA si vede per circa 2,5 secondi e poi sparisce.
- **HUD**: durante la presentazione del boss le schede del party sono nascoste. I nomi delle mosse sono più grandi e stanno in basso. Echo e i fumetti tornano in alto a sinistra.
- **HUD**: la chat di Rio sta sopra la barra RITMO/ARDORE.
- **Zona sicura**: tutto l'HUD sta a 10 px dai bordi e, sul telefono, resta fuori da tacca e angoli.
- **ORDINE e DEBOLE A**: ORDINE mostra anche i nemici normali. DEBOLE A mostra solo il colore.
- **Modelli 3D**: un personaggio rialzato da Nox torna in piedi, e i compagni nascosti tornano visibili quando parte l'azione.
- **Regia**: la camera segue il colpo dell'ultimate. Quando il nemico colpisce un solo personaggio, l'inquadratura mostra chi viene colpito. Le scosse sono più leggere e il drone di Saul è più leggibile.

## 0.64.0 · HUD Combat 2.0, gerarchia a 4 livelli

- **Pannello del nemico** in alto: PV grandi, equilibrio più discreto e prossima mossa in evidenza, con il volto del nemico.
- **Pannello del personaggio**: ritratto un po' più discreto, comandi non scelti su una lastra leggera e, su PC, il numero del tasto separato dall'icona.
- **Squadra e ORDINE**: barre della vita più spesse e tutte della stessa lunghezza, PV critici in rosso, mirini piccoli quando il colpo prende tutti. ORDINE mostra il volto del nemico.
- Echo sta sopra la descrizione.

## 0.63.0 · Cornici HUD dei personaggi

- **Cornici nuove** per Saul, Rio, Lance e Nox nell'HUD di battaglia, ciascuna con il suo colore.
- **COLORI** nel menu pausa.
- I comandi tornano come nella 0.58; ORDINE sta più in alto.
- x1, AUTO e pausa stanno in alto a sinistra; REC e CAM non ci sono più.
- PR #75.

## 0.62.0 · Nuovo HUD di battaglia

- **Ritmo di squadra**: una barra mostra quanto è carica la squadra (CALMO, ACCESO, INCANDESCENTE, APICE).
- **Prossima mossa**: una targa dice cosa farà il nemico al turno dopo: tipo di attacco, colpo FORTE, MARCHIO o SANGUINA, STORDITO, e segna i ritratti presi di mira.
- Ogni parte nuova si può spegnere nelle Impostazioni.
- Dettagli in `docs/HUD_0.61.md` (PR #73).


## 0.61.0 · Modelli 3D dai ritratti ufficiali

- **Lance, Nox, Rio e Saul**: i modelli 3D sono rifatti a partire dai ritratti ufficiali dell'autore (PR #68).
- **Nox**: gonna lunga fino alle caviglie, come nel design ufficiale (PR #69).
- **Saul**: cappotto verde (PR #70).
- Solo modifiche grafiche (`data/cast_visual.gd`, `scripts/v3/anime_builder.gd`): le regole del combattimento non cambiano.

## 0.60.1 · Rio, design ufficiale

- **Ritratto di Rio**: nell'HUD di battaglia e nella barra della squadra c'è il design ufficiale disegnato dall'autore (maschera a croce, maglia viola). Il ritratto è fermo come quelli di Lance, Nox e Saul; il disegno di prima, con testa, busto e sciarpa animati, è conservato nella cartella del progetto.
- **Varianti di Rio** (ferito, ombra, K.O., pausa, caricamento...): restano spente come dalla 0.44 e sono ancora del disegno di prima; vanno ridisegnate prima di riaccenderle.

## 0.60.0 · Feedback degli amici e Nox disegnata a mano

- **Ritratto di Nox**: nell'HUD di battaglia c'è il disegno a mano dell'autore, fermo come Lance e Saul; anche il volto piccolo della squadra viene dal nuovo disegno.
- **HUD di battaglia**: la tendina delle abilità sta sopra le barre del boss, cartellino compatto, chat di Rio leggibile.
- **Camera**: regia morbida in battaglia, meno giri e scatti (feedback dei tester).
- **QTE**: presentazione cinematica prima dei minigiochi, con le battute approvate.
- **Impostazioni**: il pannello non si rimpicciolisce più quando premi un tasto.
- **Prove**: 32 test su 33 verdi (resta il test dei dialoghi, già rosso nella 0.59.0: espressioni «sorpresa»/«sorriso» e colori di Echo e del Distributore).

## 0.59.0 · Lance e Rio anche nel codice

- **Id canonici**: nel codice, nei dati, nei dialoghi e nei file dei ritratti i personaggi si chiamano `lance` e `rio` (prima `ferri` e `zecca`). Le battute di Lance che usavano già il nome nuovo ora mostrano il suo ritratto.
- **Salvataggi**: le partite salvate con le versioni precedenti si caricano da sole con i nomi nuovi (livelli, equipaggiamento e storia restano).
- **Prove**: 31 test su 32 verdi (resta il test dei dialoghi: espressioni «sorpresa»/«sorriso» e colori di Echo e del Distributore da sistemare); atto 1 completo in AUTO.

## 0.58.0 · Dialoghi dell'Atto 1

- **Revisione narrativa**: integrate le battute approvate e gli ampliamenti dei personaggi nell'Atto 1, compreso il finale del Capitolo 4 (Il Varco e Il Crollo).
- **Continuità del cast**: le scene aggiornate riportano gli interlocutori e le battute nell'ordine approvato; JSON e generatore restano sincronizzati.


## 0.57.0 · Lance e Saul disegnati dall'autore nell'HUD

- **Nuovi ritratti di Lance e Saul** nell'HUD di battaglia e nel volto piccolo della squadra, disegnati a mano dall'autore. Sono fermi: niente respiro né animazioni, entrano con la lastra e restano immobili.
- **Correzioni**: il gioco tornava a non compilare per un errore nella telemetria del Soccorso (`react_bonus`); corretto anche il salvataggio in JSON della telemetria della strategia. 26 test verdi.

## 0.56.0 · RITMO: salvataggio con la parata, bonus dei livelli e tecniche APICE

- **La parata salva anche l'Ardore**: il colpo annunciato del boss toglie Ardore (6, o 12 se pesante); con la parata buona se ne perde la metà, con la perfetta niente (sui colpi pesanti si salva meno). Un salvataggio a testa per round.
- **I livelli del RITMO danno bonus**: ACCESO +1 Riserva, INCANDESCENTE +1 pressione a ogni colpo, APICE danni ×1,10 e +1 EN a tutti. In APICE ognuno ha anche il suo: Lance +1 pressione, cure di Nox ×1,25, Hype di Rio +50%, Saul +1 EN sul primo colpo debole del round. Se il livello scende, i bonus spariscono subito.
- **Tecnica APICE per personaggio**, sulla prima azione dopo aver raggiunto APICE: Lance «FINE DELLA CORSA» (toglie equilibrio), Saul «COLPO PERFETTO» (critico sicuro ×1,3), Rio «IN DIRETTA MONDIALE» (Hype pieno), Nox «TURNO DI NOTTE» (cura tutta la squadra). Torna riconquistando APICE.
- **Prove**: 25 test verdi (`test_v3_ritmo.gd` esteso); simulatore: 100% di vittorie sui boss, scontri un po' più brevi (media 4,6 → 4,5 round).

## 0.55.0 · Fase 3 del combattimento: BREAK a finestra e stabilità del nemico

- **Il BREAK dura 3 azioni degli eroi** contro i boss (2 contro i frammenti), non più «fino a fine round». Solo i turni ordinari consumano la finestra: l'azione che rompe, lo SLANCIO, le reazioni e i turni del boss no.
- **Il boss si rimette in piedi un terzo alla volta**, a ogni sua azione; finché non è in piedi non si rompe di nuovo. I frammenti si riprendono subito.
- **La pressione non va persa**: quella fatta durante il BREAK e il recupero resta da parte (pressione latente) e alla ripresa il boss riparte già incrinato.
- **SBILANCIAMENTO**: un'Interruzione riuscita lascia il boss sbilanciato per i due colpi dopo (+10% danno, +20% pressione).
- **L'attacco di squadra resta**: parte quando un eroe rompe il nemico nel suo turno.
- **Prove**: 25 test verdi (`test_v3_break.gd` esteso); simulatore: 100% di vittorie sui boss, durata media degli scontri invariata.

## 0.54.0 · Fase 2 del combattimento (SLANCIO per personaggio), RITMO di squadra nel motore, ritratti nuovi

- **SLANCIO per personaggio**: ogni eroe ha il suo SLANCIO a round (prima era uno per tutta la squadra). Scatta col colore vincente, col secondo punto debole del boss e anche sulla Scheggia. KO e rianimazione non lo azzerano. Pronto nel motore lo SLANCIO protetto, per i boss che diventeranno invulnerabili (Fase 5).
- **Una sola regola per la debolezza**: il timbro DEBOLEZZA appare anche sul secondo punto debole, come già contava per il BREAK.
- **RITMO di squadra (fase R1)**: nel motore c'è la barra di squadra (Ardore e livelli CALMO, ACCESO, INCANDESCENTE, APICE). Ancora senza grafica né bonus. La rimonta sotto il 30% dei PV si chiama ora GRINTA.
- **Ritratti a livelli** di Lance, Nox e Saul nell'HUD, dalle bozze approvate dall'autore.
- **Prove**: 25 test verdi (nuovi `test_v3_slancio.gd` e `test_v3_ritmo.gd`); simulatore: 100% di vittorie su tutti i boss dell'atto 1.

## 0.53.0 · Fase 1 del nuovo combattimento: la Timeline basata sulla velocità

Dal piano del combattimento (decisione D1 dell'autore): i turni si calcolano dalla VEL, ogni round.

- **Chi tocca lo decide il tempo**: ognuno (eroi, boss, scheggia) ha l'istante del suo prossimo turno e dopo l'azione si riprogramma in base alla VEL e al peso della mossa (ATTACCO e GUARDIA 100, FIRMA 110, ULTIMATE 130).
- **I veloci giocano subito**: se il turno di un eroe veloce torna prima che uno lento abbia giocato, lo gioca subito. Il round si chiude quando tutti e quattro hanno fatto il loro turno; i nemici possono agire due volte in un round, o nessuna.
- **SLANCIO**: l'azione rapida resta, e in più ritarda un po' il turno dopo di chi la usa.
- **Il ritmo del boss resta leggibile**: la prossima mossa si annuncia subito dopo la sua azione, Guardia, scudi e reazioni durano fino al suo colpo, e il cambio di fase occupa il boss come un'azione (gli eroi rispondono prima della mossa nuova).
- **D5**: oltre la fine dell'atto 1 la VEL dei nemici cresce col livello come quella degli eroi (New Game+).
- **Prove**: `tests/unit/test_v3_timeline.gd` (nuovo) e tutti i test verdi; simulatore: 100% di vittorie su tutti gli scontri dell'atto 1, come nella 0.52.0.

## 0.52.0 · Fase 0 del nuovo combattimento (esce con la Fase 1): il giro dei turni nel motore

Dal piano del combattimento (audit del 4/11/2026, approvato dall'autore): niente regole nuove, si prepara la Timeline.

- **Il giro dei turni sta nel motore** (`scripts/engine/battle_flow.gd`): ordine per velocità, azione rapida dello SLANCIO subito dopo, vantaggio/agguato del primo round, turno dato alla tecnica a due. Prima era nella scena della battaglia e il simulatore ne aveva una copia sua.
- La battaglia (`battle3d.gd`) e il simulatore (`tools/v3_bilancio.gd`) chiedono al motore «chi tocca adesso?»: si gioca lo stesso combattimento di prima.
- **Prova**: `tests/unit/test_v3_flusso.gd` gioca 180 scontri col giro vecchio e con quello nuovo, con gli stessi semi, e gli eventi sono identici. Il simulatore dà gli stessi numeri prima e dopo.

## 0.52.0 · Fase 1 del game director: HUD a tre livelli, feedback, archetipi dei nemici

Dalla Review 01 del game director (4/11/2026): prima si consolida il nucleo del combattimento, senza sistemi nuovi.

- **HUD a tre livelli**: ogni elemento dell'HUD di battaglia ha un livello (1 priorità: vite, chi agisce, comandi, prossima mossa del nemico; 2 contesto; 3 atmosfera: diretta, cartellino CAM, battute, timbri). Mentre scegli il livello 3 si fa da parte: la chat della diretta tace, il cartellino «CAM nn» non copre la squadra, le battute aspettano la mossa. Durante le mosse torna tutto.
- **Leggibilità sul telefono**: testo dei livelli 1 e 2 almeno 16 px nella vista di base (24 px veri su un 2400×1080), prossima mossa del nemico 18; barre della vita e dell'equilibrio del nemico più alte con la scritta più grande. Un test controlla che nessun testo dell'HUD di battaglia torni sotto il minimo.
- **Feedback**: la guardia mancata del tutto dice IN PIENO; un colpo preso tutto dallo scudo dice BLOCCATO (prima uno 0); EQUILIBRIO -n più grande, giallo quando ne toglie tanto.
- **Reazione al colpo per personaggio**: Lance alza la guardia e non arretra, Nox si piega e si chiude, Rio perde l'equilibrio e ne fa una posa, Saul la scampa per un pelo.
- **Archetipi dei nemici**: ogni nemico dell'atto 1 pone un problema (aggressore, difensore, interruttore, predatore, distorsore) ed Echo lo dice a inizio scontro, già la prima volta («Carica il ROSSO: rompilo prima che scatti»).
- **La Scheggia è una predatrice**: negli scontri a due punta chi ha meno vita, quindi abbatterla prima o proteggere il ferito è una scelta vera (prima puntava a caso). Il bilancio in AUTO non cambia.
- Prove: `tests/unit/test_v3_livelli.gd`, `tests/unit/test_v3_archetipi.gd`, `tools/v3_tre_livelli.gd` (caso peggiore mentre scegli, a tre risoluzioni), `tools/v3_reazioni_colpo.gd`.

## 0.51.0 · Suono, colpi finali, battute di squadra

- Ritratto di Rio a livelli nell'HUD di battaglia: testa, capelli e sciarpa che respirano.
- Colpo finale diverso per ogni nemico: ogni Anomalia muore a modo suo, come l'oggetto che è (il Semaforo impazzisce e cade, la Cassaforte sputa monete, la Cabina squilla e crolla...).
- Battute a fumetto della squadra in battaglia (critici, K.O., compagni a terra, il colpo finale mentre la squadra festeggia), senza fermare il gioco.
- Il titolo della copertina è la frase di chi dà il colpo finale: Rio «K.O. IN DIRETTA · NO CLICKBAIT!», Lance «OBIETTIVO NEUTRALIZZATO» o «MINACCIA NEUTRALIZZATA», Nox «CE L'HO FATTA! · ORA UN MERITATO RIPOSO», Saul «UN ALTRO COLPO ANDATO A SEGNO».
- Il combattimento non è più muto: ogni colpo si sente e il suono segue la parola a fumetto (TAP colpo secco, ZAP colpo grosso elettrico, BAM critico, CLANG scudo e parata, THUD colpo subito, PLING cura, SWISH schivata, KRAK il vetro del BREAK con la botta nei bassi).
- Suonano anche il cambio di telecamera (scatto e statica, leggero), il +1 COMBO (un blip che sale di tono a ogni colpo), il K.O. (segnale perso), il cut-in dell'ULTIMATE, l'attacco di squadra, il colpo finale, il turno, i comandi e la fine della battaglia (motivetto di vittoria o di sconfitta).
- Musica di battaglia a quattro strati sempre a tempo: tappeto e basso sempre, ritmo pieno da 2 COMBO, arpeggio da 3, melodia da 5. Col BREAK entra tutto per qualche secondo; quando il nemico agisce la musica scende piano, non si spegne di colpo. Due brani: uno per strada (La minore, 128 bpm) e uno per i boss dentro le Anomalie (Re minore, 140 bpm). Si abbassa sotto il cut-in e il colpo finale.
- IMPOSTAZIONI: volume della Musica e degli Effetti sonori (100%, 70%, 40%, spento).
- Tutti i suoni sono nostri: li genera `tools/gen_suoni.py` (solo numpy e ffmpeg, licenza CC0). Si ritoccano lì e si rigenerano, come i dialoghi.

## 0.50.0 · Combattimento più spettacolare

- Ingresso in battaglia «nastro strappato»: toccando un nemico per strada l'immagine si disturba come una VHS che si inceppa, poi si strappa in diagonale e la battaglia esce dallo strappo (una sola lettura dello schermo, nessun costo durante lo scontro).
- Boss a due fasi: a metà vita la telecamera va sul boss, l'Anomalia si squarcia (lo stesso strappo) e sotto l'arena è già cambiata: nebbia e luce del colore del boss, il boss con un alone che pulsa, e il cut-in «FASE 2» col nome della mossa nuova. Contro i nemici minori restano solo colore e luce. In FASE 3 l'alone diventa rosso.
- Inquadrature firmate delle abilità: Rio in verticale come una sua diretta (LIVE e spettatori), Lance nel mirino dell'autovelox, Nox dal basso in controluce, Saul dall'alto come un drone.
- L'arena reagisce: sui colpi forti i neon perdono un colpo; col BREAK la pioggia si ferma a mezz'aria per un attimo e le insegne si incrinano.
- Vittoria come copertina di un video di Rio: la squadra in posa, titolo in maiuscolo, durata vera dello scontro, barra rossa e visualizzazioni che salgono (fino a 32). Un tocco la salta.
- Prove: `tools/v3_strappo.gd` (ingresso) e `tools/v3_fase.gd` (boss a due fasi).

## 0.49.0 · Disturbo del cambio di telecamera

- Torna il disturbo della 0.47 (fondo bianco, blocchi 8-bit, barre di colore), ma più leggero: bianco al 42% invece del 90%, blocchi più trasparenti e un poco più brevi, sopra la carrellata fluida della 0.48.

## 0.48.0 · Telecamera fluida

- Cambio di turno senza scatti: la telecamera fa una carrellata morbida ad arco da un personaggio all'altro, dalla presentazione al primo personaggio, dal personaggio al nemico e ritorno (prima era un taglio secco coperto dal disturbo).
- Ogni spostamento della telecamera parte e frena dolcemente (molla smorzata al posto dell'inseguimento che partiva a tutta velocità); anche guardia e cure arrivano e tornano con una carrellata.
- Disturbo del cambio di telecamera più leggero: niente fondo bianco, blocchi 8-bit a metà opacità e più brevi, linea e fasce più tenui. Il BREAK resta pieno com'era.

## 0.47.0 · Tutto il combattimento nuovo anche contro i boss

- I boss si combattono dentro le Anomalie, dove la telecamera di Echo spegneva tutto: ora anche lì ci sono il cambio di telecamera coi blocchi digitali e il cartellino CAM, la presentazione del nemico, SEGNALE PERSO / RECUPERATO, i disturbi del BREAK, PARATA PERFETTA, ZOOM x2 e Rio in diretta. A riposo resta «NESSUN SEGNALE».
- Presentazione del nemico: la telecamera parte già sul nemico e non torna più sulla vista generale (prima cambiava due volte); il primo turno taglia su chi agisce. C'è anche nelle lezioni (resta saltata nel tutorial del menu e con «salta i cut-in»).
- Prestazioni: le lettere grandi del cartellino si preparano al primo disegno (erano uno scatto dell'ingresso); nelle Anomalie il mirino tremante si ridisegna 15 volte al secondo invece che a ogni fotogramma.
- Prova: `tools/v3_boss_prova.gd` (scontro col boss come nella storia) e `tools/v3_telecamere.gd -- <cartella> pc anomalia_rossa`.

## 0.46.0 · Personaggi a colori nel BREAK

- BREAK e attacco di squadra: la scena si sbianca e si sfoca, i personaggi della squadra restano nitidi e a colori sopra (seconda telecamera solo per loro, `scripts/v3/char_pop.gd`, accesa solo in quei momenti).

## 0.45.0 · Rio celeste e il nuovo BREAK

- Nuovo ritratto di Rio dell'autore (IMG_1789, contorno celeste fatto da lui: niente contorno aggiunto) e volto piccolo ritagliato perche' si veda il viso.
- Cambio di telecamera tra i personaggi: per un attimo il segnale salta con i blocchi digitali del BREAK.
- Prestazioni: lo shader del BREAK non calcola piu' le crepe normali e legge meno pixel; la cornice della telecamera si ridisegna solo quando qualcosa si muove.
- Solo il Rio grigio nell'HUD: varianti spente (i file restano, `RitrattoVarianti.attive`), niente Rio nel caricamento (solo la scritta), nella pausa e nel cut-in dell'ULTIMATE.
- Respiro piu' leggero e solo in scala dal basso: il ritratto non si stacca piu' dal bordo; entra dal basso dietro alla lastra.
- Cambio di personaggio con una lama chiara che attraversa la lastra.
- BREAK rifatto sui riferimenti dell'autore: grandi schegge spostate con filo bianco e inchiostro, scena sbiancata con sfocatura radiale arcobaleno (il centro resta nitido), fogli bianchi che volano, poi un lampo di blocchi digitali e la scena torna con qualche riga fuori posto.

## 0.44.0 · Le dieci facce di Rio

- Nuovo ritratto di Rio nell'HUD (grigio con i riflessi rosso-arancio), contorni rifiniti come il precedente (`tools/rifinisci_ritratto.py`).
- Varianti del ritratto (disegni dell'autore, 3/11/2026), ognuna col suo momento: SKILL e ULTIMATE scelte = ombra con lo sguardo magenta;
  PV sotto il 50% e il 25% = viola e rosso, sempre più scuro (anche il volto nella fila della squadra); BREAK di Rio = fotogramma
  disturbato rosso e blu; K.O. = la sagoma blu sfarfalla e si spegne (SEGNALE PERSO); pausa = Rio scuro sul lato destro; Replica (NG+) =
  skin magenta; caricamento di strada e battaglia = Rio chiaro e olografico, come un ricordo.
- Ritratto vivo: respira, entra storto e si raddrizza con un rimbalzo, scatta in avanti quando scegli un comando, si avvicina sull'ULTIMATE e cambia faccia con un lampo bianco.
- Dietro al ritratto scorrono strisce storte, come i fondali di Persona 5.
- ULTIMATE: sopra la scena il ritratto 2D di Rio (l'ombra con lo sguardo magenta) attraversa lo schermo dentro una fascia del suo colore.
- Gli altri personaggi useranno le stesse varianti appena ci sono i disegni (`assets/portraits/hud/<id>_<stato>.png`), senza codice nuovo.

## 0.43.0 · Battaglia più spettacolare: lo sguardo di Echo
- **K.O. = SEGNALE PERSO**: quando un compagno cade la sua telecamera va in frantumi, il segnale salta e nel REC compare «SEGNALE PERSO · CAM 03 · NOX». Una cura che lo riporta sopra il 50% o il 25% scrive «SEGNALE RECUPERATO».
- **Cambio di telecamera tra i turni**: quando tocca a un altro personaggio il segnale salta per un attimo (linea bianca che spazza, fasce rosse e ciano) e la telecamera è già alle sue spalle; il cartellino della CAM, inclinato alla Persona 5 con l'ombra nel colore del personaggio, entra dal suo lato, resta il tempo di leggerlo ed esce.
- **Colpo finale**: il colpo che abbatte il nemico va al rallentatore, poi l'immagine si blocca su un fermo con ■ STOP, il nome della mossa e chi l'ha fatta.
- **Ingresso del nemico**: prima dei turni la telecamera lo inquadra da vicino col cartellino (nome e classe dell'Anomalia). Saltato nelle lezioni e con «salta i cut-in».
- **Debolezza colpita**: zoom digitale x2 della telecamera di Echo sul nemico, «ZOOM x2 · PUNTO DEBOLE» nel REC.
- **Parata perfetta**: un decimo di secondo di fermo e un'inquadratura stretta su chi para.
- **Rio in diretta**: con l'Hype da 25 in su, sul bordo destro scorrono i commenti dei suoi follower (testi provvisori, da rivedere).
- **Lunga esposizione**: le pennellate di luce di abilità e ultimate restano impresse mezzo secondo.
- Tutto rispetta effetti ridotti, intensità dei lampi e salto dei cut-in. Prova: `tools/v3_telecamere.gd`.

## 0.43.0 · Storia che non si salta e primi 10 minuti
- Il prologo si apre sulla cupola (sei fumetti: cielo rosa, cupola, facce sugli schermi, la foto del tesserino), poi il cartello DUE MINUTI PRIMA e l'apertura dalle 2:58, con una riga nuova di Echo. Nessuna battuta tolta: cambia l'ordine. Sfondo nuovo «piazza» col cielo rosa.
- Battute lunghe divise in due fumetti con le stesse parole, scene lunghe in più tempi col loro riassunto, 10 chiacchiere nuove dentro le Anomalie e 18 negli angoli fuori strada, che partono solo se ci vai.

## 0.42.0 · HUD di battaglia col ritratto 2D
- In basso a sinistra il ritratto 2D di chi è di turno, con i comandi attorno (ATTACCO, SKILL e GUARDIA a sinistra, ULTIMATE a destra, tasti a rombo centrato sul cuore del personaggio, scritte tutte della stessa grandezza), ognuno col suo tasto (1-4 su PC, icona sul telefono) e il nome grande in fondo; in basso a destra la fila dei ritratti della squadra con PV, EN e barrette; sul bordo destro la colonna ORDINE dei turni. Riferimento dell'autore (2/11/2026). Rio ha il ritratto disegnato dall'autore (con contorno e ombra); gli altri sono segnaposto finché non arrivano quelli fatti a mano (guida: `docs/RITRATTI_HUD_PROCREATE.md`). La ruota attorno al personaggio resta nel codice (`Settings.hud_ritratto = false`).

## 0.42.0 · Contatore COMBO
- Quando la squadra colpisce il nemico due o più volte di fila prima che lui agisca, sul lato destro compare «N COMBO» grande, a pennarello (Permanent Marker, licenza Apache 2.0), giallo con contorno nero spesso e ombra del colore di chi ha colpito per ultimo. Si azzera quando il nemico agisce.

## 0.42.0 · Scontri con due nemici: la Scheggia
- In 5 scontri minori su 14, dal vicolo in poi, accanto al Frammento c'è una **Scheggia**: un pezzo più piccolo di un altro colore (vicolo: blu + rossa; galleria: verde + blu; caveau: verde + rossa; tangenziale: giallo + verde e rosso + blu). Strada e incrocio restano a un nemico solo, per imparare.
- La Scheggia ha il 40% dei PV e metà dell'attacco del Frammento, è un po' più veloce e ha il suo turno: un colpo solo sul bersaglio che annuncia a inizio round («Colpirà NOX» sul suo cartellino). Niente equilibrio né BREAK: quelli restano del Frammento.
- **Scelta del bersaglio**: tocca MIRA QUI ai piedi del nemico che vuoi colpire (su PC anche TAB); il mirino si sposta. Abbattere la Scheggia dà +1 Riserva. Si vince quando cade il Frammento: la Scheggia rimasta sola si dissolve.
- AUTO: Ultimate e chi ha il colore vincente sul Frammento colpiscono il Frammento, con il Frammento rotto tutti su di lui, altrimenti prima la Scheggia.
- Simulazione su 40 partite: gli scontri doppi durano 2-2,5 round (i singoli 1,5-2), AUTO vince il 98-100%; gli scontri di sempre danno numeri identici a prima.

## 0.43.0 · Dialoghi alla Persona: AUTO, velocità del testo, REGISTRO
- Nei dialoghi, accanto a SALTA, due tasti nuovi. AUTO: le battute vanno avanti da sole, con una pausa che cresce con la lunghezza della battuta (da 1,1 a 4,5 secondi); resta acceso anche nelle scene dopo e si spegne con lo stesso tasto. REGISTRO (anche col tasto R): riapre le ultime 80 battute lette, anche delle scene prima, con il nome nel colore del personaggio; si scorre col dito e si chiude con CHIUDI. Con il registro aperto la scena non va avanti.
- Impostazioni: «Velocità del testo» (NORMALE, VELOCE, ISTANTANEO) e «Dialoghi automatici» (lo stesso AUTO).
- Perché: chi legge piano non perde le battute, chi legge veloce non aspetta, e chi tocca troppo in fretta può rileggere invece di saltare la scena (feedback degli amici: «si salta la storia»). Nessuna battuta cambiata, nessun passo nuovo.

## 0.41.11 · Saltare le Ultimate ripetute
- Nuova scelta in Impostazioni, «Sequenza ultimate»: MOSTRA (come prima), SOLO LA PRIMA (la scena di ogni personaggio si vede una volta, poi resta solo il nome dell'Ultimate), SALTA (mai).
- Dalla seconda volta, durante la scena compare «TOCCA PER SALTARE»: il tocco c'era già, ora si vede. Il ricordo delle scene già viste vale per tutta la partita, non solo per lo scontro. Quando la scena si salta, si salta anche il lampo nero prima. Il suono resta per dopo (decisione dell'autore, 25/10/2026).

## 0.41.10 · Fase 4: la città che reagisce
- BREAK: oltre all'immagine che esplode, la corrente della strada salta (i neon si spengono, un guizzo, poi tornano), l'etichetta della telecamera dice «IMMAGINE ROTTA» e la lente resta incrinata sul bordo sinistro finché il nemico non si rialza.
- Ultimate: dopo il cut-in la trasmissione perde l'aggancio per un attimo (righe che ondeggiano, una fascia del colore di chi la lancia che scorre), i neon sfarfallano e l'etichetta dice «SEGNALE DISTURBATO».
- Costo quasi zero per il telefono: visibilità di una mesh, un'etichetta e il glitch che c'era già. Con «effetti ridotti» niente distorsione; con i lampi a zero niente distorsione né neon che sfarfallano. Il suono resta per dopo (decisione dell'autore, 25/10/2026).

## 0.41.9 · Fase 5: tecniche combinate
- Tecniche combinate alla Chrono Trigger: due personaggi in campo fanno una mossa insieme. Si scelgono dal menu ABILITÀ di uno dei due (riga «NOME + COMPAGNO», costo «2+2 EN»): costano 2 energia a testa e il compagno ci mette il suo turno, quindi si possono usare solo se il compagno non ha ancora agito nel round. Se non si può, la riga dice perché.
- Le sei coppie: Turno di notte (Lance + Nox, scudo 25% e cura 20% a tutti), Primo piano (Lance + Rio, colpo pesante di Lance, uno di Rio, +25 Hype), Scorta (Lance + Saul, due colpi e -10 equilibrio), Fuori onda (Nox + Rio, cura 30% e +1 energia a tutti), Caffè corretto (Nox + Saul, lo scudo del nemico passa alla squadra e due colpi), Gioco di prestigio (Saul + Rio, due colpi, -5 equilibrio, +15 Hype).
- In scena: timbro col nome della tecnica prima dei colpi, il compagno scatta insieme a chi la lancia, numeri dei due colpi separati. In AUTO l'IA usa quelle di cura quando qualcuno è sotto il 35% (non più di una ogni tre round) e quelle d'attacco a nemico rotto, se nessuno dei due ha l'Ultimate pronta. I valori sono stati alzati dopo il bilancio: con i primi l'IA perdeva il 40% degli scontri.

## 0.41.8 · Fase 3: ogni boss si rompe a modo suo
- Ogni boss dell'atto ha una strada sua verso il BREAK, oltre al colore vincente, detta in un avviso all'inizio dello scontro e tra i suggerimenti di Echo. Semaforo (ROSSO FISSO): equilibrio x2 mentre carica. Cabina (LA CHIAMATA): chi è nel mirino toglie il doppio. Manichino (LO SPECCHIO): cambiare tipo di mossa rispetto al compagno prima vale x1,5, ripeterla x0,5. Cassaforte (LA COMBINAZIONE): senza scudo x1,5, con lo scudo x0,5. Autovelox (IL VERBALE): dopo una parata perfetta il colpo dopo toglie il doppio. Il Distributore resta il boss tutorial, solo col colore. Quando la regola scatta compare un avviso («ROSSO FISSO · equilibrio x2»).
- Le fasi cambiano la domanda: la fase 2 non divora più la Riserva. Da lì in poi, mentre il boss carica un colpo pesante, l'equilibrio scende x1,5 per tutti: rompilo prima che colpisca.
- Scontri minori diversi: il frammento rosso ha la CORAZZA (solo il colore vincente fa danno pieno), il verde le RADICI (ricresce a fine round finché non lo rompi), il blu lo SCATTO (più veloce, colpisce spesso ma si rompe in fretta). Ognuno ha anche un ordine di mosse suo. Gli scontri con due nemici restano per dopo.

## 0.41.7 · Fase 2: SLANCIO con scelta, RITMO per categoria, HYPE con scelta, FINTA
- SLANCIO con scelta: nell'azione extra la Guardia diventa GUARDIA DI SLANCIO, cioè scudo dell'8% dei PV a tutta la squadra e +2 energia invece di +1. Il turno extra fa decidere tra un altro colpo e proteggere tutti. In AUTO si sceglie la guardia se arriva una carica o un compagno è sotto il 50%.
- RITMO per categoria: il +10% al colpo arriva quando cambi tipo di mossa (attacco, abilità, guardia, Ultimate), non più quando alterni due abilità. Sulla ruota i comandi che lo danno sono segnati «RITMO».
- HYPE con scelta: il Gran finale di Rio speso sotto il 50% di Hype è un'«anteprima», con un colpo più debole ma +1 energia e +15% di Ultimate a ogni compagno. Pieno resta il colpo grosso.
- Contromossa invece di tagli: dopo due parate perfette di fila il nemico fa una FINTA e l'impatto arriva più tardi. Chi tocca a memoria è in anticipo, chi guarda il cerchio para lo stesso. Parata di Lance, Pausa caffè ed equilibrio dopo il BREAK restano come sono (decisione dell'autore, 25/10/2026: si limita solo se i test lo dimostrano).

## 0.41.6 · Parata uguale a ogni FPS, finestra AMPIA, timbri in coda
- Il «+HYPE» di Rio compare sopra Rio, al suo posto, e non più sul nemico; i numeri non escono più dal bordo dello schermo.
- Il timbro DEBOLEZZA! sta in basso al centro: in alto si sovrapponeva ai numeri del colpo.
- Parata uguale a ogni FPS: la guardia a tempo si misura in millisecondi veri con l'orologio di sistema, al momento del tocco (prima avanzava a fotogrammi, quindi a 30 fps era diversa che a 120). Finestre: guardia da 300 ms prima a 120 ms dopo l'impatto, perfetta ±80 ms. La pausa ferma l'orologio. Anche il minigioco del battito misura il tocco in tempo vero.
- Nuova impostazione «Finestra di parata: NORMALE / AMPIA»: con AMPIA le finestre sono più larghe del 50% e ogni tocco che vale in normale vale anche lì.
- Niente scritte sopra il cerchio della parata o sopra la ruota dei comandi: mentre c'è il cerchio i timbri si nascondono e tornano dopo; quando si apre la ruota spariscono, e le notizie lunghe (FASE 2, MOSSA RUBATA) vanno tra gli avvisi a sinistra.
- I timbri grandi (DEBOLEZZA!, SLANCIO!, ATTACCO DI SQUADRA, IN DIRETTA) stanno sempre nello stesso punto e si mettono in coda: uno alla volta, mai uno sopra l'altro.

## 0.41.5 · Telefono e ritmo: ABILITÀ che scorre, impostazioni a posto, DEBOLEZZA e SLANCIO
- Menu ABILITÀ: con tante abilità la lista scorre (dito, rotella, frecce) e la spiegazione della mossa resta sempre visibile sotto; le mosse che non avevano un testo ora hanno una spiegazione ricavata dai loro effetti. Sul telefono la scelta avviene al rilascio del dito, così si può scorrere senza lanciare mosse per sbaglio.
- Liste scorrevoli sul telefono (es. SQUADRA): si trascinano col dito anche partendo da una voce, barra 3 px più spessa e 4 px più a destra, contenitore allargato per restare simmetrico.
- IMPOSTAZIONI: il pannello sta sempre al centro e dentro lo schermo (prima, sul telefono, usciva in basso a destra); in pausa i foglietti sotto si nascondono finché è aperto.
- Ritmo della battaglia: il colpo alla debolezza ferma il tempo per un istante con il timbro DEBOLEZZA!; lo SLANCIO ha un suo momento (camera alle spalle, timbro grande, chi agisce ancora e cosa può fare); dopo ogni azione una pausa diversa per tipo di mossa; in AUTO si vede chi tocca prima che agisca.

## 0.41.4 · Correzioni dal telefono e ABILITÀ FIRMA
- Sotto ABILITÀ nella ruota resta solo «MOSSE»: niente EN, perché la mossa si sceglie dopo.
- Telefono: il menu ABILITÀ si apre davvero (il tocco arrivava due volte, come tocco e come clic, e la seconda volta lo richiudeva).
- In pausa spariscono mirino, comandi e menu ABILITÀ; tornano alla ripresa.
- Comandi più puliti: via i puntini di vernice e l'arco bianco attorno al personaggio.
- Boss alti (Semaforo e simili): il cartellino con vita ed equilibrio va di fianco alla figura invece di coprirla.
- ABILITÀ FIRMA: in battaglia si usano tutte le abilità sbloccate; quella equipaggiata in pausa > SQUADRA è la firma del personaggio e rende di più a seconda della mossa: costa 1 EN in meno (mosse da 2 EN o più), fa +25% di danno (mosse d'attacco economiche) oppure dà uno scudo del 10% dei PV (mosse di supporto economiche). Nel menu ABILITÀ è segnata con FIRMA.

## 0.41.3 · HUD alla Persona: scena libera, menu ABILITÀ, limite FPS
- FPS: si sceglie il limite nelle impostazioni (30, 60, 120, 240); su PC parte da 120, sul telefono da 60.
- Battaglia, HUD più pulito ispirato a Metaphor e Persona 5: CONFERMA e la descrizione della mossa in basso a sinistra (su PC il clic finiva sulle reazioni), reazioni in alto a destra, barra rapida più piccola, squadra più compatta.
- Comandi più chiari: ABILITÀ come parola grande col nome della mossa sotto, stella per l'Ultimate con l'arco di carica.
- Menu ABILITÀ alla Persona 5: si apre dal comando, elenca le mosse sbloccate con icona, costo e spiegazione; il clic sulla mossa la lancia. Tolto il tasto CONFERMA.
- Sotto ogni comando una parola che spiega cosa fa: COLPISCI, MOSSE, SCATENA, DIFENDITI.
- Camera alla Persona: squadra più larga e più lontana dal boss, comandi a sinistra del personaggio, il nemico resta libero e in luce.
- Durante le mosse l'HUD sparisce: restano nome della mossa, effetti e vite. Il cartellino del nemico sta sopra la sua testa.
- Avvisi in un posto solo con icone (catena per legami e impulsi) e meno testo; chi è di turno resta in luce.

## 0.41.2 · Ultimate fluida
- **L'Ultimate si muove fluida come il resto del gioco**: particelle, fiamme, sfondo, posa e camera a ogni fotogramma (prima 12 al secondo, si vedevano a scatti). La camera fa una lenta spinta in avanti. Per non pesare sul telefono il personaggio stilizzato si ridisegna solo durante la posa e le fiamme si calcolano solo vicino alla sagoma.

## 0.41.1 · notte urbana e neon
- **Nuovo stile grafico**: città e arene di notte, quasi al buio, accese da pochi neon verdi, ciano, blu e rossi, con riflessi sul pavimento bagnato e pioggia fine. I personaggi hanno un controluce forte e staccano dal buio. La Cupola magenta resta, lontana.
- **Onomatopee a fumetto**: TAP, BAM, CLANG, KRAK, SWISH, PLING... piccole, scritte a mano con il contorno ciano-magenta, vicino al colpo.
- **Glitch** rosso-ciano un istante sui colpi forti e sulle rotture (spento con gli effetti ridotti).
- **Ultimate più fluida sul telefono**: l'effetto si ridisegna solo quando cambia e gli shader si preparano a inizio battaglia; Lance più leggibile.

## 0.41.0 · demo più leggera: tutorial a rate, HUD una cosa per volta, Ultimate in stile Edgerunners
- **Tutorial spezzato**: nella storia le spiegazioni non arrivano più tutte nel primo scontro (erano dieci). Arrivano due alla volta, quando servono: schermo e ATTACCO nel primo, GUARDIA e ABILITÀ col Distributore (e a vittoria esperienza e SQUADRA), mossa annunciata e guardia a tempo nel primo scontro del capitolo 1, poi reazioni e rottura, poi ULTIMATE ed extra. Il primo scontro picchia piano ed è più corto. Il TUTORIAL dal menu resta completo. Chi aveva già fatto il vecchio tutorial non rivede niente; nella Replica le spiegazioni non tornano.
- **HUD una cosa per volta**: la ruota dei colori è chiusa in un tasto COLORI (chi colpire lo dice già DEBOLE A sotto il nemico) e, aperta, spiega a parole chi batte chi; mentre parla Echo spariscono x1, AUTO e pausa (non si sovrappongono più al SALTA); il consiglio del primo turno compare solo quando non ci sono le spiegazioni; HYPE sulla scheda di Rio compare quando sale; al massimo due avvisi insieme.
- **Ultimate di Nox in stile Edgerunners**: nel cut-in Nox diventa un ritaglio a toni piatti in gradiente azzurro-blu notte con bordo caldo e contorno corallo, su retino ciano-viola, raggi gialli, solidi colorati che esplodono a scatti e fiamme a tre colori. Si salta al tocco; con gli effetti ridotti è più leggera.
- **Lo stesso cut-in per tutta la squadra**: Lance in rosso, Rio in viola, Saul in verde, Nox in blu; raggi gialli, fiamme e bordo caldo uguali per tutti.
- Dialoghi: Rio davanti alla mossa annunciata («Raga, quindi la riga rossa in alto non era pubblicità?»), perché ora la spiegazione arriva dopo il Distributore.

## 0.40.0 · sblocchi fino al livello 100 e New Game+ fino a NG+10
- **Si sale fino al livello 100** (prima il tetto era 30 e l'ultimo sblocco all'11). Tra il 14 e il 100 ognuno dei quattro sblocca 15 cose nuove, a turno: 3 abilità (14, 35, 65), 3 Ultimate (25, 55, 100), 3 reazioni personali più forti (20, 45, 80), 3 tratti (18, 40, 75) e 3 sinergie (coppie nuove al 30, terzetti al 50, tutti e quattro al 90 con «Il rituale della notte»).
- **New Game+ (Replica della diretta) fino a NG+10**: si ricomincia l'atto con la squadra com'è (livelli, mosse, sblocchi, mosse rubate). Nella NG+1 i nemici vanno dal livello 14 al 24, poi +9 livelli a giro; nella NG+10 dal 95 al 100. La decima si può rigiocare quanto si vuole.
- **Molta più esperienza nella Replica**: x2 nella NG+1 e +25% a ogni giro (x4,25 nella NG+10), finché la squadra non è tre livelli sopra i nemici. Simulato: il 100 arriva verso la fine della NG+9.
- **Nemici tarati per i livelli alti**: fino al 12 non cambia niente; oltre, crescono come la squadra. Il +15% a giro della Replica si ferma al quarto giro (dopo la durezza la portano i livelli).
- Menu SQUADRA: al 100 la barra dice LIVELLO MASSIMO; la lista delle scelte si apre su quello equipaggiato.

## 0.39.0 · feedback visivo più chiaro (stile Persona) e disturbo sul Break
- **Disturbo del segnale**: il nemico in BREAK e i compagni KO si riempiono a lampi di rumore statico a quadretti, che appare e sparisce come la telecamera di Echo che perde il segnale.
- **DEBOLE A**: sotto il nemico, ??? finché non lo scopri, poi il colore e chi ce l'ha; sulla card di quel personaggio compare ▲.
- **Minaccia leggibile**: la prossima mossa del nemico sta su una lastra storta, rossa piena se il colpo è FORTE, gialla quando è stordito.
- **Ordine dei turni a lastre**: chi agisce ha la lastra piena del suo colore.
- **Scia sulle barre PV**: si vede quanto ha tolto il colpo; la barretta ULTIMATE diventa gialla quando è pronta.
- **Avvisi e comandi**: gli avvisi su lastra scura non finiscono più sotto la ruota; i comandi non disponibili restano leggibili e dicono in rosso perché.
- **Minigiochi ed esplorazione**: TOCCA QUI non è più tagliato dalle card; obiettivo e azione vicina su lastra, l'azione scatta quando cambia.

## 0.38.0 · HUD essenziale street/pop, Break che si sente, minaccia del nemico a terra
- **HUD più essenziale** (Persona 5 + Jet Set Radio): il comando scelto diventa una lastra piena del colore del personaggio con la parola in nero; la squadra senza pannelli grandi, volto in cornice storta e numeri grandi su un fondo nero leggero; REC CAM in alto a sinistra sopra TURNO n, che conta i turni.
- **Attacco di squadra al BREAK**: ogni compagno colpisce più forte (più del doppio) e la barra del nemico scende a ogni colpo, col nome e il danno; poi il totale.
- **Minaccia del nemico a terra**: cerchio luminoso sotto chi dichiara; contro tutti un semicerchio che passa sotto i cerchi della squadra, contro uno un cono che si ferma sul cerchio del bersaglio.
- **Chi parla ha il suo fumetto**, come Echo, con ritratto e bordo del suo colore.
- **Vetro rotto sulle card**: sotto un quarto dei PV o al KO la card si crepa come la telecamera di Echo.
- **Il nemico preso di mira brilla**, anche quando la scena si scurisce per l'ULTIMATE.

## 0.37.0 · comandi alla Persona 5 / Metaphor
- **Comandi accanto a chi è di turno**: la camera mette il personaggio a sinistra e il nemico a destra; ATTACCO, ABILITÀ, ULTIMATE e GUARDIA sono parole grandi inclinate con l'iniziale enorme, su una macchia di vernice spray del colore del personaggio. Si tocca una volta per scegliere e una seconda (o CONFERMA) per lanciare.
- **Luce ed energia**: dal tasto scelto escono raggi di luce interi, un filo d'energia parte dal petto del personaggio; con l'ULTIMATE la scena si scurisce attorno a lui, arrivano le bande nere e il personaggio si accende col suo colore.
- **HUD**: i consigli li dà Echo in un fumetto in alto a sinistra; la squadra in basso a destra ha i ritratti e i numeri grandi.
- **Prestazioni**: vernice, raggi ed energia sono disegnati in un colpo solo e ridisegnati solo quando cambiano.

## 0.36.0 · grafica rifinita: Break col vetro rotto e feedback di ogni azione
- **BREAK col vetro rotto**: quando l'equilibrio del nemico va a zero il gioco si ferma un istante, lo schermo si crepa partendo dal nemico e le schegge con il bordo luminoso volano verso di te. Poi la scritta BREAK su una lastra storta, con sotto cosa succede al nemico. Anche l'attacco di squadra ha la sua versione corta.
- **Sai sempre cosa fare**: a ogni turno la card di chi agisce scatta e prende la freccia ▶, TURNO DI entra grande nel colore del personaggio, il mirino si aggancia al nemico e il comando che scegli scatta prima di partire.
- **Sai sempre cosa hai fatto**: EFFICACE e DEBOLE con freccia e numero grande, anello verde sulle cure, K.O. grande su chi cade.
- **Reazioni più chiare**: titolo grande e scritte TOCCA QUI, LASCIA!, TOCCA TOCCA!, ORA!, e la barra del tempo diventa rossa alla fine.
- **HUD**: barra dell'equilibrio più alta e leggibile, gialla e pulsante quando il BREAK è vicino; i pannelli entrano con uno scatto a inizio battaglia.
- **Prestazioni**: gli effetti nuovi restano accesi solo durante il loro momento (vetro circa 1 s), niente effetti a schermo intero sempre attivi.

## 0.35.0 · tutorial, livelli e menu SQUADRA, reazioni nuove
- **Tutorial di combattimento**: la prima battaglia in strada (e la voce TUTORIAL nel menu) spiega una cosa alla volta, quando serve: attacco, guardia, abilità, il colpo annunciato, la guardia a tempo, le reazioni, la rottura, l'Ultimate e il resto. Lo raccontano Echo e la squadra, con le loro battute.
- **Livelli ed esperienza**: ogni scontro, piccolo o boss, dà esperienza. A fine battaglia le barre si riempiono e si sale di livello in automatico, come in Persona 5, con gli sblocchi scritti sotto (abilità, Ultimate, reazioni, tratti e sinergie a coppie).
- **Menu SQUADRA** nella pausa (Rio si mette al centro): i quattro a sinistra, a destra statistiche e cinque spazi da equipaggiare. Le modifiche fatte in battaglia valgono dal prossimo scontro.
- **Reazioni con quattro minigiochi**: SCHIVA (tocca il lato della freccia), COPRI (tieni premuto e lascia nella fascia), FERMA (tocca a raffica), SOCCORRI (tocca col battito del cuore). Riuscita vale di più, sbagliata vale meno ma funziona lo stesso.
- **Attacco di squadra leggibile**: ROTTURA!, poi la cornice REC con i nomi della squadra in basso; ognuno entra e colpisce a turno con il suo numero, e alla fine il totale dei danni. Un tocco lo accorcia.
- **Saul ladro gentiluomo**: Mano lesta ruba lo scudo del nemico; poi si sbloccano Tasche piene (più esperienza per tutti), Il trucco del mago (ruba una mossa al nemico, per sempre: la può equipaggiare chiunque) e Il colpo del secolo. Più danno di base.
- **Nox cura davvero**: Pausa caffè cura molto di più e anche il secondo ferito; si sbloccano Camomilla (cura tutti) e Turno doppio.
- **Correzioni**: l'Ultimate lanciata fuori turno che mandava KO il nemico bloccava la partita (ora arriva la vittoria); nei vicoli stretti la telecamera non finisce più dentro i muri.
- **Prestazioni**: meno lavoro per ogni fotogramma negli attacchi di squadra (caratteri precaricati, cerchi e pannelli riusati).

## 0.34.1 · il pulsante di aggiornamento compare davvero
- **Aggiornamenti**: il gioco legge la nuova versione dal repository pubblico, perché la pagina itch protetta da password non la comunicava. Da questa versione in poi il pulsante verde AGGIORNA compare da solo nel menu.

## 0.34.0 · combattimento con più tensione, Replica della diretta
- **Il boss gioca davvero**: barra di equilibrio più lunga e recupero dopo la rottura, quindi gioca il doppio dei turni. A metà PV entra in **FASE 2** con una Furia da leggere e fermare.
- **Reazioni con la Riserva**: quando il boss carica un colpo compaiono SCHIVA, COPRI, FERMA e SOCCORRI. Con la barra piena l'**Ultimate si lancia anche fuori turno**.
- **SLANCIO**: colpire il boss col colore vincente regala mezzo turno, una volta per round. La ruota dei colori è sempre visibile in alto a destra.
- **Fermo immagine**: alla rottura la squadra attacca insieme e la telecamera di Echo congela la scena (si salta con un tap).
- **Ruoli più chiari**: Saul resta il più letale ma non da solo; la Veglia di Nox scatta e il suo caffè dà scudo ed energia a tutti. Impulso dà il nome a combo, rottura e riposo; i boss gialli hanno un secondo punto debole; la diretta di Rio si vede nella telecamera.
- **Replica della diretta**: a fine atto si rigioca con i legami già stretti, le scelte da rifare e nemici più duri a ogni giro.
- **Telefono**: le impostazioni (dal menu e dalla pausa) ora stanno intere sullo schermo; avvisi in battaglia più corti.

## 0.33.2 · kit dei personaggi, battute più secche, aggiornare è più semplice
- **Ogni personaggio combatte a modo suo** (kit presi da archetipo, oggetto e fazione). Lance protegge: Copertura prende il colpo diretto a un compagno, il Braccio della Legge spezza l'equilibrio. Saul sfrutta l'occasione: Testa o croce (testa critico, croce energia a un compagno) e Il colpo grosso, che ruba lo scudo del nemico. Rio fa spettacolo: Inquadratura e Gran finale crescono con l'Hype. Nox evita la fatica inutile: Pausa caffè cura chi serve o la fa riposare, Rispondo io rialza un compagno KO. Ognuno ha anche un tratto passivo, scritto in battaglia.
- **Effetti visivi nuovi**: pennellate di luce del colore di chi colpisce su Abilità e Ultimate, scintille d'impatto, un cerchio di luce sotto chi è di turno e due fotogrammi al buio prima dell'Ultimate. La cupola magenta resta in cielo per tutto l'atto, le esplorazioni si vedono dal mirino delle telecamere di Echo (dentro le Anomalie «NESSUN SEGNALE») e la maschera di Rio resta incrinata dal capitolo 3 in poi.
- Battute delle Ultimate di Saul e Nox scelte dall'autore, e nuove battute dell'autore nei dialoghi (lo «sbirro magico», Saul e la radio di Astrid, il rifugio).
- Tutti i dialoghi e le chiacchiere riscritti con le regole dell'autore: niente spiegazioni, botta e risposta secchi, ogni battuta fedele al personaggio. Esempi: «C'è una cupola sopra la città e tu pensi ancora alle strisce pedonali?» «Sì.»; «Ma sul pacco c'era scritto "Documenti!".» «Ma che razza di documenti porti in giro?!»
- Indizi più asciutti («Uno scontrino per terra. Prezzo: un'anima. Non dà resto VIOLA.»).
- **Avviso di aggiornamento**: all'avvio il menu controlla su itch.io se c'è una versione nuova. Se c'è, compare il pulsante verde «AGGIORNA ALLA …» che apre la pagina del gioco. Su Android la nuova versione si installa sopra la vecchia, senza disinstallare.
- Le scelte nei dialoghi non si sommano più rigiocando una scena (prima, alla seconda volta, partivano entrambi i rami).
- La vittoria si salva appena compare il pannello: chiudere il gioco lì non fa più rigiocare la battaglia.
- Il tasto indietro chiude prima Capitoli e Impostazioni, poi esce.
- Dissolvenze e lampi non rallentano più quando la battaglia è a velocità diversa.
- Esplorazione: la pausa si apre anche con un dito già sul joystick, e la telecamera non resta «agganciata» dopo un dialogo.
- Leggibilità sul telefono: testi di battaglia, pausa, riassunti e titoli più grandi; pulsanti spenti leggibili; sulle carte c'è scritto il colore di ognuno (RIO · VIOLA); i compagni troppo vicini alla telecamera si nascondono invece di coprire la scena; schermata finale centrata.

## 0.33.1 · Guardia a tempo e battaglie più veloci
- **Guardia a tempo** (idea approvata dall'autore, da Expedition 33): quando parte il colpo annunciato del nemico compare un cerchio. Tocca lo schermo al momento giusto per incassare meno danno e caricare l'Ultimate; con il tocco perfetto contrattacchi.
- Pause più brevi tra un'azione e l'altra: si guarda meno e si agisce di più.

## 0.33.0 · revisione con la bibbia di lavoro, climax al loro posto
Revisione di tutto il gioco con la bibbia di lavoro (`BIBBIA_DI_LAVORO.md`) e le decisioni dell'autore del 19/10.
- Finale: quando Echo spegne la città per farli scappare non torna come prima. Si riaccende nel telefono di Rio ma di lei resta solo il nucleo, un puntino di luce: per riaverla servono pezzi (telecamere rotte, circuiti) e i frammenti delle Anomalie. È il piccolo sacrificio deciso dall'autore e l'aggancio per il seguito.
- Varco più corto (da 49 a 36 battute): via le ripetizioni, restano il tradimento di ognuno e il salvataggio di Rio. «Le promesse erano false. Questa no.» ora arriva solo al casello, dove pesa di più.
- Riprendendo una partita a metà area si torna dove si era, con gli indizi trovati e i nemici battuti (prima si ripartiva dall'inizio dell'area e gli indizi andavano persi). Il salvataggio scatta su ogni indizio, prima di ogni battaglia, uscendo dal menu e quando il telefono mette l'app in pausa.
- L'avviso del boss segreto (l'Osservatore) nomina chi verrà colpito davvero: la telecamera colpisce in base alla vita del momento, non il bersaglio estratto a inizio turno.
- Tipografia scelta dall'autore: dialoghi e chiacchiere in Merriweather, nomi e titolo in Libre Caslon. Testi più leggibili sul telefono.
- La cupola è magenta (#E83DCE), il colore della magia nella palette dell'IP.
- Fluidità: gli shader del gioco si preparano nel menu. Prima il telefono li compilava al primo colpo, al primo bagliore e alla prima telecamera incrinata, con uno scatto proprio nei momenti forti. Lo shader della telecamera rotta non si ricompila più a ogni battaglia.
- Tolti i pezzi rimasti della direzione medievale scartata (elmo, grata, mantello) dal costruttore dei personaggi.
- Nuovo `tools/v3_prestazioni.gd`: misura chiamate di disegno, primitive, nodi e caricamento di ogni area e arena.
- Chiave di firma Android nuova (la vecchia è andata persa): chi ha la 0.32.0 deve disinstallarla una volta prima di installare questa.
- Capitolo 3: la maschera di Rio si incrina invece di cadere. Da lì si vede un occhio; Rio non è ancora pronto a toglierla e nessuno insiste. Toglierla sarà il climax del suo arco.
- Varco: Lance usa il braccio per salvare Rio, ma Echo inceppa le telecamere della piazza e il braccio lo vede solo il gruppo. Astrid non lo classifica come Anomalia davanti al paese. Mostrarlo a tutti sarà il climax dell'arco di Lance.
- Capitolo 5 allineato: sul cartellone dei ricercati Lance è «Disertore», non «Anomalia».
- Menu pausa nuovo: la riunione d'emergenza. I quattro si stringono in cerchio e sussurrano mentre il mondo resta fermo, ripresi da una telecamera di Echo. Ogni voce ha il suo padrone (Lance riparte, Nox abbassa il volume, Saul conosce un'uscita) e alla ripresa qualcuno rovina il piano.
- Saul e Rio combattono in modo diverso. Saul, veterano: Colpo basso (sfonda la difesa) e Colpo di fortuna (critico quasi sicuro). Rio, showman: In diretta (marca il nemico e carica i compagni) e Gran finale (tre colpi e tutta la squadra più forte).
- Voci rifinite: Saul parla come un negoziatore (mezze verità, il conto con gli interessi), Rio come un presentatore davanti a un pubblico che non c'è. Lance e Saul sono i veterani che chiudono i combattimenti senza sforzo.
- Gag da fuggitivi che tornano lungo l'atto: il distributore, il divano del rifugio, la batteria di Rio, l'orologio di Lance, il thermos di Nox, i travestimenti, i nomi falsi e il pasto da cinque minuti. Dodici chiacchiere nuove.

## 0.32.0 · la storia riscritta e il capitolo 5
- Nomi nuovi: Ferri ora è **Lance**, Zecca ora è **Rio**. Il Kairos si chiama **Echo**. La comandante di LibraCorp è **Astrid**, il capoturno di Nox è **Strix**.
- Apertura nuova: la racconta Echo dalle telecamere. Presenta i quattro, spiega perché ognuno è in piazza alle tre di notte, poi cala la cupola e gli schermi li accusano. Si capisce subito cosa succede e perché scappano insieme.
- Echo è un personaggio vero: ha un ritratto e parla durante le esplorazioni. Fa a ognuno una promessa su misura (il grado a Lance, le ferie a Nox, la live dell'anno a Rio, le taglie a Saul), ed è per questo che si fidano di lei.
- Il tradimento nel varco: non le servivano quattro fazioni, le servivano quattro persone compromesse che nessuno avrebbe creduto. Ogni promessa crolla davanti a chi l'aveva ricevuta. Poi la cupola viene giù e Lance usa il braccio davanti a tutte le telecamere del paese per salvare Rio.
- Tutti i dialoghi riscritti, circa 500 battute e 80 chiacchiere. Voci più distinte: Saul calmo, mai un punto esclamativo, dà un prezzo a tutto e cita nonne inventate; Rio veloce, sincero, con i titoli dei video e i suoi 32 follower. Il gruppo passa dalla diffidenza alla fiducia, poi rischia la vita l'uno per l'altro (Saul tiene aperta la porta blindata per Rio) e diventa una famiglia.
- Nuova vigilia prima del varco e una serata nuova Nox-Echo.
- **Capitolo 5 · La tangenziale**, subito dopo la caduta della cupola: la tangenziale all'alba, il cartellone dei ricercati, Astrid e Strix al casello e un boss nuovo, l'**Autovelox** (teme il viola). Echo spegne la città per farli scappare.
- Durante i dialoghi le chiacchiere non si sovrappongono più ai ritratti.

## 0.31.2 · correzioni
- Niente più blocchi sul cartello dei capitoli: toccandolo mentre lo schermo schiariva la storia andava avanti ma la schermata restava ferma. E ora il tocco sul cartello funziona davvero (prima si andava avanti solo aspettando).
- La pausa ferma tutto: in esplorazione i frammenti stanno fermi e non possono farti un agguato col menu aperto; E/F non agiscono dietro il menu. In battaglia con la pausa aperta i tasti 1-4, Spazio, AUTO e x2 non fanno partire niente.
- Tornando in un'area dopo una battaglia ci sono 2,5 secondi senza agguati.
- Articoli giusti nei nomi dei nemici («l'Osservatore», «la Cabina è stordita», «attacca per prima»).
- Un dialogo senza testo non blocca più il gioco. Salvataggio letto in modo sicuro anche se rovinato.
- CAPITOLI chiede conferma (secondo tocco) se c'è una partita avviata, perché il salto sovrascrive i progressi.
- I test e il giro automatico di prova usano un salvataggio a parte: non toccano più quello vero.

## 0.31.1 · personaggi moderni, telecamera rotta leggibile, prestazioni
- Personaggi di nuovo urbani e di oggi (il look medievale è bocciato): Ferri in divisa tattica LibraCorp col manganello elettrico, Nox col cappotto lungo delle Civette e il caffè, Zecca con la felpa oversize viola, maschera e sneakers, Saul col bomber verde, cargo, tracolla e il pacco. Ritratti rifatti.
- Tolte le cornici gotiche da menu, dialoghi, cartelli e ultimate.
- Telecamera rotta rifatta:
  - si rompe nel momento esatto del colpo, quando un nemico fa scendere un personaggio sotto il 50% o sotto il 25%;
  - anche quando la squadra manda il nemico in ROTTURA (barra bianca a 0) c'è l'animazione, poi lo schermo torna pulito;
  - sul turno di un personaggio ferito restano crepe sottili, con il centro dello schermo quasi pulito: si legge tutto.
- Prestazioni:
  - il 3D si disegna a risoluzione ridotta (circa 720 righe su telefono, 1080 su PC), l'interfaccia resta nitida;
  - i manichini della galleria si disegnano tutti insieme (da 187 a 113 chiamate di disegno);
  - via la mazza con la catena (11 pezzi mossi a ogni fotogramma), meno carte attorno a Saul.

## 0.31.0 · nuovo stile visivo
- Il gioco segue lo stile deciso dall'autore (docs/STILE_VISIVO.md): silhouette esagerate alla Kingdom Hearts con la resa dei primi Final Fantasy, classi RPG sopra vestiti di oggi.
- Ferri è il cavaliere del disegno dell'autore: elmo d'argento con alette e grata, capelli verdi, armatura a bande, stivaloni con spuntoni dorati, mantello rosso, mazza ferrata enorme su catena e la mascotte con gli occhi.
- Zecca giullare (cappello coi sonagli, scacchi, maschera, sneakers enormi), Saul ladro e giocatore d'azzardo (carte che volano, amuleti), Nox guardiana notturna. Questi tre sono PROVVISORI.
- Per tutti: mani e piedi enormi, busto e gambe sottili, metallo lucido a bande, una sola tinta forte (il colore di battaglia) su base spenta.
- Pose diagonali in battaglia, mai rigidi di fronte.
- Cornici gotiche in filigrana d'argento: menu, dialoghi, cartelli, fine dell'atto e sequenza dell'ultimate.
- Ritratti dei dialoghi rifatti dai nuovi segnaposto. Restano provvisori, in attesa dei modelli della pipeline (TRELLIS.2 + Mixamo).

## 0.30.1 · telecamera rotta
- La battaglia è vista dalle telecamere: quando tocca a un personaggio con pochi PV la sua telecamera si rompe. Sotto il 50% è incrinata, sotto il 25% è in frantumi, con schegge spostate e il nemico che si vede doppio. Quando tocca a chi sta bene, la telecamera torna pulita.
- Ogni personaggio ha la sua telecamera, quindi il suo disegno di crepe. Comandi e barre restano sempre integri.
- Nelle impostazioni: «Telecamera rotta (PV bassi)» per spegnerla. Con effetti ridotti è più leggera, con i lampi spenti non tremola.
- Boss segreto di prova in fondo alla strada del prologo, oltre il distributore: L'Osservatore. Prima chiede se sei sicuro. Porta i personaggi esattamente al 50% e al 25% ignorando scudi e difesa e non uccide mai. Si può rifare quante volte si vuole.

## 0.30.0 · atto 1 completo
- Tutto l'atto 1 giocabile: prologo, quattro capitoli e il finale (Il varco). Circa un'ora di gioco.
- Sei aree da esplorare: la strada, l'Incrocio Nove, il Vicolo delle Civette, la Galleria Lumière, il caveau LibraCorp e tre «interni» delle Anomalie (rosso, blu, verde).
- Cinque boss (Distributore, Semaforo, Cabina, Manichino, Cassaforte) e frammenti d'Anomalia minori che girano per le aree: colpiscili prima che ti tocchino.
- Gli indizi trovati rivelano la debolezza del boss.
- La squadra chiacchiera mentre cammini: fumetti con la faccina, non fermano il gioco.
- Serate al rifugio: scegli chi passa la sera insieme, nasce un legame (+5% attacco alla coppia in battaglia).
- Scelte nei dialoghi (fidarsi del Kairos, la telefonata a Saul) ricordate fino alla fine.
- Salvataggio automatico a ogni passo: CONTINUA dal menu. CAPITOLI per saltare a un capitolo.
- Le voci di due inseguitori (LibraCorp e Civette) preparano il seguito.

## 0.29.2 · cutscene stile Persona
- Dialoghi alla Persona 5: ritratti grandi che entrano di lato, chi ascolta si scurisce, l'espressione cambia a ogni battuta.
- Si parte col botto: la cupola cala sulla città e i quattro si ritrovano in piazza. Poi «Tre ore prima».
- Saul commenta mentre cammini. Due cose da scoprire in strada: una telecamera e un indizio sul distributore.
- Attacco a sorpresa: colpisci il distributore prima che si svegli e parti in vantaggio. Se resti fermo davanti a lui, attacca per primo.
- Se salti un dialogo compare un riassunto. Nelle impostazioni si può spegnere l'attacco a sorpresa per confrontare.
- I ritratti sono provvisori, fatti dai personaggi 3D: verranno sostituiti da quelli disegnati.

## 0.29.1 · personaggi in stile anime
- I quattro protagonisti rifatti in stile anime semplificato: forme morbide, viso a V con occhi anime, capelli a ciocche, contorno pulito.
- Ombre calde sulla pelle, viso senza ombre dure. Ancora segnaposto fatti da codice, in attesa dei modelli veri.

## 0.29.0 · test sul telefono
- Prima prova della V3 in 3D: una strada notturna, Saul in terza persona con la camera alle spalle, un dialogo e un mini combattimento a turni contro il Distributore con i quattro protagonisti.
- Comandi touch (stick, trascina per la camera, tasto azione) e PC (WASD, mouse o Q/R, E).
- Impostazioni: scosse, lampi, sequenza ultimate, effetti ridotti, vibrazione, contatore FPS.
- Se il gioco si chiude da solo, al riavvio il menu dice in che punto era.
