#!/usr/bin/env python3
"""Generate lightweight, vibrant 16:9 scenic backdrops for Ludo 3D built-in boards."""
import math
import random
from PIL import Image, ImageDraw, ImageFilter

W, H = 1280, 720

def lerp_col(c1, c2, t):
    t = max(0.0, min(1.0, t))
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))

def draw_gradient(img, stops):
    px = img.load()
    for y in range(H):
        t = y / float(H - 1)
        # find segment
        c = stops[-1][1]
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if t0 <= t <= t1:
                lt = (t - t0) / max(1e-6, (t1 - t0))
                c = lerp_col(c0, c1, lt)
                break
        for x in range(W):
            px[x, y] = c

def add_glow(base, cx, cy, r, col, alpha=140):
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for k in range(8, 0, -1):
        rk = int(r * (k / 8.0))
        a = int(alpha * (1.0 - (k - 1) / 8.0) * 0.35)
        d.ellipse((cx - rk, cy - rk, cx + rk, cy + rk), fill=(*col, a))
    ov = ov.filter(ImageFilter.GaussianBlur(radius=max(8, r // 6)))
    return Image.alpha_composite(base, ov)

def draw_cloud(draw, cx, cy, sx, sy, col, alpha=180):
    puffs = [
        (0.0, 0.0, 0.55),
        (-0.45, 0.12, 0.42),
        (0.45, 0.10, 0.44),
        (-0.22, -0.22, 0.40),
        (0.24, -0.18, 0.38),
        (-0.78, 0.25, 0.28),
        (0.78, 0.24, 0.28),
    ]
    for dx, dy, sc in puffs:
        rx = sx * sc
        ry = sy * sc
        x0 = cx + dx * sx - rx
        y0 = cy + dy * sy - ry
        draw.ellipse((x0, y0, x0 + rx * 2, y0 + ry * 2), fill=(*col, alpha))

def draw_floating_island(base, cx, cy, rw, rh, top_col, rock_col, accent_col, towers=3, seed=1):
    rng = random.Random(seed)
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)

    # Rock underside (inverted faceted cone)
    pts = [
        (cx - rw, cy),
        (cx - rw * 0.65, cy + rh * 0.72),
        (cx - rw * 0.18, cy + rh * 1.15),
        (cx + rw * 0.15, cy + rh * 1.05),
        (cx + rw * 0.68, cy + rh * 0.65),
        (cx + rw, cy),
    ]
    d.polygon(pts, fill=(*rock_col, 245))
    # Highlight facet on left
    pts_hi = [
        (cx - rw, cy),
        (cx - rw * 0.65, cy + rh * 0.72),
        (cx - rw * 0.18, cy + rh * 1.15),
        (cx, cy),
    ]
    d.polygon(pts_hi, fill=(*(lerp_col(rock_col, (255, 255, 255), 0.14)), 235))

    # Top grass / deck cap
    d.ellipse((cx - rw * 1.02, cy - rh * 0.26, cx + rw * 1.02, cy + rh * 0.26), fill=(*top_col, 255))

    # Futuristic skyline towers on the island
    for i in range(towers):
        tw = rng.randint(int(rw * 0.16), int(rw * 0.28))
        th = rng.randint(int(rh * 0.9), int(rh * 2.0))
        tx = int(cx - rw * 0.65 + (i + 0.5) * (rw * 1.3 / max(1, towers)) - tw * 0.5)
        ty = int(cy - th)
        body_c = lerp_col(rock_col, (235, 245, 255), 0.35 + 0.12 * (i % 2))
        d.rectangle((tx, ty, tx + tw, cy + 2), fill=(*body_c, 250))
        # Roof spire
        d.polygon([(tx, ty), (tx + tw // 2, ty - tw // 2), (tx + tw, ty)], fill=(*accent_col, 255))
        # Glowing vertical neon strip
        gx = tx + tw // 2
        d.rectangle((gx - 2, ty + 8, gx + 2, cy - 8), fill=(*accent_col, 220))
        # Windows
        for wy in range(ty + 14, cy - 12, 12):
            d.rectangle((tx + 5, wy, tx + tw - 5, wy + 4), fill=(255, 250, 220, 175))

    # Soft depth blur for distant background feel
    ov = ov.filter(ImageFilter.GaussianBlur(radius=1.2))
    return Image.alpha_composite(base, ov)

def make_sky_island():
    img = Image.new("RGB", (W, H))
    draw_gradient(img, [
        (0.00, (22, 92, 212)),
        (0.32, (62, 152, 245)),
        (0.62, (132, 206, 255)),
        (0.84, (92, 168, 242)),
        (1.00, (36, 86, 172)),
    ])
    rgba = img.convert("RGBA")
    # Warm sun & central sky aura behind board
    rgba = add_glow(rgba, W // 2, int(H * 0.24), 290, (225, 246, 255), 165)
    rgba = add_glow(rgba, int(W * 0.20), int(H * 0.18), 180, (255, 244, 200), 120)

    # Distant clouds
    cl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cl)
    for cx, cy, sx, sy, a in [
        (140, 160, 150, 55, 165),
        (430, 125, 130, 46, 145),
        (920, 140, 170, 60, 160),
        (1140, 195, 140, 50, 150),
        (240, 560, 210, 75, 170),
        (1060, 580, 220, 78, 175),
        (640, 640, 260, 82, 155),
    ]:
        draw_cloud(cd, cx, cy, sx, sy, (240, 249, 255), a)
    cl = cl.filter(ImageFilter.GaussianBlur(radius=6))
    rgba = Image.alpha_composite(rgba, cl)

    # Floating islands with futuristic towers (left & right horizon, like concept)
    rgba = draw_floating_island(rgba, 210, 290, 128, 72, (74, 198, 128), (64, 102, 176), (56, 232, 255), towers=4, seed=11)
    rgba = draw_floating_island(rgba, 835, 215, 102, 56, (82, 206, 142), (76, 114, 188), (255, 214, 72), towers=3, seed=22)
    rgba = draw_floating_island(rgba, 1105, 345, 135, 78, (68, 190, 120), (54, 86, 162), (255, 204, 48), towers=4, seed=33)
    rgba = draw_floating_island(rgba, 118, 470, 82, 46, (84, 204, 132), (62, 96, 168), (56, 232, 255), towers=2, seed=44)

    # Soft lower cloud mist
    mist = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    md = ImageDraw.Draw(mist)
    for cx, cy, sx, sy, a in [
        (80, 660, 190, 75, 180),
        (370, 690, 210, 80, 150),
        (930, 680, 220, 80, 155),
        (1200, 650, 190, 75, 185),
    ]:
        draw_cloud(md, cx, cy, sx, sy, (220, 242, 255), a)
    mist = mist.filter(ImageFilter.GaussianBlur(radius=10))
    rgba = Image.alpha_composite(rgba, mist)

    rgba.convert("RGB").save("assets/ludo/bg_sky_island.jpg", "JPEG", quality=88, optimize=True)

def make_copper_lab():
    img = Image.new("RGB", (W, H))
    draw_gradient(img, [
        (0.00, (12, 18, 34)),
        (0.38, (26, 40, 68)),
        (0.68, (54, 42, 56)),
        (1.00, (16, 14, 24)),
    ])
    rgba = img.convert("RGBA")
    rgba = add_glow(rgba, int(W * 0.25), int(H * 0.30), 220, (255, 132, 42), 145)
    rgba = add_glow(rgba, int(W * 0.78), int(H * 0.28), 230, (36, 224, 255), 145)

    # Subtle tech hex/grid lines
    grid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grid)
    for x in range(0, W, 64):
        gd.line([(x, 0), (x, H)], fill=(56, 198, 245, 22), width=1)
    for y in range(0, H, 64):
        gd.line([(0, y), (W, y)], fill=(255, 146, 56, 20), width=1)
    rgba = Image.alpha_composite(rgba, grid)

    rgba = draw_floating_island(rgba, 190, 310, 125, 68, (176, 98, 52), (48, 42, 58), (255, 142, 48), towers=4, seed=51)
    rgba = draw_floating_island(rgba, 1080, 320, 135, 74, (64, 152, 184), (44, 48, 68), (42, 232, 255), towers=4, seed=62)
    rgba = draw_floating_island(rgba, 640, 190, 92, 48, (164, 92, 48), (40, 44, 62), (255, 178, 64), towers=3, seed=73)

    rgba.convert("RGB").save("assets/ludo/bg_copper_lab.jpg", "JPEG", quality=88, optimize=True)

def make_royal_gold():
    img = Image.new("RGB", (W, H))
    draw_gradient(img, [
        (0.00, (18, 10, 48)),
        (0.35, (48, 22, 104)),
        (0.66, (88, 36, 142)),
        (1.00, (22, 12, 54)),
    ])
    rgba = img.convert("RGBA")
    rgba = add_glow(rgba, W // 2, int(H * 0.25), 280, (255, 206, 62), 150)
    rgba = add_glow(rgba, int(W * 0.18), int(H * 0.24), 190, (206, 78, 255), 140)
    rgba = add_glow(rgba, int(W * 0.84), int(H * 0.26), 190, (255, 210, 72), 140)

    # Starfield
    st = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(st)
    rng = random.Random(99)
    for _ in range(110):
        sx = rng.randint(0, W - 1)
        sy = rng.randint(0, int(H * 0.65))
        sr = rng.choice([1, 1, 2, 2, 3])
        col = rng.choice([(255, 245, 200, 210), (220, 200, 255, 190), (255, 216, 86, 220)])
        sd.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=col)
    rgba = Image.alpha_composite(rgba, st)

    rgba = draw_floating_island(rgba, 205, 300, 130, 72, (132, 74, 198), (58, 32, 104), (255, 214, 68), towers=4, seed=81)
    rgba = draw_floating_island(rgba, 1085, 315, 138, 76, (148, 86, 214), (54, 28, 98), (224, 96, 255), towers=4, seed=82)
    rgba = draw_floating_island(rgba, 640, 185, 95, 50, (196, 152, 52), (62, 36, 108), (255, 224, 98), towers=3, seed=83)

    rgba.convert("RGB").save("assets/ludo/bg_royal_gold.jpg", "JPEG", quality=88, optimize=True)

if __name__ == "__main__":
    make_sky_island()
    make_copper_lab()
    make_royal_gold()
    print("Generated 3 Ludo 3D scenic backdrops in assets/ludo/")
