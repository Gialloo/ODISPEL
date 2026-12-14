# Multiverse TCG · UI refresh 1.5

Gioco di carte collezionabili digitale, originale, in stile science fantasy. Godot 4.7.2 (Standard, GDScript), renderer `gl_compatibility`, 1280×720 orizzontale, mouse e touch. Tutto offline, nessun denaro reale, nessun pay-to-win.

Ciclo di gioco: **GIOCA → GUADAGNA crediti → APRI buste → COLLEZIONA → COSTRUISCI mazzi → GIOCA**.

## Come si avvia

- Editor: apri la cartella `tcg/` con Godot 4.7.2 e premi Play.
- Windows: `DigitalTCG_Windows.zip` → estrai → `DigitalTCG.exe` (pck incorporato).
- Android: `DigitalTCG_Android.apk` (arm64, orizzontale, firmato v2 con `digital_tcg_release.pem`, che sta solo in `/mnt/project-files/odispel/chiavi/`).
- Web: `DigitalTCG_Web.zip` → servire la cartella con un server HTTP (build senza thread, funziona anche senza header COOP/COEP).

## Struttura

```
tcg/
  data/            tutto ciò che si bilancia senza toccare il codice
    cards/set01.json      60 carte (Set 01) con effetti strutturati
    leaders/leaders.json  Razor, Varen, Nyx (passive e tecniche)
    decks/starters.json   tre mazzi iniziali da 40
    expansions/set01.json rarità, probabilità, versioni, prezzo busta
    rewards/rewards.json  crediti per partita e bonus prima vittoria
  scripts/
    core/      CardDB, GameState, EffectManager, RulesEngine, DeckValidator, GameManager
    ai/        AIPlayer (facile, normale, difficile)
    shop/      BoosterGenerator
    economy/   Rewards
    collection/ riepilogo collezione
    persistence/ ProfileData (salvataggio locale con copia .bak) e autoload Profile
    ui/        tutte le schermate, CardView, UnitView, suoni sintetizzati
  scenes/      una scena per schermata
  assets/effects/ shader (arte procedurale delle carte, foil, sfondo)
  tests/       test automatici
  tools/       simulazioni, log di una partita, schermate, controllo script
```

Il motore delle regole non dipende dall'interfaccia: `RulesEngine.decision_kind()` dice che decisione serve (mulligan, scry, scarto, intercettazione, Block, reazione, turno, fine) e `RulesEngine.apply(azione)` la esegue. Interfaccia, IA, test e simulazioni usano la stessa strada, quindi le regole sono le stesse che varranno per il TCG fisico. Il testo delle carte è generato dai dati (`CardDB.describe`), così testo ed effetto non possono divergere.

## Comandi

```
godot --headless -s tests/test_rules.gd           # regole
godot --headless -s tests/test_economy.gd         # economia, buste (100.000 aperture), salvataggi
godot --headless --path . -s tools/simulate.gd -- 100 normal   # partite IA contro IA
godot --headless --path . -s tools/log_partita.gd # una partita raccontata mossa per mossa
godot --headless -s tools/check_scripts.gd        # compila tutti gli script
xvfb-run -a godot --rendering-driver opengl3 -s tools/screens.gd -- /cartella battle 2 auto
```

Esportazione: `godot --headless --export-release "Windows Desktop" export/windows/DigitalTCG.exe` (idem `Android`, `Web`); l'APK grezzo si firma con `python3 ../tools/sign_apk.py raw.apk DigitalTCG_Android.apk <chiave.pem>`.

## Risultati (9/12/2026, misurati, non stimati)

- Test regole: **120 superati, 0 falliti**. Test economia: **37 superati, 0 falliti**. Controllo script: 0 errori.
- 100.000 buste: slot 1-3 Common 75,07% / Uncommon 24,93% (attesi 75/25); slot 4-5 Rare 69,94% / Epic 23,00% / Legendary 7,07% (attesi 70/23/7); versioni Standard 93,96% / Variant 5,04% / Alternative Art 1,00% (attesi 94/5/1); buste senza Rare o superiore: 0.
- Simulazione normale, 600 partite: Razor 46,8%, Varen 47,5%, Nyx 55,8%; 12,8 turni medi; per partita 8,3 Block, 1,0 Reazioni, 2,3 intercettazioni; 0 mazzi esauriti, 0 pareggi.
- Simulazione difficile, 300 partite: Razor 41,0%, Varen 63,0%, Nyx 46,0%; 24,0 turni medi; 31 partite finite per mazzo esaurito.

