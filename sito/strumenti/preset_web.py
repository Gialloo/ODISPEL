#!/usr/bin/env python3
"""Aggiunge un preset «Web» (senza thread, gira su GitHub Pages) a export_presets.cfg di un progetto Godot 4.
Uso: python3 preset_web.py <cartella_progetto>
Non tocca i preset esistenti: aggiunge solo il suo in fondo, se non c'è già."""
import pathlib, re, sys

root = pathlib.Path(sys.argv[1])
cfg = root / "export_presets.cfg"
text = cfg.read_text(encoding="utf-8") if cfg.exists() else ""
if 'platform="Web"' in text:
    sys.exit(0)
n = len(re.findall(r"^\[preset\.\d+\]$", text, re.M))
text += f"""
[preset.{n}]

name="Web"
platform="Web"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter="releases/*,build/*,docs/*,tests/*,sito/*"
export_path="build/web/index.html"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.{n}.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
"""
cfg.write_text(text, encoding="utf-8")
print("preset Web aggiunto come preset", n)
