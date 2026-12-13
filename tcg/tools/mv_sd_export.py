#!/usr/bin/env python3
"""Special Deck DARK MOLA CHAMPIONS (Handover 12-15, 13/12/2026): fonte unica dei dati.

Scrive tcg/data/multiverse/sd_dark_mola.json (record completi, letti dal gioco) e
tcg/data/multiverse/sd_dark_mola.dsl (righe compatte ID|NAME|RAR|FACTION|TYPE|COST|ATK/DEF|BLK|KW|EFF).
Le carte E0 non si toccano: questo file aggiunge solo SD01, SD02, SD03, i token TK e i prodotti.
Valori e testi come negli handover dell'autore; le uniche differenze sono scritte in "notes".
    python3 tcg/tools/mv_sd_export.py
"""
import json
import os

VERSION = "SD v0.1 (proposta, Handover 12-15, 13/12/2026)"
FACTION = "DARK MOLA"
CLAN = "DARK MOLA"
ARCH = "DE"            # DECEPTION: codice archetipo già usato dal database E0
RARITY_VALUE = {"C": 1, "UC": 2, "R": 3, "SR": 4, "SSR": 5, "UR": 6, "MR": 7}

# id, nome, copie, rarità, tipo, costo, atk, def, block, keywords, sottotipi, testo
SD01 = [
    ("SD01-001", "DARK MOLA WAYFARER", 2, "C", "CH", 2, 2, 2, None, [], ["SPIRIT"],
     "When this Character enters the Field, look at the top 3 cards of your Main Deck. You may reveal 1 DARK MOLA TECHNIQUE and add it to your hand. Place the remaining cards on the bottom of your Main Deck in any order."),
    ("SD01-002", "UMBRAL SQUIRE", 3, "C", "CH", 2, 2, 2, None, [], ["SWORDSMAN"],
     "When this Character enters the Field, if it was played by your Leader's ability, draw 1 card."),
    ("SD01-003", "VEILSTEP DUELIST", 3, "UC", "CH", 3, 3, 3, None, [], ["SWORDSMAN"],
     "When this Character enters the Field, you may return another Character you control with an Energy Cost of 2 or less to its owner's hand."),
    ("SD01-004", "ABYSSAL ENVOY", 3, "C", "CH", 3, 2, 3, None, [], ["MAGE"],
     "When this Character enters the Field, choose 1 opposing Character. It gets -2 DEF until the end of the turn."),
    ("SD01-005", "HOLLOW ARCHIVIST", 3, "UC", "CH", 3, 1, 4, None, [], ["SPIRIT", "MAGE"],
     "When this Character enters the Field, look at the top 3 cards of your Main Deck. You may reveal 1 DARK MOLA CHARACTER and add it to your hand. Place the remaining cards on the bottom of your Main Deck in any order."),
    ("SD01-006", "DUSKBLADE EXECUTIONER", 2, "UC", "CH", 4, 3, 3, None, [], ["SWORDSMAN"],
     "When this Character enters the Field, choose 1 opposing Exhausted Character. It gets -2 DEF until the end of the turn."),
    ("SD01-007", "BLACK MANTLE GUARDIAN", 2, "UC", "CH", 4, 2, 5, None, ["FORTIFY"], ["CONSTRUCT"],
     "FORTIFY. When this Character enters the Field, choose another Character you control. It gets +2 DEF until the end of the turn."),
    ("SD01-008", "OATHBOUND MEDIUM", 2, "R", "CH", 4, 3, 4, None, [], ["SPIRIT", "MAGE"],
     "When this Character enters the Field, you may return 1 DARK MOLA TECHNIQUE from your Discard to your hand."),
    ("SD01-009", "NIGHTFALL WARDEN", 2, "R", "CH", 5, 5, 4, None, [], ["SWORDSMAN", "SPIRIT"],
     "When this Character enters the Field, choose 1 opposing Character with an Energy Cost of 3 or less. Exhaust it."),
    ("SD01-010", "ABYSS DRAGON", 2, "SR", "CH", 6, 6, 5, None, [], ["DRAGON", "ELEMENTAL"],
     "When this Character enters the Field, choose 1 opposing Exhausted Character with an Energy Cost of 4 or less. Destroy it."),
    ("SD01-011", "VEIL OF BLACK", 3, "C", "TC", 2, None, None, 2, [], [],
     "REACTION — BLOCK 2."),
    ("SD01-012", "SHADOW PASSAGE", 2, "UC", "TC", 2, None, None, None, [], [],
     "MAIN — Return 1 Character you control to its owner's hand. Draw 1 card."),
    ("SD01-013", "SEVERED FATE", 2, "UC", "TC", 3, None, None, None, [], [],
     "MAIN — Choose 1 opposing Exhausted Character. It gets -2 DEF until the end of the turn."),
    ("SD01-014", "ECHOES OF PILGRIMAGE", 2, "R", "TC", 3, None, None, None, [], [],
     "MAIN — Draw 2 cards, then discard 1 card."),
    ("SD01-015", "NIGHT WITHOUT END", 1, "SR", "TC", 5, None, None, None, [], [],
     "MAIN — Return up to 2 Characters you control to their owners' hands. Then return 1 opposing Character with an Energy Cost of 4 or less to its owner's hand."),
    ("SD01-016", "UMBRAL BLADE", 2, "C", "EQ", 2, None, None, None, [], [],
     "Equipped Character gets +1 ATK."),
    ("SD01-017", "MANTLE OF THE LAST PILGRIM", 2, "UC", "EQ", 3, None, None, None, [], [],
     "Equipped Character gets +1 DEF and gains FORTIFY."),
    ("SD01-018", "BLACK OATH SIGIL", 2, "R", "EQ", 3, None, None, None, [], [],
     "Equipped Character gains INTERCEPT."),
]

