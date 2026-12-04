#!/usr/bin/env python3
"""Generate ksatria_cahaya.glb — Chunky Chibi Knight with T-Visor, Glowing Eyes, Pauldrons, Cape & Glowing Broadsword."""
from __future__ import annotations

import json
import math
import struct
from pathlib import Path

import numpy as np
import trimesh
from PIL import Image, ImageDraw
from trimesh.transformations import rotation_matrix

OUT = Path("/data/data/com.termux/files/home/crate-buddies/dlc/pawns")

MATS = {
    "TeamPrimary": ([0.34, 0.72, 0.92, 1.0], 0.14, 0.30, [0, 0, 0]),
    "TeamAccent":  ([0.20, 0.52, 0.78, 1.0], 0.18, 0.34, [0, 0, 0]),
    "TeamGlow":    ([0.92, 0.98, 1.00, 1.0], 0.02, 0.10, [0.78, 0.95, 1.00]),
    "DarkArmor":   ([0.05, 0.07, 0.11, 1.0], 0.20, 0.40, [0, 0, 0]),
    "EyeGlow":     ([1.00, 0.99, 0.94, 1.0], 0.00, 0.08, [0.95, 0.93, 0.84]),
}


def _sphere(rx, ry, rz, cx=0.0, cy=0.0, cz=0.0, sub=3):
    m = trimesh.creation.icosphere(subdivisions=sub, radius=1.0)
    m.apply_scale([rx, ry, rz])
    m.apply_translation([cx, cy, cz])
    return m


def _box(sx, sy, sz, cx=0.0, cy=0.0, cz=0.0, rx=0.0, ry=0.0, rz=0.0):
    m = trimesh.creation.box(extents=[sx, sy, sz])
    if rx:
        m.apply_transform(rotation_matrix(math.radians(rx), [1, 0, 0]))
    if ry:
        m.apply_transform(rotation_matrix(math.radians(ry), [0, 1, 0]))
    if rz:
        m.apply_transform(rotation_matrix(math.radians(rz), [0, 0, 1]))
    m.apply_translation([cx, cy, cz])
    return m


def _cyl(r, h, cx=0.0, cy=0.0, cz=0.0, sec=24, rx=0.0, ry=0.0, rz=0.0):
    m = trimesh.creation.cylinder(radius=r, height=h, sections=sec)
    if rx:
        m.apply_transform(rotation_matrix(math.radians(rx), [1, 0, 0]))
    if ry:
        m.apply_transform(rotation_matrix(math.radians(ry), [0, 1, 0]))
    if rz:
        m.apply_transform(rotation_matrix(math.radians(rz), [0, 0, 1]))
    m.apply_translation([cx, cy, cz])
    return m


def _capsule(r, h, cx=0.0, cy=0.0, cz=0.0, sec=20, rx=0.0, ry=0.0, rz=0.0):
    m = trimesh.creation.capsule(height=h, radius=r, count=[10, sec])
    m.apply_transform(rotation_matrix(math.radians(90), [1, 0, 0]))
    if rx:
        m.apply_transform(rotation_matrix(math.radians(rx), [1, 0, 0]))
    if ry:
        m.apply_transform(rotation_matrix(math.radians(ry), [0, 1, 0]))
    if rz:
        m.apply_transform(rotation_matrix(math.radians(rz), [0, 0, 1]))
    m.apply_translation([cx, cy, cz])
    return m


def _torus(major_r, minor_r, cx=0.0, cy=0.0, cz=0.0, rx=90.0, ry=0.0, rz=0.0):
    m = trimesh.creation.torus(major_radius=major_r, minor_radius=minor_r, major_sections=24, minor_sections=12)
    if rx:
        m.apply_transform(rotation_matrix(math.radians(rx), [1, 0, 0]))
    if ry:
        m.apply_transform(rotation_matrix(math.radians(ry), [0, 1, 0]))
    if rz:
        m.apply_transform(rotation_matrix(math.radians(rz), [0, 0, 1]))
    m.apply_translation([cx, cy, cz])
    return m


