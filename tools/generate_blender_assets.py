"""
Procedural low-poly 3D asset generator for Crate Buddies 3D (Godot 4).

Run (Blender 4.x / 5.x, atau modul `bpy` dari pip):
    blender --background --python tools/generate_blender_assets.py
    python3 tools/generate_blender_assets.py          # dengan `pip install bpy`

Output GLB ke assets/models/:
    buddy.glb      karakter blocky; sendi terpisah: Head, ArmL, ArmR, LegL, LegR
    bazooka.glb    peluncur roket bahu
    mini_tank.glb  tank mini; Turret (berisi Barrel) bisa diputar terpisah
    crate.glb      peti kayu dengan rangka dan palang silang

Konvensi (penting untuk Godot):
  * DEPAN model = +Y di Blender  ->  -Z di Godot (arah maju unit di game ini).
  * Material "TeamColor" dipakai di bagian yang diwarnai tim (biru/merah):
    di Godot cukup material_override / surface override pada mesh ber-material itu.
  * Origin model = di tanah, tepat di tengah (kaki / alas).
"""

import math
import os
import sys

import bpy

OUT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets", "models"))

# ---------------------------------------------------------------- palet
C_TEAM = (0.15, 0.55, 1.0, 1.0)      # biru; di game ditimpa merah untuk tim lawan
C_DARK = (0.13, 0.15, 0.19, 1.0)
C_METAL = (0.42, 0.45, 0.50, 1.0)
C_WHITE = (0.96, 0.96, 0.98, 1.0)
C_GOLD = (0.98, 0.78, 0.16, 1.0)
C_WOOD = (0.86, 0.60, 0.26, 1.0)
C_WOOD_D = (0.55, 0.34, 0.14, 1.0)
C_RED = (0.88, 0.20, 0.16, 1.0)

_mats = {}


def _lin(c):
    """sRGB -> linear. Palet di atas ditulis dalam sRGB (sama seperti Color(...) di Godot);
    Blender/glTF menyimpan warna linear, jadi harus dikonversi agar tampilan sama dengan game."""
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgba, rough=0.6, metal=0.0):
    if name in _mats and _mats[name].name in bpy.data.materials:
        return _mats[name]
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    rgba = (_lin(rgba[0]), _lin(rgba[1]), _lin(rgba[2]), rgba[3])
    b.inputs["Base Color"].default_value = rgba
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    m.diffuse_color = rgba
    _mats[name] = m
    return m


def reset():
    _mats.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------- primitif
def _finish(obj, material, name, bevel=0.0, segs=2):
    obj.name = name
    obj.data.name = name
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segs
        mod.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.clear()
    obj.data.materials.append(material)
    for p in obj.data.polygons:
        p.use_smooth = False
    obj.select_set(False)
    return obj


def box(name, size, loc, material, bevel=0.03, rot=(0, 0, 0), segs=2):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    return _finish(o, material, name, bevel, segs)


