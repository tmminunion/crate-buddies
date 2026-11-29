#!/usr/bin/env python3
"""
Generator karakter "Cup Tip Buddy" -> assets/models/buddy.glb
Python murni (tanpa Blender / bpy / numpy), jadi bisa dijalankan langsung di Termux.

    python3 tools/make_buddy_glb.py                       # tulis buddy.glb
    python3 tools/make_buddy_glb.py --preview out.png     # + render preview PNG

Desain: SATU badan cup tip alat welding spot (silinder tembaga berkubah dari kepala sampai
kaki), kaki kecil ala robot Android, lengan kapsul + bahu kotak, ikat kepala & headphone neon.
Karakter TIDAK lagi berbentuk kotak.

Kontrak dengan Unit.gd (jangan diubah tanpa menyesuaikan Unit.gd):
  * Node sendi: Head, ArmL, ArmR, LegL, LegR (Unit.gd memutar rotation.x ArmL/ArmR/LegL/LegR)
  * Material "TeamColor" = bagian yang ditimpa warna tim (biru/merah)
  * Depan model = -Z di Godot (+Y pada koordinat z-up di skrip ini), origin di tanah
"""

import json
import math
import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_GLB = os.path.normpath(os.path.join(HERE, "..", "assets", "models", "buddy.glb"))

# nama: (rgb sRGB, roughness, metallic)
MATS = {
    "TeamColor": ((0.09, 0.20, 0.50), 0.42, 0.00),
    "Copper": ((0.80, 0.42, 0.18), 0.34, 0.55),
    "CopperDark": ((0.46, 0.21, 0.08), 0.50, 0.45),
    "Dark": ((0.13, 0.15, 0.19), 0.70, 0.00),
    "White": ((0.96, 0.96, 0.98), 0.30, 0.00),
    "Red": ((0.88, 0.20, 0.16), 0.50, 0.00),
    "Metal": ((0.42, 0.45, 0.50), 0.45, 0.50),
    "Plate": ((0.04, 0.10, 0.28), 0.50, 0.00),    # varian gelap warna tim (sabuk, saku)
    "Glow": ((0.24, 0.65, 1.00), 0.38, 0.00),     # emisif; warna ditimpa per tim di Unit.gd
}
EMISSIVE = ("Glow",)

# titik putar sendi (koordinat z-up: x kanan, y depan, z atas)
PIVOTS = {
    "Head": (0.0, 0.0, 1.20),
    "LegL": (-0.24, 0.0, 0.34),
    "LegR": (0.24, 0.0, 0.34),
    "ArmL": (-0.74, 0.0, 1.15),
    "ArmR": (0.74, 0.0, 1.15),
}


# ---------------------------------------------------------------- vektor
def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def norm(v):
    l = math.sqrt(dot(v, v)) or 1.0
    return (v[0] / l, v[1] / l, v[2] / l)


def rotv(v, r):
    """Euler XYZ (gaya Blender): R = Rz * Ry * Rx."""
    x, y, z = v
    rx, ry, rz = r
    if rx:
        c, s = math.cos(rx), math.sin(rx)
        y, z = y * c - z * s, y * s + z * c
    if ry:
        c, s = math.cos(ry), math.sin(ry)
        x, z = x * c + z * s, -x * s + z * c
    if rz:
        c, s = math.cos(rz), math.sin(rz)
        x, y = x * c - y * s, x * s + y * c
    return (x, y, z)


# ---------------------------------------------------------------- mesh
class Mesh:
    def __init__(self):
        self.p, self.n, self.i = [], [], []

    def vert(self, p, n):
        self.p.append(p)
        self.n.append(n)
        return len(self.p) - 1

    def tri(self, a, b, c):
        pa, pb, pc = self.p[a], self.p[b], self.p[c]
        g = cross(sub(pb, pa), sub(pc, pa))
        if dot(g, g) < 1e-14:
            return  # segitiga degenerate (mis. di kutub kubah)
        nn = tuple(self.n[a][j] + self.n[b][j] + self.n[c][j] for j in range(3))
        if dot(g, nn) < 0:  # pastikan CCW menghadap normal
            b, c = c, b
        self.i += [a, b, c]