def _wedge_blade(length=0.72, width=0.145, thick=0.044):
    """Chunky beveled broadsword blade extending along +X from x=0 to x=length."""
    tip_start = length * 0.78
    hw = width * 0.5
    ht = thick * 0.5
    # 8 body verts + 2 tip ridge verts
    verts = np.array([
        [0.0,       -hw, -ht * 0.5],  # 0
        [0.0,        hw, -ht * 0.5],  # 1
        [0.0,        hw,  ht * 0.5],  # 2
        [0.0,       -hw,  ht * 0.5],  # 3
        [0.0,       0.0, -ht],        # 4 back ridge
        [0.0,       0.0,  ht],        # 5 front ridge
        [tip_start, -hw, -ht * 0.5],  # 6
        [tip_start,  hw, -ht * 0.5],  # 7
        [tip_start,  hw,  ht * 0.5],  # 8
        [tip_start, -hw,  ht * 0.5],  # 9
        [tip_start, 0.0, -ht],        # 10
        [tip_start, 0.0,  ht],        # 11
        [length,    0.0,  0.0],       # 12 sharp tip
    ], dtype=np.float64)
    faces = np.array([
        # base cap
        [0, 4, 1], [1, 2, 5], [2, 3, 5], [3, 0, 5], [0, 1, 5], [0, 3, 4],
        # sides along blade
        [0, 6, 10], [0, 10, 4],
        [4, 10, 7], [4, 7, 1],
        [1, 7, 8], [1, 8, 2],
        [2, 8, 11], [2, 11, 5],
        [5, 11, 9], [5, 9, 3],
        [3, 9, 6], [3, 6, 0],
        # tapered tip to vertex 12
        [6, 12, 10], [10, 12, 7], [7, 12, 8],
        [8, 12, 11], [11, 12, 9], [9, 12, 6],
    ], dtype=np.int64)
    m = trimesh.Trimesh(vertices=verts, faces=faces, process=True)
    pass
    return m


def build_ksatria_cahaya():
    p = []

    # 1. Stubby rounded boots sitting cleanly on the floor (Ymin = 0.0)
    for s in (-1, 1):
        p.append((_cyl(0.125, 0.14, s * 0.145, 0.09, 0.02, sec=22), "TeamPrimary"))
        p.append((_sphere(0.135, 0.075, 0.155, s * 0.145, 0.055, 0.05, sub=2), "TeamPrimary"))
        p.append((_torus(0.126, 0.018, s * 0.145, 0.145, 0.02), "TeamAccent"))

    # 2. Chunky pill-shaped armored torso + waist belt + circular buckle
    p.append((_cyl(0.32, 0.44, 0, 0.38, 0, sec=28), "TeamPrimary"))
    p.append((_sphere(0.325, 0.16, 0.305, 0, 0.18, 0, sub=3), "TeamPrimary"))
    # Chest armor plate slight bulge
    p.append((_sphere(0.285, 0.22, 0.24, 0, 0.44, 0.11, sub=3), "TeamPrimary"))
    # Belt & round center buckle
    p.append((_torus(0.322, 0.040, 0, 0.23, 0.0), "TeamAccent"))
    p.append((_cyl(0.068, 0.055, 0, 0.23, 0.33, sec=20, rx=90), "TeamAccent"))
    p.append((_cyl(0.044, 0.062, 0, 0.23, 0.335, sec=20, rx=90), "TeamPrimary"))

    # 3. Flowing flared cape behind the back
    p.append((_box(0.68, 0.52, 0.08, 0, 0.35, -0.29, rx=14), "TeamAccent"))
    for s in (-1, 1):
        p.append((_box(0.22, 0.50, 0.07, s * 0.32, 0.34, -0.22, rx=12, ry=s * -28), "TeamAccent"))

    # 4. Domed helmet seamlessly merged onto torso (exact chunky silhouette!)
    p.append((_cyl(0.315, 0.32, 0, 0.74, 0, sec=30), "TeamPrimary"))
    p.append((_sphere(0.315, 0.28, 0.31, 0, 0.89, 0, sub=3), "TeamPrimary"))
    # Helmet bottom rim / collar lip
    p.append((_torus(0.315, 0.032, 0, 0.59, 0), "TeamAccent"))
    # Tiny stubby crest nub on top of helmet
    p.append((_box(0.075, 0.085, 0.11, 0, 1.19, 0.0), "TeamPrimary"))
    p.append((_sphere(0.045, 0.032, 0.062, 0, 1.23, 0.0, sub=2), "TeamPrimary"))

    # 5. Deep T-shaped dark visor recess + nasal bridge + 2 glowing round eyes
    # Horizontal dark eye slit
    p.append((_box(0.38, 0.145, 0.14, 0, 0.835, 0.255), "DarkArmor"))
    # Vertical dark center slit extending down to chin
    p.append((_box(0.135, 0.28, 0.14, 0, 0.715, 0.255), "DarkArmor"))
    # Helmet cheek plates framing the T-visor cleanly
    for s in (-1, 1):
        p.append((_box(0.15, 0.22, 0.12, s * 0.145, 0.675, 0.265, ry=s * -18), "TeamPrimary"))
    # Center vertical nasal guard dividing the two eyes
    p.append((_box(0.086, 0.27, 0.11, 0, 0.725, 0.285), "TeamPrimary"))
    # 2 bright glowing round eyes inside the visor
    for s in (-1, 1):
        p.append((_sphere(0.048, 0.052, 0.032, s * 0.105, 0.835, 0.318, sub=2), "EyeGlow"))

    # 6. Double-layered flared shoulder pauldrons with rivets
    for s in (-1, 1):
        # Upper pauldron dome
        p.append((_sphere(0.185, 0.145, 0.205, s * 0.335, 0.575, 0.0, sub=3), "TeamPrimary"))
        p.append((_torus(0.165, 0.022, s * 0.355, 0.525, 0.0, rx=90, rz=s * -24), "TeamAccent"))
        # Lower pauldron flare
        p.append((_sphere(0.17, 0.11, 0.19, s * 0.365, 0.475, 0.0, sub=2), "TeamPrimary"))
        # Round shoulder rivet
        p.append((_sphere(0.034, 0.034, 0.034, s * 0.36, 0.52, 0.175, sub=2), "TeamAccent"))

    # 7. Stubby mitten arms (left arm relaxed, right arm forward holding sword)
    # Left arm (viewer's right, +X)
    p.append((_capsule(0.10, 0.18, 0.355, 0.34, 0.05, rz=-10), "TeamPrimary"))
    p.append((_sphere(0.105, 0.095, 0.105, 0.365, 0.265, 0.08, sub=2), "TeamPrimary"))
    # Right arm (viewer's left, -X) holding sword hilt
    p.append((_capsule(0.10, 0.18, -0.345, 0.33, 0.12, rx=-25, rz=14), "TeamPrimary"))
    p.append((_sphere(0.105, 0.095, 0.105, -0.33, 0.265, 0.22, sub=2), "TeamPrimary"))

    # 8. Glowing Chibi Broadsword angled diagonally up across the front (-X -> +X)
    sword_angle = 22.0
    rot = rotation_matrix(math.radians(sword_angle), [0, 0, 1])
    sword_origin = np.array([-0.24, 0.31, 0.33])

    def place_sword_part(mesh, mat):
        m = mesh.copy()
        m.apply_transform(rot)
        m.apply_translation(sword_origin)
        p.append((m, mat))

    # Pommel + grip behind hand
    place_sword_part(_sphere(0.052, 0.052, 0.052, -0.23, 0.0, 0.0, sub=2), "TeamAccent")
    place_sword_part(_cyl(0.036, 0.20, -0.11, 0.0, 0.0, sec=18, rz=90), "TeamAccent")
    # Stylized winged crossguard + center diamond
    place_sword_part(_box(0.065, 0.26, 0.068, 0.0, 0.0, 0.0), "TeamAccent")
    place_sword_part(_box(0.055, 0.09, 0.075, 0.0, 0.14, 0.0, rz=-25), "TeamAccent")
    place_sword_part(_box(0.055, 0.09, 0.075, 0.0, -0.14, 0.0, rz=25), "TeamAccent")
    place_sword_part(_box(0.058, 0.058, 0.078, 0.0, 0.0, 0.0, rz=45), "TeamGlow")
    # Chunky glowing white-cyan broadsword blade
    place_sword_part(_wedge_blade(length=0.78, width=0.155, thick=0.048), "TeamGlow")

    return p


