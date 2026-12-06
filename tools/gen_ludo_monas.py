#!/usr/bin/env python3
"""Generate papan DLC 3D Ludo bertema Monas (Jakarta senja).
Keluaran (di dlc/): ludo_monas_jakarta.json, ludo_monas_jakarta_bg.jpg (latar 1280x720), ludo_monas_jakarta_thumb.jpg (640x360).
Pemakaian: python3 tools/gen_ludo_monas.py [--bg-url https://...]   # url latar diisi setelah diunggah ke Drive
Tugu di tengah papan = center_style "sky_tower" (cincin & bola emas = pelataran & lidah api emas); sisanya props + latar."""
import argparse
import json
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "dlc"
W, H = 1280, 720
S = 2  # supersample


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def sky(w, h):
    stops = [(0.0, (30, 24, 84)), (0.34, (92, 44, 112)), (0.58, (214, 92, 96)), (0.74, (255, 150, 74)), (0.84, (255, 210, 138)), (1.0, (255, 224, 170))]
    im = Image.new("RGB", (w, h)); d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / (h - 1)
        for i in range(len(stops) - 1):
            if stops[i][0] <= t <= stops[i + 1][0]:
                k = (t - stops[i][0]) / (stops[i + 1][0] - stops[i][0]); d.line([(0, y), (w, y)], fill=lerp(stops[i][1], stops[i + 1][1], k)); break
    return im


def glow(im, cx, cy, r, color, strength=0.9):
    layer = Image.new("RGB", im.size, (0, 0, 0)); d = ImageDraw.Draw(layer)
    for i in range(24, 0, -1):
        k = i / 24; rr = int(r * k)
        c = tuple(int(color[j] * (1 - k) ** 1.6 * strength) for j in range(3))
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=c)
    layer = layer.filter(ImageFilter.GaussianBlur(r * 0.08))
    return ImageChops.add(im, layer)


