# Special Deck DARK MOLA CHAMPIONS (Handover 12-15) · rapporto

Stato: proposta implementata in modo aggiuntivo (via dell'autore, 13/12/2026: «Sì, in modo aggiuntivo»).
Carte E0, regole 0.8 e keyword: invariate. Tutti i test esistenti passano come prima.

## File
- `tools/mv_sd_export.py`: fonte unica dei dati (valori e testi degli handover). Genera:
  - `data/multiverse/sd_dark_mola.json`: 50 carte (SD01-001..018, SD02-001..016, SD03-001..016), 5 token TK-001..005, 3 Leader con stampa N e FOIL (VF), 3 mazzi da 40, 4 prodotti.
  - `data/multiverse/sd_dark_mola.dsl`: righe compatte `ID|NAME|RAR|FACTION|TYPE|COST|ATK/DEF|BLK|KW|EFF`.
- `scripts/multiverse/mv_cards.gd`: carica il file SD; i token stanno a parte (`MVCards.tokens`), i mazzi SD non sono Structure Deck.
- `scripts/multiverse/mv_game.gd`: sezione «Special Deck DARK MOLA» in fondo + piccoli agganci (vedi sotto).
- `mv_ai.gd`, `mv_human.gd`, `mv_battle.gd`, `mv_net_codec.gd`: abilità attivabili e scelta di carte (cima del mazzo, Scarto).
- `mv_economy.gd`, `mv_shop.gd`: scheda SPECIAL DECKS, prodotti e Mega Pack. `mv_deck_builder.gd`: Leader SD se posseduti.
- Test: `tests/test_mv_special.gd` (381 controlli, tutte le 55 carte/token). Simulazione: `tools/mv_sd_balance.gd`.

## Database (cosa mancava nello schema)
- Fazione, Clan, Sottotipi, CARD_ID/PRINT_ID, SET, VERSION, TOKEN_STATUS non esistevano: aggiunti **solo** ai record SD (`faction`, `clan`, `subtypes`, `card_id`, `print_id`, `set`, `version`, `token`). Archetipo: codice esistente `DE`.
- Un parser TCG-DSL nel repository non c'è: il `.dsl` è un'esportazione, il gioco legge il JSON.
- Stampe: carte `-N`; Leader `-N` e `-VF` (FOIL). Una sola identità di gioco per Leader.
- **ATK e Sigilli dei Leader non sono negli handover**: messi provvisori 4 ATK / 5 Sigilli (come THE VEILED REGENT). Da decidere.
- Prezzi, sconti e limiti non inventati: `price` vuoto. Con prezzo vuoto il prodotto si ottiene gratis solo nella Closed Alpha.

## Estensioni alle regole (solo carte SD)
1. **Abilità attivabili** nella Main Phase (Leader, OBSIDIAN PYROMANCER, CROWN OF THE ETERNAL FLAME): si sceglie il bersaglio, poi si paga, poi si risolve. Una volta per turno con il sistema esistente (`use_leader_once`, `use_once`, quindi New Object Rule).
2. **Token**: carte create in campo, non nel mazzo; quando lasciano il Campo spariscono. Niente posto, niente token (non sostituiscono come la regola 0.8 del campo pieno).
3. **Gioca senza pagare** (DARK RECALL): stesse regole di una giocata normale tranne l'Energia.
4. **«Gain Energy»**: Energia temporanea come E0-028, scade a fine turno. Nel motore non esiste una riserva persistente.
5. **Blocco RESTAND**: usa `skip_ready` come E0-079, ma due blocchi sullo stesso Character **non si sommano** (vale un RESTAND). Da confermare.
6. **Leader che non attacca** al prossimo turno del suo controllore; le altre abilità restano.
7. Equipment che danno keyword esistenti (FORTIFY, INTERCEPT): il motore ora legge le keyword anche dall'Equipment per FORTIFY e INTERCEPT (prima solo dalla carta). Nessun effetto su E0.

## Testi: adattamenti minimi
- Prefisso `MAIN —` sulle Tecniche MAIN (come tutte le E0); keyword ripetuta in testa al testo (come E0).
- Nessun nome, costo, statistica, rarità, copia o effetto cambiato.

## Punti da decidere (letture scelte, cambiano con una parola)
- KNIGHT ha RUSH: entra **Pronto** («regole normali»), anche se l'handover dice «enters Exhausted».
- FLAMEBOUND JAILER su un Character Pronto non fa quasi niente (resta Pronto al RESTAND). L'IA lo usa sugli Esausti.
- PAWN con più Construct: si sceglie quale prende +1 DEF.
- «in any order» (WAYFARER, ARTIFICER): le carte vanno in fondo nell'ordine in cui erano.
- DARK RECALL può rimandare in mano anche un token (che sparisce).
- OBSIDIAN OVERSEER: più copie si sommano (come BATTLE STANDARD).

## Bilanciamento: prima misura (IA euristica, 40 partite per verso, seme fisso)
| Mazzo | Vittorie totali | contro E0 | sfide SD |
|---|---|---|---|
| SD01 Kappa Pilgrims | 67% | 53-95% | 28% vs SD02, 23% vs SD03 |
| SD02 Niko Stone | 83% | 70-93% | 75% vs SD01, 73% vs SD03 |
| SD03 Flame Nolan | 73% | 45-90% | 85% vs SD01, 48% vs SD02 |

Lettura: i tre mazzi battono gli Structure Deck E0 (Leader con abilità attiva contro Leader passivi); Niko Stone è il più forte (3,5 token a partita), Kappa Pilgrims il più debole (l'IA usa DARK RECALL meno di una volta a partita). Campione piccolo e IA semplice: **nessun valore cambiato** (protocollo buff/nerf). Proposte da provare una alla volta:
- SD02: CHESSMAKER PAWN a 3 Energia (problema di risorse: token troppo economici).
- SD01: prima migliorare l'IA su DARK RECALL, poi valutare l'abilità a 1 Energia.
- Contro E0: valutare ATK/Sigilli dei Leader SD (oggi provvisori).

## Test eseguiti (Godot 4.7.2, headless)
- test_mv_rules 119/119, test_mv_effects 113/113, test_mv_cards 312/312 (ora anche le carte SD), test_economy 37/37, test_mv_special 381/381.
- Non provati a mano: schermata Store, battaglia con i pulsanti delle abilità, partita online con le carte SD.

## Revisione del 13/12/2026 (dopo la revisione dei quattro mazzi)

Applicato, con la misura dopo ogni passo (`tools/mv_sd_balance.gd -- 40`, 40 partite per verso, IA euristica):
- **Kappa potenziato (richiesta dell'autore):** WAYFARER 2/2, UMBRAL SQUIRE 2/2 e pesca senza scartare, VEILSTEP DUELIST 3/3, ABYSSAL ENVOY -2 DEF, HOLLOW ARCHIVIST guarda 3 carte, BLACK MANTLE +2 DEF, OATHBOUND MEDIUM 3/4. L'IA usa DARK RECALL anche su un Character Pronto se ha in mano un sostituto dello stesso costo. Provati e tolti perché troppo forti (Kappa all'81-83%): +1 ATK a DUSKBLADE, NIGHTFALL, DRAGON e soglie di costo più alte.
- **M1 Sigilli:** Kappa 5, Niko 4, Flame 5 (Flame a 4 crollava).
- **M4 rivista:** solo il modo Leader di CINDER SEAL Esaurisce il Leader. Con M4 intera Flame scendeva al 46%, senza M4 batteva Kappa all'88%.
- **M5:** FLAMEBOUND JAILER sceglie solo un Character Esausto.
- **M3 non applicata:** OVERSEER non sommabile non cambiava nulla in simulazione (69% contro 68%).

Risultato: Kappa 75%, Niko 67%, Flame 53% sulle 440 partite di ciascuno (sfide dirette più E0). Tra loro: Kappa-Niko 60/50, Kappa-Flame 45/48, Niko-Flame 65/53 (prima percentuale col primo mazzo come P0).
Turtlestick SD04: scheda rivista nella cartella del progetto, non implementato.

### BLOCK dalla mano (richiesta dell'autore, 13/12/2026)
Alcune carte già nei mazzi si possono scartare dalla mano, senza pagare Energia, quando il proprio Leader o Character è attaccato: l'attaccante ha -N ATK per quel combattimento. Usa la stessa risposta del BLOCK delle REACTION (una per attacco).
- Kappa (6 copie): UMBRAL SQUIRE ×3 e UMBRAL BLADE ×2 BLOCK 1; NIGHT WITHOUT END ×1 BLOCK 2.
- Niko (10): PAWNSMITH ×3, PAWN FORMATION ×3, PAWN'S ARMOR ×2 BLOCK 1; KNIGHT'S EDGE ×2 BLOCK 2.
- Flame (10): CINDER APPRENTICE ×3, EMBER RESERVOIR ×3, CINDER ARMOR ×2 BLOCK 1; PYRE CHAINS ×2 BLOCK 2.

Simulazione dopo (40 partite per verso): Kappa 74%, Niko 81%, Flame 65%. Tra loro: Niko-Kappa 68/62 (per Niko), Flame-Kappa 63/75 (per Flame), Niko-Flame 63/62 (per Niko). Contro E0 tutti salgono, perché i mazzi E0 hanno meno BLOCK.

Aggiornamento (autore: 12-14 carte con BLOCK per mazzo): Kappa 13 copie (WAYFARER ×2, SQUIRE ×3, ENVOY ×3 BLOCK 1; UMBRAL BLADE ×2, SEVERED FATE ×2, NIGHT WITHOUT END ×1 BLOCK 2), Niko 12 (+ KING'S CROWN ×2 BLOCK 1), Flame 13 (+ ASHEN SENTINEL ×3 BLOCK 1).
Simulazione: Kappa 77%, Niko 79%, Flame 66%.
DARK RECALL (autore, 13/12): dopo il rientro dà anche -1 DEF a un Character avversario. Simulazione: Kappa 79%, Niko 79%, Flame 66%; Kappa-Niko 40/58, Kappa-Flame 33/65. Kappa resta sotto negli scontri con Niko (35/55) e Flame (28/68): più BLOCK non lo cambiano, la causa è altrove (probabilmente l'IA di DARK RECALL).

## SD04 TURTLESTICK (13/12/2026, scheda rivista approvata dall'autore)
- Regola M6: `played_before(p)` e `dm_tech_before(p)` contano le carte giocate dalla mano nel proprio turno (Character, Equipment, Tecniche MAIN). Non contano BURST, giocate da Leader o effetti, token, REACTION. La carta che si risolve non conta se stessa.
- 17 carte (SD04-001..017), Leader SLEIGHT OF HAND (1 Energia + Leader Esausto, pesca 1, serve una Tecnica DARK MOLA prima), prodotto SD-PROD-04 a sé (non nel Mega Pack). FALSE TRAIL usa la regola di E0-077.
- BLOCK dalla mano: GUTTER SHADE, WHISPERGLASS, QUICK FEINT, RAZORLINE (+1), SMOKEWEAVE CLOAK (+2): 13 copie.
- Statistiche: con quelle dell'handover vinceva il 31% (0-8% contro gli altri Special Deck); con +1 ATK e/o DEF ai Character vince il 59% su 480 partite, ma resta sotto gli altri tre negli scontri diretti (23-33%). Costi più bassi a FALSE LEDGER, BLACKOUT e VENOM EDGE non cambiavano nulla e sono stati tolti. Probabile causa: l'IA non sa preparare la sequenza.
- Leader senza illustrazione: usa l'arte procedurale finché l'autore non la manda.

## Bilanciamento dei quattro mazzi (13/12/2026, 100 partite per verso)
Ritocchi: Turtlestick GUTTER SHADE 3/3, CUTPURSE 3/3, VENOM-TIP 4/3, BROKER 3/4, SMOKE-STEP 4/3, COURIER 4/3, BLACKGLASS 5/3, FIXER 5/5; Kappa NIGHTFALL 5/4, ABYSS DRAGON 6/5; Niko PAWN a 3 Energia (M2); Flame ASHEN SENTINEL 3/3. Provati e scartati: IA "apri con una Tecnica" per Turtlestick (peggiorava), OVERSEER non sommabile (nessun effetto), PAWNSMITH a 3, +1 DEF a SYPHONER ed EXECUTIONER (Flame troppo forte).
Media negli scontri tra Special Deck: Kappa 44%, Niko 56%, Flame 51%, Turtlestick 49%. Totale con E0: 76 / 75 / 67 / 70%.
Kappa (autore: migliorare i matchup): ABYSSAL ENVOY 3/3, HOLLOW ARCHIVIST 2/4, BLACK MANTLE 3/5. Kappa contro Niko 52%, Flame 50%, Turtlestick 60% (media 54%); Niko 53%, Flame 46%, Turtlestick 47%.
Flame (autore): EMBER SYPHONER 2/4. Media tra Special Deck: Kappa 53%, Niko 51%, Flame 51%, Turtlestick 45%.
