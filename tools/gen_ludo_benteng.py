#!/usr/bin/env python3
"""Generate papan DLC 3D Ludo "Benteng Ksatria" — desain BASE (kandang) baru: tiap warna memiliki benteng mini.
Satu benteng = 3 menara sudut (batang batu + lis + atap kerucut warna tim + bola emas + cincin cahaya) + dua tembok luar
berpagar bergerigi (merlon). Sudut luar (tempat bendera tim) dibiarkan kosong; pintu menghadap petak START tetap terbuka.
Semua dibuat dari prop DLC block/cylinder/cone/sphere/ring (tidak perlu mengubah kode game).

Keluaran (di dlc/ludo/):  benteng_ksatria.json  benteng_ksatria_bg.jpg (latar 1280x720)  benteng_ksatria.png (ikon 512x320)
Pemakaian:  python3 tools/gen_ludo_benteng.py [--bg-url https://...]
"""
import argparse
import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "dlc" / "ludo"
RAW = "https://raw.githubusercontent.com/tmminunion/crate-buddies/main/dlc/ludo/benteng_ksatria_bg.jpg"

TEAM = ["#d6403f", "#3b74d9", "#3fa660", "#e8b923"]            # merah, biru, hijau, kuning (urutan tim 0..3)
TEAM_LIGHT = ["#ff8a80", "#8ab4ff", "#8be3a6", "#ffe27a"]
STONE, STONE_D, STONE_L, GOLD = "#b8b2a2", "#8e887a", "#d3cdbd", "#ffd45a"
TILE_H, YARD_ELEV = 0.28, 0.50
YARD_H = TILE_H + YARD_ELEV + 0.08                              # permukaan podium kandang (sama dengan LudoBoardBuilder)
TILE_STEP = 1.05
YARD_C = [(-4.725, -4.725), (4.725, -4.725), (4.725, 4.725), (-4.725, 4.725)]   # pusat podium tim 0..3 (x, z)
OUTER = [(-1, -1), (1, -1), (1, 1), (-1, 1)]                    # arah sudut luar (tempat bendera) tiap tim


def r2(v):
    return round(v, 3)


def prop(t, pos, scale, color, accent=None, rot_y=None):
    d = {"type": t, "pos": [r2(pos[0]), r2(pos[1]), r2(pos[2])], "scale": [r2(scale[0]), r2(scale[1]), r2(scale[2])], "color": color}
    d["accent"] = accent or color
    if rot_y:
        d["rot_y"] = rot_y
    return d


def tower(cx, cz, team):
    """Menara sudut: batang, lis, atap warna tim, bola emas, cincin cahaya."""
    p = []
    h, y0 = 1.5, YARD_H
    p.append(prop("cylinder", (cx, y0 + h / 2, cz), (0.64, h, 0.64), STONE))
    p.append(prop("cylinder", (cx, y0 + h + 0.09, cz), (0.84, 0.18, 0.84), STONE_D))
    p.append(prop("cone", (cx, y0 + h + 0.18 + 0.36, cz), (0.98, 0.72, 0.98), TEAM[team]))
    p.append(prop("sphere", (cx, y0 + h + 0.18 + 0.72 + 0.04, cz), (0.16, 0.16, 0.16), GOLD))
    p.append(prop("ring", (cx, y0 + 0.95, cz), (0.37, 0.02, 0.37), TEAM_LIGHT[team], TEAM_LIGHT[team]))
    return p