SD02 = [
    ("SD02-001", "DARK MOLA PAWNSMITH", 3, "C", "CH", 2, 1, 3, None, [], ["CONSTRUCT", "MAGE"],
     "When this Character enters the Field, create 1 PAWN Construct Token if you have an available Field space."),
    ("SD02-002", "OBSIDIAN BUILDER", 3, "C", "CH", 2, 2, 2, None, [], ["CONSTRUCT"],
     "When this Character enters the Field, if you control another DARK MOLA Construct, draw 1 card."),
    ("SD02-003", "KNIGHT FORGER", 3, "UC", "CH", 3, 3, 2, None, [], ["CONSTRUCT", "SWORDSMAN"],
     "When this Character enters the Field, you may choose 1 PAWN Construct you control. It gets +2 ATK until the end of the turn."),
    ("SD02-004", "BISHOP AUTOMATON", 3, "UC", "CH", 3, 2, 4, None, [], ["CONSTRUCT", "MAGE"],
     "When this Character enters the Field, choose 1 DARK MOLA Construct you control. It gets +1 DEF until the end of the turn."),
    ("SD02-005", "DARK MOLA ARTIFICER", 3, "C", "CH", 3, 2, 3, None, [], ["MAGE"],
     "When this Character enters the Field, look at the top 3 cards of your Main Deck. You may reveal 1 DARK MOLA CHARACTER and add it to your hand. Place the remaining cards on the bottom of your Main Deck in any order."),
    ("SD02-006", "QUEEN'S SENTINEL", 3, "R", "CH", 4, 3, 4, None, [], ["CONSTRUCT", "SWORDSMAN"],
     "When this Character enters the Field, if you control 3 or more DARK MOLA Constructs, choose 1 opposing Character. It gets -1 DEF until the end of the turn."),
    ("SD02-007", "OBSIDIAN OVERSEER", 3, "R", "CH", 5, 3, 5, None, [], ["CONSTRUCT"],
     "Your other DARK MOLA Constructs get +1 ATK."),
    ("SD02-008", "THE GRAND ARCHITECT", 3, "SR", "CH", 6, 4, 5, None, [], ["CONSTRUCT", "MAGE"],
     "When this Character enters the Field, create 1 PAWN Construct Token if you have an available Field space. Your DARK MOLA Construct Tokens get +1 ATK until the end of the turn."),
    ("SD02-009", "PAWN FORMATION", 3, "C", "TC", 2, None, None, None, [], [],
     "MAIN — Create 1 PAWN Construct Token if you have an available Field space."),
    ("SD02-010", "ARTIFICIAL EXPANSION", 2, "UC", "TC", 3, None, None, None, [], [],
     "MAIN — Create 2 PAWN Construct Tokens if you have at least 2 available Field spaces."),
    ("SD02-011", "CHESSMASTER'S COMMAND", 2, "UC", "TC", 3, None, None, None, [], [],
     "MAIN — Choose 1 DARK MOLA Construct you control. It gets +2 ATK and +2 DEF until the end of the turn."),
    ("SD02-012", "OBSIDIAN RECONSTRUCTION", 2, "R", "TC", 4, None, None, None, [], [],
     "MAIN — Create 1 PAWN Construct Token and 1 KNIGHT Construct Token if you have at least 2 available Field spaces."),
    ("SD02-013", "THE FINAL CHECKMATE", 1, "SR", "TC", 6, None, None, None, [], [],
     "MAIN — Your DARK MOLA Constructs each get +1 ATK and +1 DEF until the end of the turn."),
    ("SD02-014", "PAWN'S ARMOR", 2, "C", "EQ", 2, None, None, None, [], [],
     "Equipped Character gets +1 DEF."),
    ("SD02-015", "KNIGHT'S EDGE", 2, "UC", "EQ", 3, None, None, None, [], [],
     "Equipped Character gets +2 ATK."),
    ("SD02-016", "KING'S CROWN", 2, "R", "EQ", 4, None, None, None, [], [],
     "Equipped Character gets +1 ATK and +2 DEF. If the equipped Character is a DARK MOLA Construct, it also gains FORTIFY."),
]

