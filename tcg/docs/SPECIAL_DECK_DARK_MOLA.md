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
