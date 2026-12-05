#!/usr/bin/env python3
"""Generate 10 bendera DLC Ludo 3D (PNG 512x320) -> dlc/flags/<id>.png + dlc/flags/_sheet.jpg (contact sheet)."""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent.parent / "dlc" / "flags"
W, H, S = 512, 320, 4
w, h = W * S, H * S


def star(d, cx, cy, r, fill, rot=-90, inner=0.42):
    pts = []
    for i in range(10):
        a = math.radians(rot + i * 36); rr = r if i % 2 == 0 else r * inner
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    d.polygon(pts, fill=fill)


def frame(d, col, t=14):
    d.rectangle([t * S, t * S, w - t * S, h - t * S], outline=col, width=5 * S)


def vgrad(im, top, bot):
    d = ImageDraw.Draw(im)
    for y in range(h):
        k = y / (h - 1); d.line([(0, y), (w, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * k) for i in range(3)))


def merah_putih(d, im):
    d.rectangle([0, 0, w, h // 2], fill=(222, 28, 44)); d.rectangle([0, h // 2, w, h], fill=(250, 250, 250))
    d.rectangle([0, h // 2 - 3 * S, w, h // 2 + 3 * S], fill=(200, 200, 200))


def batik_kawung(d, im):
    d.rectangle([0, 0, w, h], fill=(86, 52, 28))
    r = 34 * S
    for row in range(-1, 16):
        for col in range(-1, 12):
            cx = col * r * 1.5 + (r * 0.75 if row % 2 else 0); cy = row * r * 0.75
            for k, c in enumerate([(232, 190, 110), (86, 52, 28)]):
                rr = r * (0.62 - k * 0.2)
                d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=(232, 190, 110), width=3 * S) if k == 0 else d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=(200, 140, 60))
    frame(d, (255, 214, 120))


def sayap_emas(d, im):
    vgrad(im, (22, 18, 56), (70, 24, 80))
    cx, cy = w // 2, h // 2 + 10 * S
    for sgn in (-1, 1):
        for i in range(7):
            a0 = math.radians(-15 + i * 12); L = (150 + i * 10) * S
            x1 = cx + sgn * math.cos(a0) * L; y1 = cy - math.sin(a0) * L * 0.9
            ox = sgn * 10 * S
            d.polygon([(cx + sgn * 20 * S, cy), (x1, y1), (x1 - sgn * 22 * S, y1 + 24 * S), (cx + sgn * 20 * S, cy + 16 * S + i * 3 * S)], fill=(255, 196 - i * 10, 50 + i * 6))
    d.ellipse([cx - 34 * S, cy - 44 * S, cx + 34 * S, cy + 44 * S], fill=(255, 226, 120))
    d.ellipse([cx - 14 * S, cy - 70 * S, cx + 14 * S, cy - 44 * S], fill=(255, 226, 120))
    d.polygon([(cx, cy - 62 * S), (cx + 26 * S, cy - 52 * S), (cx, cy - 46 * S)], fill=(230, 120, 30))
    frame(d, (255, 214, 120))


def api_biru(d, im):
    vgrad(im, (8, 14, 40), (20, 40, 100))
    cx = w // 2
    for k, (sc, col) in enumerate([(1.0, (30, 90, 220)), (0.75, (60, 170, 255)), (0.5, (170, 240, 255)), (0.28, (255, 255, 255))]):
        hh = 220 * S * sc; ww = 150 * S * sc; by = h - 26 * S
        d.polygon([(cx, by - hh), (cx + ww * 0.5, by - hh * 0.35), (cx + ww * 0.62, by - hh * 0.05), (cx + ww * 0.3, by), (cx - ww * 0.3, by), (cx - ww * 0.62, by - hh * 0.05), (cx - ww * 0.5, by - hh * 0.4)], fill=col)
    for sx in (90, 190, 330, 420):
        d.polygon([(sx * S, h - 26 * S), (sx * S + 20 * S, h - 100 * S), (sx * S + 40 * S, h - 26 * S)], fill=(50, 130, 240))
    frame(d, (120, 200, 255))


def harimau(d, im):
    d.rectangle([0, 0, w, h], fill=(238, 140, 28))
    import random; r = random.Random(4)
    for i in range(16):
        x = i * 34 * S - 10 * S + r.randrange(-8, 8) * S
        d.polygon([(x, 0), (x + 24 * S, 0), (x + 40 * S + r.randrange(-12, 12) * S, h // 2), (x + 18 * S, h), (x - 6 * S, h), (x + 14 * S, h // 2)], fill=(28, 18, 14))
    d.ellipse([w // 2 - 62 * S, h // 2 - 62 * S, w // 2 + 62 * S, h // 2 + 62 * S], fill=(252, 244, 220), outline=(28, 18, 14), width=6 * S)
    star(d, w // 2, h // 2 + 2 * S, 40 * S, (28, 18, 14))


def gunungan(d, im):
    d.rectangle([0, 0, w, h], fill=(124, 22, 34))
    cx = w // 2
    d.polygon([(cx, 20 * S), (cx + 110 * S, h - 20 * S), (cx - 110 * S, h - 20 * S)], fill=(255, 205, 80))
    d.polygon([(cx, 56 * S), (cx + 82 * S, h - 30 * S), (cx - 82 * S, h - 30 * S)], fill=(124, 22, 34))
    d.polygon([(cx, 92 * S), (cx + 54 * S, h - 40 * S), (cx - 54 * S, h - 40 * S)], fill=(255, 205, 80))
    d.polygon([(cx, 124 * S), (cx + 30 * S, h - 50 * S), (cx - 30 * S, h - 50 * S)], fill=(40, 120, 90))
    star(d, cx, 188 * S, 18 * S, (255, 238, 170))
    frame(d, (255, 205, 80))


def samudra(d, im):
    vgrad(im, (150, 226, 250), (10, 60, 140))
    for k in range(7):
        y = 70 * S + k * 38 * S; amp = (10 + k * 2) * S
        pts = [(x, y + math.sin(x / (60 * S) + k) * amp) for x in range(0, w + 8 * S, 8 * S)]
        d.polygon(pts + [(w, h), (0, h)], fill=(int(30 + k * 6), int(130 - k * 12), int(210 - k * 14)))
        d.line(pts, fill=(235, 250, 255), width=3 * S)
    d.ellipse([w - 130 * S, 24 * S, w - 60 * S, 94 * S], fill=(255, 244, 190))


def cyber_grid(d, im):
    vgrad(im, (18, 4, 48), (86, 8, 90))
    hz = int(h * 0.55)
    d.ellipse([w // 2 - 90 * S, hz - 90 * S, w // 2 + 90 * S, hz + 90 * S], fill=(255, 70, 160))
    d.rectangle([0, hz, w, h], fill=(14, 4, 34))
    for k in range(-14, 15):
        d.line([(w // 2 + k * 14 * S, hz), (w // 2 + k * 90 * S, h)], fill=(40, 230, 255), width=2 * S)
    for k in range(1, 9):
        y = hz + (k / 8) ** 2 * (h - hz); d.line([(0, y), (w, y)], fill=(40, 230, 255), width=2 * S)
    for k in range(5):
        d.rectangle([0, hz - 90 * S + k * 20 * S, w, hz - 84 * S + k * 20 * S], fill=(18, 4, 48)) if k > 1 else None
    frame(d, (40, 230, 255))


def catur_mahkota(d, im):
    n = 8; cw = w // n; ch = h // 5
    for r in range(5):
        for c in range(n):
            d.rectangle([c * cw, r * ch, (c + 1) * cw, (r + 1) * ch], fill=(24, 24, 32) if (r + c) % 2 else (240, 236, 224))
    cx, cy = w // 2, h // 2
    d.ellipse([cx - 78 * S, cy - 78 * S, cx + 78 * S, cy + 78 * S], fill=(150, 20, 40), outline=(255, 205, 60), width=6 * S)
    base = cy + 30 * S
    d.polygon([(cx - 48 * S, base), (cx - 56 * S, cy - 34 * S), (cx - 26 * S, cy - 4 * S), (cx, cy - 46 * S), (cx + 26 * S, cy - 4 * S), (cx + 56 * S, cy - 34 * S), (cx + 48 * S, base)], fill=(255, 205, 60))
    d.rectangle([cx - 48 * S, base, cx + 48 * S, base + 12 * S], fill=(255, 226, 120))
    for px in (-56, 0, 56):
        d.ellipse([cx + px * S - 7 * S, cy - (34 if px else 46) * S - 7 * S, cx + px * S + 7 * S, cy - (34 if px else 46) * S + 7 * S], fill=(255, 245, 200))


def monas_senja(d, im):
    vgrad(im, (36, 28, 100), (255, 150, 74))
    d.rectangle([0, int(h * 0.78), w, h], fill=(26, 38, 34))
    cx = w // 2
    d.polygon([(cx - 22 * S, int(h * 0.78)), (cx - 7 * S, 90 * S), (cx + 7 * S, 90 * S), (cx + 22 * S, int(h * 0.78))], fill=(250, 238, 218))
    d.polygon([(cx - 34 * S, 90 * S), (cx + 34 * S, 90 * S), (cx + 18 * S, 108 * S), (cx - 18 * S, 108 * S)], fill=(246, 230, 206))
    d.polygon([(cx, 34 * S), (cx + 15 * S, 76 * S), (cx + 8 * S, 90 * S), (cx - 8 * S, 90 * S), (cx - 15 * S, 76 * S)], fill=(255, 196, 40))
    d.rectangle([cx - 90 * S, int(h * 0.78) - 10 * S, cx + 90 * S, int(h * 0.78)], fill=(226, 206, 178))
    frame(d, (255, 214, 120))


def teratai(d, im):
    vgrad(im, (24, 90, 110), (10, 40, 70))
    cx, cy = w // 2, h // 2 + 30 * S
    for ring, col in [(0, (255, 170, 200)), (1, (255, 205, 224)), (2, (255, 240, 246))]:
        n = 8 - ring * 2
        for i in range(n):
            a = math.radians(-90 + (i - (n - 1) / 2) * (170 / max(n - 1, 1)))
            L = (130 - ring * 34) * S; px = cx + math.cos(a) * L; py = cy + math.sin(a) * L
            ox, oy = -math.sin(a) * 26 * S, math.cos(a) * 26 * S
            d.polygon([(cx, cy), (px + ox, py + oy), (px, py - 10 * S), (px - ox, py - oy)], fill=col)
    d.ellipse([cx - 12 * S, cy - 12 * S, cx + 12 * S, cy + 12 * S], fill=(255, 210, 70))
    d.ellipse([cx - 150 * S, cy + 20 * S, cx + 150 * S, cy + 80 * S], outline=(120, 220, 200), width=3 * S)
    frame(d, (150, 230, 215))


FLAGS = [
    ("bendera_merah_putih", "Merah Putih", merah_putih), ("bendera_batik_kawung", "Batik Kawung", batik_kawung),
    ("bendera_sayap_emas", "Sayap Emas", sayap_emas), ("bendera_api_biru", "Api Biru", api_biru),
    ("bendera_harimau", "Harimau Loreng", harimau), ("bendera_gunungan", "Gunungan Wayang", gunungan),
    ("bendera_samudra", "Samudra", samudra), ("bendera_cyber_grid", "Cyber Senja", cyber_grid),
    ("bendera_catur_mahkota", "Catur Mahkota", catur_mahkota), ("bendera_monas_senja", "Monas Senja", monas_senja),
]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    imgs = []
    for fid, title, fn in FLAGS:
        im = Image.new("RGB", (w, h)); d = ImageDraw.Draw(im)
        fn(d, im)
        im = im.resize((W, H), Image.LANCZOS)
        im.save(OUT / (fid + ".png"), optimize=True)
        imgs.append((fid, title, im))
        print(fid, (OUT / (fid + ".png")).stat().st_size // 1024, "KB")
    sheet = Image.new("RGB", (5 * 260 + 10, 2 * 190 + 10), (20, 20, 28)); sd = ImageDraw.Draw(sheet)
    for i, (fid, title, im) in enumerate(imgs):
        x, y = 10 + (i % 5) * 260, 10 + (i // 5) * 190
        sheet.paste(im.resize((250, 156), Image.LANCZOS), (x, y)); sd.text((x + 4, y + 160), title, fill=(255, 255, 255))
    sheet.save(OUT.parent / "_flags_sheet.jpg", quality=88)


if __name__ == "__main__":
    main()
