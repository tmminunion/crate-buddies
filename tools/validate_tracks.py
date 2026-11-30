#!/usr/bin/env python3
"""Validator trek balap (modes/racing/tracks/*.json) — Python murni, tanpa Godot.

Pakai:
    python3 tools/validate_tracks.py                 # semua trek di modes/racing/tracks/*.json
    python3 tools/validate_tracks.py hill_loop       # satu trek (id file)
    python3 tools/validate_tracks.py --examples      # sertakan modes/racing/tracks/examples/*.json
    python3 tools/validate_tracks.py --strict        # panjang di luar 1.8-3 km dan peringatan lain dianggap GAGAL
Kode keluar 1 jika ada GAGAL (error). Peringatan (WARN) tidak menggagalkan kecuali --strict.

Geometri memakai Catmull-Rom tertutup pada titik kontrol (x, z, y, setengah_lebar) dengan sampel ~3.5 m,
sama seperti RaceTrack.gd (tanpa penghalusan 4x di game, jadi radius hasilnya sedikit lebih ketat dari asli).
Format titik: [x, z] (lama: y=0, lebar 8.4) atau [x, z, y, w].
"""
import glob
import json
import math
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRACK_DIR = os.path.join(ROOT, "modes", "racing", "tracks")
DEFAULT_W = 8.4
SPACING = 3.5
MIN_LEN, MAX_LEN = 1800.0, 3000.0
MIN_CTRL_GAP = 14.0         # jarak minimum antar titik kontrol berurutan (m)
OVERPASS_DY = 6.0           # beda tinggi minimum agar perpotongan dianggap overpass sah
SLOPE_WARN, SLOPE_ERR = 0.15, 0.30
SECTION_TYPES = {"bridge", "tunnel", "jump", "ramp"}


def catmull(p0, p1, p2, p3, t):
    t2, t3 = t * t, t * t * t
    return tuple(
        0.5 * ((2 * a1) + (-a0 + a2) * t + (2 * a0 - 5 * a1 + 4 * a2 - a3) * t2 + (-a0 + 3 * a1 - 3 * a2 + a3) * t3)
        for a0, a1, a2, a3 in zip(p0, p1, p2, p3)
    )


def sample_spline(ctrl):
    """ctrl: list of (x, z, y, w). Hasil: list of (x, z, y, w) per ~SPACING meter + indeks titik kontrol asal."""
    n = len(ctrl)
    # panjang horizontal perkiraan
    steps = n * 8
    prev = catmull(ctrl[-1], ctrl[0], ctrl[1], ctrl[2], 0.0)
    length = 0.0
    for k in range(1, steps + 1):
        u = k / steps * n
        seg = int(math.floor(u)) % n
        t = u - math.floor(u)
        cur = catmull(ctrl[(seg - 1) % n], ctrl[seg], ctrl[(seg + 1) % n], ctrl[(seg + 2) % n], t)
        length += math.hypot(cur[0] - prev[0], cur[1] - prev[1])
        prev = cur
    count = max(220, int(math.ceil(length / SPACING)))
    out = []
    for i in range(count):
        u = i / count * n
        seg = int(math.floor(u)) % n
        t = u - math.floor(u)
        p = catmull(ctrl[(seg - 1) % n], ctrl[seg], ctrl[(seg + 1) % n], ctrl[(seg + 2) % n], t)
        out.append((p[0], p[1], p[2], min(16.0, max(4.5, p[3])), u))
    return out, length


def seg_inter(a, b, c, d):
    def ccw(p, q, r):
        return (r[1] - p[1]) * (q[0] - p[0]) - (q[1] - p[1]) * (r[0] - p[0])
    return ccw(a, c, d) * ccw(b, c, d) < 0 and ccw(a, b, c) * ccw(a, b, d) < 0


