# Multiverse TCG: motore di regole e simulatore (Python)

> **ARCHIVIATO (13/12/2026).** Questo motore si è fermato alle regole 0.4. Da allora il motore di riferimento è quello
> in Godot (`scripts/multiverse/mv_game.gd`): lo usano il gioco, l'arbitro online e i test
> (`tests/test_mv_rules.gd`, `tests/test_mv_effects.gd`, `tests/test_mv_cards.gd`). Mancano qui l'Energia 1-10 con i DP
> temporanei, COUNTER e SPIKES al posto del contrattacco automatico, le keyword dei Champion e le correzioni del 12/12.
> Anche la fonte delle carte è cambiata: dalla v1.1 è `data/multiverse/e0_cards.json`, e `tools/mv_export_json.py` non va
> più rilanciato (chiede `--force`). Il codice resta per la storia delle regole; il bilanciamento si fa con
> `tools/mv_balance.gd`. Perché: tenere due motori uguali raddoppiava il lavoro a ogni cambio di regola.

Motore deterministico (stesso seed, stessa partita) che gioca partite complete con le 90 carte
dell'Expansion 0 v1.0 e i 9 mazzi precostruiti. Serve a provare le regole e a bilanciare prima di portare tutto in Godot.

- `data/E0_v1_0.psv`: catalogo v1.0 (90 carte) + i 3 Leader della Balance v1.1.
- `data/decks_preconstructed.txt`: A1–A3, D1–D3, X1–X3 (40 carte, X1 corretto dall'autore).
- `cards.py` carica i dati; `engine.py` regole e turno; `effects.py` gli effetti di tutte le carte;
  `ai.py` un giocatore automatico a euristiche; `sim.py` il torneo.
- Ogni punto in cui i documenti si contraddicono è un'opzione in `RULES` (engine.py): vedi `../docs/CONTRADDIZIONI.md`.

Comandi (da `tcg/`):

    python3 -m unittest discover -s multiverse/tests -t .        # 41 test di regole
    python3 -m multiverse.sim --games 10 --econ ALL               # 9 mazzi x 3 economie, 3.780 partite in ~4 s
    python3 -m multiverse.sim --games 10 --rule energy_carryover=False   # prova una variante

I risultati vengono da un'IA a euristiche: indicano tendenze, non certificano il bilanciamento.

## Versioni

- **0.4 (11/12/2026)**: tutte le contraddizioni chiuse (Warpath e Silence v1.0.2, Energy temporanea che scade, Energy senza tetto). 41 test.

- **0.3 (11/12/2026)**: handoff v1.1: contrattacco del Leader solo da Ready, combattimento Character simultaneo, New Object Rule. 38 test.

- **0.2 (11/12/2026)**: riconciliazione delle regole (vedi `../docs/CONTRADDIZIONI.md`): Start Phase DEVELOP → RECHARGE → RESTAND, nessuna Energy automatica, Energy conservata, REDIRECT solo legale. 33 test.
- 0.1 (11/12/2026): prima versione, 90 carte, 9 mazzi, IA, simulatore, 18 test.
