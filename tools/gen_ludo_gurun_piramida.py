#!/usr/bin/env python3
"""Buat papan DLC Ludo 3D "Gurun Piramida" (JSON) + thumbnail 512x320.

Jalankan dari root project:  python3 tools/gen_ludo_gurun_piramida.py
Keluaran: dlc/ludo/gurun_piramida.json dan dlc/ludo/gurun_piramida.png
Lalu validasi:  python3 tools/validate_ludo_boards.py dlc/ludo/gurun_piramida.json
"""
import json
import math
import random

from PIL import Image, ImageDraw, ImageFilter

BOARD = {
    "id": "gurun_piramida",
    "title": "Gurun Piramida",
    "subtitle": "Gurun malam di bawah bintang, ubin batu pasir emas, bintang aman toska & monumen piramida di pusat",
    "version": 1,
    "environment": {
        "sky_top": "#08081f", "sky_horizon": "#8a4414", "ground_bottom": "#1c1008",
        "ambient_color": "#ffcf94", "ambient_energy": 0.74,
        "sun_color": "#ffb866", "sun_energy": 0.95,
        "fog_color": "#5a3216", "fog_density": 0.004,
        "saturation": 1.1, "contrast": 1.06,
        "lut_preset": "warm_sunset", "fill_color": "#ff9d5c",
    },
    "board": {
        "frame_color": "#4d2e14", "trim_color": "#ffcb5c",
        "tile_color": "#e3c48a", "tile_alt_color": "#c79a5a",
        "star_color": "#35d6c2", "center_color": "#b9822f", "crown_color": "#ffe49a",
        "tile_height": 0.3, "glow_intensity": 0.85,
        "team_colors": ["#ff5448", "#3f8cff", "#35c873", "#ffc62e"],
        "tile_style": "stone", "yard_elevation": 0.44,
        "center_style": "stupa", "lounge_enabled": True, "yard_deco": "",
    },
    "rules": {"bonus_on_six": True, "bonus_on_capture": True, "safe_stars": [0, 8, 13, 21, 26, 34, 39, 47]},
    "props": [
        {"type": "island", "pos": [0, -1.65, 0], "scale": [19.0, 2.4, 19.0], "color": "#6b4120", "accent": "#ffcb5c"},
        {"type": "ring", "pos": [0, -0.35, 0], "scale": [10.8, 0.14, 10.8], "color": "#35d6c2", "accent": "#ffe49a"},
    ],
    "backdrop": {"mode": "quad", "texture": "res://assets/ludo/bg_rumah_adat.jpg", "url": "", "tint": "#ffd6a0", "brightness": 0.95},
}


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def thumbnail(path):
    random.seed(11)
    W, H, HY = 512, 320, 196
    im = Image.new("RGB", (W, H))
    px = im.load()
    top, mid, hor = (8, 8, 31), (70, 36, 72), (224, 128, 52)
    for y in range(H):
        for x in range(W):
            if y < HY:
                t = y / HY
                c = lerp(top, mid, min(1, t * 1.5)) if t < 0.66 else lerp(mid, hor, (t - 0.66) / 0.34)
            else:
                c = lerp((58, 30, 14), (20, 11, 6), (y - HY) / (H - HY))
            px[x, y] = c
    d = ImageDraw.Draw(im)
    for _ in range(90):  # bintang
        x, y, b = random.randrange(W), random.randrange(0, 150), random.randint(150, 255)
        d.point((x, y), fill=(b, b, min(255, b + 20)))
    # bulan sabit: lingkaran penuh dikurangi lingkaran bergeser, dipakai sebagai masker (tanpa piringan gelap)
    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse((400, 36, 436, 72), fill=255)
    md.ellipse((410, 32, 446, 68), fill=0)
    im.paste(Image.new("RGB", (W, H), (255, 236, 176)), (0, 0), mask)
    d = ImageDraw.Draw(im)
    d.polygon([(0, HY)] + [(x, HY - 14 - int(10 * math.sin(x / 58.0))) for x in range(0, W + 1, 8)] + [(W, HY)], fill=(96, 52, 22))

    def pyr(cx, base_y, w, h, light, dark):
        d.polygon([(cx - w // 2, base_y), (cx, base_y - h), (cx, base_y)], fill=light)
        d.polygon([(cx, base_y - h), (cx + w // 2, base_y), (cx, base_y)], fill=dark)

    pyr(150, HY - 8, 150, 104, (214, 150, 70), (122, 70, 30))
    pyr(236, HY - 6, 92, 64, (200, 138, 62), (110, 62, 26))
    pyr(372, HY - 6, 120, 84, (208, 144, 66), (116, 66, 28))
    d.polygon([(0, H)] + [(x, HY + 6 - int(12 * math.sin(x / 70.0 + 1.3))) for x in range(0, W + 1, 8)] + [(W, H)], fill=(52, 28, 12))

    cx, cy = W // 2, 258

    def diamond(rx, ry, fill, outline=None, w=0, oy=0):
        d.polygon([(cx, cy + oy - ry), (cx + rx, cy + oy), (cx, cy + oy + ry), (cx - rx, cy + oy)], fill=fill, outline=outline, width=w)

    diamond(152, 56, (40, 22, 10), oy=8)
    diamond(146, 54, (227, 196, 138), (255, 203, 92), 4)
    diamond(92, 34, (199, 154, 90))
    diamond(52, 19, (53, 214, 194), (255, 228, 154), 3)
    for dx, dy in ((-96, 0), (96, 0), (0, -34), (0, 34)):
        d.ellipse((cx + dx - 4, cy + dy - 4, cx + dx + 4, cy + dy + 4), fill=(53, 214, 194))
    im.filter(ImageFilter.GaussianBlur(0.4)).save(path, optimize=True)


def main():
    with open("dlc/ludo/gurun_piramida.json", "w", encoding="utf-8") as f:
        json.dump(BOARD, f, ensure_ascii=False, indent=1)
        f.write("\n")
    thumbnail("dlc/ludo/gurun_piramida.png")
    print("ditulis: dlc/ludo/gurun_piramida.json + .png")


if __name__ == "__main__":
    main()