def validate(path):
    errs, warns, info = [], [], {}
    try:
        with open(path, encoding="utf-8") as f:
            d = json.load(f)
    except Exception as e:  # noqa: BLE001
        return ["JSON tidak valid: %s" % e], [], {}

    raw = d.get("pts", [])
    if len(raw) < 8:
        errs.append("minimal 8 titik kontrol (ada %d)" % len(raw))
        return errs, warns, info
    ctrl = []
    for i, p in enumerate(raw):
        if not isinstance(p, list) or len(p) < 2 or not all(isinstance(v, (int, float)) and math.isfinite(v) for v in p):
            errs.append("titik %d bukan [x, z] atau [x, z, y, w] bilangan valid" % i)
            return errs, warns, info
        ctrl.append((float(p[0]), float(p[1]), float(p[2]) if len(p) > 2 else 0.0, float(p[3]) if len(p) > 3 else DEFAULT_W))
    n = len(ctrl)

    for i, c in enumerate(ctrl):
        if not (4.5 <= c[3] <= 16.0):
            errs.append("titik %d: setengah lebar %.1f di luar 4.5..16 (game memotongnya)" % (i, c[3]))
    for i in range(n):
        gap = math.hypot(ctrl[i][0] - ctrl[(i + 1) % n][0], ctrl[i][1] - ctrl[(i + 1) % n][1])
        if gap < 8.0:
            errs.append("titik kontrol %d-%d terlalu rapat (%.1f m < 8)" % (i, (i + 1) % n, gap))
        elif gap < MIN_CTRL_GAP:
            warns.append("titik kontrol %d-%d rapat (%.1f m < %.0f)" % (i, (i + 1) % n, gap, MIN_CTRL_GAP))

    samples, length = sample_spline(ctrl)
    m = len(samples)
    info["panjang_m"] = round(length)
    info["sampel"] = m
    if length < MIN_LEN or length > MAX_LEN:
        (warns if "--strict" not in sys.argv else errs).append(
            "panjang %.0f m di luar %.0f-%.0f m (target 60-90 detik/lap)" % (length, MIN_LEN, MAX_LEN))

    # radius tikungan dari perubahan arah per jarak
    min_ratio, worst = 1e9, 0
    for i in range(m):
        a, b, c = samples[i - 1], samples[i], samples[(i + 1) % m]
        h1 = math.atan2(b[1] - a[1], b[0] - a[0])
        h2 = math.atan2(c[1] - b[1], c[0] - b[0])
        dh = abs((h2 - h1 + math.pi) % (2 * math.pi) - math.pi)
        ds = (math.hypot(b[0] - a[0], b[1] - a[1]) + math.hypot(c[0] - b[0], c[1] - b[1])) / 2.0
        if dh < 1e-6:
            continue
        radius = ds / dh
        ratio = radius / b[3]
        if ratio < min_ratio:
            min_ratio, worst = ratio, i
    info["radius_min_per_lebar"] = round(min_ratio, 2) if min_ratio < 1e8 else None
    if min_ratio < 1.0:
        errs.append("tikungan di sampel %d terlalu tajam (radius %.1f m < setengah lebar jalan %.1f m)" % (
            worst, min_ratio * samples[worst][3], samples[worst][3]))
    elif min_ratio < 1.5:
        warns.append("tikungan di sampel %d sangat tajam (radius %.1f m, lebar %.1f m)" % (
            worst, min_ratio * samples[worst][3], samples[worst][3]))

    # kemiringan
    max_slope, ms_i = 0.0, 0
    for i in range(m):
        b, c = samples[i], samples[(i + 1) % m]
        ds = max(0.5, math.hypot(c[0] - b[0], c[1] - b[1]))
        sl = abs(c[2] - b[2]) / ds
        if sl > max_slope:
            max_slope, ms_i = sl, i
    info["kemiringan_maks"] = round(max_slope, 3)
    if max_slope > SLOPE_ERR:
        errs.append("kemiringan %.2f di sampel %d > %.2f (kart terbang/tembus)" % (max_slope, ms_i, SLOPE_ERR))
    elif max_slope > SLOPE_WARN:
        warns.append("kemiringan %.2f di sampel %d cukup curam (> %.2f)" % (max_slope, ms_i, SLOPE_WARN))

    # perpotongan & jalan saling menempel (hash grid)
    cell = 24.0
    grid = {}
    for i, s in enumerate(samples):
        grid.setdefault((int(s[0] // cell), int(s[1] // cell)), []).append(i)
    skip = int(60.0 / SPACING)          # abaikan tetangga dekat sepanjang lintasan
    crossings, touches = [], []
    seen = set()
    for i, s in enumerate(samples):
        gx, gz = int(s[0] // cell), int(s[1] // cell)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for j in grid.get((gx + dx, gz + dz), []):
                    if j <= i:
                        continue
                    arc = min(j - i, m - (j - i))
                    if arc < skip:
                        continue
                    dist = math.hypot(samples[j][0] - s[0], samples[j][1] - s[1])
                    dy = abs(samples[j][2] - s[2])
                    if dist < (s[3] + samples[j][3] + 1.5) and dy < OVERPASS_DY:
                        key = (i // 8, j // 8)
                        if key not in seen:
                            seen.add(key)
                            touches.append((i, j, round(dist, 1), round(dy, 1)))
    # perpotongan garis tengah (cek segmen berdekatan)
    for i in range(m):
        a, b = samples[i], samples[(i + 1) % m]
        gx, gz = int(a[0] // cell), int(a[1] // cell)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for j in grid.get((gx + dx, gz + dz), []):
                    if j <= i + 1 or (i == 0 and j == m - 1):
                        continue
                    arc = min(j - i, m - (j - i))
                    if arc < skip:
                        continue
                    c, e = samples[j], samples[(j + 1) % m]
                    if seg_inter((a[0], a[1]), (b[0], b[1]), (c[0], c[1]), (e[0], e[1])):
                        dy = abs(a[2] - c[2])
                        if dy < OVERPASS_DY:
                            crossings.append((i, j, round(dy, 1)))
    if crossings:
        errs.append("%d perpotongan di tinggi hampir sama (beda < %.0f m), mis. sampel %d x %d (dy %.1f m)" % (
            len(crossings), OVERPASS_DY, crossings[0][0], crossings[0][1], crossings[0][2]))
    if touches:
        errs.append("%d bagian jalan saling menempel/tumpang tindih, mis. sampel %d dan %d (jarak %.1f m, dy %.1f m)" % (
            len(touches), touches[0][0], touches[0][1], touches[0][2], touches[0][3]))
    info["overpass_sah"] = 0

    # seksi
    secs = d.get("sections", [])
    taken = [0] * n
    for k, sc in enumerate(secs):
        if not isinstance(sc, dict) or sc.get("type") not in SECTION_TYPES:
            errs.append("seksi %d: type harus salah satu %s" % (k, sorted(SECTION_TYPES)))
            continue
        fr, to = sc.get("from"), sc.get("to")
        if not (isinstance(fr, int) and isinstance(to, int) and 0 <= fr < n and 0 <= to <= n and fr != to):
            errs.append("seksi %d: indeks from/to harus bilangan bulat 0..%d dan berbeda" % (k, n))
            continue
        idxs = list(range(fr, to)) if to > fr else list(range(fr, n)) + list(range(0, to))
        for q in idxs:
            taken[q % n] += 1
        seg_len = sum(math.hypot(ctrl[(q + 1) % n][0] - ctrl[q % n][0], ctrl[(q + 1) % n][1] - ctrl[q % n][1]) for q in idxs)
        if sc["type"] in ("bridge", "tunnel") and seg_len < 40.0:
            warns.append("seksi %d (%s) pendek (%.0f m < 40)" % (k, sc["type"], seg_len))
    if any(t > 1 for t in taken):
        warns.append("ada seksi yang tumpang tindih")
    info["seksi"] = {t: sum(1 for s in secs if isinstance(s, dict) and s.get("type") == t) for t in SECTION_TYPES if any(isinstance(s, dict) and s.get("type") == t for s in secs)}
    return errs, warns, info


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    files = sorted(glob.glob(os.path.join(TRACK_DIR, "*.json")))
    if "--examples" in sys.argv:
        files += sorted(glob.glob(os.path.join(TRACK_DIR, "examples", "*.json")))
    if args:
        files = [f for f in files if os.path.splitext(os.path.basename(f))[0] in args]
    if not files:
        print("tidak ada trek ditemukan")
        return 1
    bad = 0
    for f in files:
        errs, warns, info = validate(f)
        name = os.path.relpath(f, TRACK_DIR)
        meta = ", ".join("%s=%s" % kv for kv in info.items() if kv[0] != "overpass_sah")
        if errs:
            bad += 1
            print("GAGAL  %-26s %s" % (name, meta))
        else:
            print("OK     %-26s %s" % (name, meta))
        for e in errs:
            print("   x  " + e)
        for w in warns:
            print("   !  " + w)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