SD03 = [
    ("SD03-001", "CINDER APPRENTICE", 3, "C", "CH", 2, 1, 3, None, [], ["MAGE"],
     "When this Character enters the Field, gain 1 Energy."),
    ("SD03-002", "ASHEN SENTINEL", 3, "C", "CH", 2, 3, 3, None, [], ["SWORDSMAN"],
     "When this Character enters the Field, choose 1 opposing Character. It gets -1 ATK until the end of the turn."),
    ("SD03-003", "EMBER SYPHONER", 3, "UC", "CH", 3, 2, 3, None, [], ["MAGE", "SPIRIT"],
     "When this Character enters the Field, if your opponent controls an Exhausted Character, gain 1 Energy."),
    ("SD03-004", "DARK MOLA PYREKEEPER", 3, "C", "CH", 3, 2, 4, None, [], ["MAGE"],
     "When this Character enters the Field, choose 1 opposing Character. It gets -2 ATK until the end of the turn."),
    ("SD03-005", "ASHEN EXECUTIONER", 3, "UC", "CH", 4, 3, 3, None, [], ["SWORDSMAN"],
     "When this Character enters the Field, choose 1 opposing Exhausted Character. It gets -2 DEF until the end of the turn."),
    ("SD03-006", "FLAMEBOUND JAILER", 3, "R", "CH", 4, 2, 5, None, [], ["CONSTRUCT", "MAGE"],
     "When this Character enters the Field, choose 1 opposing Exhausted Character. It cannot become Ready during its controller's next RESTAND Phase."),
    ("SD03-007", "OBSIDIAN PYROMANCER", 3, "R", "CH", 5, 3, 5, None, [], ["MAGE", "SPIRIT"],
     "Once per turn during your Main Phase, you may pay 1 Energy to choose 1 opposing Character. It gets -1 ATK until the end of the turn."),
    ("SD03-008", "DARK MOLA INFERNAL WARDEN", 3, "SR", "CH", 6, 4, 6, None, [], ["CONSTRUCT", "ELEMENTAL"],
     "When this Character enters the Field, choose up to 2 opposing Characters. Exhaust them. They cannot become Ready during their controllers' next RESTAND Phase."),
    ("SD03-009", "EMBER RESERVOIR", 3, "C", "TC", 2, None, None, None, [], [],
     "MAIN — Gain 2 Energy."),
    ("SD03-010", "CHAINS OF ASH", 2, "UC", "TC", 2, None, None, None, [], [],
     "MAIN — Choose 1 opposing Character. Exhaust it. It cannot become Ready during its controller's next RESTAND Phase."),
    ("SD03-011", "PYRE SUPPRESSION", 2, "UC", "TC", 3, None, None, None, [], [],
     "MAIN — Choose 1 opposing Character. It gets -3 ATK until the end of the turn. If that Character is Exhausted, it also gets -2 DEF until the end of the turn."),
    ("SD03-012", "ETERNAL EMBERS", 2, "R", "TC", 4, None, None, None, [], [],
     "MAIN — Gain 2 Energy. Then choose 1 opposing Character. It gets -2 ATK until the end of the turn."),
    ("SD03-013", "ABSOLUTE SILENCE", 1, "SR", "TC", 6, None, None, None, [], [],
     "MAIN — Choose your opponent's Leader and up to 2 opposing Characters. The chosen Leader cannot attack during its controller's next turn. The chosen Characters cannot become Ready during their controllers' next RESTAND Phase."),
    ("SD03-014", "CINDER ARMOR", 2, "C", "EQ", 2, None, None, None, [], [],
     "Equipped Character gets +2 DEF."),
    ("SD03-015", "PYRE CHAINS", 2, "UC", "EQ", 3, None, None, None, [], [],
     "When the equipped Character attacks an opposing Character, that Character gets -2 ATK until the end of the turn."),
    ("SD03-016", "CROWN OF THE ETERNAL FLAME", 2, "R", "EQ", 4, None, None, None, [], [],
     "Equipped Character gets +1 ATK and +2 DEF. Once per turn during your Main Phase, you may pay 1 Energy to choose 1 opposing Character. It gets -1 ATK until the end of the turn."),
]

