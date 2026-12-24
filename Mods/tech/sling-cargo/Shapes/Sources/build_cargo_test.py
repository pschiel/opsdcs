"""Build the independently editable Cargo Test visual and collision EDMs.

Open a new empty Blender scene with the official ED EDM exporter enabled, then
run ``runpy.run_path(path, run_name='__main__')`` from Blender's Python console.
Coordinates are model-local metres: +X forward, +Y left, +Z up, ground at Z=0.
Both export collections and their helpers remain in cargo_test.blend.
"""

import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(os.environ["OPSDCS_ROOT"])
SHAPES = ROOT / "Mods/tech/sling-cargo/Shapes"
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts/blender"))
import edm_snippets  # noqa: E402

# Alter one variable at a time, rebuild, and measure after a full DCS restart.
BODY_X, BODY_Y, BODY_TOP = 2.4, 1.6, 1.2
GROUND_Z = -0.0245  # measured flat-surface cargo settling offset; visible band stays at Z=0
CORNER_LINE_LENGTH = 0.15
ROD_TOP = 1.72
VISUAL_ATTACH = (0.0, 0.0, ROD_TOP)
INCLUDE_COCKPIT_LINE = True  # collision-line square below the rope apex
COCKPIT_LINE_Z = ROD_TOP - 0.1
ROPE_VIS_ARG = 540  # observed 0 unhooked, 1 hooked on cds_barrels cargo
ROPE_RADIUS = 0.016


def material(name, color):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    shader = edm_snippets.create_material_node(mat)
    shader.inputs["Base Color"].default_value = color
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    mat.diffuse_color = color
    return mat


def mesh_object(collection, name, verts, edges, faces, mat=None, kind=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, edges, faces)
    if mat is not None:
        mesh.uv_layers.new(name="UVMap")
        mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if kind is not None:
        obj.EDMProps.SPECIAL_TYPE = kind
    return obj


def box(collection, name, size, center, mat=None, kind=None):
    sx, sy, sz = (v / 2 for v in size)
    cx, cy, cz = center
    verts = [(cx + x * sx, cy + y * sy, cz + z * sz)
             for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1),
             (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return mesh_object(collection, name, verts, [], faces, mat, kind)


def connector(collection, point, name):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.1
    obj.location = point
    collection.objects.link(obj)
    obj.EDMProps.SPECIAL_TYPE = "CONNECTOR"


def line(collection, name, x, y, bottom, top):
    mesh_object(collection, name, [(x, y, bottom), (x, y, top)],
                [(0, 1)], [], kind="COLLISION_LINE")


def armature(collection, name):
    data = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name, data)
    collection.objects.link(rig)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    root = data.edit_bones.new("CargoRoot")
    root.head, root.tail = (0, 0, 0), (0, 0, 0.25)
    pivot = data.edit_bones.new("RopePivot")
    pivot.head, pivot.tail = (0, 0, ROD_TOP), (0, 0, ROD_TOP + 0.25)
    pivot.parent = root
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def bone_parent_keep_world(obj, rig):
    world = obj.matrix_world.copy()
    obj.parent = rig
    obj.parent_type = "BONE"
    obj.parent_bone = "RopePivot"
    obj.matrix_world = world


def rope(collection, name, base, apex, mat):
    start, end = Vector(base), Vector(apex)
    axis = (end - start).normalized()
    side = axis.cross(Vector((0, 0, 1))).normalized()
    other = axis.cross(side).normalized()
    count = 8
    vertices = []
    for center in (start, end):
        for n in range(count):
            angle = 2 * math.pi * n / count
            vertices.append(tuple(center + ROPE_RADIUS * (math.cos(angle) * side + math.sin(angle) * other)))
    faces = [tuple(range(count - 1, -1, -1)), tuple(range(count, 2 * count))]
    faces += [(n, (n + 1) % count, (n + 1) % count + count, n + count)
              for n in range(count)]
    return mesh_object(collection, name, vertices, [], faces, mat)


def add_rope_rig(visual, collision):
    """Add independent rigs: .lods exports these as separate EDM files."""
    rope_mat = material("ct_rope_tan", (0.76, 0.59, 0.30, 1))
    visual_rig = armature(visual, "Cargo_Visual_Rig")
    collision_rig = armature(collision, "Cargo_Collision_Rig")
    # The EDM exporter discards VISIBLE on bone-parented meshes; animate their
    # shared armature instead so the visibility node controls all four ropes.
    visual_rig.VISIBLE = False
    visual_rig.keyframe_insert(data_path="VISIBLE", frame=0)
    visual_rig.keyframe_insert(data_path="VISIBLE", frame=100)
    visual_rig.VISIBLE = True
    visual_rig.keyframe_insert(data_path="VISIBLE", frame=200)
    visual_rig.animation_data.action.name = f"{ROPE_VIS_ARG}_cargo_ropes_visibility"
    for curve in visual_rig.animation_data.action.fcurves:
        for key in curve.keyframe_points:
            key.interpolation = "CONSTANT"
    for xname, x in (("Front", BODY_X / 2 - 0.07), ("Rear", -BODY_X / 2 + 0.07)):
        for yname, y in (("Left", BODY_Y / 2 - 0.07),
                         ("Right", -BODY_Y / 2 + 0.07)):
            name = f"Rope_{xname}_{yname}"
            obj = rope(visual, name, (x, y, BODY_TOP + 0.04),
                       (0, 0, ROD_TOP + 0.03), rope_mat)
            bone_parent_keep_world(obj, visual_rig)
    if INCLUDE_COCKPIT_LINE:
        bone_parent_keep_world(collision.objects["COCKPIT"], collision_rig)
    bpy.context.scene.frame_set(200)  # show ropes while authoring; DCS defaults to arg 0


