#!/usr/bin/env python3
"""Generator 7 Emblem Rank Cyberpunk Esports (1★ Rookie -> 7★ Legendary) untuk The Cup Tip.

Merender pada 1024x1024 RGBA dengan 4x supersampling Lanczos ke 256x256 PNG transparan:
  - assets/ranks/rank_0.png  Rookie       (1 Bintang ★)
  - assets/ranks/rank_1.png  Veteran      (2 Bintang ★★)
  - assets/ranks/rank_2.png  Elite        (3 Bintang ★★★)
  - assets/ranks/rank_3.png  Pro          (4 Bintang ★★★★)
  - assets/ranks/rank_4.png  Master       (5 Bintang ★★★★★)
  - assets/ranks/rank_5.png  Grand Master (6 Bintang ★★★★★★)
  - assets/ranks/rank_6.png  Legendary    (7 Bintang ★★★★★★★)

Jalankan dari root proyek: python3 tools/gen_rank_emblems.py
"""
import math
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 1024
CX, CY = S // 2, S // 2 + 24
OUT_DIR = "assets/ranks"
OUT_SIZE = 256


def lerp_col(c1, c2, t):
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(3))


def make_gradient_fill(mask_img: Image.Image, c_top, c_bot, sheen=True) -> Image.Image:
    """Isi poligon dengan gradien vertikal + kilau specular metalik diagonal 45°."""
    h, w = S, S
    y = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    x = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    for ch in range(3):
        rgb[..., ch] = c_top[ch] * (1.0 - y) + c_bot[ch] * y
    if sheen:
        diag = np.exp(-(((x * 0.85 + y * 0.55) - 0.52) ** 2) / 0.012) * 0.34
        diag2 = np.exp(-(((x * 0.85 + y * 0.55) - 0.72) ** 2) / 0.004) * 0.18
        boost = (diag + diag2)[..., None] * 255.0
        rgb = np.clip(rgb + boost, 0, 255)
    alpha = np.array(mask_img, dtype=np.uint8)
    out = np.dstack([rgb.astype(np.uint8), alpha])
    return Image.fromarray(out, "RGBA")


def draw_poly_grad(base: Image.Image, pts, c_top, c_bot, outline=None, ow=8, sheen=True):
    mask = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(mask)
    md.polygon(pts, fill=255)
    grad = make_gradient_fill(mask, c_top, c_bot, sheen=sheen)
    base.alpha_composite(grad)
    if outline is not None and ow > 0:
        d = ImageDraw.Draw(base)
        closed = list(pts) + [pts[0]]
        d.line(closed, fill=outline, width=ow, joint="curve")


def draw_glow_poly(base: Image.Image, pts, col, blur_r=28, alpha=170):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.polygon(pts, fill=(col[0], col[1], col[2], alpha))
    layer = layer.filter(ImageFilter.GaussianBlur(blur_r))
    base.alpha_composite(layer)


def draw_glow_ring(base: Image.Image, cx, cy, r, col, width=16, blur_r=22):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(col[0], col[1], col[2], 220), width=width)
    glow = layer.filter(ImageFilter.GaussianBlur(blur_r))
    base.alpha_composite(glow)
    base.alpha_composite(layer)