# SD04 TURTLESTICK (Handover SD04 + scheda rivista M6-M11, via dell'autore 13/12/2026). Prodotto a sé, non nel Mega Pack.
SD04 = [
    ("SD04-001", "GUTTER SHADE", 3, "C", "CH", 2, 3, 3, None, [], ["ASSASSIN"],
     "When this Character enters the Field, if you played another card earlier this turn, choose 1 opposing Character. It gets -1 DEF until the end of the turn."),
    ("SD04-002", "DARK MOLA CUTPURSE", 3, "C", "CH", 2, 3, 3, None, [], ["ASSASSIN"],
     "When this Character attacks, if you played another card earlier this turn, it gets +2 ATK until the end of the combat."),
    ("SD04-003", "WHISPERGLASS LOOKOUT", 3, "C", "CH", 2, 2, 3, None, [], ["SPIRIT"],
     "When this Character enters the Field, look at the top 3 cards of your Main Deck. You may reveal 1 DARK MOLA TECHNIQUE and add it to your hand. Place the remaining cards on the bottom of your Main Deck in any order."),
    ("SD04-004", "VENOM-TIP DUELIST", 3, "UC", "CH", 3, 4, 3, None, [], ["SWORDSMAN"],
     "When this Character enters the Field, choose 1 opposing Character. It gets -1 DEF until the end of the turn. If you played a DARK MOLA TECHNIQUE earlier this turn, it gets -2 DEF instead."),
    ("SD04-005", "SHADOW BROKER", 3, "UC", "CH", 3, 3, 4, None, [], ["MAGE"],
     "When this Character enters the Field, if you played another card earlier this turn, draw 1 card, then discard 1 card."),
    ("SD04-006", "SMOKE-STEP INFILTRATOR", 3, "R", "CH", 3, 4, 3, None, [], ["ASSASSIN"],
     "When this Character enters the Field, if you played a DARK MOLA TECHNIQUE earlier this turn, it gains RUSH until the end of the turn."),
    ("SD04-007", "NIGHT COURIER", 2, "R", "CH", 4, 4, 3, None, [], ["SPIRIT"],
     "When this Character enters the Field, if you played a DARK MOLA TECHNIQUE earlier this turn, choose 1 opposing Exhausted Character with an Energy Cost of 3 or less. Return it to its owner's hand."),
    ("SD04-008", "BLACKGLASS ASSASSIN", 2, "SR", "CH", 4, 5, 3, None, [], ["ASSASSIN"],
     "When this Character enters the Field, if you played a DARK MOLA TECHNIQUE earlier this turn, choose 1 opposing Exhausted Character with 3 or less DEF. Destroy it."),
    ("SD04-009", "TURTLESTICK'S FIXER", 2, "SR", "CH", 5, 5, 5, None, [], ["MAGE"],
     "When this Character enters the Field, look at the top 3 cards of your Main Deck. You may reveal 1 DARK MOLA TECHNIQUE and add it to your hand. Place the remaining cards on the bottom of your Main Deck in any order."),
    ("SD04-010", "QUICK FEINT", 3, "C", "TC", 1, None, None, None, [], [],
     "MAIN — Choose 1 opposing Character. It gets -1 DEF until the end of the turn. If you played another card earlier this turn, it gets -2 DEF instead."),
    ("SD04-011", "NEEDLEPOINT", 2, "UC", "TC", 2, None, None, None, [], [],
     "MAIN — Choose 1 opposing Exhausted Character. It gets -3 DEF until the end of the turn. If you played a DARK MOLA TECHNIQUE earlier this turn, draw 1 card."),
    ("SD04-012", "FALSE TRAIL", 2, "R", "TC", 2, None, None, None, [], [],
     "REACTION — When an opposing Character declares an attack, redirect that attack to another legal target. This cannot redirect an attack that has already been redirected."),
    ("SD04-013", "FALSE LEDGER", 2, "R", "TC", 3, None, None, None, [], [],
     "MAIN — Draw 2 cards, then discard 1 card."),
    ("SD04-014", "BLACKOUT PROTOCOL", 1, "SR", "TC", 4, None, None, None, [], [],
     "MAIN — Choose up to 2 opposing Characters. Each gets -1 DEF until the end of the turn. If you played another card earlier this turn, choose 1 of them. It gets an additional -2 DEF until the end of the turn."),
    ("SD04-015", "RAZORLINE DAGGER", 2, "C", "EQ", 2, None, None, None, [], [],
     "Equipped Character gets +1 ATK. When the equipped Character attacks, if you played another card earlier this turn, it gets +1 ATK until the end of the combat."),
    ("SD04-016", "VENOM EDGE", 2, "UC", "EQ", 3, None, None, None, [], [],
     "Equipped Character gets +1 ATK. When the equipped Character attacks an opposing Character, if you played a DARK MOLA TECHNIQUE earlier this turn, that Character gets -1 DEF until the end of the turn."),
    ("SD04-017", "SMOKEWEAVE CLOAK", 2, "R", "EQ", 3, None, None, None, [], [],
     "Equipped Character gets +1 DEF. Once per turn, when the equipped Character destroys an opposing Character in combat, draw 1 card, then discard 1 card."),
]