def cyl(name, radius, depth, loc, material, rot=(0, 0, 0), verts=12, bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    return _finish(bpy.context.active_object, material, name, bevel)


def sphere(name, radius, loc, material, scale=(1, 1, 1), seg=12, rings=8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=radius, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    return _finish(o, material, name)


def cone(name, radius, depth, loc, material, rot=(0, 0, 0), verts=10):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=0.0, depth=depth, location=loc, rotation=rot)
    return _finish(bpy.context.active_object, material, name)


def pivot(name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = "PLAIN_AXES"
    e.empty_display_size = 0.15
    e.location = loc
    bpy.context.collection.objects.link(e)
    if parent:
        e.parent = parent
        e.matrix_parent_inverse = parent.matrix_world.inverted()
    return e


def attach(objs, parent):
    """Jadikan objs anak parent tanpa menggeser posisi dunianya."""
    for o in objs:
        o.parent = parent
        o.matrix_parent_inverse = parent.matrix_world.inverted()


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    o.data.name = name
    o.select_set(False)
    return o


def export_glb(filename):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_cameras=False,
        export_lights=False,
    )
    print("Exported:", path, os.path.getsize(path), "bytes")


# ---------------------------------------------------------------- model
def build_buddy():
    reset()
    team, dark, white, gold = mat("TeamColor", C_TEAM, 0.45), mat("Dark", C_DARK, 0.7), mat("White", C_WHITE, 0.3), mat("Gold", C_GOLD, 0.35, 0.4)
    metal = mat("Metal", C_METAL, 0.45, 0.5)

    # torso + sabuk + emblem + ransel
    box("Torso", (0.78, 0.46, 0.70), (0, 0, 0.95), team, 0.06)
    box("Belt", (0.82, 0.50, 0.10), (0, 0, 0.66), gold, 0.02)
    box("Emblem", (0.30, 0.04, 0.20), (0, 0.235, 1.02), white, 0.01)
    box("Backpack", (0.50, 0.22, 0.52), (0, -0.34, 1.00), dark, 0.04)
    box("PackStripe", (0.52, 0.10, 0.08), (0, -0.34, 1.12), team, 0.01)

    # kaki (pivot di pinggul)
    for side, sx in (("L", -1), ("R", 1)):
        p = pivot("Leg" + side, (sx * 0.20, 0, 0.58))
        leg = box("LegMesh" + side, (0.27, 0.28, 0.50), (sx * 0.20, 0, 0.33), dark, 0.04)
        boot = box("Boot" + side, (0.31, 0.42, 0.17), (sx * 0.20, 0.05, 0.085), metal, 0.04)
        attach([leg, boot], p)

    # lengan (pivot di bahu)
    for side, sx in (("L", -1), ("R", 1)):
        p = pivot("Arm" + side, (sx * 0.53, 0, 1.20))
        arm = box("ArmMesh" + side, (0.21, 0.23, 0.50), (sx * 0.53, 0, 0.95), team, 0.04)
        glove = box("Glove" + side, (0.25, 0.27, 0.19), (sx * 0.53, 0, 0.60), dark, 0.04)
        attach([arm, glove], p)

    # kepala (pivot di leher)
    p = pivot("Head", (0, 0, 1.30))
    helm = box("Helmet", (0.64, 0.60, 0.58), (0, 0, 1.62), team, 0.13, segs=3)
    visor = box("Visor", (0.50, 0.08, 0.20), (0, 0.30, 1.60), dark, 0.02)
    eyes = [box("Eye" + s, (0.09, 0.02, 0.11), (sx * 0.12, 0.345, 1.60), white, 0.0) for s, sx in (("L", -1), ("R", 1))]
    ant = cyl("Antenna", 0.025, 0.28, (0.20, -0.05, 2.04), dark, verts=6)
    tip = sphere("AntennaTip", 0.06, (0.20, -0.05, 2.20), gold, seg=8, rings=6)
    attach([helm, visor, ant, tip] + eyes, p)

    export_glb("buddy.glb")


def build_bazooka():
    reset()
    body, metal, dark, red, gold = mat("TeamColor", C_RED, 0.4, 0.2), mat("Metal", C_METAL, 0.45, 0.6), mat("Dark", C_DARK, 0.7), mat("Red", C_RED, 0.4), mat("Gold", C_GOLD, 0.35, 0.4)
    R = (math.pi / 2, 0, 0)
    cyl("Tube", 0.13, 1.30, (0, 0, 0), mat("Olive", (0.34, 0.42, 0.26, 1.0), 0.55, 0.15), rot=R, verts=12)
    cyl("FrontFlare", 0.19, 0.16, (0, 0.67, 0), metal, rot=R, verts=12)
    cyl("RearFlare", 0.20, 0.18, (0, -0.68, 0), metal, rot=R, verts=12)
    cyl("Band1", 0.145, 0.07, (0, 0.28, 0), gold, rot=R, verts=12)
    cyl("Band2", 0.145, 0.07, (0, -0.28, 0), gold, rot=R, verts=12)
    box("Scope", (0.08, 0.34, 0.08), (0.0, 0.10, 0.18), dark, 0.015)
    box("Grip", (0.10, 0.12, 0.28), (0, 0.10, -0.22), dark, 0.025, rot=(math.radians(-12), 0, 0))
    box("ShoulderPad", (0.20, 0.30, 0.10), (0, -0.40, -0.16), dark, 0.03)
    cone("RocketTip", 0.10, 0.26, (0, 0.88, 0), red, rot=(-math.pi / 2, 0, 0))
    cyl("RocketBody", 0.095, 0.25, (0, 0.78, 0), metal, rot=R, verts=10)
    export_glb("bazooka.glb")


def build_mini_tank():
    reset()
    team, dark, metal, gold = mat("TeamColor", C_TEAM, 0.40, 0.30), mat("Dark", C_DARK, 0.85), mat("Metal", C_METAL, 0.45, 0.55), mat("Gold", C_GOLD, 0.35, 0.55)
    plate = mat("Plate", (0.10, 0.32, 0.64, 1.0), 0.45, 0.30)

    for side, sx in (("L", -1), ("R", 1)):
        box("Track" + side, (0.40, 2.05, 0.52), (sx * 0.98, 0, 0.30), dark, 0.06)
        for i, wy in enumerate((-0.75, -0.25, 0.25, 0.75)):
            cyl(f"Wheel{side}{i}", 0.20, 0.10, (sx * 1.20, wy, 0.28), metal, rot=(0, math.pi / 2, 0), verts=10)
        box("Fender" + side, (0.46, 2.0, 0.07), (sx * 0.98, 0, 0.58), plate, 0.02)

    box("Hull", (1.60, 1.95, 0.44), (0, 0, 0.66), team, 0.07, segs=3)
    box("DeckPlate", (1.30, 1.30, 0.10), (0, -0.05, 0.93), plate, 0.03)
    box("FrontPlate", (1.50, 0.16, 0.34), (0, 1.0, 0.64), plate, 0.04, rot=(math.radians(-18), 0, 0))
    box("Exhaust", (0.30, 0.14, 0.12), (0.5, -0.98, 0.78), dark, 0.02)

    tp = pivot("Turret", (0, -0.10, 1.00))
    tur = box("TurretMesh", (1.08, 1.10, 0.42), (0, -0.10, 1.19), team, 0.10, segs=3)
    hatch = cyl("Hatch", 0.20, 0.10, (-0.25, -0.30, 1.43), metal, verts=10)
    antenna = cyl("TankAntenna", 0.018, 0.55, (0.36, -0.45, 1.65), dark, verts=6)
    flag = box("Pennant", (0.01, 0.20, 0.12), (0.36, -0.55, 1.88), gold, 0.0)
    br = pivot("Barrel", (0, 0.40, 1.19), tp)
    barrel = cyl("BarrelMesh", 0.10, 1.40, (0, 1.10, 1.19), metal, rot=(math.pi / 2, 0, 0), verts=10)
    brake = cyl("MuzzleBrake", 0.16, 0.26, (0, 1.88, 1.19), gold, rot=(math.pi / 2, 0, 0), verts=10)
    attach([tur, hatch, antenna, flag], tp)
    attach([barrel, brake], br)

    export_glb("mini_tank.glb")


def build_crate(golden=False):
    reset()
    wood = mat("CrateWood", C_GOLD if golden else C_WOOD, 0.5, 0.45 if golden else 0.0)
    wood_d = mat("CrateFrame", (0.78, 0.55, 0.10, 1.0) if golden else C_WOOD_D, 0.7, 0.3 if golden else 0.0)
    metal = mat("Metal", C_METAL, 0.4, 0.6)

    s = 1.10
    h = s / 2
    box("Body", (s, s, s), (0, 0, h), wood, 0.03)
    # empat tiang sudut
    for ix, sx in enumerate((-1, 1)):
        for iy, sy in enumerate((-1, 1)):
            box(f"Post{ix}{iy}", (0.16, 0.16, s + 0.05), (sx * 0.48, sy * 0.48, h), wood_d, 0.025)
    # bingkai atas & bawah
    for z, tag in ((0.04, "Bot"), (s - 0.04, "Top")):
        for sx in (-1, 1):
            # sedikit lebih tipis dari tiang (0.56) & lebih pendek: tidak ada permukaan sebidang
            box(f"Frame{tag}X{sx}", (0.123, s - 0.01, 0.10), (sx * 0.4915, 0, z), wood_d, 0.02)
            box(f"Frame{tag}Y{sx}", (s - 0.01, 0.123, 0.08), (0, sx * 0.4915, z), wood_d, 0.02)
    # palang silang di tiap sisi
    braces = []
    d = 1.30
    for k in (45, -45):
        r = math.radians(k)
        e = 0.0 if k == 45 else 0.012          # lapisan kedua sedikit lebih tinggi: hindari z-fighting di titik silang
        for sy in (-1, 1):
            braces.append(box(f"BrY{sy}{k}", (0.10, 0.035, d), (0, sy * (0.565 + e), h), wood_d, 0.0, rot=(0, r, 0)))
        for sx in (-1, 1):
            braces.append(box(f"BrX{sx}{k}", (0.035, 0.10, d), (sx * (0.565 + e), 0, h), wood_d, 0.0, rot=(r, 0, 0)))
        braces.append(box(f"BrZ{k}", (0.10, d, 0.035), (0, 0, s + 0.005 + e), wood_d, 0.0, rot=(0, 0, r)))
    join(braces, "Braces")
    # paku logam di sudut atas
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl(f"Rivet{sx}{sy}", 0.04, 0.03, (sx * 0.48, sy * 0.48, s + 0.04), metal, verts=8)
    export_glb("crate_gold.glb" if golden else "crate.glb")


def main():
    build_buddy()
    build_bazooka()
    build_mini_tank()
    build_crate(False)
    build_crate(True)
    print("Semua aset GLB Crate Buddies 3D dibuat di", OUT_DIR)


if __name__ == "__main__":
    main()