def walls(cx, cz, team):
    """Dua tembok di sisi luar kandang (menjauhi pusat papan) + merlon bergerigi."""
    sx, sz = OUTER[team]
    p = []
    y0 = YARD_H
    wh = 0.55
    for axis in ("z", "x"):
        if axis == "z":   # tembok sejajar sumbu X di tepi z luar
            pos = (cx, y0 + wh / 2, cz + sz * 2.75)
            p.append(prop("block", pos, (4.4, wh, 0.26), STONE))
            for i in range(6):
                x = cx - 1.9 + i * 0.76
                p.append(prop("block", (x, y0 + wh + 0.11, cz + sz * 2.75), (0.38, 0.22, 0.30), STONE_L))
        else:             # tembok sejajar sumbu Z di tepi x luar
            pos = (cx + sx * 2.75, y0 + wh / 2, cz)
            p.append(prop("block", pos, (0.26, wh, 4.4), STONE))
            for i in range(6):
                z = cz - 1.9 + i * 0.76
                p.append(prop("block", (cx + sx * 2.75, y0 + wh + 0.11, z), (0.30, 0.22, 0.38), STONE_L))
    return p


def keep_props():
    props = []
    # tanah, plaza batu, dan kolam cahaya di sekeliling papan
    props.append(prop("island", (0, -1.88, 0), (26.0, 2.8, 26.0), "#4f8f46", GOLD))
    props.append(prop("block", (0, -0.36, 0), (20.4, 0.24, 20.4), "#8d8678", GOLD))
    props.append(prop("block", (0, -0.12, 0), (18.2, 0.24, 18.2), "#a39c8b", GOLD))
    props.append(prop("ring", (0, -0.20, 0), (9.7, 0.14, 9.7), GOLD, GOLD))
    props.append(prop("ring", (0, -0.24, 0), (10.0, 0.14, 10.0), "#6cc4ff", "#6cc4ff"))
    # benteng mini di tiap kandang
    for team, (cx, cz) in enumerate(YARD_C):
        sx, sz = OUTER[team]
        for (ox, oz) in ((-sx, sz), (sx, -sz), (-sx, -sz)):       # 3 sudut selain sudut bendera
            props += tower(cx + ox * 2.75, cz + oz * 2.75, team)
        props += walls(cx, cz, team)
    # pohon cemara di tepi tanah
    rnd = random.Random(21)
    for i in range(14):
        a = i / 14 * math.tau + rnd.uniform(-0.12, 0.12)
        r = rnd.uniform(11.4, 12.6)
        x, z = r * math.cos(a), r * math.sin(a)
        s = rnd.uniform(0.85, 1.25)
        props.append(prop("cylinder", (x, -0.48 + 0.35 * s, z), (0.34 * s, 0.7 * s, 0.34 * s), "#5b3a22"))
        props.append(prop("cone", (x, -0.48 + 0.7 * s + 0.95 * s, z), (1.3 * s, 1.9 * s, 1.3 * s), rnd.choice(["#2f7a45", "#3a8a4e", "#276b3b"])))
    return props


def build_json(bg_url):
    return {
        "id": "benteng_ksatria",
        "title": "Benteng Ksatria",
        "subtitle": "Tiap warna punya benteng mini: menara bertopi warna tim, tembok bergerigi, dan plaza batu di tepi kolam cahaya",
        "version": 1,
        "environment": {
            "sky_top": "#3f6fb8", "sky_horizon": "#f2d3a4", "ground_bottom": "#2a3a2a",
            "ambient_color": "#dfe6f4", "ambient_energy": 0.66, "sun_color": "#fff0cf", "sun_energy": 0.88,
            "fog_color": "#d9c9b0", "fog_density": 0.0022, "saturation": 1.06, "contrast": 1.05,
            "lut_preset": "cinematic_day", "fill_color": "#ffd9a8",
        },
        "board": {
            "frame_color": "#3b3f4a", "trim_color": GOLD, "tile_color": "#cfc9ba", "tile_alt_color": "#aaa493",
            "star_color": GOLD, "center_color": "#8f8a7c", "crown_color": GOLD, "tile_height": TILE_H,
            "glow_intensity": 0.55, "team_colors": TEAM, "tile_style": "stone", "yard_elevation": YARD_ELEV,
            "center_style": "crown", "lounge_enabled": True, "yard_deco": "",
        },
        "rules": {"bonus_on_six": True, "bonus_on_capture": True, "safe_stars": [0, 8, 13, 21, 26, 34, 39, 47]},
        "props": keep_props(),
        "backdrop": {"mode": "quad", "texture": "", "url": bg_url, "tint": "#fff4e2", "brightness": 0.98},
    }