TOKENS = [
    ("TK-001", "PAWN", "C", 2, 1, 2, [],
     "When this Character enters the Field, if you control another DARK MOLA Construct, that Construct gets +1 DEF until the end of the turn."),
    ("TK-002", "KNIGHT", "UC", 4, 3, 2, ["RUSH"],
     "RUSH. When this Character enters the Field, you may choose another DARK MOLA Construct you control. It gets +1 ATK until the end of the turn."),
    ("TK-003", "BISHOP", "UC", 6, 2, 5, ["FORTIFY"],
     "FORTIFY. When this Character enters the Field, choose another DARK MOLA Construct you control. It gets +1 DEF until the end of the turn."),
    ("TK-004", "QUEEN", "SR", 8, 5, 5, [],
     "When this Character enters the Field, choose up to 2 other DARK MOLA Constructs you control. They each get +1 ATK until the end of the turn."),
    ("TK-005", "KING", "SSR", 10, 6, 8, ["INTERCEPT"],
     "INTERCEPT. When this Character enters the Field, your other DARK MOLA Constructs each get +1 DEF until the end of the turn."),
]

# ATK e Sigilli dei Leader NON sono negli handover: valori provvisori presi dal Champion DECEPTION di E0
# (THE VEILED REGENT, ATK 4, 5 Sigilli) finché l'autore non li decide.
LEADERS = [
    {"id": "SD01-LDR", "name": "KAPPA PILGRIMS", "title": "THE DARK BLADE", "set": "SD01", "ability": "DARK RECALL", "seals": 5,
     "ability_cost": 2,
     "text": "DARK RECALL — Once per turn during your Main Phase, you may pay 2 Energy to return 1 Character you control to your hand. Then, you may play a different Character from your hand with an Energy Cost equal to or lower than the returned Character's Energy Cost without paying its Energy Cost. Then, choose 1 opposing Character. It gets -1 DEF until the end of the turn."},
    {"id": "SD02-LDR", "name": "NIKO STONE", "title": "THE CHESS ARCHITECT", "set": "SD02", "ability": "CHESSMAKER", "seals": 4,
     "ability_options": [["TK-001", 3], ["TK-002", 4], ["TK-003", 6], ["TK-004", 8], ["TK-005", 10]],
     "text": "CHESSMAKER — Once per turn during your Main Phase, you may pay Energy to create one Construct Token: 3 Energy, PAWN; 4 Energy, KNIGHT; 6 Energy, BISHOP; 8 Energy, QUEEN; 10 Energy, KING."},
    {"id": "SD03-LDR", "name": "FLAME NOLAN", "title": "THE ETERNAL PYRE", "set": "SD03", "ability": "CINDER SEAL", "seals": 5,
     "ability_cost": 3,
     "text": "CINDER SEAL — Once per turn during your Main Phase, you may pay 3 Energy to choose one: Choose 1 opposing Character. Exhaust it. It cannot become Ready during its controller's next RESTAND Phase. Or: Exhaust this Leader and choose your opponent's Leader. It cannot attack during its controller's next turn."},
    {"id": "SD04-LDR", "name": "TURTLESTICK", "title": "THE SHADOW CONTRACTOR", "set": "SD04", "ability": "SLEIGHT OF HAND", "seals": 5,
     "ability_cost": 1,
     "text": "SLEIGHT OF HAND — Once per turn during your Main Phase, if you played a DARK MOLA TECHNIQUE earlier this turn, you may pay 1 Energy and Exhaust this Leader: Draw 1 card."},
]

