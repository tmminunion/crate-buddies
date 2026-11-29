#!/usr/bin/env python3
"""Seimbangkan posisi 4 markas: semua sama jauh dari titik tengah + arena persegi (simetris 90 derajat).

  python3 tools/rebalance_bases.py          # dry-run, hanya laporan
  python3 tools/rebalance_bases.py --write  # tulis ke maps/*.json

Bukit & danau diskalakan mengikuti arena baru (posisi saja, ukuran tetap). Danau/bukit kecil di dekat tengah
dijaga agar tidak lebih dekat ke tengah daripada semula (supaya tidak "tenggelam" di dataran tengah).
"""
import glob
import json
import math
import sys

# peta -> (jarak markas ke tengah R, setengah sisi arena H). Syarat: H - R >= 13 (tepi gunung mulai 13 dari tepi).
PLAN = {
    "island": (40.0, 55.0),
    "canyon": (40.0, 55.0),
    "factory": (40.0, 55.0),
    "arctic": (36.0, 50.0),
}
WRITE = "--write" in sys.argv


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def main():
    for f in sorted(glob.glob("maps/*.json")):
        d = json.load(open(f))
        mid = d["id"]
        if mid not in PLAN:
            print("lewati", mid)
            continue
        R, H = PLAN[mid]
        ohx, ohz = d["arena"]["half_x"], d["arena"]["half_z"]
        sx, sz = H / ohx, H / ohz
        old_bases = d["bases"]
        new_bases = [[0.0, -R], [R, 0.0], [0.0, R], [-R, 0.0]]
        print("=" * 60)
        print(f"{mid}: arena {2*ohx:.0f}x{2*ohz:.0f} -> {2*H:.0f}x{2*H:.0f} | markas ke tengah {R:.0f} | skala x{sx:.3f} z{sz:.3f}")

        def move(item, kind, idx):
            ox, oz = item[0], item[1]
            nx, nz = ox * sx, oz * sz
            od = math.hypot(ox, oz)
            nd = math.hypot(nx, nz)
            note = ""
            # jaga jarak ke tengah (plateau tengah blend 20) untuk benda kecil dekat tengah
            if od < 30.0 and nd < od and nd > 0:
                k = od / nd
                nx, nz = nx * k, nz * k
                note = " (didorong keluar dari tengah)"
            item[0], item[1] = round(nx, 1), round(nz, 1)
            ob = min(dist((ox, oz), b) for b in old_bases)
            nb = min(dist((item[0], item[1]), b) for b in new_bases)
            ext = max(abs(item[0]) + item[2], abs(item[1]) + item[3])
            warn = ""
            if kind == "lake" and nb < d["base_blend_r"] + 0.5 * (item[2] + item[3]) * 0.5 and nb < ob:
                warn += "  [DEKAT MARKAS]"
            if kind == "lake" and ext > H - 8:
                warn += "  [DEKAT TEPI]"
            print(f"  {kind}{idx}: ({ox:.0f},{oz:.0f}) -> ({item[0]:.1f},{item[1]:.1f})  ke-tengah {od:.0f}->{math.hypot(item[0], item[1]):.0f}  ke-markas {ob:.0f}->{nb:.0f}{note}{warn}")

        for i, lk in enumerate(d["lakes"]):
            move(lk, "danau", i)
        for i, hl in enumerate(d["hills"]):
            move(hl, "bukit", i)
        d["bases"] = new_bases
        d["arena"]["half_x"] = H
        d["arena"]["half_z"] = H
        if WRITE:
            with open(f, "w") as fh:
                fh.write(json.dumps(d, indent=1, ensure_ascii=False) + "\n")
            print("  -> ditulis", f)
    if not WRITE:
        print("\n(dry-run; tambahkan --write untuk menyimpan)")


if __name__ == "__main__":
    main()
