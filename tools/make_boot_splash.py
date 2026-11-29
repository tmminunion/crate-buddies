#!/usr/bin/env python3
"""Bikin assets/boot_splash.png yang bersih dari assets/icon_512.png.

Masalah lama: icon_512.png punya latar hitam solid di luar sudut membulat, jadi di splash
tampak kotak hitam. Skrip ini:
  1. membuang latar hitam di luar ikon (flood fill dari tepi, tepi dihaluskan),
  2. menaruh logo di kanvas yang warnanya SAMA PERSIS dengan boot_splash/bg_color,
     + cahaya biru lembut + bayangan, tanpa alpha (aman walau Android membuang alpha).

Jalankan dari root project:  python3 tools/make_boot_splash.py
Butuh: Pillow, numpy.
"""
from collections import deque

import numpy as np
from PIL import Image, ImageFilter

SRC = "assets/icon_512.png"
OUT = "assets/boot_splash.png"
LOGO_OUT = "assets/logo_clean.png"

BG = (10, 26, 69)        # = boot_splash/bg_color di project.godot (0.0392157, 0.1019608, 0.2705882)
CANVAS = 720
LOGO_SIZE = 420
GLOW_COL = (52, 120, 235)
GLOW_RADIUS = 340        # < CANVAS/2 supaya tepi kanvas = warna latar persis
DARK_MAX = 14            # piksel "hitam" = semua kanal <= ini


def cut_black_background(img: Image.Image) -> Image.Image:
    a = np.array(img.convert("RGBA"))
    h, w = a.shape[:2]
    dark = (a[..., :3].max(axis=2) <= DARK_MAX) | (a[..., 3] == 0)

    bg = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if dark[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if dark[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and dark[ny, nx] and not bg[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))

    alpha = Image.fromarray(np.where(bg, 0, 255).astype(np.uint8), "L")
    alpha = alpha.filter(ImageFilter.MinFilter(3))          # makan 1px agar tidak ada pinggiran hitam
    alpha = alpha.filter(ImageFilter.GaussianBlur(1.0))     # haluskan tepi
    out = img.convert("RGBA")
    out.putalpha(alpha)
    return out


def main() -> None:
    logo = cut_black_background(Image.open(SRC))
    bbox = logo.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox()
    logo = logo.crop(bbox)
    print("logo bersih:", logo.size, "bbox", bbox)
    logo.save(LOGO_OUT)

    side = LOGO_SIZE
    logo_s = logo.resize((side, int(side * logo.height / logo.width)), Image.LANCZOS)

    canvas = Image.new("RGB", (CANVAS, CANVAS), BG)

    # cahaya lembut di belakang logo (memudar halus ke warna latar)
    yy, xx = np.mgrid[0:CANVAS, 0:CANVAS]
    r = np.hypot(xx - CANVAS / 2, yy - CANVAS / 2) / GLOW_RADIUS
    t = np.clip(1.0 - r, 0.0, 1.0)
    glow = (t * t * (3 - 2 * t)) * 0.42                     # smoothstep, maks 42%
    base = np.array(canvas).astype(np.float32)
    col = np.array(GLOW_COL, dtype=np.float32)
    base = base * (1 - glow[..., None]) + col * glow[..., None]
    canvas = Image.fromarray(np.clip(base + 0.5, 0, 255).astype(np.uint8), "RGB")

    # bayangan jatuh
    pos = ((CANVAS - logo_s.width) // 2, (CANVAS - logo_s.height) // 2)
    sh = Image.new("L", (CANVAS, CANVAS), 0)
    sh.paste(logo_s.getchannel("A"), (pos[0], pos[1] + 14))
    sh = sh.filter(ImageFilter.GaussianBlur(16)).point(lambda v: int(v * 0.5))
    canvas.paste(Image.new("RGB", (CANVAS, CANVAS), (2, 6, 20)), (0, 0), sh)

    canvas.paste(logo_s, pos, logo_s)
    canvas.save(OUT, optimize=True)

    edge = np.array(canvas)[0, :, :].reshape(-1, 3)
    # ikon launcher lama (Android < 8): logo bersih, sudut transparan
    icon = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    li = logo.resize((184, int(184 * logo.height / logo.width)), Image.LANCZOS)
    icon.paste(li, ((192 - li.width) // 2, (192 - li.height) // 2), li)
    icon.save("assets/icon_main_192.png", optimize=True)

    print("tepi kanvas = BG persis:", bool((edge == np.array(BG)).all()))
    print("tersimpan:", OUT, canvas.size)


if __name__ == "__main__":
    main()