def make_visual(collection):
    shell = material("ct_body_blue", (0.03, 0.22, 0.62, 1))
    base = material("ct_ground_white", (0.92, 0.92, 0.87, 1))
    orange = material("ct_front_orange", (1, 0.28, 0.01, 1))
    lime = material("ct_left_lime", (0.16, 1, 0.05, 1))
    magenta = material("ct_right_magenta", (0.95, 0.02, 0.45, 1))
    dark = material("ct_rod_dark", (0.04, 0.04, 0.05, 1))

    # The white bottom edge is precisely at Z=0; any sinking is obvious.
    box(collection, "Body", (BODY_X, BODY_Y, BODY_TOP - 0.06),
        (0, 0, (BODY_TOP + 0.06) / 2), shell)
    box(collection, "Ground_Band", (BODY_X, BODY_Y, 0.06), (0, 0, 0.03), base)
    box(collection, "Front_Face", (0.025, BODY_Y - 0.12, 0.80),
        (BODY_X / 2 + 0.015, 0, 0.68), orange)
    # Stand proud of the box faces/top rather than sharing their planes:
    # coplanar overlapping box faces would flicker (Z-fight) in Blender/DCS.
    for xname, x in (("Front", BODY_X / 2 - 0.03), ("Rear", -BODY_X / 2 + 0.03)):
        for yname, y, mat in (("Left", BODY_Y / 2 - 0.03, lime),
                              ("Right", -BODY_Y / 2 + 0.03, magenta)):
            box(collection, f"Corner_{xname}_{yname}", (0.20, 0.20, BODY_TOP + 0.03),
                (x, y, (BODY_TOP + 0.03) / 2), mat)
    # One rigid, easily visible little lifting eye atop the centre of the box.
    box(collection, "Rod_Left", (0.07, 0.07, ROD_TOP - BODY_TOP - 0.035),
        (0, 0.17, (BODY_TOP + ROD_TOP - 0.035) / 2), dark)
    box(collection, "Rod_Right", (0.07, 0.07, ROD_TOP - BODY_TOP - 0.035),
        (0, -0.17, (BODY_TOP + ROD_TOP - 0.035) / 2), dark)
    box(collection, "Rod_Top", (0.09, 0.41, 0.07), (0, 0, ROD_TOP), orange)
    connector(collection, VISUAL_ATTACH, "AttachPoint")


def make_collision(collection):
    box(collection, "Test_Collision_Shell", (BODY_X, BODY_Y, BODY_TOP - GROUND_Z),
        (0, 0, (BODY_TOP + GROUND_Z) / 2), kind="COLLISION_SHELL")
    corners = ((-BODY_X / 2, -BODY_Y / 2), (-BODY_X / 2, BODY_Y / 2),
               (BODY_X / 2, -BODY_Y / 2), (BODY_X / 2, BODY_Y / 2))
    for name, (x, y) in zip(("ENGINE_R", "MTG_L", "RIGHT_GEAR_BOX", "MTG_L_BOTTOM"), corners):
        line(collection, name, x, y, GROUND_Z, GROUND_Z + CORNER_LINE_LENGTH)
    for name, (x, y) in zip(("NOSE_RIGHT_SIDE", "NOSE_LEFT_SIDE", "NOSE_CENTER", "PYLONL"), corners):
        line(collection, name, x, y, BODY_TOP - CORNER_LINE_LENGTH, BODY_TOP)
    if INCLUDE_COCKPIT_LINE:
        corners = [(-0.22, -0.22, COCKPIT_LINE_Z), (-0.22, 0.22, COCKPIT_LINE_Z),
                   (0.22, 0.22, COCKPIT_LINE_Z), (0.22, -0.22, COCKPIT_LINE_Z)]
        mesh_object(collection, "COCKPIT", corners,
                    [(0, 1), (1, 2), (2, 3), (3, 0)], [], kind="COLLISION_LINE")


def build(overwrite=False):
    if bpy.context.mode != "OBJECT" or bpy.context.scene.objects:
        raise RuntimeError("Open an empty Blender scene in Object Mode before building")
    paths = (SHAPES / "cargo_test_visual.edm", SHAPES / "cargo_test_collision.edm",
             SHAPES / "Sources/cargo_test.blend")
    if not overwrite and any(p.exists() for p in paths):
        raise FileExistsError("Cargo Test outputs exist; use build(overwrite=True) to replace them")

    visual = bpy.data.collections.new("EXPORT_VISUAL")
    collision = bpy.data.collections.new("EXPORT_COLLISION")
    bpy.context.scene.collection.children.link(visual)
    bpy.context.scene.collection.children.link(collision)
    make_visual(visual)
    make_collision(collision)
    add_rope_rig(visual, collision)
    layers = bpy.context.view_layer.layer_collection.children
    for path, shown in ((paths[0], visual.name), (paths[1], collision.name)):
        for layer in layers:
            layer.exclude = layer.name != shown
            if layer.name == shown:
                layer.hide_viewport = False
        result = bpy.ops.edm.export(filepath=str(path), check_existing=not overwrite)
        if "FINISHED" not in result or not path.exists() or not path.stat().st_size:
            raise RuntimeError(f"EDM export failed: {path}: {result}")
        print(f"Exported {path} ({path.stat().st_size} bytes)")
    for layer in layers:
        layer.exclude = layer.name == collision.name
    bpy.context.scene.name = "Cargo_Test"
    bpy.ops.wm.save_as_mainfile(filepath=str(paths[2]), check_existing=not overwrite)
    print(f"Saved {paths[2]}")
    return paths


if __name__ == "__main__":
    build()