# ---------------------------------------------------------------- gambar
def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def build_bg(w=1280, h=720, S=2):
    W, H = w * S, h * S
    rnd = random.Random(33)
    stops = [(0.0, (56, 96, 170)), (0.42, (132, 168, 218)), (0.70, (238, 206, 160)), (1.0, (250, 226, 186))]
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(H):
        t = y / (H - 1)
        for i in range(len(stops) - 1):
            if stops[i][0] <= t <= stops[i + 1][0]:
                k = (t - stops[i][0]) / (stops[i + 1][0] - stops[i][0])
                d.line([(0, y), (W, y)], fill=lerp(stops[i][1], stops[i + 1][1], k))
                break
    # awan
    cl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cl)
    for _ in range(16):
        cx, cy = rnd.randrange(W), rnd.randrange(int(H * 0.10), int(H * 0.46))
        for _k in range(5):
            rr = rnd.randrange(40, 120) * S // 2
            ox, oy = rnd.randrange(-110, 110) * S // 2, rnd.randrange(-18, 18) * S // 2
            cd.ellipse([cx + ox - rr, cy + oy - rr * 0.5, cx + ox + rr, cy + oy + rr * 0.5], fill=(255, 255, 255, 120))
    im = Image.alpha_composite(im.convert("RGBA"), cl.filter(ImageFilter.GaussianBlur(10 * S))).convert("RGB")
    d = ImageDraw.Draw(im)
    hz = int(H * 0.74)
    # pegunungan berlapis
    for layer, (col, amp, base) in enumerate([((150, 168, 200), 0.10, 0.62), ((112, 138, 172), 0.12, 0.68), ((78, 108, 112), 0.10, 0.73)]):
        pts = [(0, H)]
        x = 0
        ph = rnd.uniform(0, 6)
        while x <= W + 40:
            y = int(H * base - H * amp * (0.5 + 0.5 * math.sin(x / (170 * S) + ph + layer)) - rnd.randrange(0, 8) * S)
            pts.append((x, y))
            x += 40 * S
        pts.append((W, H))
        d.polygon(pts, fill=col)
    # siluet benteng besar di kejauhan
    def castle(cx, base_y, sc, col, lit):
        parts = [(-3.2, 0, 1.4, 4.6), (-1.6, 0, 1.0, 3.2), (0.0, 0, 2.0, 5.4), (1.9, 0, 1.0, 3.4), (3.4, 0, 1.4, 4.4)]
        for ox, _, bw, bh in parts:
            x0, x1 = cx + (ox - bw / 2) * sc, cx + (ox + bw / 2) * sc
            d.rectangle([x0, base_y - bh * sc, x1, base_y], fill=col)
            for m in range(int(bw * 2)):                                    # gerigi
                mx = x0 + m * (x1 - x0) / max(1, int(bw * 2))
                d.rectangle([mx, base_y - bh * sc - 0.22 * sc, mx + 0.22 * sc, base_y - bh * sc], fill=col)
            d.polygon([(x0 - 0.1 * sc, base_y - bh * sc - 0.2 * sc), ((x0 + x1) / 2, base_y - (bh + 1.5) * sc), (x1 + 0.1 * sc, base_y - bh * sc - 0.2 * sc)], fill=col)
            for wy in range(1, int(bh)):                                     # jendela menyala
                if rnd.random() < 0.55:
                    wx = (x0 + x1) / 2
                    d.rectangle([wx - 0.08 * sc, base_y - (wy + 0.2) * sc, wx + 0.08 * sc, base_y - (wy + 0.7) * sc], fill=lit)
        d.rectangle([cx - 4.4 * sc, base_y - 1.4 * sc, cx + 4.6 * sc, base_y], fill=col)
    castle(int(W * 0.50), hz + int(H * 0.012), 34 * S, (62, 72, 100), (255, 214, 120))
    castle(int(W * 0.17), hz + int(H * 0.02), 18 * S, (74, 90, 118), (255, 222, 150))
    castle(int(W * 0.86), hz + int(H * 0.02), 20 * S, (74, 90, 118), (255, 222, 150))
    # padang & jalan
    d.rectangle([0, hz, W, H], fill=(94, 148, 82))
    for i in range(0, W, 60 * S):
        d.polygon([(i, H), (i + 70 * S, H), (i + 35 * S, hz + 8 * S)], fill=(84, 138, 74))
    d.polygon([(W * 0.46, hz), (W * 0.54, hz), (W * 0.74, H), (W * 0.26, H)], fill=(196, 172, 128))
    # bendera warna tim di barisan depan
    for i, col in enumerate(TEAM):
        x = int(W * (0.12 + 0.25 * i))
        d.rectangle([x, hz - 90 * S, x + 3 * S, hz + 6 * S], fill=(70, 60, 50))
        d.polygon([(x + 3 * S, hz - 90 * S), (x + 52 * S, hz - 76 * S), (x + 3 * S, hz - 60 * S)], fill=tuple(int(col[j:j + 2], 16) for j in (1, 3, 5)))
    return im.resize((w, h), Image.LANCZOS)