def _grid(m, rows):
    for j in range(len(rows) - 1):
        for k in range(len(rows[j]) - 1):
            a, b = rows[j][k], rows[j][k + 1]
            c, d = rows[j + 1][k + 1], rows[j + 1][k]
            m.tri(a, b, c)
            m.tri(a, c, d)


def lathe(strips, seg=24):
    """Putar profil (r, z, nr, nz) mengelilingi sumbu Z. Tiap strip = satu permukaan (tepi keras antar strip)."""
    m = Mesh()
    for strip in strips:
        rows = []
        for (r, z, nr, nz) in strip:
            row = []
            for k in range(seg + 1):
                t = 2 * math.pi * k / seg
                c, s = math.cos(t), math.sin(t)
                row.append(m.vert((r * c, r * s, z), (nr * c, nr * s, nz)))
            rows.append(row)
        _grid(m, rows)
    return m


def ellipsoid(rx, ry, rz, seg=14, rings=8):
    m = Mesh()
    rows = []
    for i in range(rings + 1):
        ph = math.pi * i / rings
        sp, cp = math.sin(ph), math.cos(ph)
        row = []
        for k in range(seg + 1):
            t = 2 * math.pi * k / seg
            c, s = math.cos(t), math.sin(t)
            row.append(m.vert((rx * sp * c, ry * sp * s, rz * cp), norm((sp * c / rx, sp * s / ry, cp / rz))))
        rows.append(row)
    _grid(m, rows)
    return m


def cylinder(rx, ry, depth, seg=16):
    m = Mesh()
    h = depth / 2
    lo, hi = [], []
    for k in range(seg + 1):
        t = 2 * math.pi * k / seg
        c, s = math.cos(t), math.sin(t)
        n = norm((c / rx, s / ry, 0))
        lo.append(m.vert((rx * c, ry * s, -h), n))
        hi.append(m.vert((rx * c, ry * s, h), n))
    _grid(m, [lo, hi])
    for z, nz in ((-h, -1), (h, 1)):
        c0 = m.vert((0, 0, z), (0, 0, nz))
        ring = [m.vert((rx * math.cos(2 * math.pi * k / seg), ry * math.sin(2 * math.pi * k / seg), z), (0, 0, nz)) for k in range(seg)]
        for k in range(seg):
            m.tri(c0, ring[k], ring[(k + 1) % seg])
    return m


def box(sx, sy, sz):
    m = Mesh()
    half = (sx / 2, sy / 2, sz / 2)
    for ax in range(3):
        for sg in (-1, 1):
            u, v = (ax + 1) % 3, (ax + 2) % 3
            quad = []
            for (a, b) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p, n = [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]
                p[ax], p[u], p[v] = sg * half[ax], a * half[u], b * half[v]
                n[ax] = float(sg)
                quad.append(m.vert(tuple(p), tuple(n)))
            m.tri(quad[0], quad[1], quad[2])
            m.tri(quad[0], quad[2], quad[3])
    return m


def xform(m, loc=(0, 0, 0), rot=(0, 0, 0), pivot=(0, 0, 0)):
    o = Mesh()
    o.p = [tuple(rotv(p, rot)[j] + loc[j] - pivot[j] for j in range(3)) for p in m.p]
    o.n = [rotv(n, rot) for n in m.n]
    o.i = list(m.i)
    return o


# ---------------------------------------------------------------- model
PARTS = []  # (group, name, material, mesh(relatif ke pivot grup), pivot)


def add(name, mat, mesh, loc=(0, 0, 0), rot=(0, 0, 0), group=None):
    piv = PIVOTS.get(group, (0.0, 0.0, 0.0))
    PARTS.append((group, name, mat, xform(mesh, loc, rot, piv), piv))


# dimensi cup tip (SATU badan utuh: kepala + badan)
R = 0.62      # radius
H0 = 0.32     # dasar cup (di atas kaki pendek)
ZC = 1.72     # akhir bagian silinder, awal kubah
B = 0.62      # tinggi kubah


def rd(z):
    """Radius permukaan cup tip pada ketinggian z."""
    if z <= ZC:
        return R
    return R * math.sqrt(max(0.0, 1 - ((z - ZC) / B) ** 2))


