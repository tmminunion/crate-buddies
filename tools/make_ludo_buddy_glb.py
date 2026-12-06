#!/usr/bin/env python3
"""
Generator karakter utama "Ludo Buddy" -> assets/models/ludo_buddy.glb  (berdampingan dengan buddy.glb / Cup Tip Buddy)
Python murni (tanpa Blender/numpy): memakai mesin make_buddy_glb.py (mesh, penulis GLB, renderer pratinjau).

    python3 tools/make_ludo_buddy_glb.py                       # tulis assets/models/ludo_buddy.glb
    python3 tools/make_ludo_buddy_glb.py --teams out.png       # + pratinjau 4 tim (biru, merah, kuning, hijau)

Desain mengikuti ilustrasi splash "3D LUDO": bocah chibi berhelm bulat besar warna tim, headphone/penutup telinga
berlogam, wajah krem dengan mata besar & alis menukik marah-imut, seringai bergigi, zirah dada warna tim, sarung
tangan kepalan besar dan sepatu bot tebal.

Kontrak SAMA dengan buddy.glb / Unit.gd (drop-in):
  * Node sendi: Head, ArmL, ArmR, LegL, LegR (rotation.x diputar Unit.gd)
  * Material "TeamColor" (warna tim), "Plate" (varian gelap), "Glow" (emisif) ditimpa per tim
  * Depan model = -Z di Godot, origin di tanah, tinggi ±2.3 (setara buddy.glb)
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_buddy_glb as mb  # noqa: E402

OUT_GLB = os.path.normpath(os.path.join(HERE, "..", "assets", "models", "ludo_buddy.glb"))

# nama: (rgb sRGB, roughness, metallic)
MATS = {
    "TeamColor": ((0.14, 0.40, 0.92), 0.38, 0.05),
    "Plate": ((0.08, 0.24, 0.62), 0.46, 0.05),
    "Glow": ((0.30, 0.85, 1.00), 0.36, 0.00),
    "Skin": ((0.99, 0.80, 0.66), 0.55, 0.00),
    "SkinShade": ((0.93, 0.66, 0.52), 0.60, 0.00),
    "White": ((0.97, 0.97, 0.99), 0.30, 0.00),
    "Dark": ((0.10, 0.11, 0.16), 0.60, 0.00),
    "Metal": ((0.72, 0.75, 0.80), 0.30, 0.75),
    "Gray": ((0.56, 0.60, 0.68), 0.45, 0.30),
}
PIVOTS = {
    "Head": (0.0, 0.0, 1.08),
    "LegL": (-0.22, 0.0, 0.36),
    "LegR": (0.22, 0.0, 0.36),
    "ArmL": (-0.66, 0.0, 1.00),
    "ArmR": (0.66, 0.0, 1.00),
}


def build_model():
    mb.PARTS.clear()
    add, ell, cyl, box = mb.add, mb.ellipsoid, mb.cylinder, mb.box
    LR = (("L", -1), ("R", 1))
    side = (0, math.pi / 2, 0)   # silinder menghadap sumbu X

    # ---------------- badan (kecil, zirah warna tim)
    add("Torso", "TeamColor", ell(0.50, 0.40, 0.46, 18, 10), (0, 0, 0.78))
    add("ChestPlate", "Plate", ell(0.34, 0.14, 0.26, 16, 8), (0, 0.30, 0.86))
    add("ChestGlow", "Glow", box(0.22, 0.03, 0.07), (0, 0.425, 0.92))
    add("ChestLogo", "White", box(0.10, 0.03, 0.10), (0, 0.43, 0.76))
    add("Belt", "Dark", cyl(0.47, 0.39, 0.10, 20), (0, 0, 0.52))
    add("Buckle", "Metal", box(0.15, 0.04, 0.11), (0, 0.395, 0.52))
    add("Pelvis", "Plate", ell(0.38, 0.32, 0.20, 16, 8), (0, 0, 0.44))
    add("Collar", "Gray", cyl(0.30, 0.27, 0.14, 18), (0, 0, 1.06))

    # ---------------- kepala besar: helm bulat warna tim + wajah (grup Head)
    add("Helmet", "TeamColor", ell(0.82, 0.76, 0.74, 24, 14), (0, 0, 1.64), group="Head")
    add("HelmetTopRim", "Metal", cyl(0.20, 0.20, 0.07, 18), (0, 0, 2.37), group="Head")          # kenop atas helm
    add("HelmetStripe", "White", box(0.14, 0.66, 0.05), (0, 0.05, 2.30), group="Head")           # garis tengah helm
    add("VisorFrame", "Plate", ell(0.66, 0.44, 0.54, 22, 12), (0, 0.33, 1.50), group="Head")     # bingkai wajah gelap
    add("Face", "Skin", ell(0.58, 0.41, 0.46, 22, 12), (0, 0.40, 1.50), group="Head")
    add("Brim", "Metal", box(0.80, 0.08, 0.07), (0, 0.69, 1.99), (0.10, 0, 0), group="Head")   # lis logam di atas alis
    for s, sx in LR:
        add("EarCup" + s, "TeamColor", cyl(0.31, 0.31, 0.22, 22), (sx * 0.78, 0, 1.62), side, group="Head")
        add("EarRing" + s, "Metal", cyl(0.23, 0.23, 0.07, 20), (sx * 0.90, 0, 1.62), side, group="Head")
        add("EarGlow" + s, "Glow", cyl(0.12, 0.12, 0.05, 16), (sx * 0.945, 0, 1.62), side, group="Head")
        add("Cheek" + s, "SkinShade", ell(0.10, 0.04, 0.06, 10, 6), (sx * 0.34, 0.76, 1.30), group="Head")
        # mata besar + pupil + kilau
        add("Eye" + s, "White", ell(0.17, 0.08, 0.20), (sx * 0.23, 0.77, 1.56), group="Head")
        add("Pupil" + s, "Dark", ell(0.10, 0.06, 0.14), (sx * 0.22, 0.83, 1.55), group="Head")
        add("Glint" + s, "White", ell(0.032, 0.025, 0.04, 8, 5), (sx * 0.19, 0.88, 1.61), group="Head")
        # alis menukik ke tengah: marah tapi imut
        add("Brow" + s, "Dark", box(0.30, 0.07, 0.08), (sx * 0.25, 0.80, 1.82), (0, -sx * 0.46, 0), group="Head")
    add("Nose", "SkinShade", ell(0.05, 0.05, 0.04, 8, 5), (0, 0.80, 1.38), group="Head")
    add("MouthOpen", "Dark", ell(0.19, 0.05, 0.095), (0, 0.78, 1.22), group="Head")
    add("Teeth", "White", box(0.22, 0.03, 0.045), (0, 0.815, 1.265), group="Head")

    # ---------------- lengan: bahu bulat, lengan, manset logam, kepalan besar
    for s, sx in LR:
        g = "Arm" + s
        x = sx * 0.66
        add("Shoulder" + s, "TeamColor", ell(0.20, 0.20, 0.17, 14, 8), (x, 0, 1.04), group=g)
        add("UpperArm" + s, "TeamColor", cyl(0.12, 0.12, 0.34, 14), (x, 0, 0.84), group=g)
        add("Cuff" + s, "Metal", cyl(0.145, 0.145, 0.07, 14), (x, 0, 0.66), group=g)
        add("Fist" + s, "White", ell(0.19, 0.19, 0.17, 16, 9), (x, 0.02, 0.52), group=g)
        add("FistBand" + s, "Glow", box(0.05, 0.20, 0.035), (sx * 0.84, 0.02, 0.50), group=g)

    # ---------------- kaki pendek + sepatu bot tebal
    for s, sx in LR:
        g = "Leg" + s
        x = sx * 0.22
        add("Thigh" + s, "Plate", cyl(0.13, 0.13, 0.20, 14), (x, 0, 0.27), group=g)
        add("Boot" + s, "TeamColor", ell(0.21, 0.30, 0.15, 16, 9), (x, 0.06, 0.14), group=g)
        add("ToeCap" + s, "White", ell(0.19, 0.14, 0.10, 12, 7), (x, 0.24, 0.12), group=g)
        add("Sole" + s, "Dark", ell(0.22, 0.32, 0.045, 16, 6), (x, 0.06, 0.045), group=g)
        add("BootGlow" + s, "Glow", box(0.14, 0.03, 0.03), (x, 0.355, 0.20), group=g)


def main():
    # pasang konfigurasi model ini ke mesin make_buddy_glb
    mb.MATS.clear()
    mb.MATS.update(MATS)
    mb.PIVOTS.clear()
    mb.PIVOTS.update(PIVOTS)
    build_model()
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    data = mb.build_glb()
    open(OUT_GLB, "wb").write(data)
    print("Ditulis:", OUT_GLB, "%.1f KB" % (len(data) / 1024.0))
    print(mb.verify(OUT_GLB))
    if "--teams" in sys.argv:
        pals = [
            {"TeamColor": (0.14, 0.40, 0.92), "Plate": (0.08, 0.24, 0.62), "Glow": (0.30, 0.85, 1.0)},
            {"TeamColor": (0.92, 0.16, 0.18), "Plate": (0.58, 0.08, 0.10), "Glow": (1.0, 0.52, 0.22)},
            {"TeamColor": (1.00, 0.78, 0.10), "Plate": (0.70, 0.50, 0.04), "Glow": (1.0, 0.94, 0.40)},
            {"TeamColor": (0.18, 0.76, 0.28), "Plate": (0.09, 0.42, 0.15), "Glow": (0.45, 1.0, 0.52)},
        ]
        out = sys.argv[sys.argv.index("--teams") + 1]
        mb.render(out, views=[(0.5, p) for p in pals])
        print("Pratinjau tim:", out)


if __name__ == "__main__":
    main()
