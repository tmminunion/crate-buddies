#!/usr/bin/env python3
"""Konversi sebuah lobi mode ke gaya NEON-SIBER (scripts/LobbyKit.gd) — hanya gaya, logika lobi tidak disentuh.

  python3 tools/neonize_lobby.py modes/tdm/TdmLobby.gd --accent 0.18,0.86,1.0 --title "TEAM DEATHMATCH" --sub "4v4v4v4 · 4 MARKAS" [--dry]

Yang dilakukan:
  1. tambah `const LobbyKit` + `const ACCENT` (warna aksen mode, sama dengan registry)
  2. blok header standar (tombol Kembali + judul + pil) -> LobbyKit.header(...)   [bila polanya cocok]
  3. UiTheme.comic_box/btn/pill/style_segment/style_swatch -> LobbyKit.* (gaya neon)
  4. label judul bagian berwarna emas -> warna aksen
  5. tombol aksi utama (UiTheme.btn dengan tinggi >= 70) -> LobbyKit.cta (warna aksen)
Laporan akhir menyebut langkah mana yang kena / tidak, agar sisanya dikerjakan manual.
"""
import argparse
import re
import sys

ap = argparse.ArgumentParser()
ap.add_argument("path")
ap.add_argument("--accent", required=True)
ap.add_argument("--title", required=True)
ap.add_argument("--sub", default="")
ap.add_argument("--dry", action="store_true")
a = ap.parse_args()

s = open(a.path, encoding="utf-8").read()
orig = s
rep = {}

r, g, b = [x.strip() for x in a.accent.split(",")]
accent_expr = f"Color({r}, {g}, {b})"

# 1. const
if "LobbyKit" not in s:
    m = re.search(r'^const UiTheme = preload\("res://scripts/UiTheme.gd"\)\n', s, re.M)
    assert m, "const UiTheme tidak ditemukan"
    s = s[:m.end()] + 'const LobbyKit = preload("res://scripts/LobbyKit.gd")\n' + s[m.end():]
    rep["const LobbyKit"] = 1
if "const ACCENT" not in s:
    m = re.search(r'^const LobbyKit = preload\([^\n]*\)\n', s, re.M)
    s = s[:m.end()] + f"const ACCENT: Color = {accent_expr}   # sama dengan accent di ModeRegistry\n" + s[m.end():]
    rep["const ACCENT"] = 1

# 2. header standar
hdr = re.compile(
    r'(?P<ind>\t)var head := HBoxContainer\.new\(\)\n'
    r'\thead\.add_theme_constant_override\("separation", \d+\)\n'
    r'\tadd_child\(head\)\n'
    r'\tvar back := UiTheme\.btn\([^\n]*\)\n'
    r'\tback\.pressed\.connect\(func\(\): back_requested\.emit\(\)\)\n'
    r'\thead\.add_child\(back\)\n'
    r'\tvar title := UiTheme\.label\([^\n]*\)\n'
    r'(?:\ttitle\.[^\n]*\n)*'
    r'\thead\.add_child\(title\)\n'
    r'(?P<pills>(?:\thead\.add_child\(UiTheme\.pill\([^\n]*\)\)\n)*)'
)
m = hdr.search(s)
if m:
    pills = re.findall(r'\thead\.add_child\(UiTheme\.pill\((.*)\)\)\n', m.group("pills"))
    plist = "".join(f"\t\tLobbyKit.pill({p}),\n" for p in pills)
    new = (f'\tadd_child(LobbyKit.header("{a.title}", "{a.sub}", ACCENT, [\n{plist}\t], func(): back_requested.emit()))\n')
    s = s[:m.start()] + new + s[m.end():]
    rep["header"] = 1
else:
    rep["header"] = 0

# 3. prefix gaya
for fn in ("comic_box", "btn", "pill", "style_segment", "style_swatch"):
    new_fn = "box" if fn == "comic_box" else fn
    s, n = re.subn(rf'\bUiTheme\.{fn}\(', f'LobbyKit.{new_fn}(', s)
    rep[f"UiTheme.{fn}->LobbyKit.{new_fn}"] = n

# 4. label judul bagian emas -> aksen
s, n = re.subn(r'UiTheme\.label\(([^\n]*?), UiTheme\.COL_GOLD, (\d+)\)', r'LobbyKit.label(\1, ACCENT.lightened(0.45), \2)', s)
rep["label emas->aksen"] = n

# 5. tombol aksi utama (tinggi >= 70)
cta = re.compile(r'LobbyKit\.btn\(("[^"\n]*"|[^,\n]+), [^,\n]+, (\d+), Vector2\(0, (\d+)\)\)')
def _cta(m):
    h = int(m.group(3))
    if h < 70:
        return m.group(0)
    return f'LobbyKit.cta({m.group(1)}, ACCENT, {h}.0, {m.group(2)})'
s, n = cta.subn(_cta, s)
rep["cta"] = len(re.findall(r'LobbyKit\.cta\(', s))

print(a.path)
for k, v in rep.items():
    print(f"  {k}: {v}")
if s == orig:
    print("  (tidak ada perubahan)")
if not a.dry:
    open(a.path, "w", encoding="utf-8").write(s)
    print("  -> ditulis")