def normalize_parts(parts, target_h=1.35, max_fp=1.08):
    all_v = np.vstack([m.vertices for m, _ in parts])
    mins, maxs = all_v.min(axis=0), all_v.max(axis=0)
    cx = (mins[0] + maxs[0]) * 0.5
    cz = (mins[2] + maxs[2]) * 0.5
    y0 = mins[1]
    h = maxs[1] - mins[1]
    fp = max(maxs[0] - mins[0], maxs[2] - mins[2])
    s = min(target_h / h, max_fp / fp) if h > 0 and fp > 0 else 1.0
    out = []
    for m, mat in parts:
        m2 = m.copy()
        m2.apply_translation([-cx, -y0, -cz])
        m2.apply_scale(s)
        out.append((m2, mat))
    return out


def align4(n: int) -> int:
    return (n + 3) & ~3


def build_glb(parts) -> bytes:
    grouped: dict[str, list[trimesh.Trimesh]] = {}
    for m, mat in parts:
        grouped.setdefault(mat, []).append(m)

    bin_chunks, buffer_views, accessors, primitives = [], [], [], []
    mat_order = list(grouped.keys())

    def add_buf(raw: bytes, target: int) -> int:
        offset = sum(len(c) for c in bin_chunks)
        pad = align4(offset) - offset
        if pad:
            bin_chunks.append(b"\x00" * pad)
            offset += pad
        bin_chunks.append(raw)
        bv_idx = len(buffer_views)
        buffer_views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(raw), "target": target})
        return bv_idx

    for mat_idx, mname in enumerate(mat_order):
        mesh = trimesh.util.concatenate(grouped[mname])
        verts = np.asarray(mesh.vertices, dtype=np.float32)
        norms = np.asarray(mesh.vertex_normals, dtype=np.float32)
        faces = np.asarray(mesh.faces, dtype=np.uint32).reshape(-1)

        bv_pos = add_buf(verts.tobytes(), 34962)
        bv_nrm = add_buf(norms.tobytes(), 34962)
        bv_idx = add_buf(faces.tobytes(), 34963)

        acc_pos = len(accessors)
        accessors.append({
            "bufferView": bv_pos, "componentType": 5126, "count": len(verts), "type": "VEC3",
            "min": verts.min(axis=0).tolist(), "max": verts.max(axis=0).tolist(),
        })
        acc_nrm = len(accessors)
        accessors.append({"bufferView": bv_nrm, "componentType": 5126, "count": len(norms), "type": "VEC3"})
        acc_idx = len(accessors)
        accessors.append({"bufferView": bv_idx, "componentType": 5125, "count": len(faces), "type": "SCALAR"})

        primitives.append({
            "attributes": {"POSITION": acc_pos, "NORMAL": acc_nrm},
            "indices": acc_idx,
            "material": mat_idx,
        })

    materials = []
    for mname in mat_order:
        color, metal, rough, emis = MATS[mname]
        mat = {
            "name": mname,
            "doubleSided": True,
            "pbrMetallicRoughness": {
                "baseColorFactor": color,
                "metallicFactor": metal,
                "roughnessFactor": rough,
            },
        }
        if any(e > 0 for e in emis):
            mat["emissiveFactor"] = emis
        materials.append(mat)

    blob = b"".join(bin_chunks)
    blob += b"\x00" * (align4(len(blob)) - len(blob))

    gltf = {
        "asset": {"version": "2.0", "generator": "3d-ludo-ksatria-cahaya"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": "PawnRoot", "mesh": 0}],
        "meshes": [{"primitives": primitives}],
        "materials": materials,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(blob)}],
    }

    jbytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    jbytes += b" " * (align4(len(jbytes)) - len(jbytes))
    total_len = 12 + 8 + len(jbytes) + 8 + len(blob)

    out = bytearray()
    out += b"glTF"
    out += struct.pack("<II", 2, total_len)
    out += struct.pack("<I", len(jbytes)) + b"JSON" + jbytes
    out += struct.pack("<I", len(blob)) + b"BIN\x00" + blob
    return bytes(out)


