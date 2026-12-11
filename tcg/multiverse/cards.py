"""Multiverse TCG — card data loader (Expansion 0 v1.0).

The English rules text in data/E0_v1_0.psv is authoritative. This module only reads it;
the behaviour of each card lives in effects.py, one entry per card ID.
"""
from __future__ import annotations

import os
from dataclasses import dataclass, field

DATA = os.path.join(os.path.dirname(__file__), "data", "E0_v1_0.psv")
NONE = {"—", "-", ""}


@dataclass(frozen=True)
class Card:
    id: str
    name: str
    rarity: str
    arch: str
    type: str          # CH, TC, EQ
    cost: int
    atk: int | None
    defense: int | None
    block: int | None
    keywords: frozenset = field(default_factory=frozenset)
    text: str = ""

    @property
    def timing(self) -> str | None:
        """MAIN / REACTION for Techniques (a timing, not a keyword)."""
        if self.type != "TC":
            return None
        return "REACTION" if self.text.startswith("REACTION") else "MAIN"


@dataclass(frozen=True)
class LeaderCard:
    id: str
    name: str
    arch: str
    color: str
    atk: int
    seals: int
    text: str


def _num(s: str) -> int | None:
    return None if s.strip() in NONE else int(s)


def load(path: str = DATA) -> tuple[dict[str, Card], dict[str, LeaderCard]]:
    cards: dict[str, Card] = {}
    leaders: dict[str, LeaderCard] = {}
    with open(path, encoding="utf-8") as f:
        for raw in f:
            line = raw.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            parts = line.split("|")
            if parts[0].startswith("E0-L"):
                lid, name, arch, color, atk, seals, text = parts
                leaders[lid] = LeaderCard(lid, name, arch, color, int(atk), int(seals), text)
                continue
            if len(parts) != 11:
                raise ValueError(f"bad record ({len(parts)} fields): {line}")
            cid, name, rar, arch, _fac, typ, cost, stats, blk, kw, text = parts
            atk = df = None
            if stats.strip() not in NONE:
                a, d = stats.split("/")
                atk, df = int(a), int(d)
            kws = frozenset() if kw.strip() in NONE else frozenset(k.strip() for k in kw.split(","))
            if cid in cards:
                raise ValueError(f"duplicate id {cid}")
            cards[cid] = Card(cid, name, rar, arch, typ, int(cost), atk, df, _num(blk), kws,
                              "" if text.strip() in NONE else text)
    return cards, leaders


CARDS, LEADERS = load()
