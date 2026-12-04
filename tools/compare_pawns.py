#!/usr/bin/env python3
"""Banding pion Ludo: metrik + gambar berdampingan dengan SKALA SAMA (garis = lebar 1 tile 1.05, collider tinggi 1.35).
Pemakaian: python3 tools/compare_pawns.py out.png [file.glb ...]"""
import json, math, struct, sys
from pathlib import Path
import numpy as np, trimesh
from PIL import Image, ImageDraw
from trimesh.transformations import rotation_matrix

ROOT = Path(__file__).resolve().parent.parent
DEFAULT = ["dlc/pawns/bajak_dadu.glb", "dlc/pawns/ratu_permata.glb", "dlc/pawns/ksatria_cahaya.glb", "dlc/pawns/naga_mungil.glb"]

def load_parts(path):
    raw = Path(path).read_bytes(); jl = struct.unpack("<I", raw[12:16])[0]
    j = json.loads(raw[20:20 + jl]); mats = j.get("materials", [])
    sc = trimesh.load(path); geoms = list(sc.geometry.values())
    out = []
    prims = j["meshes"][0]["primitives"]
    for g, pr in zip(geoms, prims):
        col = mats[pr.get("material", 0)].get("pbrMetallicRoughness", {}).get("baseColorFactor", [0.7, 0.7, 0.7, 1])
        emi = "emissiveFactor" in mats[pr.get("material", 0)]
        out.append((g, np.array(col[:3]) * 255, emi))
    return out

def draw(d, parts, ox, oy, scale, R):
    light = np.array([-0.45, 0.75, 0.55]); light /= np.linalg.norm(light)
    tris, cols = [], []
    for m, c, emi in parts:
        v = np.asarray(m.vertices) @ R.T; f = np.asarray(m.faces); t = v[f]
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); ln = np.linalg.norm(n, axis=1, keepdims=True); ln[ln == 0] = 1; n /= ln
        lam = np.clip(n @ (R @ light), 0, 1); sh = (0.82 + 0.18 * lam) if emi else (0.46 + 0.62 * lam)
        for tri, nn, s in zip(t, n, sh):
            if nn[2] > -0.02: tris.append(tri); cols.append(np.clip(c * s, 0, 255))
    tris = np.array(tris); cols = np.array(cols)
    for i in np.argsort(tris[:, :, 2].mean(axis=1)):
        pts = [(ox + x * scale, oy - y * scale) for x, y, _ in tris[i]]
        c = tuple(int(x) for x in cols[i]); d.polygon(pts, fill=c, outline=c)

def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "pawns_compare.png"
    files = sys.argv[2:] or [str(ROOT / f) for f in DEFAULT]
    S = 2; cell = 330 * S; H = 520 * S; scale = 210 * S  # px per unit
    im = Image.new("RGB", (cell * len(files), H), (226, 236, 232)); d = ImageDraw.Draw(im)
    R = rotation_matrix(math.radians(10), [1, 0, 0])[:3, :3] @ rotation_matrix(math.radians(-30), [0, 1, 0])[:3, :3]
    base_y = H - 90 * S
    for k, f in enumerate(files):
        ox = cell * k + cell / 2
        parts = load_parts(f)
        draw(d, parts, ox, base_y, scale, R)
        b = trimesh.load(f).bounds; e = b[1] - b[0]
        d.line([(ox - 0.525 * scale, base_y + 14 * S), (ox + 0.525 * scale, base_y + 14 * S)], fill=(40, 70, 60), width=3 * S)
        d.line([(cell * k + 8 * S, base_y - 1.35 * scale), (cell * k + 30 * S, base_y - 1.35 * scale)], fill=(200, 60, 60), width=2 * S)
        tri = sum(len(m.faces) for m, _, _ in parts)
        d.text((cell * k + 14 * S, 14 * S), f"{Path(f).stem}", fill=(20, 40, 30))
        d.text((cell * k + 14 * S, 30 * S), f"W{e[0]:.2f} H{e[1]:.2f} D{e[2]:.2f}  {tri} tri", fill=(20, 40, 30))
    im.resize((im.width // S, im.height // S), Image.LANCZOS).save(out, optimize=True)
    print("OK", out)

if __name__ == "__main__":
    main()
