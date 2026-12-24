"""Build missile_stand.edm (launcher with four rails) and missile_stand_sam.edm (its missile).

Run: blender -b --python build_missile_stand.py   (Blender 4.5 with the official EDM exporter)

Axes (Blender: X forward, Y left, Z up; DCS: x forward, y up, z right).
Launcher: base on the ground, azimuth control (argument 0, -1..1 = -180..+180 deg about Z, positive
  left), elevation control under it (argument 1, -1..1 = -90..+90 deg, positive nose up).
  POINT_MISSILE_01..04 (GT.WS LN.BR) are the missile origins on the rails, POINT_SIGHT is GT.WS.pointer,
  CENTER_POINT (GT.WS.center) is the static elevation pivot. One COLLISION_SHELL covers base and turret.
Missile: origin at the middle, nose at +1.6 m, tail at -1.6 m (X_back in Database/stand_sam.lua).
This script is the only source of both models.
"""
import math
import os
import pathlib
import sys

import bpy
from mathutils import Matrix, Quaternion

SOURCES = pathlib.Path(__file__).resolve().parent
SHAPES = SOURCES.parent
ROOT = pathlib.Path(os.environ.get("OPSDCS_ROOT", str(SOURCES.parents[4])))
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts/blender"))
import edm_snippets  # noqa: E402

AZ_PIVOT = (0.0, 0.0, 1.0)
EL_PIVOT = (0.0, 0.0, 2.0)
RAIL_Y = (0.9, 0.3, -0.3, -0.9)  # POINT_MISSILE_01..04, left to right
RAIL_LENGTH = 3.0
MISSILE_X = 0.4                  # missile origin ahead of the elevation pivot
MISSILE_Z = EL_PIVOT[2] + 0.35
MISSILE_LENGTH = 3.2
MISSILE_RADIUS = 0.105


def new_scene():
    bpy.ops.wm.read_homefile(use_empty=True)
    collection = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(collection)
    return collection


def material(name, color):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(mat)
    shader.inputs["Base Color"].default_value = (*color, 1)
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    mat.diffuse_color = (*color, 1)
    return mat


def attach(obj, parent):
    if parent:
        bpy.context.view_layer.update()  # matrix_world of new objects is stale until updated
        obj.parent = parent
        obj.matrix_parent_inverse = parent.matrix_world.inverted()