DECK_NAMES = {"SD01": "Kappa Pilgrims Special Deck", "SD02": "Niko Stone Special Deck", "SD03": "Flame Nolan Special Deck",
              "SD04": "Turtlestick Special Deck"}

NOTES = [
    "SD04 TURTLESTICK (13/12/2026, revised sheet M6-M11): standalone product SD-PROD-04, not in the Mega Pack. Characters +1 ATK and/or DEF over the handover after testing (stock stats won 31%). 'Played earlier this turn' counts cards played from hand in your own turn (Characters, Equipment, MAIN Techniques); not BURST, Leader or effect plays, tokens or REACTIONs.",
    "Hand BLOCK (author request 13/12/2026): some non-REACTION cards have block N; discard from hand at no Energy cost when attacked, attacker -N ATK. One defender response per attack, as for every BLOCK.",
    "Review 13/12/2026, Kappa buff (author request): every SD01 Character +1 ATK or +1 DEF and stronger On Entry effects (SQUIRE no discard, ENVOY -2, ARCHIVIST top 3, MANTLE +2, NIGHTFALL cost 4, DRAGON cost 5).",
    "Review 13/12/2026 (M1, M4, M5): Seals 5 Kappa, 4 Niko, 5 Flame; Seals 5 for Flame after testing; CINDER SEAL Leader mode also Exhausts this Leader (Character mode unchanged, full M4 dropped Flame to 46%); FLAMEBOUND JAILER targets only Exhausted Characters.",
    "MAIN — prefix added to MAIN Techniques, as in every E0 Technique (text convention only).",
    "Keyword cards repeat the keyword at the start of the text, as in E0 (e.g. 'FORTIFY.').",
    "Leader ATK and Seals are not in the handovers: provisional 4 ATK / 5 Seals (same as THE VEILED REGENT) until the author decides.",
    "Faction, clan, subtypes, card_id, print_id, set, version and token are new fields: E0 records are unchanged.",
]