def cup_tip():
    s = 2 ** -0.5
    ri = R - 0.06
    dome = [(R, H0 + 0.05, 1.0, 0.0)]
    n = 12
    for i in range(1, n + 1):
        ph = (math.pi / 2) * i / n
        nn = norm((math.cos(ph) / R, math.sin(ph) / B, 0))
        dome.append((R * math.cos(ph), ZC + B * math.sin(ph), nn[0], nn[1]))
    return lathe([
        [(0, H0, 0, -1), (ri, H0, 0, -1)],                  # alas
        [(ri, H0, s, -s), (R, H0 + 0.05, s, -s)],            # chamfer bibir bawah
        dome,                                               # dinding + kubah (mulus)
    ], seg=36)


def band(z0, z1, t):
    """Cincin tipis yang mengikuti kontur cup tip (seam, sabuk, ikat kepala)."""
    r0, r1 = rd(z0), rd(z1)
    dr, dz = r1 - r0, z1 - z0
    ln = math.hypot(dr, dz)
    n = (dz / ln, -dr / ln)
    return lathe([
        [(r0, z0, 0, -1), (r0 + t, z0, 0, -1)],
        [(r0 + t, z0, n[0], n[1]), (r1 + t, z1, n[0], n[1])],
        [(r1 + t, z1, 0, 1), (r1, z1, 0, 1)],
    ], seg=36)


def arc_panel(a0, a1, z0, z1, r_in, r_out, seg=14):
    """Potongan dinding silinder bertebal (untuk apron). Sudut dalam derajat; depan karakter = 90."""
    m = Mesh()
    ang = [math.radians(a0 + (a1 - a0) * k / seg) for k in range(seg + 1)]
    _grid(m, [[m.vert((r_out * math.cos(t), r_out * math.sin(t), z), (math.cos(t), math.sin(t), 0)) for t in ang]
              for z in (z0, z1)])
    for z, nz in ((z0, -1), (z1, 1)):
        _grid(m, [[m.vert((r * math.cos(t), r * math.sin(t), z), (0, 0, nz)) for t in ang] for r in (r_in, r_out)])
    for a, sgn in ((math.radians(a0), 1), (math.radians(a1), -1)):
        n = (sgn * math.sin(a), -sgn * math.cos(a), 0)
        _grid(m, [[m.vert((r * math.cos(a), r * math.sin(a), z), n) for z in (z0, z1)] for r in (r_in, r_out)])
    return m