def draw_3d_star(base: Image.Image, cx, cy, r_out, col_light=(255, 250, 195), col_mid=(255, 206, 48), col_dark=(195, 118, 12), glow_col=(255, 208, 60)):
    """Gambar bintang 5-sudut 3D berfaset tajam dengan halo neon."""
    r_in = r_out * 0.43
    outer = []
    inner = []
    for k in range(5):
        a_out = -math.pi / 2.0 + k * (2.0 * math.pi / 5.0)
        a_in = a_out + math.pi / 5.0
        outer.append((cx + math.cos(a_out) * r_out, cy + math.sin(a_out) * r_out))
        inner.append((cx + math.cos(a_in) * r_in, cy + math.sin(a_in) * r_in))

    # Glow belakang bintang
    pts_full = []
    for k in range(5):
        pts_full.append(outer[k])
        pts_full.append(inner[k])
    draw_glow_poly(base, pts_full, glow_col, blur_r=max(8, int(r_out * 0.38)), alpha=200)

    # 10 segitiga faset 3D (kiri terang, kanan gelap)
    d = ImageDraw.Draw(base)
    c_pt = (cx, cy)
    for k in range(5):
        p_out = outer[k]
        p_in_r = inner[k]
        p_in_l = inner[(k - 1) % 5]
        # faset terang
        d.polygon([c_pt, p_in_l, p_out], fill=(col_light[0], col_light[1], col_light[2], 255))
        # faset sedang/gelap
        f_col = col_mid if k in (0, 1, 4) else col_dark
        d.polygon([c_pt, p_out, p_in_r], fill=(f_col[0], f_col[1], f_col[2], 255))

    # Rim emas tajam
    closed = pts_full + [pts_full[0]]
    d.line(closed, fill=(255, 248, 205, 245), width=max(3, int(r_out * 0.08)), joint="curve")


def draw_mecha_wings(base: Image.Image, n_blades: int, c_top, c_bot, accent, spread=1.0):
    """Sayap mecha cyberpunk berlapis simetris kiri-kanan."""
    if n_blades <= 0:
        return
    for side in (-1, 1):
        for b in range(n_blades):
            frac = b / max(1, n_blades - 1) if n_blades > 1 else 0.0
            y0 = CY - 140 + b * 54
            length = (165 + (n_blades - b) * 44) * spread
            tip_y = y0 - (72 - b * 24)
            thickness = 58 - b * 5
            pts = [
                (CX + side * 145, y0),
                (CX + side * (145 + length), tip_y),
                (CX + side * (145 + length * 0.84), tip_y + thickness),
                (CX + side * 150, y0 + thickness + 12),
            ]
            draw_glow_poly(base, pts, accent, blur_r=22, alpha=145)
            draw_poly_grad(base, pts, c_top, c_bot, outline=(accent[0], accent[1], accent[2], 245), ow=6)
            # Garis aksen energi di tengah bilah
            d = ImageDraw.Draw(base)
            d.line(
                [(CX + side * 168, y0 + thickness * 0.42), (CX + side * (145 + length * 0.80), tip_y + thickness * 0.48)],
                fill=(255, 255, 255, 195),
                width=5,
            )


def shield_points(scale=1.0, sharp=0.0, cy_off=0.0):
    cy = CY + cy_off
    w = 235 * scale
    h_top = 225 * scale
    h_mid = 95 * scale
    h_bot = 275 * scale
    return [
        (CX, cy - h_top - sharp * 28),
        (CX + w * 0.88, cy - h_top * 0.68),
        (CX + w, cy + h_mid * 0.35),
        (CX + w * 0.62, cy + h_bot * 0.72),
        (CX, cy + h_bot),
        (CX - w * 0.62, cy + h_bot * 0.72),
        (CX - w, cy + h_mid * 0.35),
        (CX - w * 0.88, cy - h_top * 0.68),
    ]


def draw_crown(base: Image.Image, cy_base: float, scale=1.0, gem_col=(45, 245, 255)):
    """Mahkota kaisar 5-pucuk emas berpermata neon."""
    w = 195 * scale
    h = 135 * scale
    pts = [
        (CX - w * 0.78, cy_base),
        (CX - w, cy_base - h * 0.72),
        (CX - w * 0.48, cy_base - h * 0.35),
        (CX - w * 0.34, cy_base - h * 0.90),
        (CX - w * 0.14, cy_base - h * 0.48),
        (CX, cy_base - h * 1.12),
        (CX + w * 0.14, cy_base - h * 0.48),
        (CX + w * 0.34, cy_base - h * 0.90),
        (CX + w * 0.48, cy_base - h * 0.35),
        (CX + w, cy_base - h * 0.72),
        (CX + w * 0.78, cy_base),
    ]
    draw_glow_poly(base, pts, (255, 210, 50), blur_r=22, alpha=180)
    draw_poly_grad(base, pts, (255, 244, 150), (218, 138, 18), outline=(255, 250, 210, 255), ow=7)
    # Permata tengah + 2 samping
    for gx, gy, gr in [(CX, cy_base - h * 0.36, 24 * scale), (CX - w * 0.48, cy_base - h * 0.24, 15 * scale), (CX + w * 0.48, cy_base - h * 0.24, 15 * scale)]:
        g_pts = [(gx, gy - gr), (gx + gr * 0.75, gy), (gx, gy + gr), (gx - gr * 0.75, gy)]
        draw_glow_poly(base, g_pts, gem_col, blur_r=14, alpha=210)
        draw_poly_grad(base, g_pts, (235, 255, 255), gem_col, outline=(255, 255, 255, 240), ow=4, sheen=False)


