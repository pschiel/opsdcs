"""Build the separate, ground-resting DebugMod drag chute.

Run with Blender 4.5 and the ED exporter enabled:
    blender -b --python Mods/aircraft/debug-mod/Shapes/Sources/build_debug_mod_landed_chute.py

This script is the only source; it overwrites Shapes/debug-mod_landed-chute.edm.
Blender +Z is up; the ground is Z=0.
This is a static released-chute shape, separate from the animated aircraft EDM.
"""

import math
import os
import sys
from pathlib import Path

import bpy


SOURCES = Path(__file__).resolve().parent
SHAPES = SOURCES.parent
ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCES.parents[4])))
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts/blender"))
import edm_snippets  # noqa: E402

EDM = SHAPES / "debug-mod_landed-chute.edm"
GORES = 12
RADIUS = 1.30


def material(name, rgb):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(mat)
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    mat.diffuse_color = (*rgb, 1)
    return mat


def mesh_object(collection, name, verts, faces, mat, two_sided=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.uv_layers.new(name="UVMap")
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.EDMProps.TWO_SIDED = two_sided
    return obj


def tube(collection, name, start, end, radius, mat):
    # Baked endpoints keep object transforms at identity for EDM export.
    from mathutils import Vector

    a, b = Vector(start), Vector(end)
    direction = (b - a).normalized()
    across = direction.cross(Vector((0, 0, 1)))
    if across.length < 0.01:
        across = direction.cross(Vector((0, 1, 0)))
    across.normalize()
    up = direction.cross(across).normalized()
    sides = 6
    verts = [tuple(center + radius * (math.cos(2 * math.pi * i / sides) * across
                                    + math.sin(2 * math.pi * i / sides) * up))
             for center in (a, b) for i in range(sides)]
    faces = [tuple(reversed(range(sides))), tuple(range(sides, 2 * sides))]
    faces += [(i, (i + 1) % sides, (i + 1) % sides + sides, i + sides)
              for i in range(sides)]
    return mesh_object(collection, name, verts, faces, mat)


def canopy_point(radius, angle, gore):
    # Slightly uneven scallops and shallow wrinkles: spread open, deflated,
    # and touching the ground rather than standing upright like a deployed dome.
    rim = 1 + 0.035 * math.sin(3 * angle + 0.4) + 0.025 * math.cos(5 * angle)
    r = RADIUS * radius * rim
    x = r * math.cos(angle)
    y = r * math.sin(angle) * 0.94
    pleat = math.sin(math.pi * gore) ** 2
    z = 0.035 + 0.095 * math.sin(math.pi * radius) ** 2 * pleat
    z += 0.015 * radius * (1 + math.sin(4 * angle))
    return (x, y, z)


def build():
    if not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError("Enable the official ED EDM exporter in Blender")

    bpy.ops.wm.read_homefile(use_empty=True)
    scene = bpy.context.scene
    scene.name = "DebugMod_Landed_Chute"
    scene.unit_settings.system = "METRIC"
    collection = bpy.data.collections.new("EXPORT")
    scene.collection.children.link(collection)

    orange = material("Chute_Orange", (0.83, 0.19, 0.04))
    cream = material("Chute_Cream", (0.82, 0.77, 0.57))
    cord = material("Chute_Cord", (0.18, 0.16, 0.12))

    # Twelve individually editable fabric gores and a small open crown vent.
    rings = (0.12, 0.27, 0.50, 0.73, 0.91, 1.0)
    for i in range(GORES):
        a = 2 * math.pi * i / GORES
        b = 2 * math.pi * (i + 1) / GORES
        angles = tuple(a + (b - a) * j / 4 for j in range(5))
        vertices = [canopy_point(r, angle, j / 4)
                    for r in rings for j, angle in enumerate(angles)]
        faces = [(k * 5 + j, (k + 1) * 5 + j,
                  (k + 1) * 5 + j + 1, k * 5 + j + 1)
                 for k in range(len(rings) - 1) for j in range(4)]
        mesh_object(collection, f"Landed_Canopy_{i:02d}", vertices, faces,
                    orange if i % 2 == 0 else cream, two_sided=True)

        # Seam piping and suspension lines remain near ground level.
        for k in range(len(rings) - 1):
            p = canopy_point(rings[k], a, 0)
            q = canopy_point(rings[k + 1], a, 0)
            tube(collection, f"Landed_Seam_{i:02d}_{k:02d}",
                 (p[0], p[1], p[2] + 0.006),
                 (q[0], q[1], q[2] + 0.006), 0.005, cord)

        rim = canopy_point(1, (a + b) / 2, 0.5)
        anchor = (2.18 + 0.04 * (i % 3), (i - 5.5) * 0.012, 0.060)
        tube(collection, f"Landed_Shroud_{i:02d}",
             (rim[0], rim[1], rim[2] + 0.018), anchor, 0.007, cord)

    # The parted tow line trails toward where the aircraft was before release.
    tube(collection, "Landed_Tow_Line", (2.2, 0, 0.06), (3.45, 0.04, 0.045),
         0.014, cord)
    tube(collection, "Landed_Line_Gather", (2.17, 0, 0.06),
         (2.28, 0, 0.06), 0.043, cord)

    bounds = bpy.data.objects.new("Landed_Chute_Bounds", None)
    collection.objects.link(bounds)
    bounds.empty_display_type = "CUBE"
    bounds.location = (0.9, 0, 0.16)
    bounds.scale = (5.4, 3.1, 0.44)
    bounds.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"

    result = bpy.ops.edm.export(filepath=str(EDM), check_existing=False)
    if result != {"FINISHED"} or not EDM.is_file() or not EDM.stat().st_size:
        raise RuntimeError(f"Landed chute EDM export failed: {result}")
    print(f"Exported {EDM} ({EDM.stat().st_size} bytes)")


if __name__ == "__main__":
    build()