def build_model():
    PARTS.clear()
    LR = (("L", -1), ("R", 1))

    # ---------------- badan: satu cup tip tembaga utuh
    add("CupTip", "Copper", cup_tip())
    add("Seam", "Dark", band(1.13, 1.17, 0.02))              # garis sambungan ala cup tip / Android
    # cincin/sabuk warna tim FULL 360° melingkari seluruh badan agar kawan & lawan sangat jelas dari segala arah
    add("BodyRingMain", "TeamColor", band(0.40, 1.06, 0.038))
    add("BodyRingBotTrim", "Dark", band(0.38, 0.425, 0.046))
    add("BodyRingTopTrim", "Dark", band(1.035, 1.08, 0.046))
    add("WaistBelt", "Plate", band(0.70, 0.81, 0.054))
    add("WaistGlowRing", "Glow", band(0.738, 0.772, 0.062))
    add("Pocket", "Plate", box(0.30, 0.035, 0.16), (0, 0.672, 0.54))
    add("PocketGlow", "Glow", box(0.20, 0.03, 0.025), (0, 0.692, 0.615))
    add("BibPlate", "White", box(0.26, 0.03, 0.12), (0, 0.665, 0.93))

    # ---------------- kepala-bagian-atas: ikat kepala, headphone, wajah (grup Head)
    add("Headband", "TeamColor", band(1.88, 2.06, 0.035), group="Head")
    phi = math.radians(34)
    rr = rd(1.97) + 0.047
    for s, sx in LR:
        add("BandGlow" + s, "Glow", box(0.16, 0.025, 0.035),
            (sx * rr * math.sin(phi), rr * math.cos(phi), 1.97), (0, 0, -sx * phi), group="Head")

    # ekor ikat kepala berkibar di belakang-kiri
    for tag, z, ang in (("A", 2.00, 215), ("B", 1.92, 240)):
        a = math.radians(ang)
        r = rd(z) + 0.03
        base = (r * math.cos(a), r * math.sin(a), z)
        d = (math.cos(a), math.sin(a))
        ctr = (base[0] + d[0] * 0.17, base[1] + d[1] * 0.17, z - 0.03)
        add("Tail" + tag, "TeamColor", box(0.34, 0.022, 0.12), ctr, (0, 0.2, math.atan2(d[1], d[0])), group="Head")
    add("Knot", "TeamColor", ellipsoid(0.08, 0.08, 0.08, 10, 6), (-0.43, -0.39, 1.98), group="Head")

    # headphone berlapis (cup gelap, cincin tim, cincin neon, tutup)
    rot = (0, math.pi / 2, 0)
    for s, sx in LR:
        add("Earcup" + s, "Dark", cylinder(0.25, 0.25, 0.16, 20), (sx * 0.600, 0, 1.97), rot, group="Head")
        add("EarRing" + s, "TeamColor", cylinder(0.20, 0.20, 0.05, 20), (sx * 0.695, 0, 1.97), rot, group="Head")
        add("EarGlow" + s, "Glow", cylinder(0.145, 0.145, 0.025, 20), (sx * 0.725, 0, 1.97), rot, group="Head")
        add("EarCap" + s, "Dark", cylinder(0.095, 0.095, 0.03, 16), (sx * 0.740, 0, 1.97), rot, group="Head")

    # wajah di bagian atas cup (di atas seam): mata besar, alis menukik, senyum
    for s, sx in LR:
        add("Eye" + s, "White", ellipsoid(0.15, 0.07, 0.17), (sx * 0.22, 0.550, 1.55), group="Head")
        add("Pupil" + s, "Dark", ellipsoid(0.08, 0.045, 0.105), (sx * 0.21, 0.600, 1.54), group="Head")
        add("Glint" + s, "White", ellipsoid(0.026, 0.02, 0.032, 8, 5), (sx * 0.18, 0.640, 1.59), group="Head")
        add("Brow" + s, "Dark", box(0.25, 0.06, 0.065), (sx * 0.22, 0.585, 1.76), (0, -sx * 0.40, 0), group="Head")
    add("SmileC", "Dark", box(0.11, 0.03, 0.025), (0, 0.610, 1.30), group="Head")
    for s, sx in LR:
        add("Smile" + s, "Dark", box(0.08, 0.03, 0.025), (sx * 0.085, 0.603, 1.325), (0, -sx * 0.55, 0), group="Head")

    # ---------------- kaki kecil seperti robot Android (pivot di dasar cup)
    for s, sx in LR:
        g = "Leg" + s
        x = sx * 0.24
        add("Thigh" + s, "Copper", cylinder(0.12, 0.12, 0.26, 14), (x, 0, 0.21), group=g)
        add("Boot" + s, "TeamColor", ellipsoid(0.17, 0.25, 0.11, 14, 8), (x, 0.05, 0.10), group=g)
        add("Sole" + s, "Dark", ellipsoid(0.18, 0.27, 0.04, 14, 6), (x, 0.05, 0.04), group=g)
        add("BootGlow" + s, "Glow", box(0.13, 0.03, 0.03), (x, 0.295, 0.09), group=g)

    # ---------------- lengan kapsul di sisi badan, bahu kotak (pivot di bahu)
    for s, sx in LR:
        g = "Arm" + s
        x = sx * 0.74
        add("ShoulderPad" + s, "TeamColor", box(0.22, 0.24, 0.22), (sx * 0.70, 0, 1.15), group=g)
        add("ArmTop" + s, "Copper", ellipsoid(0.11, 0.11, 0.09, 12, 6), (x, 0, 1.09), group=g)
        add("UpperArm" + s, "Copper", cylinder(0.11, 0.11, 0.36, 14), (x, 0, 0.91), group=g)
        add("Cuff" + s, "Dark", cylinder(0.125, 0.125, 0.05, 14), (x, 0, 0.76), group=g)
        add("Fist" + s, "TeamColor", ellipsoid(0.15, 0.15, 0.14, 14, 8), (x, 0, 0.66), group=g)
        add("FistGlow" + s, "Glow", box(0.03, 0.12, 0.035), (sx * 0.89, 0, 0.65), group=g)


