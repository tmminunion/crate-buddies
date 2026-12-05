#!/usr/bin/env python3
"""Generate black_peach_americano.glb — Cute Chibi Iced Black Peach Americano Cup Pawn for 3D Ludo DLC."""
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
    "TeamPrimary":   ([0.22, 0.58, 0.94, 1.0], 0.10, 0.32, [0, 0, 0]),
    "TeamAccent":    ([0.14, 0.36, 0.72, 1.0], 0.14, 0.36, [0, 0, 0]),
    "TeamGlow":      ([0.45, 0.92, 1.00, 1.0], 0.04, 0.16, [0.28, 0.80, 1.00]),
    "EspressoBlack": ([0.10, 0.06, 0.04, 1.0], 0.08, 0.18, [0, 0, 0]),
    "CoffeeCrema":   ([0.48, 0.27, 0.14, 1.0], 0.06, 0.26, [0, 0, 0]),
    "PeachWarm":     ([0.99, 0.56, 0.36, 1.0], 0.04, 0.28, [0.08, 0.03, 0.01]),
    "PeachBlush":    ([0.99, 0.42, 0.38, 1.0], 0.04, 0.32, [0, 0, 0]),
    "LeafGreen":     ([0.22, 0.72, 0.34, 1.0], 0.06, 0.34, [0, 0, 0]),
    "PearlWhite":    ([0.94, 0.97, 1.00, 1.0], 0.05, 0.16, [0, 0, 0]),
    "DarkArmor":     ([0.09, 0.10, 0.13, 1.0], 0.25, 0.30, [0, 0, 0]),
    "EyeWhite":      ([0.99, 0.99, 1.00, 1.0], 0.00, 0.14, [0, 0, 0]),
    "EyeDark":       ([0.05, 0.06, 0.09, 1.0], 0.06, 0.16, [0, 0, 0]),
    "GoldTrim":      ([0.96, 0.78, 0.24, 1.0], 0.60, 0.24, [0.08, 0.05, 0.01]),
}


def _sphere(rx, ry, rz, cx=0.0, cy=0.0, cz=0.0, sub=2):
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


def _frustum(r_bottom, r_top, h, cy=0.0, sec=28):
    """Smooth tapered cup frustum centered at y=cy."""
    angles = np.linspace(0, 2 * math.pi, sec, endpoint=False)
    y0, y1 = cy - h * 0.5, cy + h * 0.5
    verts = []
    # 0..sec-1 bottom ring, sec..2*sec-1 top ring, 2*sec bottom center, 2*sec+1 top center
    for a in angles:
        verts.append([math.cos(a) * r_bottom, y0, math.sin(a) * r_bottom])
    for a in angles:
        verts.append([math.cos(a) * r_top, y1, math.sin(a) * r_top])
    verts.append([0.0, y0, 0.0])
    verts.append([0.0, y1, 0.0])
    bc, tc = 2 * sec, 2 * sec + 1
    faces = []
    for i in range(sec):
        j = (i + 1) % sec
        faces.append([i, j, sec + j])
        faces.append([i, sec + j, sec + i])
        faces.append([bc, j, i])
        faces.append([tc, sec + i, sec + j])
    return trimesh.Trimesh(vertices=np.array(verts, dtype=np.float64), faces=np.array(faces, dtype=np.int64), process=True)


def _capsule(r, h, cx=0.0, cy=0.0, cz=0.0, sec=16, rx=0.0, ry=0.0, rz=0.0):
    m = trimesh.creation.capsule(height=h, radius=r, count=[8, sec])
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
    m = trimesh.creation.torus(major_radius=major_r, minor_radius=minor_r, major_sections=26, minor_sections=12)
    if rx:
        m.apply_transform(rotation_matrix(math.radians(rx), [1, 0, 0]))
    if ry:
        m.apply_transform(rotation_matrix(math.radians(ry), [0, 1, 0]))
    if rz:
        m.apply_transform(rotation_matrix(math.radians(rz), [0, 0, 1]))
    m.apply_translation([cx, cy, cz])
    return m