def draw_faceted_gem(base: Image.Image, cx, cy, rx, ry, c_hi, c_mid, c_dark, glow_col):
    outer = [(cx, cy - ry), (cx + rx, cy), (cx, cy + ry), (cx - rx, cy)]
    draw_glow_poly(base, outer, glow_col, blur_r=30, alpha=215)
    d = ImageDraw.Draw(base)
    c = (cx, cy)
    d.polygon([c, outer[3], outer[0]], fill=(c_hi[0], c_hi[1], c_hi[2], 255))
    d.polygon([c, outer[0], outer[1]], fill=(c_mid[0], c_mid[1], c_mid[2], 255))
    d.polygon([c, outer[1], outer[2]], fill=(c_dark[0], c_dark[1], c_dark[2], 255))
    d.polygon([c, outer[2], outer[3]], fill=(c_mid[0], c_mid[1], c_mid[2], 255))
    # Inti refleksi kecil
    inner = [(cx, cy - ry * 0.46), (cx + rx * 0.46, cy), (cx, cy + ry * 0.46), (cx - rx * 0.46, cy)]
    d.polygon(inner, fill=(255, 255, 255, 130))
    d.line(outer + [outer[0]], fill=(255, 255, 255, 235), width=6, joint="curve")


def draw_cuptip_core(base: Image.Image, cx, cy):
    """Silinder ujung elektroda las tembaga mini khas The Cup Tip."""
    d = ImageDraw.Draw(base)
    rw, rh = 68, 96
    # Kubah atas
    d.pieslice((cx - rw, cy - rh - 10, cx + rw, cy - rh + rw * 2 - 10), 180, 360, fill=(242, 146, 68, 255))
    # Badan silinder
    d.rectangle((cx - rw, cy - rh + rw - 10, cx + rw, cy + rh * 0.65), fill=(214, 112, 46, 255))
    # Kilau kiri
    d.rectangle((cx - rw + 14, cy - rh + rw - 18, cx - rw + 38, cy + rh * 0.60), fill=(255, 212, 155, 155))
    # Sabuk biru tim + garis neon
    d.rectangle((cx - rw - 6, cy + 4, cx + rw + 6, cy + 48), fill=(24, 62, 156, 255))
    d.rectangle((cx - rw - 6, cy + 20, cx + rw + 6, cy + 32), fill=(52, 238, 255, 255))
    # Mata kecil ekspresif
    for sx in (-24, 24):
        d.ellipse((cx + sx - 13, cy - 36, cx + sx + 13, cy - 10), fill=(255, 255, 255, 255))
        d.ellipse((cx + sx - 7, cy - 30, cx + sx + 7, cy - 16), fill=(18, 24, 38, 255))


def draw_stars_arc(base: Image.Image, count: int, cy_arc: float, span_x: float, arc_lift: float, star_r: float, star_pal=None):
    """Gambar deret bintang (1..7) presisi sepanjang busur simetris."""
    if star_pal is None:
        star_pal = ((255, 252, 200), (255, 208, 44), (195, 118, 12), (255, 210, 65))
    c_l, c_m, c_d, c_g = star_pal
    if count == 1:
        draw_3d_star(base, CX, cy_arc - arc_lift * 0.35, star_r * 1.15, c_l, c_m, c_d, c_g)
        return
    for i in range(count):
        t = (i / (count - 1)) * 2.0 - 1.0  # -1 .. +1
        sx = CX + t * span_x
        # Busur melengkung anggun (bintang tengah sedikit lebih tinggi & sedikit lebih besar)
        sy = cy_arc - (1.0 - t * t) * arc_lift
        r = star_r * (1.16 if abs(t) < 0.05 else (1.02 - abs(t) * 0.08))
        draw_3d_star(base, sx, sy, r, c_l, c_m, c_d, c_g)