def build_bg():
    w, h = W * S, H * S
    rnd = random.Random(17)
    im = sky(w, h)
    hz = int(h * 0.80)  # garis cakrawala
    d = ImageDraw.Draw(im)
    for _ in range(90):  # bintang di langit atas
        x, y = rnd.randrange(w), rnd.randrange(int(h * 0.30)); r = rnd.choice([1, 1, 2]) * S
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 244, 220))
    im = glow(im, int(w * 0.70), int(h * 0.74), int(h * 0.55), (255, 140, 60), 0.85)
    # awan
    cl = Image.new("RGBA", (w, h), (0, 0, 0, 0)); cd = ImageDraw.Draw(cl)
    for _ in range(22):
        cx, cy = rnd.randrange(w), rnd.randrange(int(h * 0.18), int(h * 0.62)); rw = rnd.randrange(160, 420) * S // 2; rh = rnd.randrange(14, 34) * S // 2
        col = rnd.choice([(255, 170, 120, 70), (240, 120, 130, 60), (255, 205, 150, 55)])
        cd.ellipse([cx - rw, cy - rh, cx + rw, cy + rh], fill=col)
    cl = cl.filter(ImageFilter.GaussianBlur(10 * S))
    im = Image.alpha_composite(im.convert("RGBA"), cl).convert("RGB"); d = ImageDraw.Draw(im)

    def skyline(base_col, y_base, hmin, hmax, seed, win=False):
        r2 = random.Random(seed); x = -20 * S
        while x < w:
            bw = r2.randrange(34, 96) * S; bh = r2.randrange(hmin, hmax) * S
            d.rectangle([x, y_base - bh, x + bw, y_base], fill=base_col)
            if r2.random() < 0.28:  # antena / atap
                d.rectangle([x + bw // 2 - 2 * S, y_base - bh - r2.randrange(10, 36) * S, x + bw // 2 + 2 * S, y_base - bh], fill=base_col)
            if win:
                for wy in range(y_base - bh + 10 * S, y_base - 6 * S, 14 * S):
                    for wx in range(x + 8 * S, x + bw - 8 * S, 12 * S):
                        if r2.random() < 0.34:
                            d.rectangle([wx, wy, wx + 4 * S, wy + 6 * S], fill=(255, 214, 120))
            x += bw + r2.randrange(0, 10) * S
    skyline((150, 82, 112), hz, 60, 150, 3)          # lapis jauh (berkabut)
    skyline((70, 40, 82), hz, 40, 120, 9, win=True)  # lapis dekat

    # ---------------- MONAS (kiri) ----------------
    mx = int(w * 0.20); gy = hz
    plat_w, plat_h = 300 * S, 20 * S
    d.rectangle([mx - plat_w // 2, gy - plat_h, mx + plat_w // 2, gy], fill=(226, 206, 178))          # pelataran
    d.rectangle([mx - plat_w // 2 + 14 * S, gy - plat_h - 12 * S, mx + plat_w // 2 - 14 * S, gy - plat_h], fill=(240, 224, 198))
    base_top = gy - plat_h - 12 * S
    sh_top = base_top - 330 * S
    bw0, bw1 = 40 * S, 17 * S  # lebar poros bawah & atas
    left = [(mx - bw0, base_top), (mx - bw1, sh_top)]; right = [(mx + bw0, base_top), (mx + bw1, sh_top)]
    d.polygon([left[0], left[1], (mx, sh_top), (mx, base_top)], fill=(250, 238, 218))   # sisi terang
    d.polygon([(mx, base_top), (mx, sh_top), right[1], right[0]], fill=(214, 186, 168))  # sisi bayangan
    cup_y = sh_top - 6 * S
    d.polygon([(mx - 40 * S, cup_y - 30 * S), (mx + 40 * S, cup_y - 30 * S), (mx + 22 * S, cup_y + 10 * S), (mx - 22 * S, cup_y + 10 * S)], fill=(246, 230, 206))  # cawan
    d.rectangle([mx - 44 * S, cup_y - 36 * S, mx + 44 * S, cup_y - 28 * S], fill=(255, 244, 224))
    d.rectangle([mx - 7 * S, cup_y - 62 * S, mx + 7 * S, cup_y - 36 * S], fill=(240, 224, 200))  # leher
    fy = cup_y - 62 * S
    im = glow(im, mx, fy - 24 * S, 120 * S, (255, 190, 70), 1.0); d = ImageDraw.Draw(im)
    d.polygon([(mx, fy - 82 * S), (mx + 22 * S, fy - 28 * S), (mx + 14 * S, fy), (mx - 14 * S, fy), (mx - 22 * S, fy - 28 * S)], fill=(255, 196, 40))  # lidah api emas
    d.polygon([(mx, fy - 60 * S), (mx + 11 * S, fy - 26 * S), (mx + 6 * S, fy - 2 * S), (mx - 6 * S, fy - 2 * S), (mx - 11 * S, fy - 26 * S)], fill=(255, 240, 160))
    for k in (-1, 1):  # sorot lampu dari tanah
        beam = Image.new("RGBA", (w, h), (0, 0, 0, 0)); bd = ImageDraw.Draw(beam)
        bd.polygon([(mx + k * 150 * S, gy), (mx + k * 170 * S, gy), (mx + k * 12 * S, sh_top), (mx + k * 4 * S, sh_top)], fill=(255, 240, 200, 46))
        im = Image.alpha_composite(im.convert("RGBA"), beam.filter(ImageFilter.GaussianBlur(4 * S))).convert("RGB")
    d = ImageDraw.Draw(im)

    # ---------------- tanah, kolam, pohon, lampu ----------------
    for y in range(hz, h):
        t = (y - hz) / (h - hz); d.line([(0, y), (w, y)], fill=lerp((58, 70, 60), (20, 30, 28), t ** 0.8))
    pool = Image.new("RGBA", (w, h), (0, 0, 0, 0)); pd = ImageDraw.Draw(pool)
    pd.ellipse([int(w * 0.04), hz + 16 * S, int(w * 0.36), hz + 70 * S], fill=(120, 190, 220, 130))  # kolam pantul
    pd.rectangle([mx - 8 * S, hz + 20 * S, mx + 8 * S, hz + 66 * S], fill=(255, 200, 80, 90))
    im = Image.alpha_composite(im.convert("RGBA"), pool.filter(ImageFilter.GaussianBlur(5 * S))).convert("RGB"); d = ImageDraw.Draw(im)
    r3 = random.Random(5)
    for x in range(0, w, 70 * S):  # pohon taman (siluet)
        th = r3.randrange(46, 90) * S; tx = x + r3.randrange(-10, 10) * S
        d.rectangle([tx - 3 * S, hz - 4 * S, tx + 3 * S, hz + 6 * S], fill=(30, 24, 30))
        d.ellipse([tx - 26 * S, hz - th, tx + 26 * S, hz + 4 * S], fill=(32, 54, 46))
    for lx in range(int(w * 0.40), w, 120 * S):  # lampu taman
        d.rectangle([lx - S, hz - 38 * S, lx + S, hz + 4 * S], fill=(40, 30, 40))
        im = glow(im, lx, hz - 40 * S, 20 * S, (255, 210, 120), 0.8); d = ImageDraw.Draw(im)
    # palem di sudut depan
    def taper(pts, w0, w1):
        """Poligon pita yang menyempit dari lebar w0 ke w1 di sepanjang titik tengah pts."""
        L, R = [], []
        for k, (x, y) in enumerate(pts):
            nx, ny = pts[min(k + 1, len(pts) - 1)]; px_, py_ = pts[max(k - 1, 0)]
            dx, dy = nx - px_, ny - py_; n = math.hypot(dx, dy) or 1
            ox, oy = -dy / n, dx / n; ww = (w0 + (w1 - w0) * k / (len(pts) - 1)) / 2
            L.append((x + ox * ww, y + oy * ww)); R.append((x - ox * ww, y - oy * ww))
        return L + R[::-1]

    def palm(px, py, lean, hgt):
        col = (18, 14, 22)
        pts = [(px, py)]
        for i in range(1, 15):
            t = i / 14; pts.append((px + lean * t * t * hgt, py - hgt * t))
        d.polygon(taper(pts, 15 * S, 7 * S), fill=col)  # batang meruncing
        tx, ty = pts[-1]
        for a in range(-25, 206, 20):  # pelepah: pita melengkung menyempit ke ujung
            ang = math.radians(a); ln = (105 if 30 < a < 150 else 125) * S
            c = []
            for i in range(0, 15):
                t = i / 14
                c.append((tx + math.cos(ang) * ln * t, ty - math.sin(ang) * ln * t * 0.7 + (t ** 2) * 80 * S))
            d.polygon(taper(c, 30 * S, 2 * S), fill=col)
        for ox, oy in ((-9, 10), (9, 12), (0, 18)):  # kelapa
            d.ellipse([tx + (ox - 8) * S, ty + (oy - 8) * S, tx + (ox + 8) * S, ty + (oy + 8) * S], fill=col)
    palm(int(w * 0.015), h + 10 * S, 0.22, 330 * S)
    palm(int(w * 0.985), h + 10 * S, -0.22, 380 * S)
    # vinyet
    vig = Image.new("L", (w, h), 0); vd = ImageDraw.Draw(vig)
    vd.ellipse([-w * 0.15, -h * 0.25, w * 1.15, h * 1.2], fill=255); vig = vig.filter(ImageFilter.GaussianBlur(120 * S))
    dark = Image.new("RGB", (w, h), (20, 10, 30))
    im = Image.composite(im, dark, vig.point(lambda v: int(120 + v * 135 / 255)))
    return im.resize((W, H), Image.LANCZOS)


def board_json(bg_url):
    cx = 11.4
    props = [
        {"type": "island", "pos": [0, -1.9, 0], "scale": [24.0, 2.6, 24.0], "color": "#2e7a3f", "accent": "#ffc83d"},
        {"type": "block", "pos": [0, -1.08, 0], "scale": [20.6, 0.5, 20.6], "color": "#cfc6ae", "accent": "#ffc83d"},
        {"type": "block", "pos": [0, -0.72, 0], "scale": [18.2, 0.3, 18.2], "color": "#ece5d2", "accent": "#ffc83d"},
        {"type": "ring", "pos": [0, -0.5, 0], "scale": [9.9, 0.14, 9.9], "color": "#e63946", "accent": "#e63946"},
        {"type": "ring", "pos": [0, -0.56, 0], "scale": [10.5, 0.14, 10.5], "color": "#ffffff", "accent": "#ffffff"},
    ]
    for i in range(16):  # pohon trembesi/beringin di tepi taman
        a = i / 16 * math.tau + 0.12; x, z = math.cos(a) * cx, math.sin(a) * cx
        props.append({"type": "cylinder", "pos": [round(x, 2), -0.2, round(z, 2)], "scale": [0.34, 1.5, 0.34], "color": "#5b3a22", "accent": "#5b3a22"})
        props.append({"type": "sphere", "pos": [round(x, 2), 1.15, round(z, 2)], "scale": [2.1, 1.9, 2.1], "color": "#2f7d3d" if i % 2 else "#276c35", "accent": "#2f7d3d"})
    for k, (px, pz) in enumerate([(0, 10.2), (10.2, 0), (0, -10.2), (-10.2, 0)]):  # kolam
        props.append({"type": "cylinder", "pos": [px, -0.62, pz], "scale": [3.4, 0.18, 3.4], "color": "#4fb6e6", "accent": "#4fb6e6"})
        props.append({"type": "cylinder", "pos": [px, -0.56, pz], "scale": [3.9, 0.12, 3.9], "color": "#e7dfca", "accent": "#e7dfca"})
    props.append({"type": "ring", "pos": [0, -0.42, 0], "scale": [8.0, 0.1, 8.0], "color": "#ffc83d", "accent": "#ffc83d"})
    return {
        "id": "monas_jakarta",
        "title": "Monas Jakarta",
        "subtitle": "Plaza Merdeka senja: tugu putih berlidah api emas, kolam, taman, dan cakrawala Jakarta",
        "version": 1,
        "environment": {
            "sky_top": "#2a2060", "sky_horizon": "#ff9a52", "ground_bottom": "#3a2a30",
            "ambient_color": "#ffe0c0", "ambient_energy": 0.62, "sun_color": "#ffd3a0", "sun_energy": 0.86,
            "fog_color": "#d6785a", "fog_density": 0.0026, "saturation": 1.06, "contrast": 1.04,
            "lut_preset": "warm_sunset", "fill_color": "#ffb27a",
        },
        "board": {
            "frame_color": "#7a1f2a", "trim_color": "#ffc83d", "tile_color": "#f2ecdc", "tile_alt_color": "#ddd3bb",
            "star_color": "#e63946", "center_color": "#f4efe2", "crown_color": "#ffc83d",
            "tile_height": 0.26, "glow_intensity": 0.8,
            "team_colors": ["#e63946", "#3a86ff", "#2dc46a", "#ffc83d"],
            "tile_style": "marble", "yard_elevation": 0.42, "center_style": "monas",
            "lounge_enabled": True, "yard_deco": "",
        },
        "rules": {"bonus_on_six": True, "bonus_on_capture": True, "safe_stars": [0, 8, 13, 21, 26, 34, 39, 47]},
        "props": props,
        "backdrop": {"mode": "quad", "texture": "", "url": bg_url, "tint": "#fff0e0", "brightness": 0.96},
    }


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--bg-url", default=""); ap.add_argument("--bg-only", action="store_true", help="hanya tulis gambar latar+thumbnail, jangan sentuh JSON"); a = ap.parse_args()
    bg = build_bg()
    bg.save(OUT / "ludo_monas_jakarta_bg.jpg", quality=90, optimize=True)
    bg.resize((640, 360), Image.LANCZOS).save(OUT / "ludo_monas_jakarta_thumb.jpg", quality=88, optimize=True)
    if a.bg_only:
        print("OK bg-only"); return
    data = board_json(a.bg_url)
    (OUT / "ludo_monas_jakarta.json").write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print("OK props=%d bg=%dKB" % (len(data["props"]), (OUT / "ludo_monas_jakarta_bg.jpg").stat().st_size // 1024))


if __name__ == "__main__":
    main()
