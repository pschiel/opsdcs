"""Build a separate ground-resting MiG-21MF chute from the source canopy UV mesh.

Skill: dcs-edm (references/tobsen-legacy-to-official-edm.md).

Set MIG21MF_SOURCE_DIR to the mod's Shapes/Sources folder. Keep the chute
texture in Shapes/LandedChute/Textures. Run in Blender with the official EDM
exporter. Outputs Shapes/LandedChute/vwv_mig21mf-landed-chute.blend and
Shapes/vwv_mig21mf-landed-chute.edm; never changes the supplied aircraft .blend.
Pass ``-- --overwrite`` to rebuild the already generated landed-chute files.
"""

import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Vector


SOURCES = Path(os.environ["MIG21MF_SOURCE_DIR"]).expanduser().resolve()
SHAPES = SOURCES.parent
CHUTE_SOURCE = SHAPES / "LandedChute"
ORIGINAL = SOURCES / "vwv_mig21mf.blend"
TEXTURE = CHUTE_SOURCE / "Textures" / "MiG21MF_BrakeChute.dds"
BLEND = CHUTE_SOURCE / "vwv_mig21mf-landed-chute.blend"
EDM = SHAPES / "vwv_mig21mf-landed-chute.edm"
NAME = "MiG21_BrakeChute_Chute"


def edm_material(name, image):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    material.node_tree.nodes.clear()
    root = os.environ.get("OPSDCS_ROOT")
    if not root:
        raise RuntimeError("Set OPSDCS_ROOT to the repository containing edm_snippets")
    sys.path.insert(0, str(Path(root) / "skills/dcs-edm/scripts/blender"))
    import edm_snippets

    shader = edm_snippets.create_material_node(material)
    output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
    source = material.node_tree.nodes.new("ShaderNodeTexImage")
    source.image = image
    material.node_tree.links.new(source.outputs["Color"], shader.inputs["Base Color"])
    material.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    material.diffuse_color = (0.9, 0.85, 0.7, 1.0)
    return material


