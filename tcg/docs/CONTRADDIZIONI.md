# Multiverse TCG: riconciliazione delle regole e del motore

**Versione 0.3 (11/12/2026)**, dopo l'«Handoff v1.1 Core Rules & Engine Reconciliation» dell'autore (la 0.2 seguiva il primo handoff).
La versione 0.1 (prima tabella delle 14 contraddizioni) è nella storia git, commit 5e943a0.

Ordine di autorità: decisioni dell'autore, poi documento ufficiale più recente, poi Core Rules Draft, poi STEP, poi il motore.
Il motore implementa il regolamento, non lo decide. Le carte E0 v1.0 non sono state toccate.

## Stato dei 14 punti

| # | Punto | Stato | Cosa fa ora il motore (`tcg/multiverse/`) | Test |
|---|---|---|---|---|
| 01 | Energy non usata | APPROVATO | Resta tra i turni, mai azzerata in End Phase (`energy_carryover=True`) | test_01 |
| 02 | Ordine Start Phase | APPROVATO | DEVELOP (DP e pescate) → RECHARGE (l'Energy dei DP diventa disponibile) → RESTAND (Character e Leader Ready) | test_02 |
| 03 | Energy automatica dal mazzo | APPROVATO (System C) | Nessuna Energy automatica: `auto_resource=False`, `base_energy_start=0`. Tutta l'Energy viene dai DP. `base_energy_max` vale solo se si riaccende la vecchia regola | test_03, test_dp_conversions |
| 04 | INTERCEPT | APPROVATO | Criterio del bersaglio legale (`intercept_mode=literal`): protegge solo se il Character INTERCEPT è un bersaglio legale per quell'attacco | test_04 (×2) |
| 05 | FORTIFY e Citadel Standard | APERTO (verifica fatta) | Testo v1.0 di E0-058: «Equipped Character gets +1 DEF. While it is Ready, other friendly Characters get +1 DEF.» Nel motore: +1 DEF fisso all'equipaggiato, +1 DEF agli altri finché l'equipaggiato è Ready; FORTIFY +1 DEF finché Ready, prima del confronto; BREACH attacca i Ready. Nessuna eccezione aggiunta | test_05 |
| 06 | REDIRECT | APPROVATO | Solo bersagli legali, una volta per attacco; se non c'è alternativa legale l'attacco resta. Tolta l'opzione `any` | test_06 |
| 07 | Contrattacco del Leader | APPROVATO (handoff v1.1) | Il Leader deve essere Ready; ATK ≥ DEF dell'attaccante lo distrugge; non si esaurisce; Sigillo e contrattacco indipendenti. Nota: alle 4:24 sulla scheda avevi scelto «sempre»; l'handoff delle 4:26 dice «solo Ready» e ho seguito l'handoff, il più recente (`counter_requires_ready`) | test_07 (×4) |
| 08 | E0-010 Warpath Captain | GAP DEL MOTORE | Testo v1.0 completo: R, ASSAULT, Character, costo 4, 3/3, nessuna keyword, «When this Character attacks, another friendly Character gets +1 ATK for that combat.» L'altro Character non è nel combattimento, quindi non ha effetto. Proposta sotto | — |
| 09 | E0-049 Silence Decree | GAP DEL MOTORE | Testo v1.0 completo: UC, DOMINION, Technique, costo 3, «MAIN — Choose an opposing Character. It cannot activate abilities until end of turn.» Nessuna carta E0 ha abilità attivate. Proposta sotto | — |
| 10 | Bersagli impliciti | APPROVATO (opzione A) | Ogni selezione specifica è un bersaglio, anche senza la parola «target» (vale Magistrate's Seal, False Identity, Mirror Wraith…). Era già così | test_10 |
| 11 | Once per turn e cambio zona | APPROVATO (opzione A, New Object Rule) | Una carta che cambia zona è un oggetto nuovo: perde i limiti Once per turn e gli effetti della vecchia istanza (`new_object_rule`) | test_11 (×2) |
| 12 | Leader contro Leader | APPROVATO | ATK attaccante ≥ ATK difensore: un Sigillo in meno; nessun contrattacco; i Leader non vengono distrutti | test_12 |
| 15 | Combattimento Character contro Character | APPROVATO (handoff v1.1 §5) | Controlli simultanei: anche il difensore confronta la sua ATK con la DEF dell'attaccante e possono morire entrambi; il Leader che attacca un Character non subisce risposta (`defender_strikes_back`). **Prima il motore non lo faceva** | test_mutual_destruction, test_leader_attack_takes_no_strike_back |
| 13 | Valori obsoleti | DA ARMONIZZARE | 5 Sigilli, 5 Character, 3 archetipi, RUSH, mano 5, un mulligan, Energy conservata | test_14, test_deck_rules |
| 14 | Mano iniziale e mulligan | APPROVATO | 5 carte; un mulligan facoltativo, integrale (tutte e 5 nel mazzo, si mescola, si ripescano 5), nessuna penalità | test_14 |

## Modifiche al codice (changelog motore 0.2)

- `engine.py`: Start Phase riordinata in DEVELOP → RECHARGE → RESTAND, con registro delle fasi (`phase_log`) per i test.
- `engine.py`: nuove opzioni `auto_resource=False` e `base_energy_start=0`; la vecchia risorsa dal mazzo resta solo come opzione spenta.
- `engine.py`: commenti di `RULES` aggiornati con lo stato approvato.
- `effects.py`: REDIRECT usa solo bersagli legali; tolto il ramo `redirect_rule=any` (richiesta dell'autore, punto 06).
- `ai.py`: l'IA calcola i costi giocabili sull'Energy disponibile (non c'è più l'Energy base).
- `tests/test_engine.py`: da 18 a 33 test, tutti superati; 15 nuovi per i test obbligatori dell'handoff.

(changelog 0.2 qui sopra; 0.3 sotto)

## Modifiche al codice (changelog motore 0.3)

- `effects.py`: contrattacco del Leader solo se Ready (`counter_requires_ready`).
- `effects.py`: combattimento Character contro Character simultaneo (`defender_strikes_back`), anche quando l'attaccante finisce a ATK 0.
- `engine.py`: New Object Rule (`new_object_rule`): quando un Character lascia il Field, la carta e il suo Equipment diventano oggetti nuovi.
- `ai.py`: l'IA mette nel conto la risposta del difensore e la condizione Ready del contrattacco.
- `tests/test_engine.py`: 38 test, tutti superati.

## Testi E0 v1.0.1

Le nove correzioni (E0-013, 014, 039, 050, 053, 057, 067, 074, 077) nel catalogo del motore sono le frasi complete che mi hai mandato come v1.0 (es. Misdirector: «This ability cannot redirect an attack that has already been redirected.»). Se le v1.0.1 hanno un testo diverso, mandamele e le metto al posto giusto senza toccare le altre.

## Punti ancora aperti (il motore non è stato cambiato)

2. **05** FORTIFY e Citadel Standard: confermare che contano soprattutto contro BREACH.
4. **Nuovo, Energy «temporanea»**: E0-028 Ember Engine dà «1 temporary Energy». Con l'Energy conservata, quella Energy deve scadere o restare? Ora resta.
5. **Nuovo, Sigilli dal mazzo**: il motore prende i 5 Sigilli dalla cima del Main Deck (System C §6.3), quindi restano 35 carte. Il Draft v0.1 non ne parla: confermare.

## Punto 11 (approvato), esempio

Legare Once per turn **all'istanza sul campo**: se la carta esce e rientra (es. Veil of the Unseen la rimanda in mano e la rigiochi), è un oggetto nuovo e può riusare l'abilità.
Esempi: Mantle (E0-057) usato, il Character torna in mano con Veil e rientra lo stesso turno: con la carta fisica non può riusarlo, con l'istanza sì.
È la regola più comune nei TCG ed è più facile da capire al tavolo. Approvato dall'autore l'11/12 e implementato.

## Proposte per E0-010 e E0-049 (PROPOSTA, canone E0 v1.0 non modificato)

**E0-010 Warpath Captain** (oggi: «When attacking: another friendly Character gets +1 ATK for combat.»)
- A, consigliata: «When attacking: another friendly Character gets +1 ATK EOT.» Il bonus vale per gli attacchi successivi del turno; è la stessa durata (EOT) delle altre carte ASSAULT.
- B: «Whenever another friendly Character declares an attack: it gets +1 ATK for combat.» Funziona, ma si sovrappone a E0-014 Redline Commander.

**E0-049 Silence Decree** (oggi: «MAIN: choose opposing Character; it cannot activate abilities EOT.»)
- A, consigliata: «MAIN: choose opposing Character; its abilities have no effect EOT.» Colpisce carte che esistono già (Crown Arbiter, Misdirector, Grand Illusionist, Mirror Wraith, The Last Bulwark). Nel motore è già simulabile con `silence_blocks_triggered=True`.
- B: lasciarla così e riservarla alle espansioni con abilità attivate.
- Nota: anche E0-083 Perfect Deception dice «activate abilities»; la stessa scelta vale per lei.

## Simulazioni dopo la riconciliazione (IA a euristiche: tendenze, non bilanciamento)

3.780 partite (9 mazzi × 3 economie, 10 per coppia), nessun errore, partite di 14,3 turni in media (da 9 a 28), nessuna sconfitta per mazzo finito.
- ASSAULT vince il 76–91%, DOMINION e DECEPTION il 16–54%. Con sole 2 Energy per turno conviene quasi sempre 2 Energy.
- Il Leader ASSAULT (ATK 5) toglie un Sigillo ogni turno ai Leader con ATK 4, che non possono ricambiare (punto 12, approvato così).
- Le carte da 6–7 Energy richiedono 3–4 turni di risparmio.
- Silence Decree come proposta A: nessuna differenza misurabile (l'IA la gioca poco).
- Con la vecchia regola dell'Energy dal mazzo: 16,6 turni in media, divario simile.
Dati completi in `tcg/multiverse/SIM_RISULTATI_2026-12-11_v0.2.txt`.

Con le regole 0.3 (combattimento reciproco, contrattacco solo da Ready): stessi numeri entro 1–2 punti, ASSAULT 76–92%. File `SIM_RISULTATI_2026-12-11_v0.3.txt`.
