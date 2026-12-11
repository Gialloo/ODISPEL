"""Multiverse TCG — simulation runner.

python3 -m multiverse.sim --games 10 [--econ ALL] [--rule key=value ...]
Every number printed here is produced by the engine in this run; nothing is estimated.
"""
from __future__ import annotations

import argparse
import itertools
import json
import os
import time
from collections import defaultdict

from .ai import GreedyAgent
from .engine import Game

HERE = os.path.dirname(__file__)
LEADER_OF = {"A": "E0-L01", "D": "E0-L02", "X": "E0-L03"}


def load_decks(path=os.path.join(HERE, "data", "decks_preconstructed.txt")) -> dict:
    decks = {}
    with open(path, encoding="utf-8") as f:
        lines = f.read().splitlines()
    for line in lines:
        if not line.strip() or line.startswith("#"):
            continue
        did, name, spec = line.strip().split("|")
        ids = []
        for tok in spec.split():
            cid, n = tok.split("×")
            ids += [cid] * int(n)
        decks[did] = (name, ids)
    return decks


def play_one(d0, d1, econ0, econ1, seed, rules=None, log=False):
    decks = load_decks()
    g = Game([decks[d0][1], decks[d1][1]], [LEADER_OF[d0[0]], LEADER_OF[d1[0]]],
             [GreedyAgent(econ0), GreedyAgent(econ1)], seed=seed, rules=rules, log=log)
    res = g.play()
    return res, g


def run(games: int, econs: list, rules: dict | None, seed0=1):
    decks = load_decks()
    ids = sorted(decks)
    configs = [(d, e) for d in ids for e in econs]
    out = defaultdict(lambda: {"w": 0, "l": 0, "d": 0, "t": 0})
    pair = defaultdict(lambda: [0, 0, 0])
    turns, anomalies, total = [], defaultdict(int), 0
    seed = seed0
    for a, b in itertools.combinations_with_replacement(configs, 2):
        for k in range(games):
            # alternate seats so the first-player coin is not tied to a side
            x, y = (a, b) if k % 2 == 0 else (b, a)
            res, g = play_one(x[0], y[0], x[1], y[1], seed, rules)
            seed += 1
            total += 1
            turns.append(g.turn)
            for key, v in g.stats.items():
                anomalies["sum_" + key] += v
            if res[0] == "win":
                win, lose = (x, y) if res[1] == 0 else (y, x)
                out[win]["w"] += 1
                out[lose]["l"] += 1
                if win[0] != lose[0]:
                    pair[(win[0], lose[0])][0] += 1
            elif res[0] == "draw":
                out[x]["d"] += 1; out[y]["d"] += 1
                anomalies["draw_simultaneous"] += 1
            else:
                out[x]["t"] += 1; out[y]["t"] += 1
                anomalies["timeout"] += 1
            if res[0] == "win":
                loser = 1 - res[1]
                if g.loser_flags[loser]:
                    anomalies["deck_out_losses"] += 1
    return out, pair, turns, anomalies, total


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--games", type=int, default=10)
    ap.add_argument("--econ", default="ADAPTIVE", help="ADAPTIVE or ALL (ENERGY, DRAW, BALANCED)")
    ap.add_argument("--rule", action="append", default=[])
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    econs = ["ENERGY", "DRAW", "BALANCED"] if a.econ == "ALL" else [a.econ]
    rules = {}
    for r in a.rule:
        k, v = r.split("=")
        rules[k] = {"True": True, "False": False}.get(v, int(v) if v.isdigit() else v)
    t0 = time.time()
    out, pair, turns, anomalies, total = run(a.games, econs, rules)
    print(f"games: {total}  time: {time.time() - t0:.1f}s  rules: {rules or 'default'}")
    print(f"average global turns: {sum(turns) / len(turns):.1f}  (min {min(turns)}, max {max(turns)})")
    for k, v in sorted(anomalies.items()):
        print(f"  {k}: {v}")
    print("config                 W     L    D    T   win% (of W+L)")
    for cfg, r in sorted(out.items(), key=lambda kv: -kv[1]["w"] / max(1, kv[1]["w"] + kv[1]["l"])):
        n = r["w"] + r["l"]
        print(f"{cfg[0]:3} {cfg[1]:9} {r['w']:7} {r['l']:5} {r['d']:4} {r['t']:4}   {100 * r['w'] / max(1, n):5.1f}")
    if a.json:
        json.dump({"total": total, "anomalies": anomalies,
                   "configs": {f"{c[0]}/{c[1]}": r for c, r in out.items()}}, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()