RANKS = [
    {
        "idx": 0, "name": "ROOKIE", "stars": 1,
        "rim_top": (236, 152, 86), "rim_bot": (132, 68, 28),
        "in_top": (78, 44, 26), "in_bot": (26, 16, 18),
        "glow": (238, 138, 62), "accent": (255, 186, 98),
        "wings": 0, "crown": False, "core": "cuptip",
        "star_pal": ((255, 236, 190), (236, 152, 74), (156, 82, 28), (242, 156, 78)),
    },
    {
        "idx": 1, "name": "VETERAN", "stars": 2,
        "rim_top": (222, 236, 252), "rim_bot": (102, 124, 152),
        "in_top": (32, 54, 86), "in_bot": (12, 22, 42),
        "glow": (96, 198, 255), "accent": (140, 226, 255),
        "wings": 1, "crown": False, "core": "chevron",
        "star_pal": ((240, 252, 255), (168, 218, 255), (72, 124, 186), (110, 208, 255)),
    },
    {
        "idx": 2, "name": "ELITE", "stars": 3,
        "rim_top": (255, 230, 112), "rim_bot": (196, 118, 18),
        "in_top": (84, 48, 16), "in_bot": (30, 18, 12),
        "glow": (255, 178, 36), "accent": (255, 216, 82),
        "wings": 2, "crown": False, "core": "amber_gem",
        "star_pal": ((255, 252, 204), (255, 206, 48), (190, 114, 14), (255, 196, 45)),
    },
    {
        "idx": 3, "name": "PRO", "stars": 4,
        "rim_top": (128, 248, 255), "rim_bot": (18, 144, 192),
        "in_top": (16, 62, 92), "in_bot": (8, 24, 48),
        "glow": (36, 232, 255), "accent": (110, 248, 255),
        "wings": 2, "crown": False, "core": "diamond",
        "star_pal": ((236, 255, 255), (68, 238, 255), (18, 134, 184), (48, 236, 255)),
    },
    {
        "idx": 4, "name": "MASTER", "stars": 5,
        "rim_top": (218, 152, 255), "rim_bot": (108, 42, 214),
        "in_top": (56, 22, 102), "in_bot": (20, 10, 46),
        "glow": (186, 82, 255), "accent": (236, 132, 255),
        "wings": 3, "crown": False, "core": "plasma",
        "star_pal": ((255, 244, 214), (242, 184, 255), (146, 68, 228), (210, 112, 255)),
    },
    {
        "idx": 5, "name": "G. MASTER", "stars": 6,
        "rim_top": (255, 198, 78), "rim_bot": (208, 62, 24),
        "in_top": (94, 24, 18), "in_bot": (36, 10, 18),
        "glow": (255, 112, 34), "accent": (255, 206, 76),
        "wings": 4, "crown": True, "core": "trident",
        "star_pal": ((255, 252, 204), (255, 196, 44), (206, 92, 16), (255, 166, 38)),
    },
    {
        "idx": 6, "name": "LEGENDARY", "stars": 7,
        "rim_top": (255, 240, 128), "rim_bot": (224, 122, 20),
        "in_top": (132, 18, 44), "in_bot": (34, 8, 32),
        "glow": (255, 68, 106), "accent": (52, 244, 255),
        "wings": 5, "crown": True, "core": "ruby_legend",
        "star_pal": ((255, 255, 218), (255, 214, 46), (204, 122, 14), (255, 220, 72)),
    },
]