# ---------------------------------------------------------------- GLB
def conv(v):
    """z-up (depan +Y) -> glTF y-up (depan -Z); rotasi murni, winding tetap."""
    return (v[0], v[2], -v[1])


def _lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def build_glb():
    g = {
        "asset": {"version": "2.0", "generator": "make_buddy_glb.py"},
        "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [], "meshes": [], "materials": [], "accessors": [], "bufferViews": [], "buffers": [],
    }
    midx = {}
    for name, (rgb, rough, metal) in MATS.items():
        midx[name] = len(g["materials"])
        mat = {
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": [_lin(rgb[0]), _lin(rgb[1]), _lin(rgb[2]), 1.0],
                "metallicFactor": metal, "roughnessFactor": rough,
            },
        }
        if name in EMISSIVE:
            mat["emissiveFactor"] = [_lin(rgb[0]), _lin(rgb[1]), _lin(rgb[2])]
        g["materials"].append(mat)

    blob = bytearray()

    def view(data, target):
        while len(blob) % 4:
            blob.append(0)
        off = len(blob)
        blob.extend(data)
        g["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": len(data), "target": target})
        return len(g["bufferViews"]) - 1

    nodes = g["nodes"]
    nodes.append({"name": "Buddy", "children": []})
    gidx = {}
    for gname, piv in PIVOTS.items():
        nodes.append({"name": gname, "translation": list(conv(piv)), "children": []})
        gidx[gname] = len(nodes) - 1
        nodes[0]["children"].append(gidx[gname])

    for (group, name, mat, mesh, _piv) in PARTS:
        pos = [conv(p) for p in mesh.p]
        nrm = [conv(n) for n in mesh.n]
        vp = view(struct.pack("<%df" % (len(pos) * 3), *[c for p in pos for c in p]), 34962)
        vn = view(struct.pack("<%df" % (len(nrm) * 3), *[c for n in nrm for c in n]), 34962)
        vi = view(struct.pack("<%dH" % len(mesh.i), *mesh.i), 34963)
        mn = [min(p[j] for p in pos) for j in range(3)]
        mx = [max(p[j] for p in pos) for j in range(3)]
        a = len(g["accessors"])
        g["accessors"] += [
            {"bufferView": vp, "componentType": 5126, "count": len(pos), "type": "VEC3", "min": mn, "max": mx},
            {"bufferView": vn, "componentType": 5126, "count": len(nrm), "type": "VEC3"},
            {"bufferView": vi, "componentType": 5123, "count": len(mesh.i), "type": "SCALAR"},
        ]
        g["meshes"].append({"name": name, "primitives": [{
            "attributes": {"POSITION": a, "NORMAL": a + 1}, "indices": a + 2, "material": midx[mat]}]})
        nodes.append({"name": name, "mesh": len(g["meshes"]) - 1})
        parent = nodes[gidx[group]] if group else nodes[0]
        parent["children"].append(len(nodes) - 1)

    while len(blob) % 4:
        blob.append(0)
    g["buffers"].append({"byteLength": len(blob)})
    js = json.dumps(g, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    total = 12 + 8 + len(js) + 8 + len(blob)
    return (struct.pack("<III", 0x46546C67, 2, total)
            + struct.pack("<II", len(js), 0x4E4F534A) + js
            + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


def verify(path):
    data = open(path, "rb").read()
    magic, ver, total = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67 and ver == 2 and total == len(data), "header GLB salah"
    jl, _ = struct.unpack_from("<II", data, 12)
    g = json.loads(data[20:20 + jl])
    off = 20 + jl
    bl, _ = struct.unpack_from("<II", data, off)
    blob = data[off + 8:off + 8 + bl]
    names = [n["name"] for n in g["nodes"]]
    for need in ("Head", "ArmL", "ArmR", "LegL", "LegR"):
        assert need in names, "node hilang: " + need
    assert len(set(names)) == len(names), "nama node tidak unik"
    tris = 0
    lo, hi = [1e9] * 3, [-1e9] * 3
    for acc in g["accessors"]:
        bv = g["bufferViews"][acc["bufferView"]]
        if acc["type"] == "VEC3":
            vals = struct.unpack_from("<%df" % (acc["count"] * 3), blob, bv["byteOffset"])
            assert all(math.isfinite(v) for v in vals), "NaN/inf"
            if "min" in acc:
                for j in range(3):
                    lo[j] = min(lo[j], acc["min"][j])
                    hi[j] = max(hi[j], acc["max"][j])
            nverts = acc["count"]
        else:
            idx = struct.unpack_from("<%dH" % acc["count"], blob, bv["byteOffset"])
            assert max(idx) < nverts, "indeks di luar jangkauan"
            assert acc["count"] % 3 == 0
            tris += acc["count"] // 3
    mats = {m["name"] for m in g["materials"]}
    return {"bytes": len(data), "meshes": len(g["meshes"]), "triangles": tris, "materials": sorted(mats),
            "bounds_min": [round(v, 3) for v in lo], "bounds_max": [round(v, 3) for v in hi]}


# ---------------------------------------------------------------- preview
def write_png(path, w, h, rows):
    raw = b"".join(b"\x00" + bytes(r) for r in rows)

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
    open(path, "wb").write(png)


def render(path, views=((0.0, None), (0.75, None), (1.5708, None)), W=340, H=520, scale=160.0, elev=0.25):
    bg = (222, 232, 242)
    L = norm((-0.45, 0.55, 0.75))
    V = (0.0, math.cos(elev), math.sin(elev))
    hv = norm((L[0] + V[0], L[1] + V[1], L[2] + V[2]))
    se, ce = math.sin(elev), math.cos(elev)
    frames = []
    for yaw, pal in views:
        cy, sy_ = math.cos(yaw), math.sin(yaw)
        col = bytearray(bytes(bg) * (W * H))
        zb = [-1e9] * (W * H)
        for (_g, _n, mat, mesh, piv) in PARTS:
            rgb, _r, metal = MATS[mat]
            if pal and mat in pal:
                rgb = pal[mat]
            tv = []
            for p, n in zip(mesh.p, mesh.n):
                x, y, z = p[0] + piv[0], p[1] + piv[1], p[2] + piv[2]
                xr, yr = x * cy - y * sy_, x * sy_ + y * cy
                nx, ny = n[0] * cy - n[1] * sy_, n[0] * sy_ + n[1] * cy
                sx = W / 2 + xr * scale
                sy = H - 30 - (-yr * se + z * ce) * scale
                tv.append((sx, sy, yr * ce + z * se, (nx, ny, n[2])))
            for t in range(0, len(mesh.i), 3):
                v0, v1, v2 = (tv[mesh.i[t]], tv[mesh.i[t + 1]], tv[mesh.i[t + 2]])
                x0, y0, x1, y1, x2, y2 = v0[0], v0[1], v1[0], v1[1], v2[0], v2[1]
                area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
                if abs(area) < 1e-9:
                    continue
                for py in range(max(0, int(min(y0, y1, y2))), min(H - 1, int(max(y0, y1, y2)) + 1) + 1):
                    fy = py + 0.5
                    for px in range(max(0, int(min(x0, x1, x2))), min(W - 1, int(max(x0, x1, x2)) + 1) + 1):
                        fx = px + 0.5
                        w0 = ((x1 - fx) * (y2 - fy) - (x2 - fx) * (y1 - fy)) / area
                        w1 = ((x2 - fx) * (y0 - fy) - (x0 - fx) * (y2 - fy)) / area
                        w2 = 1.0 - w0 - w1
                        if w0 < -1e-6 or w1 < -1e-6 or w2 < -1e-6:
                            continue
                        z = w0 * v0[2] + w1 * v1[2] + w2 * v2[2]
                        idx = py * W + px
                        if z <= zb[idx]:
                            continue
                        zb[idx] = z
                        n = norm((w0 * v0[3][0] + w1 * v1[3][0] + w2 * v2[3][0],
                                  w0 * v0[3][1] + w1 * v1[3][1] + w2 * v2[3][1],
                                  w0 * v0[3][2] + w1 * v1[3][2] + w2 * v2[3][2]))
                        if mat in EMISSIVE:
                            sh, sp = 1.0, 0.0
                        else:
                            sh = 0.40 + 0.60 * max(0.0, dot(n, L))
                            sp = (max(0.0, dot(n, hv)) ** 22) * (0.15 + metal * 0.9)
                        o = idx * 3
                        for j in range(3):
                            col[o + j] = min(255, int((rgb[j] * sh + sp) * 255))
        frames.append(col)
    rows = []
    for y in range(H):
        rows.append(b"".join(bytes(f[y * W * 3:(y + 1) * W * 3]) for f in frames))
    write_png(path, W * len(frames), H, rows)



def render_portrait_png(path, pal, W=320, H=400, yaw=0.22, elev=0.14):
    """Render 1 karakter 3D RGBA transparan dengan 2x supersampling, rim light, & podium neon."""
    from PIL import Image, ImageDraw, ImageFilter
    SW, SH = W * 2, H * 2
    scale = 235.0
    L = norm((-0.42, 0.62, 0.72))
    L_rim = norm((0.68, -0.35, 0.52))
    V = (0.0, math.cos(elev), math.sin(elev))
    hv = norm((L[0] + V[0], L[1] + V[1], L[2] + V[2]))
    se, ce = math.sin(elev), math.cos(elev)
    cy, sy_ = math.cos(yaw), math.sin(yaw)

    rgba = bytearray(SW * SH * 4)
    zb = [-1e9] * (SW * SH)

    for (_g, _n, mat, mesh, piv) in PARTS:
        rgb, rough, metal = MATS[mat]
        if pal and mat in pal:
            rgb = pal[mat]
        glow_col = pal.get("Glow", MATS["Glow"][0]) if pal else MATS["Glow"][0]
        tv = []
        for p, n in zip(mesh.p, mesh.n):
            x, y, z = p[0] + piv[0], p[1] + piv[1], p[2] + piv[2]
            xr, yr = x * cy - y * sy_, x * sy_ + y * cy
            nx, ny = n[0] * cy - n[1] * sy_, n[0] * sy_ + n[1] * cy
            sx = SW * 0.5 + xr * scale
            sy = SH - 108.0 - (-yr * se + z * ce) * scale
            tv.append((sx, sy, yr * ce + z * se, (nx, ny, n[2])))
        for t in range(0, len(mesh.i), 3):
            v0, v1, v2 = tv[mesh.i[t]], tv[mesh.i[t + 1]], tv[mesh.i[t + 2]]
            x0, y0, x1, y1, x2, y2 = v0[0], v0[1], v1[0], v1[1], v2[0], v2[1]
            area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
            if abs(area) < 1e-9:
                continue
            min_y = max(0, int(min(y0, y1, y2)))
            max_y = min(SH - 1, int(max(y0, y1, y2)) + 1)
            min_x = max(0, int(min(x0, x1, x2)))
            max_x = min(SW - 1, int(max(x0, x1, x2)) + 1)
            for py in range(min_y, max_y + 1):
                fy = py + 0.5
                for px in range(min_x, max_x + 1):
                    fx = px + 0.5
                    w0 = ((x1 - fx) * (y2 - fy) - (x2 - fx) * (y1 - fy)) / area
                    w1 = ((x2 - fx) * (y0 - fy) - (x0 - fx) * (y2 - fy)) / area
                    w2 = 1.0 - w0 - w1
                    if w0 < -1e-6 or w1 < -1e-6 or w2 < -1e-6:
                        continue
                    z = w0 * v0[2] + w1 * v1[2] + w2 * v2[2]
                    idx = py * SW + px
                    if z <= zb[idx]:
                        continue
                    zb[idx] = z
                    n = norm((w0 * v0[3][0] + w1 * v1[3][0] + w2 * v2[3][0],
                              w0 * v0[3][1] + w1 * v1[3][1] + w2 * v2[3][1],
                              w0 * v0[3][2] + w1 * v1[3][2] + w2 * v2[3][2]))
                    o = idx * 4
                    if mat in EMISSIVE:
                        for j in range(3):
                            rgba[o + j] = min(255, int(rgb[j] * 255))
                    else:
                        ndotl = max(0.0, dot(n, L))
                        sh = 0.42 + 0.62 * ndotl
                        sp = (max(0.0, dot(n, hv)) ** 26) * (0.18 + metal * 0.85)
                        rim = (1.0 - max(0.0, dot(n, V))) ** 2.6 * max(0.0, dot(n, L_rim) + 0.35) * 0.42
                        for j in range(3):
                            val = rgb[j] * sh + sp + glow_col[j] * rim
                            rgba[o + j] = min(255, max(0, int(val * 255)))
                    rgba[o + 3] = 255

    char_img = Image.frombytes("RGBA", (SW, SH), bytes(rgba))

    # Podium neon futuristik di bawah kaki karakter
    base = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    gc = pal.get("Glow", (0.24, 0.65, 1.0)) if pal else (0.24, 0.65, 1.0)
    mc = pal.get("TeamColor", (0.09, 0.20, 0.50)) if pal else (0.09, 0.20, 0.50)
    g255 = (int(gc[0] * 255), int(gc[1] * 255), int(gc[2] * 255))
    m255 = (int(mc[0] * 255), int(mc[1] * 255), int(mc[2] * 255))

    glow_layer = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer)
    cx, cy_p = SW // 2, SH - 94
    gd.ellipse([cx - 210, cy_p - 58, cx + 210, cy_p + 58], fill=(g255[0], g255[1], g255[2], 120))
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(radius=20))
    base.alpha_composite(glow_layer)

    pd = ImageDraw.Draw(base)
    # Bayangan & alas podium
    pd.ellipse([cx - 196, cy_p - 48, cx + 196, cy_p + 54], fill=(8, 14, 28, 220), outline=(g255[0], g255[1], g255[2], 230), width=6)
    pd.ellipse([cx - 160, cy_p - 36, cx + 160, cy_p + 38], fill=(m255[0], m255[1], m255[2], 150), outline=(255, 255, 255, 180), width=4)
    pd.ellipse([cx - 110, cy_p - 22, cx + 110, cy_p + 22], fill=(0, 0, 0, 120))

    base.alpha_composite(char_img)
    out_img = base.resize((W, H), Image.Resampling.LANCZOS)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out_img.save(path, "PNG")


