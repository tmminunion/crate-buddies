#!/usr/bin/env python3
"""Validasi papan Ludo 3D (JSON) sebelum dipublikasikan sebagai DLC `kind: ludo`.

Game hanya memeriksa bahwa file DLC berupa JSON objek; salah ketik warna / nama gaya jatuh ke nilai bawaan tanpa pesan.
Skrip ini menangkapnya lebih awal.

Pakai:
  python3 tools/validate_ludo_boards.py                      # semua papan bawaan + dlc/ludo_*.json
  python3 tools/validate_ludo_boards.py taman_aurora         # satu id (dicari di boards/ lalu dlc/)
  python3 tools/validate_ludo_boards.py path/ke/papan.json   # satu file
Keluar kode 1 bila ada kesalahan (peringatan tidak menggagalkan).
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BOARD_DIR = os.path.join(ROOT, "modes", "ludo", "boards")
DLC_DIR = os.path.join(ROOT, "dlc")

HEX = re.compile(r"^#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$")
ID_RE = re.compile(r"^[a-z0-9_-]+$")
LUT = {"cinematic_day", "cyber_copper", "royal_velvet", "warm_sunset", "none", "off"}
TILE_STYLE = {"futuristic", "metallic", "marble", "stone", "wood", "candy"}
CENTER_STYLE = {"blackhole", "stupa", "rumah_adat", "lollipop", "sky_tower", "tesla_coil", "crown"}
YARD_DECO = {"", "stupa", "rumah_adat", "lollipop", "sky_tower", "tesla_coil", "royal_pillar", "neon_pylon"}
BACKDROP_MODE = {"quad", "panorama"}
PROP_RENDERED = {"island", "ring", "block", "cylinder", "cone", "sphere"}
RING_TILES = 52  # panjang lintasan utama


def is_num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def check_hex(errs, where, v):
    if not (isinstance(v, str) and HEX.match(v)):
        errs.append("%s: warna harus '#RRGGBB' (dapat %r)" % (where, v))


def num_range(errs, where, v, lo, hi):
    if not is_num(v) or v < lo or v > hi:
        errs.append("%s: angka harus %s..%s (dapat %r)" % (where, lo, hi, v))


def vec3(errs, where, v):
    if not (isinstance(v, list) and len(v) == 3 and all(is_num(x) for x in v)):
        errs.append("%s: harus [x, y, z]" % where)


def validate(path):
    errs, warns = [], []
    stem = os.path.splitext(os.path.basename(path))[0]
    if stem.startswith("ludo_"):
        stem = stem[len("ludo_"):]  # berkas contoh di dlc/ memakai awalan ludo_
    try:
        with open(path, encoding="utf-8") as f:
            d = json.load(f)
    except Exception as e:  # noqa: BLE001
        return ["JSON tidak valid: %s" % e], warns
    if not isinstance(d, dict):
        return ["isi harus objek JSON"], warns

    bid = d.get("id", "")
    if not isinstance(bid, str) or not ID_RE.match(bid):
        errs.append("id harus huruf kecil/angka/_/- (dapat %r)" % bid)
    elif bid != stem:
        warns.append("id '%s' berbeda dari nama berkas '%s' — id paket DLC harus sama dengan id di JSON" % (bid, stem))
    if not d.get("title"):
        errs.append("title wajib diisi")
    if not isinstance(d.get("version", 1), int) or d.get("version", 1) < 1:
        errs.append("version harus integer >= 1")

    env = d.get("environment", {})
    if not isinstance(env, dict) or not env:
        errs.append("environment wajib ada")
        env = {}
    for k in ("sky_top", "sky_horizon", "ground_bottom", "ambient_color", "sun_color", "fog_color", "fill_color"):
        if k in env:
            check_hex(errs, "environment.%s" % k, env[k])
        elif k in ("sky_top", "sky_horizon", "ambient_color", "sun_color"):
            warns.append("environment.%s kosong (memakai nilai bawaan)" % k)
    for k, lo, hi in (("ambient_energy", 0.0, 3.0), ("sun_energy", 0.0, 4.0), ("fog_density", 0.0, 0.05),
                      ("saturation", 0.2, 2.0), ("contrast", 0.5, 1.8)):
        if k in env:
            num_range(errs, "environment.%s" % k, env[k], lo, hi)
    if "lut_preset" in env and str(env["lut_preset"]).lower() not in LUT:
        errs.append("environment.lut_preset '%s' tidak dikenal (%s)" % (env["lut_preset"], ", ".join(sorted(LUT))))

    brd = d.get("board", {})
    if not isinstance(brd, dict) or not brd:
        errs.append("board wajib ada")
        brd = {}
    for k in ("frame_color", "trim_color", "tile_color", "tile_alt_color", "star_color", "center_color", "crown_color"):
        if k in brd:
            check_hex(errs, "board.%s" % k, brd[k])
    tc = brd.get("team_colors")
    if tc is None:
        warns.append("board.team_colors kosong (memakai warna tim bawaan)")
    elif not (isinstance(tc, list) and len(tc) == 4):
        errs.append("board.team_colors harus tepat 4 warna (urutan tim 0..3)")
    else:
        for i, c in enumerate(tc):
            check_hex(errs, "board.team_colors[%d]" % i, c)
    if "tile_height" in brd:
        num_range(errs, "board.tile_height", brd["tile_height"], 0.05, 0.8)
    if "glow_intensity" in brd:
        num_range(errs, "board.glow_intensity", brd["glow_intensity"], 0.0, 3.0)
    for k in ("yard_elevation", "home_step_rise"):
        if k in brd:
            num_range(errs, "board.%s" % k, brd[k], 0.0, 2.0)
    if "tile_style" in brd and str(brd["tile_style"]).lower() not in TILE_STYLE:
        errs.append("board.tile_style '%s' tidak dikenal (%s)" % (brd["tile_style"], ", ".join(sorted(TILE_STYLE))))
    if "center_style" in brd and str(brd["center_style"]).lower() not in CENTER_STYLE:
        errs.append("board.center_style '%s' tidak dikenal (%s)" % (brd["center_style"], ", ".join(sorted(CENTER_STYLE))))
    if "yard_deco" in brd and str(brd["yard_deco"]).lower() not in YARD_DECO:
        errs.append("board.yard_deco '%s' tidak dikenal (kosong, stupa, rumah_adat, lollipop)" % brd["yard_deco"])

    rules = d.get("rules", {})
    if isinstance(rules, dict):
        ss = rules.get("safe_stars")
        if ss is not None:
            if not (isinstance(ss, list) and all(isinstance(x, int) for x in ss)):
                errs.append("rules.safe_stars harus daftar integer")
            else:
                if len(ss) != 8:
                    warns.append("rules.safe_stars: bawaan 8 petak aman (dapat %d)" % len(ss))
                if len(set(ss)) != len(ss):
                    errs.append("rules.safe_stars berisi indeks ganda")
                if any(x < 0 or x >= RING_TILES for x in ss):
                    errs.append("rules.safe_stars harus 0..%d" % (RING_TILES - 1))
        for k in ("bonus_on_six", "bonus_on_capture"):
            if k in rules and not isinstance(rules[k], bool):
                errs.append("rules.%s harus true/false" % k)

    for i, p in enumerate(d.get("props", []) or []):
        tag = "props[%d]" % i
        if not isinstance(p, dict):
            errs.append(tag + " harus objek")
            continue
        t = str(p.get("type", "tower")).lower()
        if t not in PROP_RENDERED:
            warns.append("%s: tipe '%s' tidak dirender (hanya island & ring)" % (tag, t))
            continue
        vec3(errs, tag + ".pos", p.get("pos"))
        vec3(errs, tag + ".scale", p.get("scale"))
        for ck in ("color", "accent"):
            if ck in p:
                check_hex(errs, "%s.%s" % (tag, ck), p[ck])

    bd = d.get("backdrop", {})
    if isinstance(bd, dict) and bd:
        if str(bd.get("mode", "quad")).lower() not in BACKDROP_MODE:
            errs.append("backdrop.mode harus quad atau panorama")
        url = bd.get("url", "")
        if url and not str(url).startswith("https://"):
            errs.append("backdrop.url harus diawali https://")
        tex = bd.get("texture", "")
        if tex and not (str(tex).startswith("res://") or str(tex).startswith("user://")):
            errs.append("backdrop.texture harus res:// atau user://")
        if "tint" in bd:
            check_hex(errs, "backdrop.tint", bd["tint"])
        if "brightness" in bd:
            num_range(errs, "backdrop.brightness", bd["brightness"], 0.1, 2.5)
        if not url and not tex:
            warns.append("backdrop tanpa url/texture — memakai langit prosedural dari environment")
    return errs, warns


def resolve(arg):
    if os.path.isfile(arg):
        return [arg]
    for base in (os.path.join(BOARD_DIR, arg + ".json"), os.path.join(DLC_DIR, "ludo_" + arg + ".json"),
                 os.path.join(DLC_DIR, arg + ".json")):
        if os.path.isfile(base):
            return [base]
    return []


def main():
    args = sys.argv[1:]
    files = []
    if args:
        for a in args:
            r = resolve(a)
            if not r:
                print("tidak ditemukan:", a)
                return 1
            files += r
    else:
        files = sorted(glob.glob(os.path.join(BOARD_DIR, "*.json")) + glob.glob(os.path.join(DLC_DIR, "ludo_*.json")))
    bad = 0
    for f in files:
        errs, warns = validate(f)
        name = os.path.relpath(f, ROOT)
        if errs:
            bad += 1
            print("GAGAL  %s" % name)
            for e in errs:
                print("   - " + e)
        else:
            print("OK     %s" % name)
        for w in warns:
            print("   ! " + w)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
