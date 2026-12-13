"""Rebuild data/multiverse/*.json from the Python engine's source data (single source of truth).
Run from tcg/: python3 tools/mv_export_json.py"""
import json, os, sys
# ARCHIVIATO (13/12/2026): dalla v1.1 (COUNTER/SPIKES, Champion, testi IT ritoccati) la fonte delle carte è
# data/multiverse/e0_cards.json, modificato direttamente. Rilanciare questo script lo sovrascriverebbe con la v1.0:
# serve --force, e solo per ricostruire da zero sapendo cosa si perde.
if "--force" not in sys.argv:
    sys.exit("mv_export_json.py è archiviato: la fonte delle carte ora è data/multiverse/e0_cards.json (vedi multiverse/README.md). Usa --force solo se sai cosa sovrascrivi.")
sys.path.insert(0, os.getcwd())
from multiverse.cards import CARDS, LEADERS
from multiverse.sim import load_decks, LEADER_OF

out = {"version": "E0 v1.0 (+ v1.0.2 texts for E0-010, E0-049, E0-083)", "cards": [], "leaders": []}
V102 = {
    "E0-010": "When this Character attacks, another friendly Character gets +1 ATK until end of turn.",
    "E0-049": "MAIN — Choose an opposing Character. Its abilities have no effect until end of turn.",
    "E0-083": "MAIN — Choose an opposing Character. It cannot attack and its abilities have no effect until the end of its controller's next turn.",
}
for c in CARDS.values():
    out["cards"].append({"id": c.id, "name": c.name, "rarity": c.rarity, "arch": c.arch, "type": c.type,
                         "cost": c.cost, "atk": c.atk, "def": c.defense, "block": c.block,
                         "keywords": sorted(c.keywords), "timing": c.timing,
                         "text": V102.get(c.id, c.text), "text_v1_0": c.text})
for l in LEADERS.values():
    out["leaders"].append({"id": l.id, "name": l.name, "arch": l.arch, "color": l.color,
                           "atk": l.atk, "seals": l.seals, "text": l.text})
os.makedirs("data/multiverse", exist_ok=True)
# Italian texts (multiverse/data/E0_testi_it.psv), matched by the English text: cards that share a text share its translation.
_it_by_id = dict(l.rstrip("\n").split("|", 1) for l in open("multiverse/data/E0_testi_it.psv", encoding="utf-8") if l.strip() and not l.startswith("#"))
_en_by_id = {x["id"]: x["text"] for x in out["cards"] + out["leaders"]}
_it_by_text = {_en_by_id[i]: t for i, t in _it_by_id.items()}
_name_it = dict(l.rstrip("\n").split("|", 1) for l in open("multiverse/data/E0_nomi_it.psv", encoding="utf-8") if l.strip() and not l.startswith("#"))
for x in out["cards"] + out["leaders"]:
    x["name_it"] = _name_it[x["id"]]
for x in out["cards"] + out["leaders"]:
    x["text_it"] = _it_by_text.get(x["text"], "") if x["text"] else ""
    assert not x["text"] or x["text_it"], x["id"]
json.dump(out, open("data/multiverse/e0_cards.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
decks = [{"id": k, "name": n, "leader": LEADER_OF[k[0]], "cards": ids} for k, (n, ids) in sorted(load_decks().items())]
json.dump({"decks": decks}, open("data/multiverse/e0_decks.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(out["cards"]), "cards", len(out["leaders"]), "leaders", len(decks), "decks")