def main():
    build_model()
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    open(OUT_GLB, "wb").write(build_glb())
    print("Ditulis:", OUT_GLB)
    print(verify(OUT_GLB))
    if "--teams" in sys.argv:
        pals = [  # TeamColor, Plate, Glow
            {"TeamColor": (0.14, 0.54, 1.0), "Plate": (0.08, 0.30, 0.64), "Glow": (0.25, 0.95, 1.0)},
            {"TeamColor": (0.95, 0.20, 0.20), "Plate": (0.58, 0.10, 0.12), "Glow": (1.0, 0.5, 0.2)},
            {"TeamColor": (1.0, 0.82, 0.12), "Plate": (0.68, 0.50, 0.04), "Glow": (1.0, 0.95, 0.4)},
            {"TeamColor": (0.20, 0.80, 0.30), "Plate": (0.10, 0.45, 0.16), "Glow": (0.5, 1.0, 0.5)},
        ]
        out = sys.argv[sys.argv.index("--teams") + 1]
        render(out, views=[(0.5, p) for p in pals])
        print("Preview tim:", out)
    if "--portraits" in sys.argv:
        out_dir = os.path.normpath(os.path.join(HERE, "..", "assets", "portraits"))
        pals = [
            {"TeamColor": (0.09, 0.20, 0.50), "Plate": (0.04, 0.10, 0.28), "Glow": (0.24, 0.65, 1.0)},
            {"TeamColor": (0.92, 0.18, 0.20), "Plate": (0.55, 0.08, 0.10), "Glow": (1.0, 0.52, 0.22)},
            {"TeamColor": (0.98, 0.78, 0.10), "Plate": (0.64, 0.46, 0.04), "Glow": (1.0, 0.94, 0.40)},
            {"TeamColor": (0.16, 0.74, 0.30), "Plate": (0.08, 0.40, 0.14), "Glow": (0.45, 1.0, 0.52)},
        ]
        for idx, p in enumerate(pals):
            p_path = os.path.join(out_dir, f"buddy_{idx}.png")
            render_portrait_png(p_path, p, W=320, H=400, yaw=0.22, elev=0.14)
            print("Portrait:", p_path, os.path.getsize(p_path), "bytes")
    if "--preview" in sys.argv:
        render(sys.argv[sys.argv.index("--preview") + 1])
        print("Preview:", sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