def render_emblem(cfg: dict) -> Image.Image:
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    idx = cfg["idx"]
    glow = cfg["glow"]
    accent = cfg["accent"]

    # 1. Cincin energi belakang untuk Pro..Legendary
    if idx >= 3:
        draw_glow_ring(img, CX, CY, 305 + idx * 14, glow, width=14 + idx * 2, blur_r=26)
    if idx == 6:
        # Halo ganda kosmik emas + cyan untuk Legendary
        draw_glow_ring(img, CX, CY - 6, 385, (52, 244, 255), width=12, blur_r=22)
        draw_glow_ring(img, CX, CY - 6, 345, (255, 214, 54), width=16, blur_r=24)

    # 2. Sayap Mecha Cyber
    if cfg["wings"] > 0:
        draw_mecha_wings(
            img,
            cfg["wings"],
            cfg["rim_top"],
            cfg["rim_bot"],
            accent,
            spread=0.86 + idx * 0.055,
        )

    # 3. Mahkota Kaisar di atas perisai (Grand Master & Legendary)
    if cfg["crown"]:
        draw_crown(img, CY - 226, scale=0.88 if idx == 5 else 1.06, gem_col=(52, 244, 255))

    # 4. Perisai Utama Berbevel 3D
    outer_pts = shield_points(scale=1.04 if idx == 6 else 0.98, sharp=0.55 if idx >= 3 else 0.15)
    inner_pts = shield_points(scale=0.85 if idx == 6 else 0.80, sharp=0.45 if idx >= 3 else 0.10)
    draw_glow_poly(img, outer_pts, glow, blur_r=36, alpha=185)
    draw_poly_grad(img, outer_pts, cfg["rim_top"], cfg["rim_bot"], outline=(255, 250, 220, 235), ow=10)
    draw_poly_grad(img, inner_pts, cfg["in_top"], cfg["in_bot"], outline=(accent[0], accent[1], accent[2], 230), ow=7)

    # Garis teknologi internal tipis
    d = ImageDraw.Draw(img)
    d.line([(CX - 148, CY - 78), (CX - 110, CY - 40), (CX - 110, CY + 62)], fill=(accent[0], accent[1], accent[2], 145), width=5)
    d.line([(CX + 148, CY - 78), (CX + 110, CY - 40), (CX + 110, CY + 62)], fill=(accent[0], accent[1], accent[2], 145), width=5)

    # 5. Inti Emblem Khas per Rank
    core = cfg["core"]
    if core == "cuptip":
        draw_cuptip_core(img, CX, CY + 8)
    elif core == "chevron":
        for dy in (-44, 34):
            chev = [
                (CX, CY + dy - 56), (CX + 108, CY + dy + 16), (CX + 108, CY + dy + 56),
                (CX, CY + dy - 16), (CX - 108, CY + dy + 56), (CX - 108, CY + dy + 16),
            ]
            draw_glow_poly(img, chev, (96, 214, 255), blur_r=18, alpha=185)
            draw_poly_grad(img, chev, (230, 250, 255), (72, 164, 238), outline=(255, 255, 255, 220), ow=5)
    elif core == "amber_gem":
        draw_faceted_gem(img, CX, CY + 6, 98, 126, (255, 252, 198), (255, 190, 42), (186, 92, 14), (255, 180, 40))
    elif core == "diamond":
        draw_faceted_gem(img, CX, CY + 4, 108, 138, (236, 255, 255), (56, 236, 255), (14, 118, 178), (38, 232, 255))
    elif core == "plasma":
        # Pedang plasma silang belakang + inti kristal ungu
        for sgn in (-1, 1):
            blade = [
                (CX + sgn * 112, CY - 112), (CX + sgn * 134, CY - 90),
                (CX - sgn * 96, CY + 132), (CX - sgn * 118, CY + 110),
            ]
            draw_poly_grad(img, blade, (242, 210, 255), (138, 66, 234), outline=(255, 255, 255, 220), ow=4)
        draw_faceted_gem(img, CX, CY + 4, 88, 118, (255, 232, 255), (206, 86, 255), (96, 24, 176), (204, 88, 255))
    elif core == "trident":
        # Trisula emas menyala di tengah
        for sx, h_off in [(-64, 46), (0, 96), (64, 46)]:
            prong = [(CX + sx, CY - 56 - h_off), (CX + sx + 22, CY + 18), (CX + sx, CY + 34), (CX + sx - 22, CY + 18)]
            draw_glow_poly(img, prong, (255, 180, 42), blur_r=16, alpha=180)
            draw_poly_grad(img, prong, (255, 248, 175), (235, 112, 22), outline=(255, 250, 215, 230), ow=4)
        shaft = [(CX - 18, CY + 12), (CX + 18, CY + 12), (CX + 12, CY + 148), (CX - 12, CY + 148)]
        draw_poly_grad(img, shaft, (255, 234, 130), (204, 86, 18), outline=(255, 248, 210, 220), ow=4)
        draw_faceted_gem(img, CX, CY + 24, 52, 66, (255, 244, 198), (255, 110, 34), (168, 24, 24), (255, 120, 38))
    elif core == "ruby_legend":
        # Inti Permata Rubi-Emas Raksasa + Bingkai Berlian Cyan
        draw_faceted_gem(img, CX, CY + 4, 118, 148, (255, 236, 188), (255, 58, 92), (138, 12, 46), (255, 62, 108))
        draw_faceted_gem(img, CX, CY + 4, 56, 70, (236, 255, 255), (56, 244, 255), (16, 134, 196), (48, 240, 255))

    # 6. DERET BINTANG PRESISI (1★ s/d 7★!) di busur bawah-depan perisai agar selalu terbaca jelas!
    stars = cfg["stars"]
    if stars <= 3:
        draw_stars_arc(img, stars, cy_arc=CY + 296, span_x=115 if stars == 3 else 68, arc_lift=24, star_r=54, star_pal=cfg["star_pal"])
    elif stars <= 5:
        draw_stars_arc(img, stars, cy_arc=CY + 300, span_x=196 if stars == 5 else 160, arc_lift=44, star_r=49, star_pal=cfg["star_pal"])
    elif stars == 6:
        draw_stars_arc(img, 6, cy_arc=CY + 306, span_x=245, arc_lift=56, star_r=45, star_pal=cfg["star_pal"])
    else:
        # LEGENDARY: 7 Bintang Emas Berkilau megah melengkung simetris (★ ★ ★ ★ ★ ★ ★)!
        draw_stars_arc(img, 7, cy_arc=CY + 314, span_x=304, arc_lift=72, star_r=46, star_pal=cfg["star_pal"])

    return img.resize((OUT_SIZE, OUT_SIZE), Image.Resampling.LANCZOS)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    rendered = []
    for cfg in RANKS:
        im = render_emblem(cfg)
        out_path = os.path.join(OUT_DIR, f"rank_{cfg['idx']}.png")
        im.save(out_path, "PNG", optimize=True)
        kb = os.path.getsize(out_path) / 1024.0
        print(f"OK {out_path} ({cfg['name']}, {cfg['stars']}★) -> {kb:.1f} KB")
        rendered.append((cfg, im))

    # Buat preview sheet komposit bila argumen --preview diberikan
    if "--preview" in sys.argv:
        idx = sys.argv.index("--preview")
        preview_path = sys.argv[idx + 1] if idx + 1 < len(sys.argv) else "ranks_preview_sheet.png"
        os.makedirs(os.path.dirname(os.path.abspath(preview_path)), exist_ok=True)
        pad = 24
        cw = OUT_SIZE + pad
        sheet = Image.new("RGBA", (cw * 4 + pad, (OUT_SIZE + 54) * 2 + pad), (8, 18, 44, 255))
        sd = ImageDraw.Draw(sheet)
        for i, (cfg, im) in enumerate(rendered):
            col = i % 4
            row = i // 4
            x = pad + col * cw
            y = pad + row * (OUT_SIZE + 54)
            sd.rounded_rectangle((x - 8, y - 8, x + OUT_SIZE + 8, y + OUT_SIZE + 38), radius=18, fill=(14, 28, 64, 255), outline=(46, 210, 255, 180), width=2)
            sheet.alpha_composite(im, (x, y))
            sd.text((x + 16, y + OUT_SIZE + 10), f"{cfg['name']} ({cfg['stars']} STARS)", fill=(255, 224, 96, 255))
        sheet.save(preview_path, "PNG")
        print(f"PREVIEW saved -> {preview_path}")


if __name__ == "__main__":
    main()
