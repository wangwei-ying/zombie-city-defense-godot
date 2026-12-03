#!/usr/bin/env python3
"""
Blender 4.0+ headless generator exporting 21 realistic beveled PBR .glb models
for Godot 4 Forward+ (with clean material naming so Godot AssetLibrary binds
shared 512x512 triplanar PBR Normal/Roughness/Detail maps & zombie SSS).
All models face +Y in Blender => -Z (standard Godot forward) upon glTF import.
"""
import bpy
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "models")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.1, roughness=0.55, emission=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = (*emission, 1.0)
    return mat


def set_smooth(obj):
    if obj.type != 'MESH':
        return
    for p in obj.data.polygons:
        p.use_smooth = True


def add_bevel(obj, width=0.04, segments=2):
    mod = obj.modifiers.new(name="Bevel", type='BEVEL')
    mod.width = width
    mod.segments = segments
    mod.limit_method = 'ANGLE'
    mod.angle_limit = math.radians(32)


def create_box(name, loc, scale, rot=(0, 0, 0), mat=None, bevel=0.0, smooth=False):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        add_bevel(obj, bevel, 2)
    if smooth:
        set_smooth(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


def create_cyl(name, loc, r, depth, segs=16, rot=(0, 0, 0), mat=None, smooth=True, bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if bevel > 0:
        add_bevel(obj, bevel, 2)
    if smooth:
        set_smooth(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


def create_cone(name, loc, r1, r2, depth, segs=16, rot=(0, 0, 0), mat=None, smooth=True):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if smooth:
        set_smooth(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


def create_sphere(name, loc, r, scale=(1, 1, 1), segs=16, rings=10, mat=None, smooth=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if smooth:
        set_smooth(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


def create_torus(name, loc, major_r, minor_r, rot=(0, 0, 0), mat=None, major_s=24, minor_s=10):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r, minor_radius=minor_r,
        major_segments=major_s, minor_segments=minor_s,
        location=loc, rotation=rot
    )
    obj = bpy.context.active_object
    obj.name = name
    set_smooth(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


def join_and_export(filename):
    objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    bpy.ops.object.select_all(action='DESELECT')
    if objs:
        for o in objs:
            bpy.context.view_layer.objects.active = o
            for m in list(o.modifiers):
                try:
                    bpy.ops.object.modifier_apply(modifier=m.name)
                except Exception:
                    pass
        if len(objs) > 1:
            bpy.ops.object.select_all(action='DESELECT')
            for o in objs:
                o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            bpy.ops.object.join()

    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=False,
        export_apply=True,
        export_normals=True,
        export_materials='EXPORT',
    )
    verts = sum(len(o.data.vertices) for o in bpy.context.scene.objects if o.type == 'MESH')
    print(f"[GODOT GLB] {filename:26s} -> {verts:5d} verts")


# ==================== ZOMBIES (8 Archetypes + Gore Gib) ====================
def build_zombie_walker():
    clear_scene()
    skin = make_mat("Flesh_Walker", (0.34, 0.43, 0.31), 0.05, 0.65)
    coat = make_mat("Cloth_Coat", (0.15, 0.18, 0.21), 0.06, 0.85)
    pants = make_mat("Cloth_Pants", (0.10, 0.12, 0.15), 0.05, 0.88)
    boots = make_mat("Rubber_Boots", (0.06, 0.06, 0.05), 0.12, 0.68)
    blood = make_mat("Flesh_Blood", (0.36, 0.03, 0.04), 0.08, 0.22)
    eyes = make_mat("Emit_Eyes", (0.95, 1.0, 0.3), 0.0, 0.2, emission=(0.95, 1.0, 0.3), emission_strength=4.5)

    for side in (-1, 1):
        x = side * 0.14
        create_cyl(f"Thigh_{side}", (x, 0.03 * side, 0.62), 0.095, 0.42, 10, (math.radians(12 * side), 0, 0), pants)
        create_cyl(f"Shin_{side}", (x, -0.02 * side, 0.25), 0.075, 0.38, 10, (math.radians(-8 * side), 0, 0), pants)
        create_box(f"Boot_{side}", (x, 0.04, 0.06), (0.13, 0.24, 0.12), mat=boots, bevel=0.025, smooth=True)
    create_sphere("Pelvis", (0, 0, 0.84), 0.19, (1.15, 0.8, 0.85), 12, 8, pants)
    create_sphere("Torso", (0, 0.05, 1.16), 0.24, (1.18, 0.85, 1.38), 14, 10, coat)
    create_sphere("BloodPatch", (0.04, 0.23, 1.12), 0.14, (1.0, 0.35, 1.2), 10, 8, blood)
    for side in (-1, 1):
        x = side * 0.31
        create_sphere(f"Shld_{side}", (x, 0.08, 1.33), 0.10, (1, 1, 1), 10, 8, coat)
        create_cyl(f"UArm_{side}", (x, 0.26, 1.29), 0.072, 0.34, 10, (math.radians(78), 0, math.radians(-8 * side)), coat)
        create_cyl(f"FArm_{side}", (x * 0.94, 0.54, 1.26), 0.058, 0.32, 10, (math.radians(88), 0, 0), skin)
        create_sphere(f"Hand_{side}", (x * 0.92, 0.72, 1.24), 0.062, (0.9, 1.35, 0.7), 8, 6, blood)
    create_cyl("Neck", (0, 0.14, 1.49), 0.068, 0.16, 10, (math.radians(28), 0, 0), skin)
    create_sphere("Skull", (0.02, 0.22, 1.64), 0.15, (0.92, 1.06, 1.12), 14, 10, skin)
    create_box("Jaw", (0.02, 0.29, 1.54), (0.14, 0.15, 0.12), (math.radians(15), 0, 0), skin, bevel=0.03, smooth=True)
    create_sphere("EyeL", (-0.045, 0.35, 1.66), 0.024, (1, 0.6, 0.7), 8, 6, eyes)
    create_sphere("EyeR", (0.065, 0.35, 1.65), 0.024, (1, 0.6, 0.7), 8, 6, eyes)
    join_and_export("zombie_walker.glb")


def build_zombie_boomer():
    clear_scene()
    skin = make_mat("Flesh_Boomer", (0.48, 0.58, 0.28), 0.05, 0.52)
    suit = make_mat("Cloth_Boomer", (0.26, 0.29, 0.18), 0.1, 0.75)
    tank_red = make_mat("Steel_Propane", (0.85, 0.09, 0.09), 0.65, 0.28, emission=(0.7, 0.08, 0.05), emission_strength=0.7)
    brass = make_mat("Steel_Brass", (0.82, 0.62, 0.22), 0.88, 0.24)
    glow = make_mat("Emit_Acid", (0.35, 1.0, 0.18), 0.0, 0.2, emission=(0.35, 1.0, 0.18), emission_strength=4.5)

    for side in (-1, 1):
        create_cyl(f"Leg_{side}", (side * 0.28, 0, 0.38), 0.16, 0.72, 12, mat=suit)
        create_box(f"Boot_{side}", (side * 0.28, 0.06, 0.08), (0.22, 0.34, 0.16), mat=suit, bevel=0.03, smooth=True)
    create_sphere("Belly", (0, 0.14, 1.12), 0.62, (1.15, 1.18, 1.12), 18, 12, skin)
    create_sphere("Pustule", (0.18, 0.72, 1.18), 0.22, (1, 0.6, 1), 10, 8, glow)
    create_sphere("Chest", (0, 0.04, 1.56), 0.48, (1.25, 0.95, 0.88), 16, 10, suit)
    for side in (-1, 1):
        create_cyl(f"Arm_{side}", (side * 0.62, 0.26, 1.38), 0.14, 0.65, 12, (math.radians(65), 0, math.radians(-18 * side)), skin)
    create_sphere("Head", (0, 0.22, 1.98), 0.22, (1.05, 1.1, 1.0), 14, 10, skin)
    create_cyl("PropaneTank", (0, -0.58, 1.48), 0.36, 1.15, 18, mat=tank_red)
    create_sphere("TankTop", (0, -0.58, 2.05), 0.36, (1, 1, 0.55), 16, 8, tank_red)
    create_sphere("TankBot", (0, -0.58, 0.90), 0.36, (1, 1, 0.55), 16, 8, tank_red)
    create_cyl("ValveStem", (0, -0.58, 2.28), 0.06, 0.22, 10, mat=brass)
    create_torus("ValveWheel", (0, -0.58, 2.38), 0.14, 0.03, mat=brass, major_s=14, minor_s=6)
    join_and_export("zombie_boomer.glb")


def build_zombie_leaper():
    clear_scene()
    flesh = make_mat("Flesh_Leaper", (0.48, 0.14, 0.20), 0.08, 0.38)
    claw = make_mat("Flesh_Claw", (0.78, 0.10, 0.14), 0.18, 0.22, emission=(0.75, 0.08, 0.12), emission_strength=1.2)
    eyes = make_mat("Emit_LeaperEyes", (1.0, 0.12, 0.35), 0.0, 0.15, emission=(1.0, 0.12, 0.35), emission_strength=5.5)

    for side in (-1, 1):
        create_cyl(f"Leg_{side}", (side * 0.16, -0.05, 0.48), 0.075, 0.88, 10, (math.radians(22), 0, 0), flesh)
        create_cone(f"Claw_{side}", (side * 0.36, 0.55, 1.08), 0.11, 0.015, 0.95, 8, (math.radians(-78), 0, math.radians(-14 * side)), claw)
    create_sphere("Torso", (0, 0.14, 1.0), 0.25, (0.98, 0.78, 1.28), 14, 10, flesh)
    create_sphere("Head", (0, 0.32, 1.48), 0.18, (0.92, 1.18, 1.0), 12, 8, flesh)
    create_box("EyeStrip", (0, 0.50, 1.50), (0.22, 0.06, 0.07), mat=eyes)
    for k in range(4):
        create_cone(f"BackSpike_{k}", (0, -0.14, 0.9 + k * 0.16), 0.06, 0.01, 0.32, 6, (math.radians(-50), 0, 0), claw)
    join_and_export("zombie_leaper.glb")


def build_zombie_ram():
    clear_scene()
    armor = make_mat("Steel_RamArmor", (0.18, 0.22, 0.27), 0.78, 0.36)
    plate = make_mat("Steel_RamPlate", (0.30, 0.35, 0.42), 0.84, 0.30)
    flesh = make_mat("Flesh_Ram", (0.30, 0.35, 0.30), 0.06, 0.62)
    ram_wood = make_mat("Steel_BatteringRam", (0.42, 0.31, 0.22), 0.75, 0.42)
    visor = make_mat("Emit_RamVisor", (1.0, 0.12, 0.16), 0.1, 0.15, emission=(1.0, 0.12, 0.18), emission_strength=5.5)

    for side in (-1, 1):
        create_cyl(f"Leg_{side}", (side * 0.50, 0, 0.72), 0.29, 1.38, 12, mat=armor)
        create_box(f"Knee_{side}", (side * 0.50, 0.28, 0.78), (0.38, 0.22, 0.44), mat=plate, bevel=0.05, smooth=True)
        create_sphere(f"Shld_{side}", (side * 1.18, 0.02, 2.68), 0.55, (1.05, 1.15, 0.92), 14, 10, plate)
        create_cyl(f"Arm_{side}", (side * 1.18, 0.48, 1.92), 0.25, 1.35, 12, (math.radians(42), 0, 0), flesh)
    create_box("Torso", (0, 0, 2.08), (1.76, 1.12, 1.68), mat=armor, bevel=0.14, smooth=True)
    create_box("Chest", (0, 0.58, 2.18), (1.38, 0.25, 1.08), mat=plate, bevel=0.07, smooth=True)
    # Massive steel battering ram held in front
    create_cyl("BatteringRam", (0, 1.30, 1.55), 0.40, 2.95, 14, (0, math.radians(90), 0), ram_wood, bevel=0.05)
    create_cone("RamTipL", (-1.55, 1.30, 1.55), 0.40, 0.12, 0.55, 10, (0, math.radians(-90), 0), plate)
    create_cone("RamTipR", (1.55, 1.30, 1.55), 0.40, 0.12, 0.55, 10, (0, math.radians(90), 0), plate)
    create_sphere("Helmet", (0, 0.14, 3.24), 0.44, (1.0, 1.08, 0.98), 16, 10, armor)
    create_box("Visor", (0, 0.54, 3.26), (0.60, 0.14, 0.18), mat=visor, bevel=0.03, smooth=True)
    join_and_export("zombie_ram.glb")


def build_zombie_bomber():
    clear_scene()
    flesh = make_mat("Flesh_Bomber", (0.42, 0.28, 0.24), 0.06, 0.64)
    pants = make_mat("Cloth_Bomber", (0.16, 0.14, 0.12), 0.06, 0.85)
    c4 = make_mat("Emit_C4Red", (1.0, 0.14, 0.10), 0.2, 0.3, emission=(1.0, 0.14, 0.08), emission_strength=4.2)
    timer = make_mat("Emit_C4Timer", (1.0, 0.92, 0.25), 0.0, 0.1, emission=(1.0, 0.92, 0.25), emission_strength=6.0)

    for side in (-1, 1):
        create_cyl(f"Leg_{side}", (side * 0.16, 0, 0.45), 0.08, 0.85, 10, mat=pants)
        create_cyl(f"Arm_{side}", (side * 0.32, 0.32, 1.20), 0.065, 0.58, 8, (math.radians(72), 0, math.radians(24 * side)), flesh)
    create_sphere("Torso", (0, 0.06, 1.18), 0.26, (1.1, 0.9, 1.3), 12, 8, flesh)
    create_sphere("Head", (0, 0.14, 1.66), 0.17, (1, 1, 1.06), 12, 8, flesh)
    # Huge armed C4 bomb pack strapped to chest
    create_box("BombPack", (0, 0.45, 1.18), (0.68, 0.45, 0.56), mat=c4, bevel=0.05, smooth=True)
    create_box("BombTimer", (0, 0.69, 1.18), (0.36, 0.08, 0.18), mat=timer)
    join_and_export("zombie_bomber.glb")


def build_zombie_flyer():
    clear_scene()
    flesh = make_mat("Flesh_Flyer", (0.32, 0.12, 0.18), 0.08, 0.45)
    wing = make_mat("Flesh_WingMembrane", (0.52, 0.14, 0.22), 0.1, 0.50)
    eyes = make_mat("Emit_FlyerEyes", (1.0, 0.18, 0.32), 0.0, 0.1, emission=(1.0, 0.18, 0.32), emission_strength=6.0)

    create_sphere("Body", (0, 0, 0), 0.48, (0.85, 1.75, 0.72), 14, 10, flesh)
    for side in (-1, 1):
        create_box(f"Wing_{side}", (side * 1.45, -0.1, 0.18), (2.4, 1.3, 0.09), (0, math.radians(-16 * side), math.radians(-14 * side)), wing, bevel=0.03, smooth=True)
        create_cone(f"WingTip_{side}", (side * 2.65, -0.35, 0.45), 0.18, 0.02, 0.9, 6, (0, math.radians(78 * side), 0), flesh)
    create_box("Eyes", (0, 0.85, 0.15), (0.42, 0.12, 0.16), mat=eyes)
    join_and_export("zombie_flyer.glb")


def build_zombie_boss():
    clear_scene()
    flesh = make_mat("Flesh_Boss", (0.28, 0.17, 0.21), 0.08, 0.56)
    bone = make_mat("Concrete_BossBone", (0.72, 0.65, 0.54), 0.1, 0.52)
    core = make_mat("Emit_BossCore", (1.0, 0.10, 0.16), 0.1, 0.15, emission=(1.0, 0.12, 0.18), emission_strength=7.0)

    for side in (-1, 1):
        create_cyl(f"Leg_{side}", (side * 2.1, 0, 2.6), 1.15, 5.0, 14, mat=flesh)
        create_sphere(f"Foot_{side}", (side * 2.1, 0.7, 0.6), 1.45, (1.0, 1.4, 0.5), 12, 8, flesh)
        create_sphere(f"Shld_{side}", (side * 4.8, 0.5, 9.6), 2.1, (1.1, 1.0, 1.0), 14, 10, flesh)
        create_cyl(f"Arm_{side}", (side * 5.2, 2.2, 6.2), 1.15, 6.2, 14, (math.radians(28), 0, math.radians(-10 * side)), flesh)
        create_sphere(f"Fist_{side}", (side * 5.6, 3.8, 3.5), 1.75, (1.0, 1.1, 1.2), 14, 10, bone)
    create_sphere("MainTorso", (0, 0.4, 7.6), 4.0, (1.18, 0.95, 1.15), 20, 14, flesh)
    create_sphere("BioCore", (0, 3.5, 7.8), 1.75, (1.0, 0.65, 1.1), 16, 12, core)
    for rz in (6.4, 7.4, 8.4, 9.4):
        for side in (-1, 1):
            create_torus(f"Rib_{rz}_{side}", (side * 0.4, 2.2, rz), 2.3, 0.28, (0, math.radians(18 * side), 0), bone, 16, 8)
    for k in range(5):
        create_cone(f"Spine_{k}", (0, -2.8 - k * 0.25, 6.0 + k * 1.4), 0.75, 0.08, 2.8, 8, (math.radians(-55), 0, 0), bone)
    create_sphere("BossHead", (0, 1.8, 12.6), 2.05, (0.95, 1.15, 1.0), 16, 12, flesh)
    create_box("BossEyes", (0, 3.8, 12.9), (2.4, 0.45, 0.65), mat=core, bevel=0.1, smooth=True)
    join_and_export("zombie_boss.glb")


def build_gore_gib():
    clear_scene()
    meat = make_mat("Flesh_WetGib", (0.42, 0.03, 0.04), 0.1, 0.16)
    bone = make_mat("Concrete_GibBone", (0.78, 0.72, 0.62), 0.08, 0.45)
    create_sphere("MeatChunk", (0, 0, 0), 0.28, (1.35, 0.9, 0.75), 10, 8, meat)
    create_cyl("BoneShard", (0.18, 0, 0.04), 0.06, 0.42, 8, (0, math.radians(78), 0), bone)
    join_and_export("gore_gib.glb")


# ==================== SUPERWEAPONS & VEHICLES ====================
def build_tank_m1a2():
    clear_scene()
    olive = make_mat("Steel_TankOlive", (0.28, 0.32, 0.24), 0.52, 0.45)
    dark_steel = make_mat("Steel_DarkGun", (0.14, 0.16, 0.18), 0.82, 0.36)
    rubber = make_mat("Rubber_Track", (0.07, 0.07, 0.08), 0.1, 0.88)
    era = make_mat("Steel_ERA", (0.34, 0.37, 0.27), 0.44, 0.50)
    lamp = make_mat("Emit_Headlamp", (1.0, 0.92, 0.65), 0.1, 0.1, emission=(1.0, 0.9, 0.6), emission_strength=6.0)
    muzzle = make_mat("Emit_MuzzleGlow", (1.0, 0.45, 0.12), 0.5, 0.3, emission=(1.0, 0.45, 0.12), emission_strength=2.5)

    create_box("HullMain", (0, 0, 1.02), (3.1, 5.8, 1.02), mat=olive, bevel=0.12, smooth=True)
    create_box("Glacis", (0, 3.15, 0.92), (3.05, 1.45, 0.58), (math.radians(24), 0, 0), olive, bevel=0.08, smooth=True)
    create_box("EngineDeck", (0, -1.9, 1.56), (2.5, 1.8, 0.18), mat=dark_steel, bevel=0.04)
    for side in (-1, 1):
        create_box(f"Skirt_{side}", (side * 1.72, 0.1, 0.95), (0.22, 6.2, 0.72), mat=olive, bevel=0.04, smooth=True)
        create_box(f"TrackT_{side}", (side * 1.42, 0, 0.98), (0.68, 6.1, 0.14), mat=rubber)
        create_box(f"TrackB_{side}", (side * 1.42, 0, 0.08), (0.68, 5.5, 0.14), mat=rubber)
        for w in range(7):
            wy = -2.45 + w * 0.82
            create_cyl(f"Wheel_{side}_{w}", (side * 1.42, wy, 0.46), 0.38, 0.62, 16, (0, math.radians(90), 0), rubber)
            create_cyl(f"Hub_{side}_{w}", (side * 1.42, wy, 0.46), 0.22, 0.66, 12, (0, math.radians(90), 0), dark_steel)
        for e in range(5):
            create_box(f"ERA_{side}_{e}", (side * 1.86, -1.6 + e * 0.88, 1.0), (0.14, 0.72, 0.48), mat=era, bevel=0.025)
        create_box(f"Lamp_{side}", (side * 1.15, 3.65, 1.15), (0.36, 0.16, 0.22), mat=lamp, bevel=0.03)
    create_box("TurretBase", (0, -0.15, 1.98), (2.55, 3.55, 0.92), mat=olive, bevel=0.18, smooth=True)
    create_box("CheekL", (-0.82, 1.48, 1.96), (1.15, 1.25, 0.82), (0, 0, math.radians(-22)), olive, bevel=0.1, smooth=True)
    create_box("CheekR", (0.82, 1.48, 1.96), (1.15, 1.25, 0.82), (0, 0, math.radians(22)), olive, bevel=0.1, smooth=True)
    create_box("Bustle", (0, -2.25, 2.02), (2.2, 0.85, 0.62), mat=dark_steel, bevel=0.05)
    create_cyl("Cupola", (0.55, -0.45, 2.55), 0.44, 0.26, 16, mat=dark_steel)
    create_box("Mantlet", (0, 1.92, 1.98), (0.95, 0.55, 0.65), mat=dark_steel, bevel=0.06, smooth=True)
    create_cyl("Barrel", (0, 4.35, 2.00), 0.13, 4.7, 16, (math.radians(90), 0, 0), dark_steel)
    create_cyl("BoreEvac", (0, 3.85, 2.00), 0.20, 0.95, 16, (math.radians(90), 0, 0), olive)
    create_cyl("Muzzle", (0, 6.72, 2.00), 0.17, 0.28, 16, (math.radians(90), 0, 0), muzzle)
    join_and_export("tank_m1a2.glb")


def build_fighter_jet():
    clear_scene()
    body = make_mat("Steel_StealthGray", (0.28, 0.33, 0.39), 0.70, 0.32)
    dark = make_mat("Steel_StealthDark", (0.14, 0.17, 0.21), 0.80, 0.32)
    glass = make_mat("Emit_CanopyGlass", (0.12, 0.55, 0.78), 0.2, 0.08, emission=(0.15, 0.7, 1.0), emission_strength=1.5)
    burn = make_mat("Emit_Afterburner", (1.0, 0.48, 0.12), 0.0, 0.1, emission=(1.0, 0.52, 0.14), emission_strength=7.5)

    create_cone("Nose", (0, 4.6, 0), 0.82, 0.06, 3.6, 12, (math.radians(-90), 0, 0), body)
    create_box("Fuselage", (0, 0.2, 0), (1.75, 5.8, 0.82), mat=body, bevel=0.22, smooth=True)
    create_sphere("Canopy", (0, 2.1, 0.46), 0.52, (0.78, 2.4, 0.78), 16, 10, glass)
    for side in (-1, 1):
        create_box(f"Wing_{side}", (side * 2.55, -0.55, -0.05), (4.2, 2.35, 0.16), (0, 0, math.radians(-26 * side)), body, bevel=0.05, smooth=True)
        create_box(f"TailH_{side}", (side * 1.45, -2.8, 0.02), (1.9, 1.15, 0.12), (0, 0, math.radians(-20 * side)), dark, bevel=0.03)
        create_box(f"TailV_{side}", (side * 1.08, -2.55, 0.85), (0.14, 1.65, 1.55), (math.radians(-18), math.radians(24 * side), 0), body, bevel=0.03)
        create_cyl(f"Nozzle_{side}", (side * 0.46, -3.05, -0.04), 0.34, 0.9, 14, (math.radians(90), 0, 0), dark)
        create_cone(f"Burn_{side}", (side * 0.46, -4.45, -0.04), 0.30, 0.03, 2.2, 12, (math.radians(90), 0, 0), burn)
    join_and_export("fighter_jet.glb")


def build_kaiju_mech():
    clear_scene()
    armor_g = make_mat("Steel_MechGreen", (0.16, 0.38, 0.28), 0.76, 0.32)
    armor_r = make_mat("Steel_MechRed", (0.72, 0.16, 0.16), 0.68, 0.34)
    frame = make_mat("Steel_MechFrame", (0.14, 0.17, 0.20), 0.88, 0.30)
    reactor = make_mat("Emit_ArcReactor", (0.2, 0.95, 1.0), 0.1, 0.1, emission=(0.2, 0.95, 1.0), emission_strength=8.5)

    for side in (-1, 1):
        lx = side * 2.5
        create_box(f"Foot_{side}", (lx, 0.6, 0.75), (3.1, 4.4, 1.5), mat=armor_r, bevel=0.22, smooth=True)
        create_cyl(f"Shin_{side}", (lx, -0.2, 3.6), 1.25, 4.6, 14, mat=armor_g)
        create_box(f"Knee_{side}", (lx, 1.25, 5.6), (2.2, 1.1, 1.9), mat=armor_r, bevel=0.2, smooth=True)
        create_cyl(f"Thigh_{side}", (lx, 0.1, 7.2), 1.35, 3.6, 14, mat=frame)
        create_box(f"Shld_{side}", (side * 5.2, 0, 14.4), (3.2, 4.8, 3.4), mat=armor_r, bevel=0.35, smooth=True)
        create_box(f"Pod_{side}", (side * 3.4, -0.6, 16.4), (2.4, 2.6, 2.2), mat=frame, bevel=0.18)
        create_cyl(f"UArm_{side}", (side * 5.5, 0.5, 11.4), 1.05, 4.0, 12, mat=frame)
        create_box(f"FArm_{side}", (side * 5.6, 2.4, 9.6), (2.2, 4.6, 2.2), mat=armor_g, bevel=0.24, smooth=True)
        create_cyl(f"Can_{side}", (side * 5.6, 5.4, 9.6), 0.55, 2.4, 14, (math.radians(90), 0, 0), reactor)
    create_box("Pelvis", (0, 0, 8.8), (6.2, 3.6, 2.2), mat=frame, bevel=0.25, smooth=True)
    create_box("Chest", (0, 0.2, 12.6), (7.6, 4.8, 5.8), mat=armor_g, bevel=0.45, smooth=True)
    create_cyl("ReactorRing", (0, 2.7, 12.8), 1.75, 0.55, 20, (math.radians(90), 0, 0), frame)
    create_sphere("ReactorCore", (0, 2.95, 12.8), 1.35, (1, 0.45, 1), 16, 12, reactor)
    create_box("Head", (0, 0.5, 16.6), (3.2, 3.2, 2.6), mat=armor_g, bevel=0.32, smooth=True)
    create_box("Visor", (0, 2.15, 16.7), (2.6, 0.35, 0.82), mat=reactor, bevel=0.08, smooth=True)
    join_and_export("kaiju_mech.glb")


# ==================== DEFENSES (Animated Split Parts!) ====================
def build_wall_barricade():
    clear_scene()
    concrete = make_mat("Concrete_Wall", (0.50, 0.52, 0.54), 0.08, 0.85)
    sandbag = make_mat("Concrete_Sandbag", (0.58, 0.51, 0.38), 0.02, 0.92)
    steel = make_mat("Steel_Wire", (0.55, 0.60, 0.65), 0.88, 0.30)
    warn = make_mat("Emit_Warn", (1.0, 0.62, 0.08), 0.1, 0.2, emission=(1.0, 0.58, 0.08), emission_strength=2.5)

    create_box("BaseFoot", (0, 0, 0.28), (4.6, 1.35, 0.56), mat=concrete, bevel=0.08, smooth=True)
    create_box("MidWall", (0, 0, 0.92), (4.5, 0.85, 0.82), mat=concrete, bevel=0.08, smooth=True)
    create_box("TopCap", (0, 0, 1.48), (4.45, 0.52, 0.36), mat=concrete, bevel=0.06, smooth=True)
    for s in range(5):
        create_sphere(f"Bag_{s}", (-1.8 + s * 0.9, 0.68, 0.24), 0.32, (1.4, 0.85, 0.62), 10, 8, sandbag)
        if s < 4:
            create_sphere(f"Bag2_{s}", (-1.35 + s * 0.9, 0.62, 0.58), 0.30, (1.35, 0.82, 0.58), 10, 8, sandbag)
    for x in (-1.9, 0.0, 1.9):
        create_box(f"Post_{x}", (x, 0, 1.45), (0.16, 0.16, 1.9), mat=steel)
        create_box(f"Ref_{x}", (x, 0.45, 1.35), (0.24, 0.08, 0.16), mat=warn)
    for k in range(8):
        create_torus(f"Coil_{k}", (-1.75 + k * 0.5, 0, 2.02), 0.38, 0.035, (0, math.radians(78), 0), steel, 16, 6)
    join_and_export("wall_barricade.glb")


def build_trap_launchpad():
    clear_scene()
    frame = make_mat("Steel_PadFrame", (0.18, 0.21, 0.25), 0.84, 0.34)
    yellow = make_mat("Steel_PadYellow", (0.95, 0.68, 0.10), 0.40, 0.36)
    chrome = make_mat("Steel_Chrome", (0.85, 0.88, 0.92), 0.95, 0.14)
    arrow = make_mat("Emit_Arrow", (0.2, 0.95, 1.0), 0.1, 0.15, emission=(0.2, 0.95, 1.0), emission_strength=4.8)

    create_box("Anchor", (0, 0, 0.14), (4.4, 4.4, 0.28), mat=frame, bevel=0.06)
    for sx in (-1.3, 1.3):
        for sy in (-1.0, 1.0):
            create_cyl(f"Piston_{sx}_{sy}", (sx, sy, 0.45), 0.22, 0.65, 12, mat=chrome)
    create_box("RampDeck", (0, 0, 0.62), (4.0, 4.0, 0.22), (math.radians(-14), 0, 0), yellow, bevel=0.06, smooth=True)
    create_box("InnerPlate", (0, 0, 0.70), (3.1, 3.1, 0.10), (math.radians(-14), 0, 0), frame)
    create_cone("Arrow", (0, 0.3, 0.82), 0.95, 0.05, 1.6, 3, (math.radians(-104), 0, 0), arrow)
    join_and_export("trap_launchpad.glb")


def build_trap_grinder_parts():
    # Base
    clear_scene()
    steel = make_mat("Steel_Grinder", (0.25, 0.29, 0.33), 0.86, 0.30)
    yellow = make_mat("Steel_CautionYel", (0.92, 0.65, 0.08), 0.40, 0.38)
    create_box("BasePlate", (0, 0, 0.12), (5.2, 2.4, 0.24), mat=steel, bevel=0.05)
    for side in (-1, 1):
        create_box(f"Pillar_{side}", (side * 2.35, 0, 0.95), (0.55, 1.8, 1.65), mat=yellow, bevel=0.08, smooth=True)
        create_cyl(f"Motor_{side}", (side * 2.75, 0, 1.05), 0.45, 0.55, 14, (0, math.radians(90), 0), steel)
    join_and_export("trap_grinder_base.glb")

    # Spinning spiked drum centered at origin so Godot spins X cleanly!
    clear_scene()
    steel = make_mat("Steel_GrinderDrum", (0.28, 0.32, 0.36), 0.88, 0.26)
    blade = make_mat("Steel_Blade", (0.80, 0.84, 0.88), 0.95, 0.16)
    blood_tip = make_mat("Flesh_BloodBlade", (0.68, 0.05, 0.06), 0.5, 0.22, emission=(0.6, 0.05, 0.05), emission_strength=0.8)
    create_cyl("Drum", (0, 0, 0), 0.58, 4.3, 20, (0, math.radians(90), 0), steel)
    for row in range(6):
        rx = -1.75 + row * 0.70
        for s in range(6):
            ang = (s / 6) * math.pi * 2 + row * 0.5
            create_cone(f"Spike_{row}_{s}", (rx, math.cos(ang) * 0.82, math.sin(ang) * 0.82), 0.14, 0.02, 0.55, 6, (ang - math.pi / 2, 0, 0), blood_tip if s % 2 == 0 else blade)
    join_and_export("trap_grinder_drum.glb")


def build_turret_gatling_parts():
    # Base pillbox
    clear_scene()
    concrete = make_mat("Concrete_Bunker", (0.42, 0.45, 0.48), 0.08, 0.86)
    armor = make_mat("Steel_TurretRing", (0.24, 0.29, 0.34), 0.80, 0.32)
    create_cyl("PillboxBase", (0, 0, 0.85), 2.15, 1.7, 8, mat=concrete, bevel=0.08)
    create_cyl("TurretRing", (0, 0, 1.85), 1.45, 0.38, 16, mat=armor)
    join_and_export("turret_gatling_base.glb")

    # Rotating head centered at Z=0 (mounted at Y=1.85 in Godot)
    clear_scene()
    armor = make_mat("Steel_TurretHead", (0.24, 0.29, 0.34), 0.80, 0.30)
    barrel = make_mat("Steel_GunMetal", (0.12, 0.14, 0.17), 0.92, 0.22)
    optic = make_mat("Emit_OpticCyan", (0.2, 0.92, 1.0), 0.1, 0.1, emission=(0.2, 0.92, 1.0), emission_strength=5.5)
    create_sphere("Dome", (0, 0, 0.50), 1.32, (1.05, 1.2, 0.78), 16, 10, armor)
    create_box("OpticBox", (0, 0.45, 1.40), (0.58, 0.62, 0.42), mat=armor, bevel=0.05)
    create_box("OpticLens", (0, 0.78, 1.40), (0.38, 0.1, 0.22), mat=optic)
    for side in (-1, 1):
        gx = side * 1.15
        create_box(f"Breech_{side}", (gx, 0.35, 0.50), (0.68, 1.35, 0.72), mat=armor, bevel=0.06)
        for b in range(6):
            ba = (b / 6) * math.pi * 2
            create_cyl(f"Bar_{side}_{b}", (gx + math.cos(ba) * 0.18, 2.25, 0.50 + math.sin(ba) * 0.18), 0.055, 2.55, 8, (math.radians(90), 0, 0), barrel)
        create_cyl(f"Clamp_{side}", (gx, 3.05, 0.50), 0.26, 0.18, 12, (math.radians(90), 0, 0), armor)
    join_and_export("turret_gatling_head.glb")


def build_tower_tesla():
    clear_scene()
    concrete = make_mat("Concrete_Tesla", (0.38, 0.41, 0.44), 0.1, 0.84)
    steel = make_mat("Steel_Tesla", (0.26, 0.32, 0.38), 0.84, 0.32)
    copper = make_mat("Steel_Copper", (0.85, 0.46, 0.18), 0.94, 0.22)
    porcelain = make_mat("Porcelain", (0.88, 0.92, 0.95), 0.12, 0.18)
    chrome = make_mat("Steel_TeslaChrome", (0.86, 0.90, 0.95), 0.96, 0.12)
    plasma = make_mat("Emit_TeslaPlasma", (0.28, 0.95, 1.0), 0.0, 0.1, emission=(0.28, 0.95, 1.0), emission_strength=8.5)

    create_cyl("Plinth", (0, 0, 0.45), 1.85, 0.9, 8, mat=concrete, bevel=0.08)
    for a in range(4):
        ang = a * math.pi * 0.5 + math.pi * 0.25
        create_cyl(f"Leg_{a}", (math.cos(ang) * 0.85, math.sin(ang) * 0.85, 2.15), 0.14, 3.4, 8, (math.sin(ang) * 0.22, -math.cos(ang) * 0.22, 0), steel)
    create_cyl("CorePylon", (0, 0, 3.2), 0.42, 4.6, 16, mat=steel)
    create_cyl("CopperCoil", (0, 0, 3.35), 0.56, 2.1, 20, mat=copper)
    for k in range(5):
        create_torus(f"Ins_{k}", (0, 0, 2.15 + k * 0.58), 0.68 - k * 0.04, 0.10, mat=porcelain, major_s=20, minor_s=8)
    create_torus("CrownTorus", (0, 0, 5.45), 1.05, 0.26, mat=chrome, major_s=28, minor_s=12)
    create_sphere("PlasmaOrb", (0, 0, 6.25), 0.68, (1, 1, 1), 20, 14, plasma)
    join_and_export("tower_tesla.glb")


# ==================== MAP ARCHITECTURE & INTERACTIVE PROPS ====================
def build_car_wreck():
    clear_scene()
    paint = make_mat("Steel_CarPaint", (0.58, 0.22, 0.18), 0.58, 0.34)
    glass = make_mat("CarGlass", (0.10, 0.14, 0.18), 0.25, 0.10)
    tire = make_mat("Rubber_Tire", (0.06, 0.06, 0.07), 0.08, 0.88)
    rim = make_mat("Steel_Rim", (0.75, 0.78, 0.82), 0.90, 0.22)
    tail = make_mat("Emit_Tail", (1.0, 0.14, 0.10), 0.1, 0.2, emission=(1.0, 0.15, 0.1), emission_strength=3.5)

    create_box("Chassis", (0, 0, 0.68), (1.92, 4.45, 0.68), mat=paint, bevel=0.14, smooth=True)
    create_box("Cabin", (0, -0.22, 1.28), (1.66, 2.25, 0.62), mat=glass, bevel=0.12, smooth=True)
    create_box("Roof", (0, -0.25, 1.58), (1.58, 1.85, 0.12), mat=paint, bevel=0.04, smooth=True)
    for sx in (-0.96, 0.96):
        for sy in (-1.35, 1.35):
            create_cyl(f"Tire_{sx}_{sy}", (sx, sy, 0.36), 0.36, 0.26, 16, (0, math.radians(90), 0), tire)
            create_cyl(f"Rim_{sx}_{sy}", (sx, sy, 0.36), 0.21, 0.28, 10, (0, math.radians(90), 0), rim)
    create_box("TailL", (-0.68, -2.23, 0.78), (0.42, 0.08, 0.16), mat=tail)
    create_box("TailR", (0.68, -2.23, 0.78), (0.42, 0.08, 0.16), mat=tail)
    join_and_export("car_wreck.glb")


def build_city_building():
    clear_scene()
    facade = make_mat("Concrete_Facade", (0.26, 0.30, 0.35), 0.12, 0.80)
    ledge = make_mat("Concrete_Ledge", (0.36, 0.40, 0.46), 0.18, 0.72)
    dark_win = make_mat("DarkWin", (0.07, 0.10, 0.15), 0.82, 0.10)
    lit_warm = make_mat("Emit_LitWarm", (1.0, 0.76, 0.38), 0.1, 0.2, emission=(1.0, 0.72, 0.32), emission_strength=2.6)
    lit_cyan = make_mat("Emit_LitCyan", (0.28, 0.88, 1.0), 0.1, 0.2, emission=(0.25, 0.85, 1.0), emission_strength=2.4)
    hvac = make_mat("Steel_RoofHVAC", (0.36, 0.40, 0.44), 0.72, 0.42)

    create_box("Core", (0, 0, 14.0), (16.0, 16.0, 28.0), mat=facade, bevel=0.18)
    create_box("Parapet", (0, 0, 28.4), (16.6, 16.6, 0.9), mat=ledge, bevel=0.1)
    for floor in range(7):
        fz = 3.2 + floor * 3.6
        create_box(f"Ledge_{floor}", (0, 0, fz - 1.4), (16.5, 16.5, 0.35), mat=ledge)
        for col in (-5.0, -1.7, 1.7, 5.0):
            m1 = lit_warm if (floor + int(col)) % 5 == 0 else (lit_cyan if (floor * 3 + int(col)) % 7 == 0 else dark_win)
            create_box(f"WF_{floor}_{col}", (col, 8.05, fz), (2.2, 0.18, 1.9), mat=m1)
            create_box(f"WB_{floor}_{col}", (col, -8.05, fz), (2.2, 0.18, 1.9), mat=dark_win)
            m2 = lit_warm if (floor * 2 + int(col)) % 6 == 0 else dark_win
            create_box(f"WL_{floor}_{col}", (-8.05, col, fz), (0.18, 2.2, 1.9), mat=m2)
            create_box(f"WR_{floor}_{col}", (8.05, col, fz), (0.18, 2.2, 1.9), mat=m2)
    create_box("HVAC1", (-3.5, -2.5, 29.8), (4.2, 3.2, 2.0), mat=hvac, bevel=0.1)
    create_box("HVAC2", (3.2, 3.0, 29.5), (3.0, 4.2, 1.4), mat=hvac, bevel=0.1)
    create_cyl("WaterTank", (3.8, -3.8, 30.8), 1.6, 3.2, 14, mat=hvac)
    join_and_export("city_building.glb")


def build_fuel_tank():
    clear_scene()
    body = make_mat("Steel_FuelTank", (0.82, 0.80, 0.76), 0.72, 0.34)
    stripe = make_mat("Emit_FuelHazard", (0.88, 0.12, 0.10), 0.45, 0.32, emission=(0.85, 0.10, 0.08), emission_strength=0.9)
    pipe = make_mat("Steel_FuelPipe", (0.28, 0.32, 0.36), 0.86, 0.30)

    create_cyl("TankBody", (0, 0, 3.8), 3.8, 7.6, 20, mat=body)
    create_cyl("RedStripe", (0, 0, 3.8), 3.92, 1.5, 20, mat=stripe)
    create_sphere("Dome", (0, 0, 7.6), 3.8, (1, 1, 0.28), 18, 8, body)
    for k in range(4):
        a = k * math.pi * 0.5
        create_cyl(f"Pipe_{k}", (math.cos(a) * 4.05, math.sin(a) * 4.05, 3.5), 0.18, 7.0, 8, mat=pipe)
    join_and_export("fuel_tank.glb")


def build_bridge_tower():
    clear_scene()
    red_steel = make_mat("Steel_BridgeRed", (0.72, 0.20, 0.12), 0.76, 0.34)
    cable = make_mat("Steel_BridgeCable", (0.62, 0.66, 0.72), 0.90, 0.25)
    beacon = make_mat("Emit_Beacon", (1.0, 0.18, 0.12), 0.0, 0.1, emission=(1.0, 0.18, 0.12), emission_strength=7.0)

    for sx in (-23.5, 23.5):
        create_box(f"Pylon_{sx}", (sx, 0, 20.0), (3.8, 4.0, 56.0), mat=red_steel, bevel=0.18)
        create_sphere(f"Beacon_{sx}", (sx, 0, 48.6), 0.75, (1, 1, 1), 10, 8, beacon)
    create_box("CrossTop", (0, 0, 42.0), (50.0, 3.4, 3.4), mat=red_steel, bevel=0.14)
    create_box("CrossMid", (0, 0, 24.0), (50.0, 2.8, 2.4), mat=red_steel, bevel=0.12)
    for dz in range(-28, 29, 7):
        for sx in (-22.6, 22.6):
            create_cyl(f"Sus_{sx}_{dz}", (sx, dz, 16.0), 0.18, 32.0, 8, mat=cable)
    join_and_export("bridge_tower.glb")


def build_airport_tower():
    clear_scene()
    conc = make_mat("Concrete_ATC", (0.44, 0.48, 0.52), 0.12, 0.78)
    glass = make_mat("Emit_ATCGlass", (0.16, 0.56, 0.78), 0.4, 0.08, emission=(0.18, 0.68, 0.95), emission_strength=1.8)
    steel = make_mat("Steel_ATCRadar", (0.72, 0.76, 0.80), 0.88, 0.26)
    beacon = make_mat("Emit_ATCBeacon", (1.0, 0.25, 0.12), 0.0, 0.1, emission=(1.0, 0.25, 0.12), emission_strength=6.5)

    create_cone("Shaft", (0, 0, 18.0), 4.4, 3.2, 36.0, 12, mat=conc)
    create_cone("Cab", (0, 0, 38.5), 4.2, 6.4, 5.5, 12, mat=glass)
    create_cyl("Roof", (0, 0, 41.6), 6.8, 1.0, 12, mat=conc)
    create_box("Radar", (0, 0, 43.8), (5.2, 0.6, 1.6), mat=steel, bevel=0.05)
    create_sphere("Beacon", (0, 0, 45.6), 0.65, (1, 1, 1), 10, 8, beacon)
    join_and_export("airport_tower.glb")


if __name__ == "__main__":
    build_zombie_walker()
    build_zombie_boomer()
    build_zombie_leaper()
    build_zombie_ram()
    build_zombie_bomber()
    build_zombie_flyer()
    build_zombie_boss()
    build_gore_gib()
    build_tank_m1a2()
    build_fighter_jet()
    build_kaiju_mech()
    build_wall_barricade()
    build_trap_launchpad()
    build_trap_grinder_parts()
    build_turret_gatling_parts()
    build_tower_tesla()
    build_car_wreck()
    build_city_building()
    build_fuel_tank()
    build_bridge_tower()
    build_airport_tower()
    print("=== ALL 22 GODOT 4 PBR .GLB MODELS EXPORTED SUCCESSFULLY ===")