def build_icon(bg):
    w, h = 512, 320
    im = bg.resize((w, int(w * bg.size[1] / bg.size[0])), Image.LANCZOS).crop((0, 40, w, 40 + h)).convert("RGB")
    d = ImageDraw.Draw(im, "RGBA")
    c, cs = 15, 14
    ox, oy = (w - c * cs) // 2, (h - c * cs) // 2 + 6
    d.rounded_rectangle([ox - 8, oy - 8, ox + c * cs + 8, oy + c * cs + 8], 10, fill=(40, 44, 58, 220), outline=(255, 212, 90, 255), width=2)
    yards = [(0, 0), (9, 0), (9, 9), (0, 9)]
    for t, (yx, yy) in enumerate(yards):
        col = tuple(int(TEAM[t][j:j + 2], 16) for j in (1, 3, 5))
        d.rectangle([ox + yx * cs, oy + yy * cs, ox + (yx + 6) * cs, oy + (yy + 6) * cs], fill=col)
        sx, sz = OUTER[t]
        for (qx, qz) in ((-sx, sz), (sx, -sz), (-sx, -sz)):                  # 3 menara sudut
            tx = ox + (yx + 3 + qx * 2.6) * cs
            ty = oy + (yy + 3 + qz * 2.6) * cs
            d.ellipse([tx - 5, ty - 5, tx + 5, ty + 5], fill=(236, 230, 214, 255), outline=(60, 50, 40, 255))
            d.ellipse([tx - 2.5, ty - 2.5, tx + 2.5, ty + 2.5], fill=col)
    for i in range(c):                                                      # salib jalur putih
        d.rectangle([ox + 6 * cs, oy + i * cs, ox + 9 * cs, oy + (i + 1) * cs], fill=(246, 240, 226, 255), outline=(150, 142, 120, 255))
        d.rectangle([ox + i * cs, oy + 6 * cs, ox + (i + 1) * cs, oy + 9 * cs], fill=(246, 240, 226, 255), outline=(150, 142, 120, 255))
    d.rectangle([ox + 6 * cs, oy + 6 * cs, ox + 9 * cs, oy + 9 * cs], fill=(255, 212, 90, 255), outline=(120, 96, 30, 255))
    return im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bg-url", default=RAW)
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    data = build_json(a.bg_url)
    (OUT / "benteng_ksatria.json").write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    bg = build_bg()
    bg.save(OUT / "benteng_ksatria_bg.jpg", quality=88)
    build_icon(bg).save(OUT / "benteng_ksatria.png", optimize=True)
    print("props:", len(data["props"]), "| json", (OUT / "benteng_ksatria.json").stat().st_size // 1024, "KB | bg", (OUT / "benteng_ksatria_bg.jpg").stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