def make_thumb(out_png: Path):
    im = Image.new("RGB", (256, 256))
    d = ImageDraw.Draw(im)
    for y in range(256):
        t = y / 255.0
        d.line([(0, y), (256, y)], fill=(int(56 + 44 * t), int(124 + 52 * t), int(176 + 46 * t)))
    # Chunky knight silhouette
    d.rounded_rectangle([66, 48, 190, 212], radius=58, fill=(88, 184, 236), outline=(48, 128, 188), width=4)
    # Crest
    d.rounded_rectangle([118, 36, 138, 54], radius=5, fill=(88, 184, 236))
    # T-visor
    d.rounded_rectangle([84, 88, 172, 118], radius=8, fill=(14, 20, 30))
    d.rectangle([116, 108, 140, 148], fill=(14, 20, 30))
    d.rectangle([121, 96, 135, 146], fill=(88, 184, 236))
    # Glowing eyes
    d.ellipse([93, 94, 113, 114], fill=(255, 252, 240))
    d.ellipse([143, 94, 163, 114], fill=(255, 252, 240))
    # Glowing diagonal sword
    d.polygon([(88, 178), (218, 134), (228, 144), (96, 194)], fill=(238, 252, 255))
    d.line([(80, 162), (104, 204)], fill=(48, 128, 188), width=10)
    im.save(out_png, optimize=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    parts = normalize_parts(build_ksatria_cahaya(), target_h=1.35, max_fp=1.08)
    data = build_glb(parts)
    out_glb = OUT / "ksatria_cahaya.glb"
    out_glb.write_bytes(data)
    make_thumb(OUT / "ksatria_cahaya.png")
    all_v = np.vstack([m.vertices for m, _ in parts])
    tris = sum(len(m.faces) for m, _ in parts)
    mins, maxs = all_v.min(axis=0), all_v.max(axis=0)
    print(f"OK {out_glb.name:<22} {len(data)/1024:6.1f} KB | tris={tris:5d} | W={maxs[0]-mins[0]:.2f} H={maxs[1]-mins[1]:.2f} D={maxs[2]-mins[2]:.2f} | Ymin={mins[1]:.3f}")


if __name__ == "__main__":
    main()
