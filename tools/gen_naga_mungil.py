#!/usr/bin/env python3
"""Generate naga_mungil.glb — pion Ludo: naga chibi gemuk (tanduk, sayap mungil, ekor berapi).
Konvensi materi sama dengan pion DLC lain: TeamPrimary/TeamAccent/TeamGlow diwarnai tim di game.
Hadap +Z, kaki di y=0. Pratinjau PNG dirender dari mesh yang sama (bukan gambar tangan)."""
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
from gen_ksatria_cahaya import _box, _capsule, _sphere, build_glb, normalize_parts  # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "dlc" / "pawns"

base.MATS.update({
    "Belly": ([0.99, 0.90, 0.68, 1.0], 0.0, 0.55, [0, 0, 0]),
    "Flame": ([1.00, 0.62, 0.18, 1.0], 0.0, 0.20, [1.0, 0.50, 0.12]),
})
PREVIEW_COL = {
    "TeamPrimary": (92, 190, 120), "TeamAccent": (52, 140, 88), "TeamGlow": (236, 255, 240),
    "DarkArmor": (18, 24, 22), "EyeGlow": (255, 253, 240), "Belly": (252, 230, 174), "Flame": (255, 150, 46),
}


def _cone(r, h, cx=0.0, cy=0.0, cz=0.0, rx=0.0, ry=0.0, rz=0.0):
    """Kerucut menghadap +Y (alas di y=0), lalu dimiringkan."""
    m = trimesh.creation.cone(radius=r, height=h, sections=16)
    m.apply_transform(rotation_matrix(math.radians(-90), [1, 0, 0]))
    for ang, ax in ((rx, [1, 0, 0]), (ry, [0, 1, 0]), (rz, [0, 0, 1])):
        if ang:
            m.apply_transform(rotation_matrix(math.radians(ang), ax))
    m.apply_translation([cx, cy, cz])
    return m


def _wing(sx, cx, cy, cz):
    """Sayap kelelawar mungil: kipas segitiga (3 jari) di bidang lokal XY, disapukan ke belakang."""
    outline = 0.68 * np.array([[0.00, 0.00], [0.18, 0.30], [0.30, 0.20], [0.40, 0.24], [0.36, 0.06],
                        [0.28, -0.08], [0.17, -0.20], [0.06, -0.14]])
    root = np.array([0.0, 0.0])
    verts = [np.append(root, 0.0)] + [np.append(o, 0.0) for o in outline]
    faces = [[0, i, i + 1] for i in range(1, len(outline))]
    m = trimesh.Trimesh(vertices=np.array(verts), faces=np.array(faces), process=False)
    # lembaran tipis dua sisi: salinan belakang dengan arah putar terbalik (render/cull aman)
    back = trimesh.Trimesh(vertices=m.vertices + [0, 0, -0.022], faces=m.faces[:, ::-1], process=False)
    m.apply_translation([0, 0, 0.0])
    m = trimesh.util.concatenate([m, back])
    if sx < 0:
        m.vertices[:, 0] *= -1
        m.faces = m.faces[:, ::-1]
    m.apply_transform(rotation_matrix(math.radians(sx * -18), [0, 1, 0]))   # sapu ke belakang
    m.apply_transform(rotation_matrix(math.radians(sx * 22), [0, 0, 1]))
    m.apply_translation([cx, cy, cz])
    return m