## Scelte di regolamento prese dove l'handoff non diceva (confermate dall'autore il 9/12/2026)

- L'Energia si ricarica all'inizio del proprio turno e resta disponibile nel turno avversario (per Reazioni e tecniche); non si accumula.
- Tecniche: Razor solo nella fase principale, Nyx solo durante un combattimento, Varen in entrambi; una volta per turno.
- Se un giocatore non ha nessuna Reazione giocabile, la sua finestra passa da sola (ritmo).
- Mulligan: si scelgono le carte da rimescolare e si pescano altrettante carte, una volta.
- Ogni carta ha una versione Alternative Art, così le probabilità 94/5/1 sono esatte. Nomi delle versioni: "Variant Foil" (C/U/R) o "Special Variant" (E/L); "Alternative Art" o "Legendary Alternative Art".
- Profilo iniziale: le carte dei tre mazzi iniziali e 500 crediti (una busta subito).
- Una partita lasciata a metà o riavviata non dà crediti.

## Bilanciamento fatto

Cambiati dati, non regole: Recluta 3/1 con Scatto, Lama Cinerea 5/2, Predone 4/2 con Scatto, Squartatore 6/2, Berserker +2 in attacco, Frenesia e Carica Furiosa +3, Ruggito costo 1, Lama a Plasma costo 1, Scudiero 2/3, Custode e Paladino 3/4, Muraglia 2/6, Mistificatrice 3/3; Scudo Rifrangente e Mantello Fasico non equipaggiano più il Leader. Obiettivo: Assalto più veloce, Guardia meno impenetrabile.

## Versione 1.1 (9/12/2026): arena più leggibile

Richiesta dell'autore: carte, effetti e azioni disponibili si vedevano poco.

- Nuova disposizione dell'arena: a sinistra la carta ingrandita (con una riga che dice cosa puoi farci adesso, o perché no), al centro le file dei combattenti e la mano, a destra cronaca, istruzioni e pulsanti. Il Leader del giocatore è in basso a sinistra.
- Mano più grande (140×196) e intera sullo schermo; la carta sotto il cursore si alza. Le carte che non puoi giocare sono scurite, quelle giocabili hanno il bordo verde.
- Il riquadro delle istruzioni ha un titolo (IL TUO TURNO, CHI ATTACCHI?, DIFENDITI, REAZIONI…) e conta le mosse disponibili: carte giocabili, combattenti pronti, tecnica.
- Sui combattenti: etichetta PUÒ ATTACCARE, abilità in breve (Scatto, In attacco, Intercetta…), bonus +/- accanto ad ATK e DEF, fascia ESAUSTO ben visibile.
- Scegliendo il bersaglio di un attacco si vede l'esito prima di confermare (es. «6 vs 4 · CADE», «-1 SIGILLO», «REGGE»), senza contare Block e Reazioni nascosti.
- Nel Block il riquadro dice se l'attacco passa o regge con i Block scelti.
- Scritte degli effetti più grandi e più lunghe; corretto il «?» nella cronaca quando intercetta un Personaggio che poi cade.
- Collezione e deck builder: anteprima grande della carta passandoci sopra. Menu: i tre Leader in vetrina.
- `tools/screens.gd` ha la modalità `main` per fotografare il proprio turno (mano, carta scelta, attacco).

Test dopo le modifiche: regole 120/120, economia 37/37, controllo script 0 errori.

## Versione 1.2 (9/12/2026): il tavolo di gioco

Richiesta dell'autore: il campo di battaglia deve essere più bello.

