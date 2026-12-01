#!/usr/bin/env python3
"""Ekstrak 7 Emblem Rank transparan (256x256 RGBA) dari sheet latar hitam murni.

Memotong tiap emblem tepat di atas nameplate teks, mengubah latar hitam menjadi
alpha halus (unpremultiplied glow tanpa halo putih/hitam) sambil menjaga bagian
dalam perisai/piala tetap 100% solid (alpha=255) melalui flood-fill tepi.

Pemakaian:
  python3 tools/extract_rank_emblems.py
  python3 tools/extract_rank_emblems.py --src /path/to/photo.jpg --preview /path/to/preview.png
"""
import argparse
from collections import deque
import os
import numpy as np
from PIL import Image, ImageDraw

DEFAULT_SRC = "/data/data/com.termux/files/home/telegram_inbox/photo_5058_1796149981.jpg"
OUT_DIR = "assets/ranks"
OUT_SIZE = 256
INNER_MAX = 242

# (idx, label, x0, y0, x1, y1) — y1 tepat di atas tepi terang nameplate teks
EMBLEMS = [
    (0, "ROOKIE",       25,  62,  288, 299),
    (1, "VETERAN",     340,  56,  618, 299),
    (2, "ELITE",       655,  28,  938, 300),
    (3, "PRO",         979,  38, 1264, 299),
    (4, "MASTER",       26, 424,  396, 713),
    (5, "G. MASTER",   421, 435,  777, 711),
    (6, "LEGENDARY",   800, 428, 1269, 713),
]


