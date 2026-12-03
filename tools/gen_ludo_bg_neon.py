#!/usr/bin/env python3
"""Membuat latar Ludo 'Neon Nexus' (langit malam kota melayang futuristik) -> assets/ludo/bg_neon_nexus.jpg.
Prosedural (PIL + numpy), deterministik dengan seed tetap. Jalankan: python3 tools/gen_ludo_bg_neon.py"""
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops

W, H = 1280, 720
rnd = random.Random(20261203)
np.random.seed(20261203)

def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

# --- langit gradasi: indigo -> violet -> magenta di cakrawala -> biru gelap di bawah
stops = [(0.00, hexc('#070a2a')), (0.34, hexc('#1c1260')), (0.55, hexc('#5a1c86')),
         (0.66, hexc('#d6469e')), (0.74, hexc('#ff8fc0')), (0.80, hexc('#5b3a9a')), (1.00, hexc('#101a46'))]
ys = np.linspace(0, 1, H)
cols = np.zeros((H, 3), dtype=np.float32)
for i in range(3):
    cols[:, i] = np.interp(ys, [s[0] for s in stops], [s[1][i] for s in stops])
sky = np.repeat(cols[:, None, :], W, axis=1)
base = Image.fromarray(sky.astype(np.uint8), 'RGB').convert('RGBA')

