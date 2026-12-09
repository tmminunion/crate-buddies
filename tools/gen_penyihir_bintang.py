#!/usr/bin/env python3
"""Generate penyihir_bintang.glb — pion Ludo: penyihir chibi dengan topi runcing berbintang & tongkat bintang bercahaya.
Konvensi materi sama dengan pion DLC lain (naga_mungil, ksatria_cahaya): TeamPrimary/TeamAccent/TeamGlow diwarnai tim di game.
Hadap +Z, kaki di y=0, tinggi 1.38, jejak maks 1.0. Pratinjau PNG dirender dari mesh yang sama (bukan gambar tangan).

    python3 tools/gen_penyihir_bintang.py
Keluaran: dlc/pawns/penyihir_bintang.glb + dlc/pawns/penyihir_bintang.png  (Python murni + trimesh/numpy/PIL, jalan di Termux)
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
import trimesh
from PIL import Image, ImageDraw
from trimesh.transformations import rotation_matrix

sys.path.insert(0, str(Path(__file__).parent))
import gen_ksatria_cahaya as base  # noqa: E402
from gen_ksatria_cahaya import _box, _capsule, _cyl, _sphere, _torus, build_glb, normalize_parts  # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "dlc" / "pawns"

# materi tambahan: (rgba, metallic, roughness, emisi)
base.MATS.update({
    "Skin": ([0.99, 0.83, 0.70, 1.0], 0.0, 0.55, [0, 0, 0]),
    "Hair": ([0.97, 0.93, 0.80, 1.0], 0.0, 0.60, [0, 0, 0]),
    "Blush": ([1.00, 0.56, 0.58, 1.0], 0.0, 0.60, [0, 0, 0]),
    "Wood": ([0.43, 0.27, 0.15, 1.0], 0.0, 0.65, [0, 0, 0]),
    "StarGold": ([1.00, 0.84, 0.28, 1.0], 0.0, 0.25, [1.0, 0.78, 0.18]),
})
PREVIEW_COL = {
    "TeamPrimary": (120, 96, 214), "TeamAccent": (78, 62, 160), "TeamGlow": (242, 238, 255),
    "DarkArmor": (28, 24, 44), "EyeGlow": (255, 253, 244), "Skin": (252, 212, 178), "Hair": (248, 238, 204),
    "Blush": (255, 142, 148), "Wood": (110, 70, 38), "StarGold": (255, 214, 72),
}
EMISSIVE = ("StarGold", "EyeGlow", "TeamGlow")


def _cone(r, h, cx=0.0, cy=0.0, cz=0.0, rx=0.0, ry=0.0, rz=0.0):
    """Kerucut menghadap +Y (alas di y=0), dimiringkan terhadap pusat alas, lalu dipindah ke (cx, cy, cz)."""
    m = trimesh.creation.cone(radius=r, height=h, sections=18)
    m.apply_transform(rotation_matrix(math.radians(-90), [1, 0, 0]))
    for ang, ax in ((rx, [1, 0, 0]), (ry, [0, 1, 0]), (rz, [0, 0, 1])):
        if ang:
            m.apply_transform(rotation_matrix(math.radians(ang), ax))
    m.apply_translation([cx, cy, cz])
    return m


def _star(cx, cy, cz, r=0.12, tip=0.17, mat="TeamGlow"):
    """Bintang 5 ujung (5 kerucut dari satu titik di bidang XY) + inti emas."""
    out = []
    for k in range(5):
        out.append((_cone(r * 0.55, tip, cx, cy, cz, rz=k * 72.0), mat))
    out.append((_sphere(r * 0.62, r * 0.62, r * 0.45, cx, cy, cz, sub=2), "StarGold"))
    return out


def build_penyihir():
    p = []
    # sepatu bot mungil
    for s in (-1, 1):
        p.append((_sphere(0.115, 0.075, 0.17, s * 0.15, 0.075, 0.07, sub=2), "DarkArmor"))
        p.append((_sphere(0.04, 0.04, 0.04, s * 0.15, 0.13, 0.19, sub=1), "StarGold"))  # kancing bot
    # jubah lebar (kerucut) + lis tepi
    p.append((_cone(0.43, 0.66, 0, 0.07, 0), "TeamPrimary"))
    p.append((_torus(0.40, 0.032, 0, 0.12, 0), "TeamAccent"))
    for i in range(6):
        a = math.radians(-70 + i * 28)
        p.append((_sphere(0.032, 0.032, 0.032, 0.40 * math.sin(a), 0.12, 0.40 * math.cos(a), sub=1), "StarGold"))
    # badan atas + sabuk + gesper bintang
    p.append((_sphere(0.285, 0.30, 0.255, 0, 0.66, 0, sub=3), "TeamPrimary"))
    p.append((_torus(0.255, 0.035, 0, 0.55, 0), "TeamAccent"))
    p.extend(_star(0, 0.55, 0.27, r=0.065, tip=0.09, mat="TeamGlow"))
    # jubah belakang (jubah bintang)
    p.append((_box(0.52, 0.62, 0.05, 0, 0.62, -0.27, rx=14), "TeamAccent"))
    # lengan: kiri melambai, kanan memegang tongkat
    p.append((_capsule(0.07, 0.17, -0.34, 0.70, 0.08, rx=-10, rz=-30), "TeamPrimary"))
    p.append((_cone(0.115, 0.13, -0.44, 0.58, 0.12, rz=60), "TeamAccent"))
    p.append((_sphere(0.075, 0.07, 0.075, -0.50, 0.55, 0.14, sub=2), "Skin"))
    p.append((_capsule(0.07, 0.17, 0.34, 0.68, 0.10, rx=-18, rz=32), "TeamPrimary"))
    p.append((_cone(0.115, 0.13, 0.43, 0.56, 0.15, rz=-60), "TeamAccent"))
    p.append((_sphere(0.075, 0.07, 0.075, 0.50, 0.54, 0.18, sub=2), "Skin"))
    # tongkat kayu + bintang bercahaya di ujung
    p.append((_cyl(0.028, 1.12, 0.52, 0.64, 0.18, sec=14, rx=-4, rz=-5), "Wood"))
    p.append((_sphere(0.05, 0.05, 0.05, 0.50, 0.12, 0.17, sub=1), "Wood"))
    p.extend(_star(0.455, 1.26, 0.17, r=0.10, tip=0.15, mat="TeamGlow"))
    # percikan bintang melayang
    for x, y, z, r in [(-0.52, 0.95, 0.20, 0.035), (-0.42, 1.12, 0.05, 0.028), (0.20, 1.40, 0.30, 0.03)]:
        p.append((_sphere(r, r, r * 0.8, x, y, z, sub=1), "StarGold"))
    # kepala besar + rambut
    p.append((_sphere(0.38, 0.345, 0.345, 0, 1.00, 0.02, sub=3), "Skin"))
    p.append((_sphere(0.40, 0.36, 0.33, 0, 1.02, -0.07, sub=3), "Hair"))      # rambut belakang
    for s in (-1, 1):
        p.append((_capsule(0.07, 0.30, s * 0.34, 0.86, 0.00, rz=s * 8), "Hair"))   # helai samping panjang
        p.append((_sphere(0.075, 0.07, 0.07, s * 0.35, 0.67, 0.00, sub=2), "StarGold"))  # jepit bintang
    p.append((_sphere(0.34, 0.15, 0.20, 0, 1.17, 0.18, sub=2), "Hair"))        # poni
    # wajah: mata besar, pipi merona, senyum
    for s in (-1, 1):
        p.append((_sphere(0.095, 0.11, 0.05, s * 0.155, 0.99, 0.335, sub=2), "EyeGlow"))
        p.append((_sphere(0.052, 0.068, 0.03, s * 0.155, 0.985, 0.372, sub=2), "DarkArmor"))
        p.append((_sphere(0.018, 0.018, 0.012, s * 0.14, 1.015, 0.396, sub=1), "EyeGlow"))   # kilau mata
        p.append((_sphere(0.07, 0.04, 0.03, s * 0.25, 0.89, 0.30, sub=2), "Blush"))
    p.append((_box(0.11, 0.02, 0.03, 0, 0.855, 0.355, rx=-6), "DarkArmor"))
    # topi: pinggiran lebar + tiga kerucut bertingkat melengkung + pita + bintang
    p.append((_cyl(0.54, 0.05, 0, 1.215, 0.0, sec=32), "TeamPrimary"))
    p.append((_torus(0.55, 0.026, 0, 1.215, 0), "TeamAccent"))
    p.append((_cone(0.36, 0.40, 0, 1.225, 0.0, rx=-4), "TeamPrimary"))
    p.append((_cone(0.25, 0.36, 0, 1.58, -0.04, rx=-16), "TeamPrimary"))
    p.append((_cone(0.15, 0.32, 0, 1.88, -0.14, rx=-34), "TeamPrimary"))
    p.append((_torus(0.355, 0.04, 0, 1.30, 0), "TeamAccent"))   # pita topi
    p.extend(_star(0, 1.36, 0.355, r=0.085, tip=0.12, mat="TeamGlow"))   # bintang di pita
    p.append((_sphere(0.05, 0.05, 0.05, 0, 2.17, -0.28, sub=1), "StarGold"))   # kelip di ujung topi
    return p


def render_preview(parts, path, view_deg=-36, pitch_deg=12, size=512):
    """Rasterizer painter's algorithm: lambert + rim, latar gradasi. Tanpa dependensi GL."""
    S = 2
    W = size * S
    az, el = math.radians(view_deg), math.radians(pitch_deg)
    R = rotation_matrix(el, [1, 0, 0])[:3, :3] @ rotation_matrix(az, [0, 1, 0])[:3, :3]
    allv = np.vstack([m.vertices for m, _ in parts])
    mid_y = float((allv[:, 1].min() + allv[:, 1].max()) * 0.5)
    half_h = float((allv[:, 1].max() - allv[:, 1].min()) * 0.5)
    tris, cols = [], []
    light = np.array([-0.45, 0.75, 0.55]); light /= np.linalg.norm(light)
    for m, mat in parts:
        v = (np.asarray(m.vertices) - [0, mid_y, 0]) @ R.T
        f = np.asarray(m.faces)
        t = v[f]
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        ln = np.linalg.norm(n, axis=1, keepdims=True); ln[ln == 0] = 1
        n = n / ln
        facing = n[:, 2] > -0.02
        lam = np.clip(n @ (R @ light), 0, 1)
        base_c = np.array(PREVIEW_COL[mat], dtype=float)
        shade = 0.84 + 0.16 * lam if mat in EMISSIVE else 0.46 + 0.62 * lam
        for tri, ok, sh in zip(t, facing, shade):
            if ok:
                tris.append(tri); cols.append(np.clip(base_c * sh, 0, 255))
    tris = np.array(tris); cols = np.array(cols)
    order = np.argsort(tris[:, :, 2].mean(axis=1))
    scale = W * 0.42 / max(half_h, 0.5)
    im = Image.new("RGB", (W, W))
    d = ImageDraw.Draw(im)
    for y in range(W):
        k = y / W
        d.line([(0, y), (W, y)], fill=(int(40 + 34 * k), int(34 + 26 * k), int(86 + 44 * k)))   # langit malam ungu
    for i in range(46):   # bintang latar (deterministik)
        sx, sy = (i * 389) % W, (i * 611) % int(W * 0.7)
        d.ellipse([sx, sy, sx + 4, sy + 4], fill=(236, 232, 255))
    d.ellipse([W * 0.22, W * 0.82, W * 0.78, W * 0.93], fill=(34, 28, 66))   # bayangan
    for i in order:
        pts = [(W / 2 + x * scale, W * 0.50 - y * scale) for x, y, _ in tris[i]]
        c = tuple(int(x) for x in cols[i])
        d.polygon(pts, fill=c, outline=c)
    im.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    parts = normalize_parts(build_penyihir(), target_h=1.38, max_fp=1.0)
    data = build_glb(parts)
    out = OUT / "penyihir_bintang.glb"
    out.write_bytes(data)
    render_preview(parts, OUT / "penyihir_bintang.png")
    allv = np.vstack([m.vertices for m, _ in parts])
    mn, mx = allv.min(0), allv.max(0)
    print(f"OK {out.name} {len(data)/1024:.1f} KB tris={sum(len(m.faces) for m,_ in parts)} "
          f"W={mx[0]-mn[0]:.2f} H={mx[1]-mn[1]:.2f} D={mx[2]-mn[2]:.2f} Ymin={mn[1]:.3f}")


if __name__ == "__main__":
    main()