# BLOCK dalla mano (richiesta dell'autore 13/12/2026, come i counter): si scarta la carta senza pagare Energia
# quando il proprio Leader o Character è attaccato. Kappa 5 copie +1 e 1 da +2 (pesca molto); Niko e Flame 8 +1 e 2 +2.
HAND_BLOCK = {   # 13/12 (autore): 12-14 copie per mazzo; Kappa 13, Niko 12, Flame 13 (misurato in simulazione)
    "SD01-001": 1, "SD01-002": 1, "SD01-004": 1, "SD01-016": 2, "SD01-013": 2, "SD01-015": 2,
    "SD02-001": 1, "SD02-009": 1, "SD02-014": 1, "SD02-016": 1, "SD02-015": 2,
    "SD03-001": 1, "SD03-002": 1, "SD03-009": 1, "SD03-014": 1, "SD03-015": 2,
    "SD04-001": 1, "SD04-003": 1, "SD04-010": 1, "SD04-015": 1, "SD04-017": 2,
}


def hand_block_text(n):
    return ("BLOCK %d — When your Leader or a Character you control is attacked, you may discard this card from your hand "
            "without paying its Energy Cost: the attacking Character gets -%d ATK for this combat.") % (n, n)


def card_record(row, set_id):
    cid, name, copies, rar, typ, cost, atk, dfn, blk, kws, subs, text = row
    if cid in HAND_BLOCK:
        blk = HAND_BLOCK[cid]
        text = text + " " + hand_block_text(blk)
    return {
        "id": cid, "card_id": cid, "print_id": cid + "-N", "name": name, "rarity": rar,
        "arch": ARCH, "faction": FACTION, "clan": CLAN, "type": typ, "subtypes": subs,
        "cost": cost, "atk": atk, "def": dfn, "block": blk, "keywords": kws,
        "timing": None if typ != "TC" else ("REACTION" if text.startswith("REACTION") else "MAIN"),
        "text": text, "set": set_id, "version": "0.1", "token": False,
    }


def dsl_line(c):
    ad = "-" if c["atk"] is None else "%d/%d" % (c["atk"], c["def"])
    return "|".join([c["id"], c["name"], c["rarity"], c["faction"], c["type"], str(c["cost"]), ad,
                     "-" if c["block"] is None else str(c["block"]), ",".join(c["keywords"]) or "-", c["text"]])