def flood_exterior(mx: np.ndarray, threshold: int = 90) -> np.ndarray:
    """BFS flood-fill dari 4 sisi gambar melalui piksel gelap (mx < threshold)."""
    h, w = mx.shape
    passable = mx < threshold
    ext = np.zeros((h, w), dtype=bool)
    q = deque()

    for x in range(w):
        if passable[0, x]:
            ext[0, x] = True
            q.append((0, x))
        if passable[h - 1, x] and not ext[h - 1, x]:
            ext[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if passable[y, 0] and not ext[y, 0]:
            ext[y, 0] = True
            q.append((y, 0))
        if passable[y, w - 1] and not ext[y, w - 1]:
            ext[y, w - 1] = True
            q.append((y, w - 1))

    # Tambah seed dari kantong hitam pekat (mx <= 10) yang tertutup cincin energi luar
    # sambil melindungi ruang gelap di dalam perisai tengah (belakang piala)
    cx = w * 0.5
    core_rx = w * 0.19
    core_y0 = h * 0.22
    core_y1 = h * 0.68
    black_ys, black_xs = np.where(mx <= 10)
    for by, bx in zip(black_ys.tolist(), black_xs.tolist()):
        in_shield_core = (abs(bx - cx) <= core_rx) and (core_y0 <= by <= core_y1)
        if not in_shield_core and not ext[by, bx]:
            ext[by, bx] = True
            q.append((by, bx))

    while q:
        cy, cx = q.popleft()
        if cy > 0 and passable[cy - 1, cx] and not ext[cy - 1, cx]:
            ext[cy - 1, cx] = True
            q.append((cy - 1, cx))
        if cy + 1 < h and passable[cy + 1, cx] and not ext[cy + 1, cx]:
            ext[cy + 1, cx] = True
            q.append((cy + 1, cx))
        if cx > 0 and passable[cy, cx - 1] and not ext[cy, cx - 1]:
            ext[cy, cx - 1] = True
            q.append((cy, cx - 1))
        if cx + 1 < w and passable[cy, cx + 1] and not ext[cy, cx + 1]:
            ext[cy, cx + 1] = True
            q.append((cy, cx + 1))

    return ext


def extract_one(src_rgb: np.ndarray, x0: int, y0: int, x1: int, y1: int) -> Image.Image:
    patch = src_rgb[y0:y1, x0:x1].copy()
    h, w, _ = patch.shape
    mx = patch.max(axis=2)

    ext = flood_exterior(mx, threshold=90)

    # Interior solid (alpha = 1.0, RGB asli)
    alpha = np.ones((h, w), dtype=np.float32)
    rgb_out = patch.astype(np.float32)

    # Eksterior (latar hitam + glow neon) -> alpha halus & unpremultiply terhadap hitam
    m = mx.astype(np.float32) / 255.0
    a_ext = np.clip((m - 0.042) / (0.62 - 0.042), 0.0, 1.0) ** 0.92
    a_ext[mx <= 11] = 0.0

    # Taper halus 4 baris terbawah hanya untuk glow luar (bukan bintang/perisai solid)
    taper_rows = min(4, h)
    for k in range(taper_rows):
        row_idx = h - taper_rows + k
        fade = float(taper_rows - 1 - k) / float(taper_rows)
        soft_mask = ext[row_idx] & (mx[row_idx] < 165)
        a_ext[row_idx, soft_mask] *= fade

    alpha[ext] = a_ext[ext]

    # Unpremultiply RGB pada piksel eksterior yang punya glow
    ext_nonzero = ext & (alpha > 0.0)
    ext_zero = ext & (alpha <= 0.0)
    denom = np.maximum(alpha[ext_nonzero, None], 0.14)
    rgb_out[ext_nonzero] = np.clip(rgb_out[ext_nonzero] / denom, 0.0, 255.0)
    rgb_out[ext_zero] = 0.0

    a_u8 = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
    rgba = np.dstack([np.clip(np.round(rgb_out), 0, 255).astype(np.uint8), a_u8])

    # Trim ke bounding box piksel tidak transparan
    ys, xs = np.where(a_u8 > 4)
    if len(xs) == 0 or len(ys) == 0:
        return Image.new("RGBA", (OUT_SIZE, OUT_SIZE), (0, 0, 0, 0))
    trimmed = Image.fromarray(rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1], "RGBA")

    tw, th = trimmed.size
    scale = float(INNER_MAX) / float(max(tw, th))
    nw = max(1, int(round(tw * scale)))
    nh = max(1, int(round(th * scale)))
    resized = trimmed.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (OUT_SIZE, OUT_SIZE), (0, 0, 0, 0))
    ox = (OUT_SIZE - nw) // 2
    oy = (OUT_SIZE - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def build_preview(rendered: list, preview_path: str) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(preview_path)), exist_ok=True)
    pad = 24
    cw = OUT_SIZE + pad
    row_h = OUT_SIZE + 54
    sheet = Image.new("RGBA", (cw * 4 + pad, row_h * 2 + pad), (8, 18, 44, 255))
    sd = ImageDraw.Draw(sheet)

    for i, (idx, label, im) in enumerate(rendered):
        col = i % 4
        row = i // 4
        x = pad + col * cw
        y = pad + row * row_h
        sd.rounded_rectangle(
            (x - 8, y - 8, x + OUT_SIZE + 8, y + OUT_SIZE + 36),
            radius=18,
            fill=(12, 24, 56, 255),
            outline=(46, 210, 255, 190),
            width=2,
        )
        sheet.alpha_composite(im, (x, y))
        sd.text((x + 14, y + OUT_SIZE + 10), f"rank_{idx} · {label}", fill=(255, 224, 96, 255))

    # Slot ke-8: uji transparansi rank_6 (Legendary) di atas latar terang kotak-kotak
    x = pad + 3 * cw
    y = pad + row_h
    tile_sz = 16
    for ty in range(0, OUT_SIZE, tile_sz):
        for tx in range(0, OUT_SIZE, tile_sz):
            c = (210, 220, 234, 255) if ((tx // tile_sz + ty // tile_sz) % 2 == 0) else (172, 186, 206, 255)
            sd.rectangle((x + tx, y + ty, x + min(tx + tile_sz, OUT_SIZE), y + min(ty + tile_sz, OUT_SIZE)), fill=c)
    sheet.alpha_composite(rendered[-1][2], (x, y))
    sd.text((x + 10, y + OUT_SIZE + 10), "ALPHA CHECK (rank_6)", fill=(140, 240, 255, 255))

    sheet.save(preview_path, "PNG")
    print(f"PREVIEW saved -> {preview_path}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Extract 7 rank emblems from black-bg sheet.")
    parser.add_argument("--src", default=DEFAULT_SRC, help="Path gambar sumber emblem")
    parser.add_argument("--out", default=OUT_DIR, help="Direktori output PNG")
    parser.add_argument("--preview", default="", help="Path opsional lembar pratinjau komposit")
    args = parser.parse_args()

    src_im = Image.open(args.src).convert("RGB")
    src_rgb = np.array(src_im)
    os.makedirs(args.out, exist_ok=True)

    rendered = []
    for idx, label, x0, y0, x1, y1 in EMBLEMS:
        im = extract_one(src_rgb, x0, y0, x1, y1)
        out_path = os.path.join(args.out, f"rank_{idx}.png")
        im.save(out_path, "PNG", optimize=True)
        kb = os.path.getsize(out_path) / 1024.0
        print(f"OK {out_path} ({label}) -> {kb:.1f} KB")
        rendered.append((idx, label, im))

    if args.preview:
        build_preview(rendered, args.preview)


if __name__ == "__main__":
    main()