def cord(collection, name, start, end, radius, material):
    a, b = Vector(start), Vector(end)
    direction = (b - a).normalized()
    across = direction.cross(Vector((0, 0, 1)))
    if across.length < 0.01:
        across = direction.cross(Vector((0, 1, 0)))
    across.normalize()
    upward = direction.cross(across).normalized()
    sides = 6
    vertices = [tuple(center + radius * (math.cos(2 * math.pi * i / sides) * across
                                       + math.sin(2 * math.pi * i / sides) * upward))
                for center in (a, b) for i in range(sides)]
    faces = [tuple(reversed(range(sides))), tuple(range(sides, 2 * sides))]
    faces += [(i, (i + 1) % sides, (i + 1) % sides + sides, i + sides)
              for i in range(sides)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    uv = mesh.uv_layers.new(name="UVMap")
    for loop in uv.data:
        loop.uv = (0.97, 0.50)  # Dark line area of the same chute atlas.
    mesh.materials.append(material)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


def build():
    overwrite = "--overwrite" in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else False
    if not overwrite and (BLEND.exists() or EDM.exists()):
        raise FileExistsError("Landed chute already exists; pass -- --overwrite to rebuild it")
    if not ORIGINAL.is_file() or not TEXTURE.is_file():
        raise FileNotFoundError("Missing the original .blend or extracted brake-chute DDS")
    if not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError("Enable the official ED EDM exporter")

    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.open_mainfile(filepath=str(ORIGINAL))
    scene = bpy.context.scene
    scene.frame_set(100)
    original = bpy.data.objects[NAME]
    evaluated = original.evaluated_get(bpy.context.evaluated_depsgraph_get())
    source = evaluated.to_mesh(preserve_all_data_layers=True, depsgraph=bpy.context.evaluated_depsgraph_get())
    try:
        world = [evaluated.matrix_world @ vertex.co for vertex in source.vertices]
        faces = [tuple(face.vertices) for face in source.polygons]
        source_uv = source.uv_layers.active
        if source_uv is None:
            raise ValueError("Original chute has no UV map")
        face_uvs = [tuple(tuple(source_uv.data[face.loop_start + i].uv)
                          for i in range(face.loop_total)) for face in source.polygons]
    finally:
        evaluated.to_mesh_clear()

    # The source chute opens along -Y. Lay its X/Z cross section onto the
    # ground; retain a shallow vertical relief from its original axial depth.
    center_x = (min(v.x for v in world) + max(v.x for v in world)) * 0.5
    center_y = (min(v.z for v in world) + max(v.z for v in world)) * 0.5
    front = min(v.y for v in world)
    depth = max(v.y for v in world) - front

    def lift(x, y):
        radius = math.hypot(x, y)
        center_weight = max(0.0, 1.0 - (radius / 2.3) ** 2)
        irregularity = 0.5 + 0.5 * math.sin(2.7 * x + 1.4 * y) * math.cos(2.1 * y - 0.6 * x)
        return 0.012 + 0.08 * (0.35 + 0.65 * center_weight) * irregularity

    def flatten(point):
        x, y = point.x - center_x, point.z - center_y
        angle = math.atan2(y, x)
        radius = math.hypot(x, y)
        pleat = min(radius / 1.8, 1)
        ripple = pleat * (0.019 * math.sin(10 * angle + 2 * radius)
                          + 0.006 * math.sin(17 * angle - 2.5 * radius))
        return (x, y, 0.045 + 0.075 * (point.y - front) / depth + ripple + lift(x, y))

    vertices = [flatten(vertex) for vertex in world]
    bpy.ops.wm.read_homefile(use_empty=True)
    scene = bpy.context.scene
    scene.name = "MiG21MF_Landed_Chute"
    scene.unit_settings.system = "METRIC"
    scene.frame_set(100)
    export = bpy.data.collections.new("EXPORT")
    scene.collection.children.link(export)

    image = bpy.data.images.load(str(TEXTURE))
    image.filepath = "//Textures/MiG21MF_BrakeChute.dds"
    fabric = edm_material("MiG21MF_BrakeChute", image)
    lines = edm_material("MiG21MF_BrakeChute_Lines", image)

    mesh = bpy.data.meshes.new("Landed_Chute_Fabric")
    mesh.from_pydata(vertices, [], faces)
    uv = mesh.uv_layers.new(name="UVMap")
    for face, coordinates in zip(mesh.polygons, face_uvs):
        for index, value in enumerate(coordinates):
            uv.data[face.loop_start + index].uv = value
    mesh.materials.append(fabric)
    mesh.update()
    canopy = bpy.data.objects.new("Landed_Chute_Canopy", mesh)
    export.objects.link(canopy)

    anchor = (3.05, 0, 0.065)
    render_meshes = [canopy]
    for index in range(12):
        angle = 2 * math.pi * index / 12
        rim = max(vertices, key=lambda v: math.cos(angle) * v[0] + math.sin(angle) * v[1])
        render_meshes.append(cord(export, f"Landed_Shroud_{index:02d}",
                                  (rim[0], rim[1], rim[2] + 0.012), anchor, 0.006, lines))
    render_meshes.append(cord(export, "Landed_Tow_Line", anchor,
                              (4.05, 0.06, 0.060), 0.012, lines))

    import edm_snippets
    plan = edm_snippets.plan_swept_bounds(render_meshes, [100], padding=0.08)
    edm_snippets.scaffold_bounds(export, "Landed_Chute_Bounds", plan)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    result = edm_snippets.smoke_test_export(str(EDM), overwrite=overwrite)
    if result["result"] != "FINISHED":
        raise RuntimeError(f"EDM export failed: {result}")
    print("LANDED_CHUTE_OK", BLEND, EDM, "bytes", result["size"],
          "faces", len(mesh.polygons), "bounds", plan["size"],
          "preflight", result["preflight"]["counts"])


if __name__ == "__main__":
    build()
