#!/usr/bin/env python3
"""Taglia i fogli 2x2 delle illustrazioni (ASSAULT_01.jpg ...) nei pannelli delle carte.

Uso: python3 tools/mv_slice_sheets.py <cartella_fogli> [cartella_uscita]
Trova da solo le righe nere tra i pannelli, toglie bordi e righe e salva
assets/cards/art/<ID>.jpg (qualità 90). La mappa foglio -> carte è in data/multiverse/art_sheets.json.
"""
import json, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def gutter(lum, n, lo, hi):
    """Indice della riga/colonna più scura vicino al centro (la riga nera tra i pannelli)."""
    best, bi = None, n // 2
    for i in range(int(n * lo), int(n * hi)):
        if best is None or lum[i] < best:
            best, bi = lum[i], i
    # allarga finché resta scuro
    a = b = bi
    thr = best + 18
    while a > 0 and lum[a - 1] <= thr:
        a -= 1
    while b < n - 1 and lum[b + 1] <= thr:
        b += 1
    return a, b


def profile(img, axis):
    g = img.convert("L")
    w, h = g.size
    px = g.load()
    if axis == "x":
        return [sum(px[x, y] for y in range(0, h, 4)) / len(range(0, h, 4)) for x in range(w)]
    return [sum(px[x, y] for x in range(0, w, 4)) / len(range(0, w, 4)) for y in range(h)]


def slice_sheet(path):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    gx = gutter(profile(im, "x"), w, 0.4, 0.6)
    gy = gutter(profile(im, "y"), h, 0.4, 0.6)
    pad = 2
    boxes = [(0, 0, gx[0] - pad, gy[0] - pad), (gx[1] + 1 + pad, 0, w, gy[0] - pad),
             (0, gy[1] + 1 + pad, gx[0] - pad, h), (gx[1] + 1 + pad, gy[1] + 1 + pad, w, h)]
    return [im.crop(b) for b in boxes]


def main():
    src = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "assets/cards/art")
    os.makedirs(out, exist_ok=True)
    mp = json.load(open(os.path.join(ROOT, "data/multiverse/art_sheets.json")))["sheets"]
    n = 0
    for f in sorted(os.listdir(src)):
        key, ext = os.path.splitext(f)
        if key not in mp or ext.lower() not in (".jpg", ".jpeg", ".png", ".webp"):
            continue
        for cid, panel in zip(mp[key], slice_sheet(os.path.join(src, f))):
            panel.save(os.path.join(out, cid + ".jpg"), quality=90)
            print(f"{key} -> {cid} {panel.size[0]}x{panel.size[1]}")
            n += 1
    print(f"MVSLICE {n} pannelli")


if __name__ == "__main__":
    main()
