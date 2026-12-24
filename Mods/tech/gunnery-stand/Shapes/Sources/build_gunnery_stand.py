"""Build gunnery_stand.edm: a Combined Arms controllable test gun with the sight on the barrel axis.

Run: blender -b --python build_gunnery_stand.py

Layout (Blender: X forward, Y left, Z up; DCS: x forward, y up, z right):
  base box on the ground, azimuth control (argument 0, -1..1 = -180..+180 deg about Z, positive left),
  elevation control under it (argument 1, -1..1 = -90..+90 deg, positive nose up), barrel along +X.
  POINT_GUN (launcher muzzle) and POINT_SIGHT (Combined Arms gunner camera, GT.WS.pointer) sit at the
  same spot on the barrel axis just ahead of the muzzle, so the sight line equals the bore line.
  CENTER_POINT (GT.WS.center) is the static elevation pivot. One COLLISION_SHELL covers base and turret.
"""
import math
import os
import pathlib
import sys

import bpy
from mathutils import Quaternion

SOURCES = pathlib.Path(__file__).resolve().parent
SHAPES = SOURCES.parent
ROOT = pathlib.Path(os.environ.get("OPSDCS_ROOT", str(SOURCES.parents[4])))
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts/blender"))
import edm_snippets  # noqa: E402

EDM = SHAPES / "gunnery_stand.edm"
AZ_PIVOT = (0.0, 0.0, 1.0)      # top of the base
EL_PIVOT = (0.0, 0.0, 1.5)      # trunnion height
BARREL_LENGTH = 3.0
MUZZLE = (BARREL_LENGTH + 0.15, 0.0, EL_PIVOT[2])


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


def box(collection, name, center, size, mat=None, special=None, parent=None):
    x, y, z = center
    dx, dy, dz = (s / 2 for s in size)
    verts = [(x + a * dx, y + b * dy, z + c * dz) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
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
    if parent:
        bpy.context.view_layer.update()  # matrix_world of new objects is stale until updated
        obj.parent = parent
        obj.matrix_parent_inverse = parent.matrix_world.inverted()
    return obj


def empty(collection, name, location, special=None, parent=None):
    obj = bpy.data.objects.new(name, None)
    collection.objects.link(obj)
    obj.location = location
    obj.rotation_mode = "QUATERNION"
    if special:
        obj.EDMProps.SPECIAL_TYPE = special
    if parent:
        bpy.context.view_layer.update()  # matrix_world of new objects is stale until updated
        obj.parent = parent
        obj.matrix_parent_inverse = parent.matrix_world.inverted()
    return obj


def rotation_keys(axis, sign, max_deg):
    """Quaternion keys at argument values -1, -0.5, 0, 0.5, 1 (keys at most 90 deg apart)."""
    vector = {"Y": (0.0, 1.0, 0.0), "Z": (0.0, 0.0, 1.0)}[axis]
    return {a: tuple(Quaternion(vector, sign * math.radians(max_deg * a)))
            for a in (-1.0, -0.5, 0.0, 0.5, 1.0)}


def main():
    bpy.ops.wm.read_homefile(use_empty=True)
    collection = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(collection)
    grey = material("GS_Grey", (0.35, 0.37, 0.36))
    orange = material("GS_Orange", (0.85, 0.35, 0.05))

    box(collection, "GS_Base", (0, 0, 0.5), (2.4, 2.4, 1.0), grey)
    box(collection, "GS_Body", (0, 0, 0.9), (2.6, 2.6, 1.8), special="COLLISION_SHELL")
    empty(collection, "CENTER_POINT", EL_PIVOT, special="CONNECTOR")

    az = empty(collection, "GS_Aim_Azimuth", AZ_PIVOT)
    box(collection, "GS_Turret", (0, 0, 1.25), (1.2, 1.2, 0.5), grey, parent=az)
    el = empty(collection, "GS_Aim_Elevation", EL_PIVOT, parent=az)
    box(collection, "GS_Barrel", (BARREL_LENGTH / 2, 0, EL_PIVOT[2]), (BARREL_LENGTH, 0.16, 0.16), orange, parent=el)
    box(collection, "GS_Trunnion", EL_PIVOT, (0.5, 0.6, 0.4), orange, parent=el)
    empty(collection, "POINT_GUN", MUZZLE, special="CONNECTOR", parent=el)
    empty(collection, "POINT_SIGHT", MUZZLE, special="CONNECTOR", parent=el)

    edm_snippets.key_argument(az, 0, "Aim_Azimuth", "rotation_quaternion", rotation_keys("Z", 1, 180))
    edm_snippets.key_argument(el, 1, "Aim_Elevation", "rotation_quaternion", rotation_keys("Y", -1, 90))

    bounds = empty(collection, "GS_Bounds", (0, 0, 1.5))
    bounds.empty_display_type = "CUBE"
    bounds.scale = (4.0, 4.0, 2.0)
    bounds.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"

    result = bpy.ops.edm.export(filepath=str(EDM), check_existing=False)
    if result != {"FINISHED"} or not EDM.is_file() or not EDM.stat().st_size:
        raise RuntimeError(f"Export failed: {EDM}")
    print(f"Exported {EDM} ({EDM.stat().st_size} bytes)")
    blend = SOURCES / "gunnery_stand.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend), copy=True)
    print(f"Saved {blend}")


if __name__ == "__main__":
    main()
