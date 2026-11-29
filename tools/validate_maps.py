#!/usr/bin/env python3
"""Validasi semua peta di maps/*.json (skema yang sama dengan scripts/MapLoader.gd + pemeriksaan tambahan).

Pakai:  python3 tools/validate_maps.py            # semua peta
        python3 tools/validate_maps.py island     # satu peta
Keluar kode 1 jika ada kesalahan.
"""
import glob
import json
import math
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PALETTE_KEYS = ["g1", "g2", "sand", "rock", "high", "bed", "road", "roadedge", "plaza", "center", "water", "outer"]
ENV_KEYS = ["sky_top", "sky_hor", "sun_col", "sun_energy", "amb_col", "amb_energy", "fill_col", "fog_col", "grade_tint"]
MESH_KINDS = {"cyl": ["top", "bottom", "h"], "sph": ["r", "h"], "box": ["size"]}
MATS = {"base", "metal", "beacon"}


def is_num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def is_color(v):
    return isinstance(v, list) and len(v) in (3, 4) and all(is_num(x) and 0.0 <= x <= 1.0 for x in v)


def validate(path):
    errs = []
    pid = os.path.splitext(os.path.basename(path))[0]
    try:
        with open(path, encoding="utf-8") as f:
            d = json.load(f)
    except Exception as e:  # noqa: BLE001
        return ["JSON tidak valid: %s" % e]

    if d.get("id", pid) != pid:
        errs.append("field id '%s' tidak sama dengan nama file '%s'" % (d.get("id"), pid))

    ar = d.get("arena", {"half_x": 72.0, "half_z": 51.0, "cell": 2.0})
    hx, hz, cell = ar.get("half_x", 72.0), ar.get("half_z", 51.0), ar.get("cell", 2.0)
    if not (is_num(hx) and is_num(hz) and is_num(cell)) or hx < 30 or hz < 20 or cell < 0.5:
        errs.append("arena tidak valid (half_x>=30, half_z>=20, cell>=0.5)")
        return errs

    bases = d.get("bases", [[-52, 32], [52, -32], [52, 32], [-52, -32]])
    if len(bases) != 4 or not all(isinstance(b, list) and len(b) >= 2 and is_num(b[0]) and is_num(b[1]) for b in bases):
        errs.append("bases harus 4 titik [x, z]")
        bases = []
    for i, b in enumerate(bases):
        if abs(b[0]) > hx - 14 or abs(b[1]) > hz - 14:
            errs.append("base %d terlalu dekat tepi arena" % i)
    for i in range(len(bases)):
        for j in range(i + 1, len(bases)):
            if math.dist(bases[i], bases[j]) < 30:
                errs.append("base %d dan %d terlalu berdekatan (<30)" % (i, j))

    for i, lk in enumerate(d.get("lakes", [])):
        if not (isinstance(lk, list) and len(lk) >= 5 and all(is_num(x) for x in lk[:5])):
            errs.append("danau %d harus [cx, cz, rx, rz, kedalaman]" % i)
            continue
        for bi, b in enumerate(bases):
            if math.dist((lk[0], lk[1]), b) < max(lk[2], lk[3]) * 1.5 + 8:
                errs.append("danau %d menutupi/menempel markas %d" % (i, bi))
        if math.hypot(lk[0], lk[1]) < max(lk[2], lk[3]) * 1.5 + 8:
            errs.append("danau %d menutupi dataran tengah (Golden Crate)" % i)

    for i, hl in enumerate(d.get("hills", [])):
        if not (isinstance(hl, list) and len(hl) >= 7 and all(is_num(x) for x in hl[:7])):
            errs.append("bukit %d harus [cx, cz, rx, rz, tinggi, rata, rotasi]" % i)
        elif not (0.0 <= hl[5] <= 0.95):
            errs.append("bukit %d: 'rata' harus 0..0.95" % i)

    pal = d.get("palette", {})
    for k in PALETTE_KEYS:
        if k not in pal:
            errs.append("palet kekurangan: " + k)
        elif not is_color(pal[k]):
            errs.append("palet '%s' bukan warna [r,g,b(,a)] 0..1" % k)

    env = d.get("environment", {})
    for k in env:
        if k not in ENV_KEYS:
            errs.append("environment: kunci tak dikenal '%s'" % k)
        elif k.endswith("_energy"):
            if not is_num(env[k]) or env[k] < 0:
                errs.append("environment.%s harus angka >= 0" % k)
        elif not is_color(env[k]):
            errs.append("environment.%s bukan warna" % k)

    for pr in d.get("roads", []):
        if not (isinstance(pr, list) and len(pr) >= 2 and all(isinstance(x, int) and 0 <= x <= 3 for x in pr[:2])):
            errs.append("jalan harus [tim_a, tim_b] dengan tim 0..3")

    tr = d.get("terrain", {})
    if not (0.0 <= tr.get("clump", 0.6) <= 1.0):
        errs.append("terrain.clump harus 0..1")
    if not (0.0 <= tr.get("terrace_amt", 0.0) <= 0.5):
        errs.append("terrain.terrace_amt harus 0..0.5 (lebih dari itu tebing undakan memblok jalan)")
    if tr.get("terrace_step", 0.0) < 0:
        errs.append("terrain.terrace_step tidak boleh negatif")

    menu = d.get("menu", {})
    if not menu.get("name"):
        errs.append("menu.name wajib diisi")
    for k in ("sky", "ground"):
        if k in menu and not is_color(menu[k]):
            errs.append("menu.%s bukan warna" % k)

    for i, p in enumerate(d.get("props", [])):
        tag = "prop %d" % i
        if not isinstance(p, dict) or not p.get("parts"):
            errs.append(tag + ": butuh 'parts'")
            continue
        if p.get("height_ref", "ground") not in ("ground", "water"):
            errs.append(tag + ": height_ref harus ground/water")
        for key in ("scale", "coll", "height"):
            if key in p and not (isinstance(p[key], list) and len(p[key]) == 2 and all(is_num(x) for x in p[key])):
                errs.append("%s: %s harus [min, maks]" % (tag, key))
        if p.get("count", 0) > 400:
            errs.append(tag + ": count > 400 (berat di HP)")
        for j, pt in enumerate(p["parts"]):
            kind = pt.get("mesh", "sph")
            if kind not in MESH_KINDS:
                errs.append("%s part %d: mesh '%s' tak dikenal (cyl/sph/box)" % (tag, j, kind))
                continue
            for need in MESH_KINDS[kind]:
                if need not in pt:
                    errs.append("%s part %d (%s): kurang '%s'" % (tag, j, kind, need))
            if pt.get("mat", "base") not in MATS:
                errs.append("%s part %d: mat harus base/metal/beacon" % (tag, j))
            cols = pt.get("colors", [[1, 1, 1]])
            if not cols or not all(is_color(c) for c in cols):
                errs.append("%s part %d: colors tidak valid" % (tag, j))
    return errs


def main():
    want = sys.argv[1:]
    files = sorted(glob.glob(os.path.join(ROOT, "maps", "*.json")))
    if want:
        files = [f for f in files if os.path.splitext(os.path.basename(f))[0] in want]
    if not files:
        print("tidak ada peta ditemukan di maps/")
        return 1
    bad = 0
    for f in files:
        errs = validate(f)
        name = os.path.basename(f)
        if errs:
            bad += 1
            print("GAGAL  %s" % name)
            for e in errs:
                print("   - " + e)
        else:
            print("OK     %s" % name)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