glow = Image.new('RGBA', (W, H), (0, 0, 0, 0))   # lapisan yang akan di-bloom
d_glow = ImageDraw.Draw(glow)
layer = Image.new('RGBA', (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(layer)

# --- bintang
for _ in range(260):
    x, y = rnd.randrange(W), int(rnd.random() ** 1.6 * H * 0.52)
    b = rnd.randint(150, 255)
    r = 1 if rnd.random() < 0.85 else 2
    d.ellipse([x - r, y - r, x + r, y + r], fill=(b, b, 255, rnd.randint(120, 230)))

# --- planet bercincin
pcx, pcy, pr = 1010, 170, 74
d.ellipse([pcx - pr, pcy - pr, pcx + pr, pcy + pr], fill=hexc('#8e4bd8'))
d.ellipse([pcx - pr + 14, pcy - pr + 10, pcx + pr - 6, pcy + pr - 4], fill=hexc('#b56cf0'))
d.ellipse([pcx - 26, pcy - 36, pcx + 4, pcy - 8], fill=hexc('#d9a0ff', 120))
ring = Image.new('RGBA', (W, H), (0, 0, 0, 0))
dr = ImageDraw.Draw(ring)
dr.ellipse([pcx - 150, pcy - 30, pcx + 150, pcy + 30], outline=hexc('#5cf1ff', 230), width=6)
dr.ellipse([pcx - 166, pcy - 36, pcx + 166, pcy + 36], outline=hexc('#ff6ad5', 170), width=3)
ring = ring.rotate(-14, center=(pcx, pcy), resample=Image.BICUBIC)
glow = Image.alpha_composite(glow, ring)

# --- matahari/cahaya cakrawala (halo magenta)
halo = Image.new('RGBA', (W, H), (0, 0, 0, 0))
ImageDraw.Draw(halo).ellipse([W * 0.5 - 520, int(H * 0.74) - 120, W * 0.5 + 520, int(H * 0.74) + 120], fill=hexc('#ff5fb8', 150))
halo = halo.filter(ImageFilter.GaussianBlur(60))
glow = Image.alpha_composite(glow, halo)

NEON = [hexc('#4df3ff'), hexc('#ff4fd8'), hexc('#ffd84d'), hexc('#7dff9a')]

def skyline(horizon, base_col, hmin, hmax, wmin, wmax, win_p, edge_alpha, x0=0, x1=W):
    x = x0
    while x < x1:
        bw = rnd.randint(wmin, wmax)
        bh = rnd.randint(hmin, hmax)
        top = horizon - bh
        d.rectangle([x, top, x + bw, horizon + 400], fill=base_col)
        # atap berundak / antena
        if rnd.random() < 0.35:
            sw = bw // 2
            d.rectangle([x + (bw - sw) // 2, top - 10, x + (bw + sw) // 2, top], fill=base_col)
        if rnd.random() < 0.25:
            ax = x + bw // 2
            d.line([ax, top - 26, ax, top], fill=base_col, width=2)
            d_glow.ellipse([ax - 3, top - 30, ax + 3, top - 24], fill=hexc('#ff4a6a', 255))
        # garis neon di tepi atas
        if rnd.random() < 0.5:
            c = rnd.choice(NEON)
            d_glow.line([x, top, x + bw, top], fill=(c[0], c[1], c[2], edge_alpha), width=2)
        # jendela menyala
        for wy in range(top + 8, horizon, 10):
            for wx in range(x + 5, x + bw - 4, 8):
                if rnd.random() < win_p:
                    c = rnd.choice(NEON)
                    d.rectangle([wx, wy, wx + 2, wy + 3], fill=(c[0], c[1], c[2], rnd.randint(120, 230)))
        x += bw + rnd.randint(0, 6)

# lapisan gedung jauh -> dekat (tinggi tengah dikosongkan lewat awan; papan menutup pusat)
skyline(470, hexc('#2a1668'), 30, 120, 22, 46, 0.05, 90)
skyline(520, hexc('#1a1150'), 50, 170, 26, 54, 0.07, 130)

# --- pulau melayang dengan menara (kiri & kanan)
def floating_island(cx, cy, w, h, towers):
    top = [(cx - w // 2, cy), (cx + w // 2, cy), (cx + w // 3, cy + h // 3), (cx + w // 6, cy + h), (cx - w // 6, cy + int(h * 0.9)), (cx - w // 3, cy + h // 3)]
    d.polygon(top, fill=hexc('#241a5e'))
    d.polygon([(cx - w // 2, cy), (cx + w // 2, cy), (cx + w // 2 - 10, cy + 12), (cx - w // 2 + 10, cy + 12)], fill=hexc('#3a2a8a'))
    d_glow.line([(cx - w // 2, cy + 2), (cx + w // 2, cy + 2)], fill=hexc('#4df3ff', 255), width=3)
    # cahaya bawah pulau
    d_glow.ellipse([cx - w // 4, cy + h - 6, cx + w // 4, cy + h + 14], fill=hexc('#4df3ff', 140))
    # rumput neon
    d.rectangle([cx - w // 2 + 6, cy - 5, cx + w // 2 - 6, cy], fill=hexc('#2fe0a8', 200))
    for tx, th, tw in towers:
        c = rnd.choice(NEON)
        d.rectangle([cx + tx, cy - th, cx + tx + tw, cy - 4], fill=hexc('#2c2478'))
        d.rectangle([cx + tx - 3, cy - th - 6, cx + tx + tw + 3, cy - th], fill=(c[0], c[1], c[2], 255))
        d_glow.rectangle([cx + tx - 3, cy - th - 6, cx + tx + tw + 3, cy - th], fill=(c[0], c[1], c[2], 255))
        for wy in range(cy - th + 8, cy - 8, 11):
            d.rectangle([cx + tx + 4, wy, cx + tx + tw - 4, wy + 3], fill=(c[0], c[1], c[2], 190))

floating_island(170, 330, 260, 90, [(-90, 120, 26), (-40, 190, 30), (10, 100, 24), (50, 150, 28)])
floating_island(1130, 300, 230, 84, [(-70, 150, 28), (-20, 210, 32), (30, 110, 26)])
floating_island(330, 150, 150, 54, [(-30, 60, 20), (10, 90, 22)])
floating_island(60, 560, 140, 50, [(-20, 50, 18)])
floating_island(1230, 520, 150, 52, [(-20, 70, 20), (20, 44, 16)])

# --- lapisan gedung dekat di bawah (tertutup awan)
skyline(640, hexc('#10103a'), 60, 150, 30, 64, 0.09, 160, 0, 360)
skyline(640, hexc('#10103a'), 60, 150, 30, 64, 0.09, 160, 920, W)

# --- balok cahaya vertikal
beams = Image.new('RGBA', (W, H), (0, 0, 0, 0))
db = ImageDraw.Draw(beams)
for bx, col in [(120, '#4df3ff'), (1190, '#ff4fd8'), (300, '#ff4fd8'), (990, '#4df3ff')]:
    c = hexc(col, 46)
    db.polygon([(bx - 4, 0), (bx + 4, 0), (bx + 26, 600), (bx - 26, 600)], fill=c)
beams = beams.filter(ImageFilter.GaussianBlur(5))

# --- lautan awan neon di bagian bawah
clouds = Image.new('RGBA', (W, H), (0, 0, 0, 0))
dc = ImageDraw.Draw(clouds)
for _ in range(70):
    cx = rnd.randrange(-100, W + 100)
    cy = rnd.randint(int(H * 0.80), H + 30)
    rw, rh = rnd.randint(120, 300), rnd.randint(26, 64)
    tint = rnd.choice(['#6a3fb8', '#ff7ac0', '#4a5cd8', '#a05ae8'])
    dc.ellipse([cx - rw, cy - rh, cx + rw, cy + rh], fill=hexc(tint, rnd.randint(40, 90)))
clouds = clouds.filter(ImageFilter.GaussianBlur(26))

# --- gabung & bloom
img = Image.alpha_composite(base, glow.filter(ImageFilter.GaussianBlur(14)))
img = Image.alpha_composite(img, layer)
img = Image.alpha_composite(img, beams)
img = Image.alpha_composite(img, clouds)
bloom = glow.filter(ImageFilter.GaussianBlur(10))
bl_rgb = Image.alpha_composite(Image.new('RGBA', (W, H), (0, 0, 0, 255)), bloom).convert('RGB')
out = ImageChops.screen(img.convert('RGB'), bl_rgb)
# gradasi vinyet halus supaya pusat (area papan) tetap terang & tepi menggelap
yy, xx = np.mgrid[0:H, 0:W]
vig = 1.0 - 0.34 * (((xx - W / 2) / (W / 2)) ** 2 * 0.7 + ((yy - H / 2) / (H / 2)) ** 2 * 0.6)
arr = np.clip(np.asarray(out).astype(np.float32) * vig[..., None], 0, 255)
arr += np.random.normal(0, 2.0, arr.shape)
Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save('assets/ludo/bg_neon_nexus.jpg', quality=88)
print('ok')
