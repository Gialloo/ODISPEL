# Multiverse TCG: contraddizioni tra i documenti e scelte del motore

Regola usata: vince il documento approvato più recente. Ogni scelta è un'opzione in `RULES`
(`tcg/multiverse/engine.py`), quindi si cambia con una riga e si può simulare. L'ultima parola è dell'autore.

| # | Punto | Documenti in conflitto | Scelta attuale nel motore | Opzione |
|---|---|---|---|---|
| 1 | Energy non usata | STEP 1.9/2.3 e System C: scade a fine turno. Nota decklist e Core Rules Draft v0.1 §6.2 (11/12): resta | **Resta** (risolto dal Draft v0.1) | `energy_carryover` |
| 2 | Ordine della Start Phase | STEP 1.3: Ready → Risorsa → DP. v1.1 e Draft v0.1 §7.1: Develop → Recharge → Restand | Ready prima dei DP (nessun effetto E0 dipende dall'ordine) | da decidere |
| 3 | Risorsa dal mazzo (+1 Energy base per turno, max 10) | Core Rules v1.1 sì; Draft v0.1 §6–7 dice che RECHARGE non genera altra Energy | Tenuta (v1.1) | `base_energy_max` |
| 4 | INTERCEPT | Letto alla lettera protegge il Leader solo da chi ha BREACH (un Character Ready non è bersaglio legale) | Letterale | `intercept_mode` (`literal` / `ready_blocks`) |
| 5 | FORTIFY, Citadel Standard | Stesso motivo: contano solo contro BREACH | Letterale | — |
| 6 | REDIRECT verso «legal Character» | Deve essere Exhausted salvo BREACH dell'attaccante? | Sì, bersaglio legale | `redirect_rule` (`legal` / `any`) |
| 7 | Contrattacco del Leader | «sufficiente» = ≥ o >? Il Leader deve essere Ready? Si esaurisce? | ≥, sempre, non si esaurisce | `leader_counterattack` |
| 8 | E0-010 Warpath Captain | «+1 ATK for combat» a un Character che non è nel combattimento: non fa nulla | Nessun effetto (gap) | — |
| 9 | E0-049 Silence Decree | Nessuna carta E0 ha abilità attivate: non fa nulla | Nessun effetto (gap) | `silence_blocks_triggered` |
| 10 | Bersaglio | «an opposing Character» senza la parola target | Trattato come bersaglio (vale Magistrate's Seal ecc.) | — |
| 11 | Once per turn e cambio zona | v1.1 §13.3 vs STEP 1.29 (nuovo oggetto) | Legato alla carta fisica | — |
| 12 | Leader contro Leader | Warlord ATK 5 rompe i Sigilli di Arbiter e Regent (ATK 4) ogni turno; loro non possono ricambiare | Come da carte | — |
| 13 | Valori vecchi | 2 Sigilli vs 5; Energy max 6 vs 10; campo 3 vs 5; mano max 6 vs illimitata; 6 archetipi vs 3; RUSH vs IMPETO | Valori più recenti (5, 10, 5, illimitata, 3, RUSH) | `RULES` |
| 14 | Mulligan e mano iniziale | Draft v0.1 §3.2: da definire | 5 carte, un mulligan (rimescola e ripesca) | `opening_hand` |
