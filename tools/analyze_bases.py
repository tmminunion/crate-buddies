#!/usr/bin/env python3
"""Analisis keadilan posisi 4 markas terhadap titik tengah tiap peta.

Meniru rumus ketinggian Terrain.gd (bukit, danau, dataran markas, dataran tengah) TANPA noise acak.
Jalankan dari root project:  python3 tools/analyze_bases.py
"""
import glob
import json
import math

SPEED = 5.8   # kecepatan unit (lihat Unit.gd)
NAMES = ["Utara", "Timur", "Selatan", "Barat"]


def smoothstep(a, b, x):
    if a == b:
        return 0.0 if x < a else 1.0
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def make_height(d):
    t = d["terrain"]
    land, flat_h = t["land_h"], t["flat_h"]
    bases = d["bases"]
    c = d["center"]
    hx, hz = d["arena"]["half_x"], d["arena"]["half_z"]

    def height(x, z):
        h = land
        for hl in d["hills"]:
            dx, dz = x - hl[0], z - hl[1]
            rot = hl[6]
            if rot:
                cs, sn = math.cos(rot), math.sin(rot)
                dx, dz = dx * cs + dz * sn, -dx * sn + dz * cs
            tt = math.hypot(dx / hl[2], dz / hl[3])
            if tt < 1.0:
                h += hl[4] * (1.0 - smoothstep(hl[5], 1.0, tt))
        for lk in d["lakes"]:
            tt = math.hypot((x - lk[0]) / lk[2], (z - lk[1]) / lk[3])
            if tt < 1.5:
                h -= lk[4] * (1.0 - smoothstep(0.35, 1.5, tt))
        fw = 0.0
        for b in bases:
            fw = max(fw, 1.0 - smoothstep(d["base_flat_r"], d["base_blend_r"], math.hypot(x - b[0], z - b[1])))
        h = h + (flat_h - h) * fw
        cw = 1.0 - smoothstep(c["flat_r"], c["blend_r"], math.hypot(x, z))
        h = h + (c["height"] - h) * cw
        return h

    return height


def main():
    for f in sorted(glob.glob("maps/*.json")):
        d = json.load(open(f))
        bases = d["bases"]
        height = make_height(d)
        wy = d["water_y"]
        hx, hz = d["arena"]["half_x"], d["arena"]["half_z"]
        print("=" * 64)
        print(f"{d['id'].upper()}  arena {2*hx:.0f}x{2*hz:.0f}")
        print(f"{'markas':8} {'ke tengah':>9} {'waktu':>6} {'tanjakan':>8} {'air':>5}  jarak ke markas lain")
        rows = []
        for i, b in enumerate(bases):
            dist = math.hypot(b[0], b[1])
            n = 400
            asc, water, prev = 0.0, 0, height(b[0], b[1])
            for k in range(1, n + 1):
                x, z = b[0] * (1 - k / n), b[1] * (1 - k / n)
                h = height(x, z)
                asc += max(0.0, h - prev)
                prev = h
                if h < wy:
                    water += 1
            others = [math.hypot(b[0] - o[0], b[1] - o[1]) for j, o in enumerate(bases) if j != i]
            rows.append((dist, asc, water / n))
            print(f"{NAMES[i]:8} {dist:8.1f}u {dist/SPEED:5.1f}s {asc:7.1f}u {100*water/n:4.0f}%  "
                  + " / ".join(f"{v:.0f}" for v in sorted(others)))
        ds = [r[0] for r in rows]
        print(f"  selisih jarak terjauh vs terdekat: {max(ds)-min(ds):.1f}u  (rasio {max(ds)/min(ds):.2f}x, "
              f"{(max(ds)-min(ds))/SPEED:.1f} dtk jalan kaki)")

        # wilayah terdekat (Voronoi) per markas, di area datar yang bukan air
        cell = 2.0
        cnt = [0] * 4
        total = 0
        x = -hx + cell / 2
        while x < hx:
            z = -hz + cell / 2
            while z < hz:
                if height(x, z) >= wy:
                    k = min(range(4), key=lambda i: math.hypot(x - bases[i][0], z - bases[i][1]))
                    cnt[k] += 1
                    total += 1
                z += cell
            x += cell
        print("  wilayah terdekat: " + "  ".join(f"{NAMES[i]} {100*cnt[i]/total:.0f}%" for i in range(4)))


if __name__ == "__main__":
    main()