- Tappeto da gioco disegnato (`assets/effects/arena_mat.gdshader`): due metà coi colori d'identità dei due Leader, trama esagonale incisa, cerchio al centro che ruota piano, linea d'energia con impulsi che scorrono, bordi in ombra e un riflesso che passa.
- `scripts/ui/table_view.gd`: cornice con angoli dorati, tre slot incisi per lato (con il simbolo del set quando sono vuoti), scritte AVVERSARIO e TU, piedistallo luminoso sotto i Leader.
- Quando scegli un Personaggio da schierare, lo slot dove entrerà pulsa con la scritta SCHIERA QUI.
- Fuori dal tavolo lo sfondo resta il cielo stellato, senza griglia.

Test dopo le modifiche: regole 120/120, controllo script 0 errori.

## Versione 1.3 (9/12/2026): testi leggibili, carte trascinabili, banner delle fasi, fluidità

Richiesta dell'autore: font poco chiari e scritte troppo piccole.

- Font nuovo: Inter (licenza OFL, in `assets/fonts/` con la licenza). SemiBold per i testi, Bold per nomi, numeri e pulsanti, Display Black per i titoli. Si prende con `UIKit.font("text" | "bold" | "display")`.
- Tutte le scritte dell'interfaccia un po' più grandi, con un minimo di 15 px, e un'ombra leggera sotto per staccarle dallo sfondo.
- Carte: illustrazione più bassa per dare spazio al testo, testo a 12,5 px sulla carta intera e mai sotto i 10 px in mano, riquadro scuro dietro il testo, nomi in grassetto con contorno, costo e statistiche più grossi.
- Carte trascinabili (richiesta dell'autore, 9/12/2026): una carta dalla mano si trascina sul campo per giocarla o su un bersaglio dorato; un combattente pronto si trascina su un nemico per attaccare (freccia rossa con l'esito previsto); nella mano si trascina per riordinarla (l'ordine è solo visivo). Nel Block, nelle Reazioni e nello scarto trascinare sul campo vale come scegliere la carta. Il tocco funziona come prima. Prova automatica con eventi del mouse veri: `tools/prova_trascina.gd` (riordino, gioca, attacca: tutte ok).
- Banner al centro del tavolo a ogni cambio di fase, con titolo e una riga di spiegazione: IL TUO TURNO, TURNO AVVERSARIO, INTERCETTA?, BLOCK («Scarta dalla mano le carte che vuoi usare per difenderti…»), REAZIONI, SCARTA.
- Fluidità: le illustrazioni delle carte leggono un rumore precalcolato (una texture condivisa) invece di calcolarlo per ogni pixel; impostazione «FPS massimi» (Automatico, come lo schermo, 60, 120, 144, 240, 360, illimitati). Automatico vuol dire 360 FPS senza V-Sync su PC e la frequenza dello schermo su telefono e browser, dove di più non si può. Input più reattivo (`agile_event_flushing`). Misura: `tools/prestazioni.gd` (nel container il disegno è software, i numeri servono solo a confrontare versioni).
- Arena: nomi dei combattenti a 15 px, abilità a 12 px, etichette che si adattano alla larghezza, bonus +/- con contorno, carta ingrandita più larga (214 px), cronaca e istruzioni più grandi.

## Versione 1.4 (13/12/2026): rifinitura visiva della battaglia

Primo passaggio di restyling dell'interfaccia Multiverse, senza interventi su costi, keyword, combattimento o bilanciamento.

- Pannelli laterali e ispettore carta con superfici più profonde, bordi sobri e accenti oro controllati.
- Pannello delle azioni contestuali separato visivamente dal tavolo: le decisioni e i pulsanti hanno una gerarchia più chiara.
- Pulsanti secondari della battaglia uniformati a uno stile tattico scuro; le azioni principali mantengono l'evidenza oro.
- HUD Energia con maggiore gerarchia tra risorsa disponibile, costo selezionato e gemme; bordo superiore legato alla Fazione.
- Cornice dell'arena rifinita con linea centrale più discreta e dettagli metallici meno luminosi.
- La struttura del campo, le dimensioni delle carte, le zone interattive e i flussi di gioco restano invariati.

Verifica: modifiche revisionate sul branch dedicato; test Godot e controllo visivo runtime ancora da eseguire.

## Versione 1.5 (13/12/2026): restyling carte, Champion e navigazione

Secondo passaggio di restyling, con priorità alla gerarchia visiva e all'uso su schermi piccoli.

- Carte: firma cromatica della Fazione sul bordo, gemma di rarità dedicata, ingrandimento leggero al passaggio del puntatore e mantenimento delle cornici/foil per rarità.
- Champion: anelli di risonanza animati legati al ritmo della firma del Leader; aura con archi e scintille orbitanti, senza intercettare input o cambiare regole.
- Menu mobile: layout verticale scorrevole, vetrina del Champion, wallet che va a capo e sezioni di navigazione a due colonne.
- Scelta del mazzo: anteprime delle carte Leader, indicazione chiara della selezione, descrizione del Champion e impostazioni partita in un flusso adattivo.
- Deck Builder mobile: selezione visiva del Champion, filtri a capo, griglia carte e riepilogo mazzo/progressione nello stesso flusso verticale.
- Galleria Champion: schede più ampie e griglia adattiva a 1/2/3 colonne in base alla larghezza disponibile.

Nessuna modifica a regole, effetti delle carte, costi, keyword o bilanciamento. Verifica visiva e test in Godot 4.7.2 ancora da eseguire.

## Versione 1.6 (13/12/2026): scelte di battaglia più leggibili

- Il pannello delle decisioni contestuali ora scorre verticalmente quando una scelta presenta molte opzioni (per esempio difese, reazioni o selezioni multiple), evitando di coprire mano e tavolo.
- Altezza e area visibile del pannello si adattano allo spazio residuo sotto le istruzioni del turno.
- I pulsanti mantengono il testo completo disponibile tramite tooltip quando la larghezza non consente di mostrarlo interamente.
- Navigazione da tastiera: il focus evidenzia chiaramente il pulsante attivo e il pannello segue automaticamente la scelta selezionata anche quando serve scorrere.
- Nessuna modifica alle risposte disponibili, alle priorità di risoluzione o alle regole: cambia soltanto la presentazione delle scelte.

Verifica runtime e screenshot Godot ancora da eseguire.

## Versione 1.7 (13/12/2026): accessibilità e Deck Builder

- Le carte mostrano un anello di focus azzurro e bianco, distinto dal bordo oro usato per la selezione: tastiera e controller risultano più leggibili anche quando la carta è già selezionata.
- Gli stati vuoti del Deck Builder distinguono tra collezione senza carte e filtri/ricerca che non restituiscono risultati.
- Se la collezione è vuota viene proposto l'accesso allo Shop; se le carte esistono ma non corrispondono ai filtri, è disponibile un comando per azzerare ricerca e filtri.
- Nessuna modifica alle regole di costruzione, ai limiti di copia o alle carte possedute.

Verifica runtime e screenshot Godot ancora da eseguire.

## Versione 1.8 (13/12/2026): ispettore carta leggibile

- Il testo descrittivo, le keyword e le informazioni aggiuntive della carta nell'ispettore laterale ora scorrono in verticale quando superano lo spazio disponibile.
- L'immagine della carta e il nome restano immediatamente visibili; i dettagli lunghi non vengono più tagliati in fondo al pannello.
- La navigazione del contenuto segue il focus da tastiera/controller e non modifica il campo di battaglia né le regole.

Verifica runtime e screenshot Godot ancora da eseguire.

## Versione 1.9 (13/12/2026): gerarchia del pannello Energia

- Il nome del giocatore CPU ha una riga dedicata sopra all'indicatore Energia.
- La testata Energia e il valore massimo sono allineati sulla seconda riga.
- Il nome non collide più con l'indicatore dell'Energia temporanea nella parte inferiore del pannello.
- Nessuna modifica a Energia base, bonus temporanei, costi o ordine di spesa.

Verifica runtime e screenshot Godot ancora da eseguire.

## Versione 2.0 (13/12/2026): tavolo adattivo per telefoni in orizzontale

- Sotto i 520 px di altezza, le fasce dei Leader, le linee dei Personaggi e la fascia centrale ridimensionano le proprie proporzioni.
- Il layout riserva uno spazio minimo alla mano, invece di mantenere altezze desktop che possono spingere le zone inferiori fuori dallo schermo.
- Le carte in mano usano una dimensione minima più adatta agli schermi bassi; la carta selezionata si ingrandisce meno per coprire meno campo.
- Le zone, il numero di slot, le regole e le interazioni restano invariati.

Verifica visiva su dispositivi reali e test Godot ancora da eseguire.

## Versione 2.1 (13/12/2026): pulsanti e pannello azioni su schermi bassi

- Il contenuto del pannello azioni ora usa la stessa larghezza del viewport scorrevole: i pulsanti non eccedono più il VBox e non rischiano di essere tagliati lateralmente.
- Sotto i 520 px di altezza, i testi dei pulsanti usano una dimensione leggermente più contenuta per ridurre le etichette troncate.
- Il pulsante FINE TURNO mantiene un'area tattile ampia, con altezza e corpo del testo adattati agli schermi bassi.
- Le azioni e le regole non cambiano.

Verifica runtime Godot e controllo su dispositivo reale ancora da eseguire.

## Versione 2.2 (13/12/2026): foil premium e impatti più ricchi

- Shader foil multilivello: banda prismatica diagonale, riflesso metallico, luce sul bordo e micro-lampi, con intensità distinta per rarità e variante Full Art.
- Il foil rispetta ora sempre il livello animazioni selezionato (Full, Balanced, Competitive), anche sulle carte in mano; sulle illustrazioni reali resta più delicato ma più leggibile.
- SSR/UR/MR e Full Art hanno una scia luminosa più continua; MR aggiunge scintille sottili sull'illustrazione.
- Le evocazioni aggiungono tacche runiche orbitanti al portale.
- Gli impatti hanno un breve flash radiale; energia e squarci dimensionali ricevono dettagli dedicati.
- L'aura dei Champion ha un'orbita di scintille più articolata.
- Nessuna modifica a regole, valori, bersagli o risoluzione degli effetti.

Test shader e verifica runtime Godot 4.7.2 ancora da eseguire; controllare in particolare leggibilità e prestazioni su telefono.

## Versione 2.3 (13/12/2026): cornici showcase MR e risonanza Champion

- Le carte MR e Full Art con dimensione leggibile ricevono una cornice showcase dedicata: doppio binario interno, sigilli agli angoli, gemme centrali e un punto luce mobile.
- Le MR aggiungono quattro micro-luci orbitanti intorno alla gemma superiore; i dettagli non invadono le aree di nome, illustrazione o testo regole.
- I Champion mostrano quattro glifi di risonanza in orbita intorno al ritratto, con ritmo legato alla firma individuale del Leader.
- Le decorazioni showcase sono limitate alle carte sufficientemente grandi per restare nitide; le miniature mantengono una cornice pulita.
- Nessuna modifica a regole, valori, rarità funzionale o risoluzione degli effetti.

Verifica visiva, shader e prestazioni su Godot 4.7.2 ancora da eseguire.

## Versione 2.4 (13/12/2026): feedback di pescata, rivelazione e combattimento

- La pescata mostra una scia luminosa dal mazzo alla carta appena entrata in mano, con un impulso discreto sul punto di arrivo. La carta resta utilizzabile secondo le normali regole e tempistiche.
- Le carte giocate dalla CPU (Tecniche, Equipaggiamenti e REACTION mostrate in anteprima) ricevono una scansione luminosa e un accento agli angoli durante la rivelazione.
- Gli attacchi mostrano una traiettoria energetica direzionale che anticipa il punto d'impatto; l'effetto è applicato sia agli attacchi del giocatore sia a quelli della CPU.
- La distruzione conserva il proprio stile deterministico per carta e aggiunge un breve segnale comune di rottura, senza cambiare l'esito.
- Evocazione, impatto e manifestazione mantengono le sequenze esistenti, ora coordinate con il nuovo linguaggio visivo.
- Tutti gli effetti rispettano il livello animazioni e la velocità selezionati; nessuna modifica a regole, bersagli, costi, priorità o risoluzione.

Verifica visiva, runtime Godot 4.7.2 e prestazioni su dispositivi reali ancora da eseguire.

## Versione 2.5 (13/12/2026): Premium Product Presentation

Primo passaggio di consolidamento della direzione commerciale: meno stili isolati, più coerenza tra menu, navigazione e galleria Champion.

- Introdotte in `UIKit` superfici premium riutilizzabili: fondi obsidian, bordi metallici sobri, profondità controllata e accenti colore coerenti.
- Introdotti pulsanti premium con stati normal/hover/pressed/disabled distinti; l'oro è riservato alle azioni primarie, mentre le azioni secondarie mantengono il proprio colore di sezione.
- Menu principale: DUEL diventa il fulcro visivo, con trattamento primario condiviso tra desktop e mobile; pannelli di navigazione e gruppi mobile usano superfici coerenti.
- Le voci di navigazione e il comando Back adottano lo stesso linguaggio visivo.
- La galleria Champion usa pannelli premium con accento cromatico legato alla Fazione.
- Nessuna modifica a regole, carte, costi, progressione, economia o flussi di gioco.

Verifica visiva, controllo script e test runtime con Godot 4.7.2 ancora da eseguire.

## Versione 2.6 (13/12/2026): collezione, Deck Builder e Shop premium

Secondo passaggio della presentazione commerciale, dedicato ai sistemi che il giocatore consulta e usa più spesso fuori dalla battaglia.

- Collezione: cornici obsidian con accento della rarità, contatore delle copie possedute e varianti in un chip dedicato; la selezione resta evidenziata senza coprire la carta.
- Pannello dettagli della Collezione e riepilogo del Deck Builder aggiornati alle superfici premium condivise.
- Deck Builder: carte della raccolta presentate in tile incorniciate con accento della Fazione e indicatore copie inserite rispetto al limite effettivo posseduto; miniature, testi e aree interattive restano separati.
- Shop: pannelli booster e finestra elenco mazzo con superfici premium; le carte del reveal booster ricevono una cornice legata alla rarità.
- Nessuna modifica a proprietà, possesso, limiti copie, validazione mazzi, prezzi, probabilità, ricompense o economia.

Verifica visiva, controllo script e test runtime con Godot 4.7.2 ancora da eseguire.

## Versione 2.7 (13/12/2026): battaglia con superfici premium

Terzo passaggio di coerenza visiva, applicato al tavolo e alle decisioni durante la partita.

- HUD Energia: superficie premium con accento della Fazione e maggiore profondità; l'evidenza del turno attivo resta distinta.
- I pannelli dell'ispettore, del registro, delle istruzioni e delle azioni contestuali condividono ora superfici obsidian e bordi metallici.
- Regole rapide, dettagli carta e finestre di conferma adottano lo stesso trattamento premium, mantenendo gli accenti cromatici funzionali.
- I pulsanti contestuali della battaglia condividono superfici e stati premium (normale, hover, pressione, focus e disabilitato), mantenendo gli stessi callback e le stesse scelte.
- I pulsanti e le scelte disponibili non cambiano: nessuna modifica a REACTION, BLOCK, REDIRECT, priorità, fasi, costi, bersagli o risoluzione.
- Nessuna modifica al layout delle zone, al numero di slot o alle dimensioni funzionali delle carte.

Verifica visiva, controllo script, test runtime con Godot 4.7.2 e misurazione prestazioni su PC/mobile ancora da eseguire.

## Versione 2.8 (13/12/2026): audio e impostazioni premium

Quarto passaggio di rifinitura, dedicato alla coerenza dei controlli audio e alla schermata Impostazioni.

- Effetti sonori: rispettano ora sia l'interruttore Audio generale sia il Volume generale, oltre al Volume effetti.
- Musica: aggiunto aggiornamento immediato dei livelli durante la regolazione; il mute arresta la riproduzione e la riattivazione riprende il tema selezionato.
- Impostazioni: aggiunto il controllo dedicato al Volume musica, con aggiornamento in tempo reale.
- Pannelli delle Impostazioni uniformati alle superfici premium condivise.
- Nessuna modifica a contenuti audio, eventi che attivano i suoni, sequenze di gioco o regole.

Verifica audio reale, test runtime e controllo script con Godot 4.7.2 ancora da eseguire.

## Versione 2.9 (13/12/2026): Audio-Visual Identity

Quinto passaggio di presentazione: i segnali sonori seguono gli eventi già prodotti dal motore, senza introdurre nuove condizioni o modificare la risoluzione delle azioni.

- Battaglia: cue dedicati per inizio turno, pescata, attacco, impatto, distruzione, rottura del Sigillo e risveglio del Champion.
- Difesa: REACTION, GUARD/BLOCK e REDIRECT hanno firme sonore distinte dall'attacco.
- Tecniche ed Equipaggiamenti CPU ricevono un cue di giocata sincronizzato con la relativa rivelazione.
- Shop: apertura booster mantenuta; ogni carta rivelata usa un cue graduato per rarità, con una firma speciale per la rarità massima e le varianti premium.
- I suoni usano gli effetti già presenti nel generatore sintetico; nessun asset audio esterno o dipendenza aggiunta.
- Nessuna modifica a regole, carte, trigger, priorità, costi, esiti o ricompense. I suoni sono soltanto feedback successivi agli eventi.

Verifica d'ascolto, test script/runtime con Godot 4.7.2 e controllo mix su PC/mobile ancora da eseguire.

## Versione 3.0 (13/12/2026): Cinematic Experience & Champion Showcase

Sesto passaggio di presentazione: transizioni più fluide tra schermate e una galleria Champion con ingressi visivi scanditi.

- Navigazione: `UIKit.go()` introduce una dissolvenza breve verso il nero e una riapertura progressiva della nuova schermata. La transizione usa un overlay dedicato e blocca richieste duplicate mentre è in corso.
- Durata delle dissolvenze adattata al preset animazioni già disponibile: Completa, Bilanciata o Competitiva.
- La navigazione mantiene le stesse destinazioni e gli stessi callback; nessuna schermata o funzione di gioco viene rimossa.
- Galleria Champion: le carte entrano con un reveal sequenziale, scala morbida e aura di fazione più intensa.
- Ogni anteprima riceve un anello di risonanza coordinato al colore della propria Fazione; gli effetti restano dietro la carta e non intercettano input.
- Layout e dimensioni delle carte, dati dei Leader, statistiche e abilità restano invariati.
- Nessuna modifica a regole, carte, mazzi, economia, progressione o combattimento.

Verifica delle transizioni, test runtime e controllo prestazioni con Godot 4.7.2 su desktop e dispositivi mobili ancora da eseguire.

## Versione 3.1 (13/12/2026): Screen Polish & Quality Assurance

Settimo passaggio: rifinitura responsive delle schermate e revisione statica dei punti di interazione più delicati.

- Collezione mobile: filtri organizzati in un pannello scorrevole, ricerca sempre accessibile, griglia carte adattiva e dettagli/crafting sotto la griglia nello stesso flusso verticale.
- Collezione: campo ricerca mantenuto in primo piano anche dopo il rebuild causato dai filtri; larghezza del pannello dettagli e dei pulsanti adattata ai display stretti.
- Shop: schede di navigazione scorrevoli su display stretti; scaffali Structure/Special Deck consultabili con scorrimento orizzontale; booster impilati verticalmente e contenuti in uno scroll mobile.
- Apertura booster: disposizione 2×4 su schermi stretti e 4×2 su schermi ampi; dimensioni delle carte e pulsanti ricalcolati sullo spazio disponibile.
- Reveal Champion dopo l'acquisto: carte consultabili orizzontalmente su mobile, testo adattivo e pulsante Continua sempre raggiungibile.
- Impostazioni: colonne convertite in flusso verticale su display stretti, pagina scorrevole, righe e slider adattivi; controlli di accessibilità e rete dimensionati per la larghezza disponibile.
- Controllo statico: corretta la chiusura del callback audio del reveal booster; nessuna modifica a regole, carte, costi, probabilità, progressione o ricompense.

**Stato QA:** revisione del codice e coerenza dei layout eseguite a livello sorgente. Compilazione degli script, suite test, screenshot e prova interattiva con Godot 4.7.2 non sono stati eseguiti in questo ambiente e restano necessari prima del merge.

Comandi di verifica da eseguire dalla cartella `tcg/`:

```bash
godot --headless -s tools/check_scripts.gd
godot --headless -s tests/test_mv_rules.gd
godot --headless -s tests/test_mv_cards.gd
godot --headless -s tests/test_mv_effects.gd
godot --headless --path . -s tests/test_economy.gd
godot --path . -s tools/screens.gd -- user://qa_shots mv_collection 2 lang=it
godot --path . -s tools/screens.gd -- user://qa_shots mv_shop 2 lang=it
godot --path . -s tools/screens.gd -- user://qa_shots mv_leaders 2 lang=it
godot --path . -s tools/screens.gd -- user://qa_shots settings 2 lang=it
godot --path . -s tools/mv_screens.gd -- user://qa_shots A2 X1 it
```

Per l'audit visivo, controllare almeno 390×844 mobile, 768×1024 tablet e 1280×720 desktop.

## Versione 3.2 (14/12/2026): tavolo «arena»

Richiesta dell'autore: HUD e qualità grafica come nei TCG digitali moderni (riferimento: Shadowverse: Worlds Beyond, solo le convenzioni del genere, nessuna arte o cornice copiata).

- Palco a tutto schermo (shader `arena_stage`): notte blu, anelli incisi in bronzo e oro che girano piano, tacche runiche, raggi, polvere d'oro; colori dei due Champion in alto e in basso. Un solo passaggio, senza texture.
- Champion al centro in alto e in basso, con accanto lo scudo dei Sigilli (numero grande + una pallina per Sigillo); Mazzo e Scarti accanto.
- Due file di Personaggi compatte e centrate, con un binario d'oro sotto ognuna.
- Colonna destra: contatori della CPU, fascia del turno, Energia della CPU, pulsante **rotondo** di fine turno all'altezza della linea centrale, la tua Energia, poi le azioni.
- Contatori mano/mazzo/scarti agli angoli (CPU in alto a destra, tu in basso a sinistra); mano a ventaglio in basso a destra; dorsi della mano avversaria accanto al suo Champion.
- Ispettore della carta solo quando indichi o tocchi una carta (un tocco sul palco vuoto lo chiude); avvisi e battute al centro del palco.
- La disposizione precedente resta: Impostazioni › «Tavolo classico (disposizione precedente)».
- Prova: `tools/mv_screens.gd` ora risponde anche alle richieste che arrivavano durante la mossa dell'IA (abilità del Champion, contrattacco): prima la partita automatica si fermava a metà. Con `MV_CLASSIC=1` fotografa il tavolo classico.

Verifica: partite intere automatiche con schermate a 1280×720 e 1600×720 (telefono 20:9), tavolo classico ancora funzionante, `check_scripts` senza errori, `prova_trascina` ok, `mv_pad_test` e `mv_hotseat_test` ok. `mv_tap_play_test` fallisce circa una volta su quattro anche sul codice di prima (richieste non gestite dalla prova), non per la nuova disposizione. Da provare su telefono vero.

## Limiti noti

- L'arte è procedurale (shader): nessuna illustrazione vera, nessun asset copiato.
- IA difficile: partite lunghe (24 turni) e Varen favorito al 63%; circa una partita su dieci finisce per mazzo esaurito. Da rifinire con il prossimo giro di bilanciamento.
- Leader e carte hanno nomi segnaposto, non ancora legati all'universo ODISPEL.
- Web: primo caricamento di circa 40 MB (wasm); salvataggio nel browser.
- Non provato su un telefono vero: l'APK è firmato e verificato, ma l'installazione va confermata sul dispositivo.