def build_naga():
    p = []
    # kaki pendek + cakar
    for s in (-1, 1):
        p.append((_sphere(0.13, 0.085, 0.18, s * 0.17, 0.08, 0.07, sub=2), "TeamPrimary"))
        for k in (-1, 0, 1):
            p.append((_sphere(0.03, 0.03, 0.045, s * 0.17 + k * 0.065, 0.045, 0.235, sub=1), "Belly"))
    # badan telur + perut krem bergaris
    p.append((_sphere(0.37, 0.41, 0.34, 0, 0.44, 0, sub=3), "TeamPrimary"))
    p.append((_sphere(0.25, 0.31, 0.13, 0, 0.41, 0.25, sub=3), "Belly"))
    for y in (0.29, 0.40, 0.51):
        p.append((_box(0.26 - abs(y - 0.40) * 0.6, 0.024, 0.07, 0, y, 0.385 - abs(y - 0.40) * 0.35), "TeamAccent"))
    # lengan mungil
    for s in (-1, 1):
        p.append((_capsule(0.075, 0.15, s * 0.40, 0.45, 0.10, rx=-20, rz=s * 28), "TeamPrimary"))
        p.append((_sphere(0.085, 0.07, 0.09, s * 0.455, 0.355, 0.17, sub=2), "TeamPrimary"))
        for k in (-1, 1):
            p.append((_sphere(0.024, 0.024, 0.04, s * 0.455 + k * 0.04, 0.33, 0.245, sub=1), "Belly"))
    # kepala besar + moncong
    p.append((_sphere(0.40, 0.34, 0.37, 0, 0.93, 0.04, sub=3), "TeamPrimary"))
    p.append((_sphere(0.20, 0.14, 0.17, 0, 0.84, 0.35, sub=3), "TeamPrimary"))
    for s in (-1, 1):
        p.append((_sphere(0.028, 0.022, 0.02, s * 0.075, 0.885, 0.505, sub=1), "DarkArmor"))
        p.append((_sphere(0.075, 0.05, 0.03, s * 0.27, 0.80, 0.29, sub=2), "TeamAccent"))  # pipi merona
    p.append((_box(0.15, 0.022, 0.03, 0, 0.775, 0.49, rx=-8), "DarkArmor"))  # senyum
    # mata besar
    for s in (-1, 1):
        p.append((_sphere(0.095, 0.105, 0.05, s * 0.17, 0.99, 0.355, sub=2), "EyeGlow"))
        p.append((_sphere(0.052, 0.062, 0.03, s * 0.17, 0.985, 0.395, sub=2), "DarkArmor"))
        p.append((_sphere(0.017, 0.017, 0.012, s * 0.155, 1.015, 0.42, sub=1), "EyeGlow"))  # kilau
    # tanduk + jambul kepala
    for s in (-1, 1):
        p.append((_cone(0.075, 0.30, s * 0.20, 1.18, -0.02, rx=-18, rz=s * -22), "Belly"))
        p.append((_cone(0.05, 0.16, s * 0.37, 0.98, -0.06, rz=s * -78, rx=-10), "TeamAccent"))  # telinga sirip
    for i, (y, z, h) in enumerate([(1.24, 0.08, 0.15), (1.22, -0.06, 0.13), (1.15, -0.2, 0.11)]):
        p.append((_cone(0.055 - i * 0.008, h, 0, y, z, rx=-20 - i * 12), "TeamAccent"))
    # duri punggung
    for y, z, h, r in [(0.80, -0.30, 0.15, 0.06), (0.64, -0.36, 0.14, 0.055), (0.48, -0.38, 0.12, 0.05), (0.32, -0.36, 0.10, 0.045)]:
        p.append((_cone(r, h, 0, y, z, rx=-62), "TeamAccent"))
    # sayap kecil
    for s in (-1, 1):
        p.append((_capsule(0.04, 0.16, s * 0.27, 0.66, -0.25, rx=-12, rz=s * 40), "TeamPrimary"))
        p.append((_wing(s, s * 0.30, 0.70, -0.27), "TeamAccent"))
    # ekor melengkung + api
    tail = [(0.0, 0.20, -0.33, 0.15), (0.08, 0.17, -0.45, 0.125), (0.19, 0.18, -0.52, 0.105),
            (0.30, 0.26, -0.54, 0.085), (0.37, 0.37, -0.52, 0.07)]
    for x, y, z, r in tail:
        p.append((_sphere(r, r, r, x, y, z, sub=2), "TeamPrimary"))
    p.append((_sphere(0.075, 0.08, 0.075, 0.38, 0.48, -0.52, sub=2), "Flame"))
    p.append((_cone(0.075, 0.26, 0.38, 0.49, -0.52, rz=-6), "Flame"))
    p.append((_cone(0.04, 0.17, 0.38, 0.51, -0.52, rz=-6), "TeamGlow"))
    return p


def render_preview(parts, path, view_deg=-38, pitch_deg=14, size=512):
    """Rasterizer painter's algorithm: lambert + sedikit rim, latar gradasi. Tanpa dependensi GL."""
    S = 2
    W = size * S
    az, el = math.radians(view_deg), math.radians(pitch_deg)
    R = rotation_matrix(el, [1, 0, 0])[:3, :3] @ rotation_matrix(az, [0, 1, 0])[:3, :3]
    tris, cols = [], []
    light = np.array([-0.45, 0.75, 0.55]); light /= np.linalg.norm(light)
    for m, mat in parts:
        v = (np.asarray(m.vertices) - [0, 0.675, 0]) @ R.T
        f = np.asarray(m.faces)
        t = v[f]
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        ln = np.linalg.norm(n, axis=1, keepdims=True); ln[ln == 0] = 1
        n = n / ln
        facing = n[:, 2] > -0.02
        lam = np.clip(n @ (R @ light), 0, 1)
        base_c = np.array(PREVIEW_COL[mat], dtype=float)
        emissive = mat in ("Flame", "EyeGlow", "TeamGlow")
        shade = 0.82 + 0.18 * lam if emissive else 0.46 + 0.62 * lam
        for tri, ok, sh in zip(t, facing, shade):
            if ok:
                tris.append(tri); cols.append(np.clip(base_c * sh, 0, 255))
    tris = np.array(tris); cols = np.array(cols)
    order = np.argsort(tris[:, :, 2].mean(axis=1))
    scale = W * 0.40 / 0.80
    im = Image.new("RGB", (W, W))
    d = ImageDraw.Draw(im)
    for y in range(W):
        k = y / W
        d.line([(0, y), (W, y)], fill=(int(214 - 56 * k), int(236 - 44 * k), int(222 - 40 * k)))
    d.ellipse([W * 0.22, W * 0.80, W * 0.78, W * 0.90], fill=(150, 190, 164))  # bayangan
    for i in order:
        pts = [(W / 2 + x * scale, W * 0.52 - y * scale) for x, y, _ in tris[i]]
        c = tuple(int(x) for x in cols[i])
        d.polygon(pts, fill=c, outline=c)
    im.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    parts = normalize_parts(build_naga(), target_h=1.38, max_fp=1.0)
    data = build_glb(parts)
    out = OUT / "naga_mungil.glb"
    out.write_bytes(data)
    render_preview(parts, OUT / "naga_mungil.png")
    allv = np.vstack([m.vertices for m, _ in parts])
    mn, mx = allv.min(0), allv.max(0)
    print(f"OK {out.name} {len(data)/1024:.1f} KB tris={sum(len(m.faces) for m,_ in parts)} "
          f"W={mx[0]-mn[0]:.2f} H={mx[1]-mn[1]:.2f} D={mx[2]-mn[2]:.2f} Ymin={mn[1]:.3f}")


if __name__ == "__main__":
    main()