def build_black_peach_americano():
    p = []

    # 1. Cute chunky sneakers standing cleanly on Y=0.0
    for s in (-1, 1):
        p.append((_capsule(0.085, 0.12, s * 0.125, 0.14, 0.01), "DarkArmor"))
        p.append((_sphere(0.105, 0.065, 0.13, s * 0.125, 0.065, 0.045, sub=2), "TeamPrimary"))
        p.append((_sphere(0.106, 0.028, 0.132, s * 0.125, 0.028, 0.045, sub=2), "PearlWhite"))

    # 2. Layered Iced Black Peach Americano Cup Body (tapered frustum)
    # Bottom Espresso Black layer
    p.append((_frustum(0.245, 0.285, 0.26, cy=0.33, sec=30), "EspressoBlack"))
    # Middle Team-Colored Cafe Sleeve (adapts to Ludo team!)
    p.append((_frustum(0.290, 0.322, 0.28, cy=0.58, sec=30), "TeamPrimary"))
    p.append((_torus(0.292, 0.016, 0, 0.445, 0), "TeamAccent"))
    p.append((_torus(0.324, 0.016, 0, 0.715, 0), "TeamAccent"))
    # Upper Peach Syrup & Coffee Crema Swirl layers
    p.append((_frustum(0.320, 0.345, 0.18, cy=0.80, sec=30), "PeachWarm"))
    p.append((_frustum(0.345, 0.358, 0.11, cy=0.94, sec=30), "CoffeeCrema"))

    # 3. Expressive Chibi Face on the front of the cup sleeve
    for s in (-1, 1):
        p.append((_sphere(0.056, 0.064, 0.032, s * 0.112, 0.61, 0.305, sub=2), "EyeWhite"))
        p.append((_sphere(0.035, 0.042, 0.025, s * 0.112, 0.606, 0.326, sub=2), "EyeDark"))
        p.append((_sphere(0.014, 0.014, 0.012, s * 0.112 + 0.016, 0.625, 0.340, sub=1), "PearlWhite"))
        # Cute peach rosy cheeks
        p.append((_sphere(0.045, 0.026, 0.020, s * 0.185, 0.545, 0.278, sub=1), "PeachBlush"))
    # Cute happy smile curve (dots)
    for ang in (-24, -12, 0, 12, 24):
        rad = math.radians(ang)
        p.append((_sphere(0.014, 0.014, 0.014, math.sin(rad) * 0.11, 0.515 + abs(ang) * 0.0008, 0.312 - abs(ang) * 0.0006, sub=1), "EyeDark"))

    # Glowing cafe emblem badge at bottom front of sleeve
    p.append((_cyl(0.048, 0.022, 0, 0.455, 0.295, sec=20, rx=90), "GoldTrim"))
    p.append((_sphere(0.028, 0.028, 0.018, 0, 0.455, 0.308, sub=2), "TeamGlow"))

    # 4. Cute Stubby Arms (left arm waving up, right arm holding a mini peach!)
    # Left arm (+X) waving cheerfully
    p.append((_capsule(0.068, 0.17, 0.385, 0.64, 0.04, rz=-42), "TeamPrimary"))
    p.append((_sphere(0.078, 0.075, 0.078, 0.445, 0.71, 0.06, sub=2), "PearlWhite"))
    # Right arm (-X) holding a juicy little peach
    p.append((_capsule(0.068, 0.16, -0.375, 0.55, 0.08, rx=-20, rz=28), "TeamPrimary"))
    p.append((_sphere(0.078, 0.075, 0.078, -0.415, 0.49, 0.15, sub=2), "PearlWhite"))
    # Mini peach in right hand
    p.append((_sphere(0.095, 0.090, 0.090, -0.43, 0.58, 0.21, sub=2), "PeachWarm"))
    p.append((_sphere(0.060, 0.055, 0.055, -0.40, 0.60, 0.25, sub=2), "PeachBlush"))
    p.append((_sphere(0.052, 0.022, 0.032, -0.40, 0.675, 0.21, sub=2), "LeafGreen"))

    # 5. Cup Rim, Ice Cubes, Domed Cafe Lid, Fresh Peach Topper & Tilted Black Straw
    # Cup rim lip
    p.append((_torus(0.365, 0.026, 0, 1.00, 0), "PearlWhite"))
    # Ice cubes visible right under/on the top surface
    p.append((_box(0.11, 0.10, 0.11, -0.11, 1.02, 0.11, rx=18, ry=25, rz=12), "PearlWhite"))
    p.append((_box(0.10, 0.09, 0.10, 0.12, 1.01, -0.09, rx=-14, ry=-30, rz=18), "PearlWhite"))
    # Domed café lid rim & dome
    p.append((_cyl(0.372, 0.036, 0, 1.025, 0, sec=30), "PearlWhite"))
    p.append((_sphere(0.345, 0.145, 0.345, 0, 1.045, 0, sub=3), "CoffeeCrema"))
    p.append((_torus(0.285, 0.015, 0, 1.115, 0), "TeamGlow"))
    # Fresh cute Peach Garnish sitting on left-top of the lid
    p.append((_sphere(0.115, 0.108, 0.108, -0.14, 1.21, 0.06, sub=3), "PeachWarm"))
    p.append((_sphere(0.072, 0.068, 0.068, -0.10, 1.23, 0.11, sub=2), "PeachBlush"))
    p.append((_sphere(0.070, 0.024, 0.042, -0.09, 1.315, 0.06, sub=2), "LeafGreen"))
    # Iconic thick tilted Black Straw sticking out top-right (just like the photo!)
    p.append((_cyl(0.036, 0.56, 0.13, 1.34, -0.02, sec=18, rz=-16), "DarkArmor"))
    p.append((_torus(0.038, 0.008, 0.205, 1.605, -0.02, rx=90, rz=-16), "GoldTrim"))

    return p