def main():
    root = os.path.join(os.path.dirname(__file__), "..", "data", "multiverse")
    cards, decks = [], []
    for set_id, rows in (("SD01", SD01), ("SD02", SD02), ("SD03", SD03), ("SD04", SD04)):
        ids = []
        for row in rows:
            cards.append(card_record(row, set_id))
            ids += [row[0]] * row[2]
        n = {t: sum(r[2] for r in rows if r[4] == t) for t in ("CH", "TC", "EQ")}
        assert len(ids) == 40 and n == {"CH": 24, "TC": 10, "EQ": 6}, (set_id, len(ids), n)
        assert max(r[2] for r in rows) <= 3
        decks.append({"id": set_id, "name": DECK_NAMES[set_id], "leader": set_id + "-LDR", "cards": ids})
    tokens = []
    for tid, name, rar, cost, atk, dfn, kws, text in TOKENS:
        tokens.append({"id": tid, "card_id": tid, "print_id": tid + "-N", "name": name, "rarity": rar,
                       "arch": ARCH, "faction": FACTION, "clan": CLAN, "type": "CH", "subtypes": ["CONSTRUCT"],
                       "cost": cost, "atk": atk, "def": dfn, "block": None, "keywords": kws, "timing": None,
                       "text": text, "set": "SD02", "version": "0.1", "token": True})
    leaders = []
    for L in LEADERS:
        rec = {"id": L["id"], "card_id": L["id"], "name": L["name"], "title": L["title"], "arch": ARCH,
               "faction": FACTION, "clan": CLAN, "color": "VIOLET", "atk": 4, "seals": L["seals"], "keywords": [],
               "ability": L["ability"], "text": L["text"], "set": L["set"], "version": "0.1",
               "provisional": ["atk"],
               "prints": [{"print_id": L["id"] + "-N", "finish": "NORMAL"},
                          {"print_id": L["id"] + "-VF", "finish": "FOIL"}]}
        for k in ("ability_cost", "ability_options"):
            if k in L:
                rec[k] = L[k]
        leaders.append(rec)
    products = [
        {"product_id": "SD-PROD-0%d" % (i + 1), "display_name": DECK_NAMES[s], "kind": "special_deck",
         "deck": s, "leader_prints": [s + "-LDR-VF"], "contains": [],
         "price": {"currency": None, "amount": None}, "purchase_limit": None}
        for i, s in enumerate(("SD01", "SD02", "SD03", "SD04"))]
    products.append({"product_id": "SD-PROD-MEGA-01", "display_name": "Dark Mola Champions Mega Pack", "kind": "bundle",
                     "deck": None, "leader_prints": [], "contains": ["SD-PROD-01", "SD-PROD-02", "SD-PROD-03"],
                     "price": {"currency": None, "amount": None}, "purchase_limit": None})
    ids = [c["id"] for c in cards] + [t["id"] for t in tokens] + [l["id"] for l in leaders]
    assert len(ids) == len(set(ids)), "duplicate ids"
    out = {"version": VERSION, "collection": "DARK MOLA CHAMPIONS", "notes": NOTES, "cards": cards,
           "tokens": tokens, "leaders": leaders, "decks": decks, "products": products}
    with open(os.path.join(root, "sd_dark_mola.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
        f.write("\n")
    with open(os.path.join(root, "sd_dark_mola.dsl"), "w", encoding="utf-8") as f:
        f.write("# ID|NAME|RAR|FACTION|TYPE|COST|ATK/DEF|BLK|KW|EFF  (generated by tools/mv_sd_export.py)\n")
        for c in cards + tokens:
            f.write(dsl_line(c) + "\n")
    print("ok: %d cards, %d tokens, %d leaders, %d decks, %d products" % (len(cards), len(tokens), len(leaders), len(decks), len(products)))


if __name__ == "__main__":
    main()