def mesh_object(collection, name, verts, faces, mat=None, special=None, parent=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    if mat:
        mesh.uv_layers.new(name="UVMap")
        mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if special:
        obj.EDMProps.SPECIAL_TYPE = special
    attach(obj, parent)
    return obj


def box(collection, name, center, size, mat=None, special=None, parent=None):
    x, y, z = center
    dx, dy, dz = (s / 2 for s in size)
    verts = [(x + a * dx, y + b * dy, z + c * dz) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return mesh_object(collection, name, verts, faces, mat, special, parent)


def body_of_revolution(collection, name, profile, mat, sides=16):
    """Closed body along X from (x, radius) rings ordered tail to nose."""
    verts = [(x, r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides))
             for x, r in profile for i in range(sides)]
    faces = []
    for ring in range(len(profile) - 1):
        a, b = ring * sides, (ring + 1) * sides
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((a + i, a + j, b + j, b + i))
    last = (len(profile) - 1) * sides
    faces.append(tuple(reversed(range(sides))))          # tail cap, faces -X
    faces.append(tuple(last + i for i in range(sides)))  # nose cap, faces +X
    return mesh_object(collection, name, verts, faces, mat)


def empty(collection, name, location, special=None, parent=None):
    obj = bpy.data.objects.new(name, None)
    collection.objects.link(obj)
    obj.location = location
    obj.rotation_mode = "QUATERNION"
    if special:
        obj.EDMProps.SPECIAL_TYPE = special
    attach(obj, parent)
    return obj


def bounds(collection, center, half_size):
    obj = empty(collection, "Bounds", center)
    obj.empty_display_type = "CUBE"
    obj.scale = half_size
    obj.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"


def rotation_keys(axis, sign, max_deg):
    """Quaternion keys at argument values -1, -0.5, 0, 0.5, 1 (keys at most 90 deg apart)."""
    vector = {"Y": (0.0, 1.0, 0.0), "Z": (0.0, 0.0, 1.0)}[axis]
    return {a: tuple(Quaternion(vector, sign * math.radians(max_deg * a)))
            for a in (-1.0, -0.5, 0.0, 0.5, 1.0)}


def check_outward(collection):
    """Every closed mesh must have outward faces (positive signed volume)."""
    for obj in collection.objects:
        if obj.type != "MESH":
            continue
        obj.data.calc_loop_triangles()
        volume = 0.0
        for tri in obj.data.loop_triangles:
            a, b, c = (obj.data.vertices[i].co for i in tri.vertices)
            volume += a.dot(b.cross(c)) / 6
        if volume <= 0:
            raise RuntimeError(f"{obj.name}: faces point inward (volume {volume:.4f})")


def export(collection, name):
    check_outward(collection)
    path = SHAPES / f"{name}.edm"
    result = bpy.ops.edm.export(filepath=str(path), check_existing=False)
    if result != {"FINISHED"} or not path.is_file() or not path.stat().st_size:
        raise RuntimeError(f"Export failed: {path}")
    print(f"Exported {path} ({path.stat().st_size} bytes)")


def build_stand():
    collection = new_scene()
    grey = material("MS_Grey", (0.35, 0.37, 0.36))
    orange = material("MS_Orange", (0.85, 0.35, 0.05))

    box(collection, "MS_Base", (0, 0, 0.5), (2.4, 2.4, 1.0), grey)
    box(collection, "MS_Body", (0, 0, 1.1), (2.6, 2.6, 2.2), special="COLLISION_SHELL")
    empty(collection, "CENTER_POINT", EL_PIVOT, special="CONNECTOR")

    az = empty(collection, "MS_Aim_Azimuth", AZ_PIVOT)
    box(collection, "MS_Turret", (0, 0, 1.45), (1.2, 1.2, 0.9), grey, parent=az)
    el = empty(collection, "MS_Aim_Elevation", EL_PIVOT, parent=az)
    box(collection, "MS_Beam", (EL_PIVOT[0], 0, EL_PIVOT[2]), (0.4, 2.2, 0.3), orange, parent=el)
    for i, y in enumerate(RAIL_Y, start=1):
        box(collection, f"MS_Rail_{i:02d}", (MISSILE_X, y, EL_PIVOT[2] + 0.19),
            (RAIL_LENGTH, 0.08, 0.08), grey, parent=el)
        empty(collection, f"POINT_MISSILE_{i:02d}", (MISSILE_X, y, MISSILE_Z), special="CONNECTOR", parent=el)
    empty(collection, "POINT_SIGHT", (RAIL_LENGTH, 0, MISSILE_Z), special="CONNECTOR", parent=el)

    edm_snippets.key_argument(az, 0, "Aim_Azimuth", "rotation_quaternion", rotation_keys("Z", 1, 180))
    edm_snippets.key_argument(el, 1, "Aim_Elevation", "rotation_quaternion", rotation_keys("Y", -1, 90))
    bounds(collection, (0, 0, 2.0), (4.0, 4.0, 3.0))
    export(collection, "missile_stand")


def build_missile():
    collection = new_scene()
    white = material("MS_Missile_White", (0.8, 0.8, 0.78))
    red = material("MS_Missile_Red", (0.6, 0.05, 0.03))
    half = MISSILE_LENGTH / 2
    r = MISSILE_RADIUS
    body_of_revolution(collection, "MS_Missile_Body",
                       [(-half, r * 0.9), (-half + 0.1, r), (half - 0.6, r),
                        (half - 0.3, r * 0.7), (half, r * 0.08)], white)
    # Fins in an X (rotated 45 deg about the axis): straight down, the lower fin would cut through the rail.
    x_fins = Matrix.Rotation(math.radians(45), 4, "X")
    for name, x, chord, span in (("Wing", -half + 0.3, 0.45, 0.5), ("Canard", half - 0.75, 0.2, 0.36)):
        box(collection, f"MS_{name}_H", (x, 0, 0), (chord, span, 0.012), red).data.transform(x_fins)
        box(collection, f"MS_{name}_V", (x, 0, 0), (chord, 0.012, span), red).data.transform(x_fins)
    bounds(collection, (0, 0, 0), (2.0, 0.5, 0.5))
    export(collection, "missile_stand_sam")


if __name__ == "__main__":
    build_stand()
    build_missile()