def normalize_parts(parts, target_h=1.35, max_fp=0.84):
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
        "asset": {"version": "2.0", "generator": "3d-ludo-black-peach-americano"},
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
        d.line([(0, y), (256, y)], fill=(int(28 + 38 * t), int(18 + 20 * t), int(22 + 24 * t)))
    # Black straw
    d.polygon([(148, 26), (164, 28), (144, 108), (128, 106)], fill=(22, 24, 30))
    # Peach topper
    d.ellipse([80, 52, 128, 98], fill=(252, 144, 92))
    d.ellipse([104, 44, 134, 62], fill=(56, 184, 88))
    # Lid
    d.rounded_rectangle([62, 86, 194, 108], radius=12, fill=(238, 244, 252))
    # Cup body: peach top, team sleeve middle, espresso bottom
    d.polygon([(70, 108), (186, 108), (176, 142), (80, 142)], fill=(252, 144, 92))
    d.polygon([(80, 142), (176, 142), (168, 192), (88, 192)], fill=(56, 148, 240))
    d.polygon([(88, 192), (168, 192), (160, 228), (96, 228)], fill=(28, 16, 12))
    # Cute eyes
    d.ellipse([100, 152, 118, 172], fill=(255, 255, 255))
    d.ellipse([138, 152, 156, 172], fill=(255, 255, 255))
    d.ellipse([105, 157, 115, 168], fill=(15, 18, 24))
    d.ellipse([143, 157, 153, 168], fill=(15, 18, 24))
    im.save(out_png, optimize=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    parts = normalize_parts(build_black_peach_americano(), target_h=1.35, max_fp=0.84)
    data = build_glb(parts)
    out_glb = OUT / "black_peach_americano.glb"
    out_glb.write_bytes(data)
    make_thumb(OUT / "black_peach_americano.png")
    all_v = np.vstack([m.vertices for m, _ in parts])
    tris = sum(len(m.faces) for m, _ in parts)
    mins, maxs = all_v.min(axis=0), all_v.max(axis=0)
    print(f"OK {out_glb.name:<28} {len(data)/1024:6.1f} KB | tris={tris:5d} | W={maxs[0]-mins[0]:.2f} H={maxs[1]-mins[1]:.2f} D={maxs[2]-mins[2]:.2f} | Ymin={mins[1]:.3f}")


if __name__ == "__main__":
    main()
