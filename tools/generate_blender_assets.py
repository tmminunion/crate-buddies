"""
Procedural Low-Poly 3D Asset Generator for Crate Buddies 3D (Godot 4).
Run in Blender 4.x / 5.x headless mode:
    blender --background --python tools/generate_blender_assets.py

Outputs GLB files into assets/models/:
    - buddy.glb      (Team Buddies style blocky character)
    - crate.glb      (Wooden supply crate with trim bands)
    - mini_tank.glb  (Low-poly mini tank with turret & cannon)
    - bazooka.glb    (Shoulder-mounted retro rocket launcher)
"""

import os
import math
import bpy


OUT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets", "models"))
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, roughness=0.55, metallic=0.05):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=True,
    )
    print(f"Exported: {path}")


def build_buddy():
    clear_scene()
    m_body = make_mat("BuddyBody", (0.15, 0.55, 1.0, 1.0), 0.45)
    m_dark = make_mat("BuddyDark", (0.12, 0.14, 0.18, 1.0), 0.7)
    m_belt = make_mat("BuddyBelt", (0.95, 0.85, 0.2, 1.0), 0.4)
    m_eye = make_mat("BuddyEye", (0.96, 0.96, 0.98, 1.0), 0.2)

    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.5, depth=1.1, location=(0, 0, 0.78))
    assign_mat(bpy.context.active_object, m_body)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.48, location=(0, 0, 1.38))
    assign_mat(bpy.context.active_object, m_body)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -0.42, 1.38))
    visor = bpy.context.active_object
    visor.scale = (0.31, 0.09, 0.12)
    assign_mat(visor, m_dark)

    for ex in (-0.15, 0.15):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.06, location=(ex, -0.51, 1.39))
        assign_mat(bpy.context.active_object, m_eye)

    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.53, depth=0.16, location=(0, 0, 0.68))
    assign_mat(bpy.context.active_object, m_belt)

    for fx in (-0.22, 0.22):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fx, -0.05, 0.12))
        foot = bpy.context.active_object
        foot.scale = (0.14, 0.21, 0.11)
        assign_mat(foot, m_dark)

    export_glb("buddy.glb")


def build_crate():
    clear_scene()
    m_wood = make_mat("CrateWood", (0.96, 0.76, 0.14, 1.0), 0.55)
    m_band = make_mat("CrateBand", (0.45, 0.25, 0.08, 1.0), 0.8)

    bpy.ops.mesh.primitive_cube_add(size=1.1, location=(0, 0, 0.55))
    assign_mat(bpy.context.active_object, m_wood)

    for rot_z in (0.0, math.pi * 0.5):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.55), rotation=(0, 0, rot_z))
        band = bpy.context.active_object
        band.scale = (0.57, 0.57, 0.11)
        assign_mat(band, m_band)

    export_glb("crate.glb")


def build_mini_tank():
    clear_scene()
    m_hull = make_mat("TankHull", (0.12, 0.42, 0.82, 1.0), 0.4, 0.35)
    m_tread = make_mat("TankTread", (0.14, 0.15, 0.18, 1.0), 0.85, 0.1)
    m_gold = make_mat("TankGold", (0.98, 0.8, 0.18, 1.0), 0.35, 0.55)

    for tx in (-0.88, 0.88):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(tx, 0, 0.28))
        tr = bpy.context.active_object
        tr.scale = (0.21, 1.12, 0.27)
        assign_mat(tr, m_tread)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.56))
    hull = bpy.context.active_object
    hull.scale = (0.78, 1.02, 0.34)
    assign_mat(hull, m_hull)

    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.68, depth=0.55, location=(0, 0.05, 1.15))
    assign_mat(bpy.context.active_object, m_hull)

    bpy.ops.mesh.primitive_cylinder_add(
        vertices=10,
        radius=0.16,
        depth=1.65,
        location=(0, -1.1, 1.18),
        rotation=(math.pi * 0.5, 0, 0),
    )
    assign_mat(bpy.context.active_object, m_tread)

    bpy.ops.mesh.primitive_cylinder_add(
        vertices=10,
        radius=0.20,
        depth=0.22,
        location=(0, -1.9, 1.18),
        rotation=(math.pi * 0.5, 0, 0),
    )
    assign_mat(bpy.context.active_object, m_gold)

    export_glb("mini_tank.glb")


def build_bazooka():
    clear_scene()
    m_red = make_mat("BazookaRed", (0.92, 0.18, 0.15, 1.0), 0.4, 0.2)
    m_metal = make_mat("BazookaMetal", (0.2, 0.22, 0.26, 1.0), 0.45, 0.6)

    bpy.ops.mesh.primitive_cylinder_add(
        vertices=10,
        radius=0.14,
        depth=1.25,
        location=(0, 0, 0),
        rotation=(math.pi * 0.5, 0, 0),
    )
    assign_mat(bpy.context.active_object, m_red)

    for y in (-0.62, 0.62):
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=10,
            radius=0.17,
            depth=0.14,
            location=(0, y, 0),
            rotation=(math.pi * 0.5, 0, 0),
        )
        assign_mat(bpy.context.active_object, m_metal)

    export_glb("bazooka.glb")


if __name__ == "__main__":
    build_buddy()
    build_crate()
    build_mini_tank()
    build_bazooka()
    print("All Crate Buddies 3D GLB assets generated.")
