"""Nozzles of the SPM in the black rear panel under the hatch (build_kitt_animations.py, add_hatch_sides): a recess
across the panel with two groups of 4 x 2 nozzles and a grille of 5 chrome bars between them.

All parts are built in the frame of the rear panel: x into the car (the panel is at x = 0), y to the left, z up along
the panel, origin in the middle of the panel. The recess makes room: the panel moves with the hatch, so only the red
lips of the nozzles and the front of the bars reach the panel. The panel and the recess have the body paint
(CarPaint_Black) and are two-sided: from the trunk, the recess is a closed box.

Glow at night: an additive copy of the red rings and the dark inside of every nozzle, one brightness for all
(GLOW, like the scanner in build_kitt_animations.py: glow = Base Color (linear) * Emissive Value * 5).

Alone, it builds a test model of the rear panel, at the origin for ModelViewer:
    blender -b --python-exit-code 1 --python build_kitt_nozzles.py -- <folder>
Writes  <folder>/kitt_nozzles_test.edm, and the RoughMet images to the mod's Textures/. The body paint comes from
<KITT_WORK>/kitt.blend; the glow is on argument TEST_GLOW_ARG.
"""

import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCE.parents[4])))
sys.path[:0] = [str(SOURCE), str(ROOT / "skills/dcs-edm/scripts/blender")]
import build_kitt_textures as textures
import edm_snippets as edm

# Layout in metres: the panel is 1.368 x 0.20 (build_kitt_animations.py)
PITCH = 0.08                 # between the nozzles, sideways and between the two rows
GRILLE_WIDTH = 0.56
RECESS = (1.30, 0.17, 0.07)  # width, height, depth of the opening in the panel
RECESS_ROUND, RECESS_SEGMENTS = 0.025, 6  # radius of its corners

# One nozzle: its profile from the back of the sleeve to the inside of the inner tube, as (depth, radius, part).
# depth: metres into the car from the panel, radius: from the nozzle's axis. Turned around the axis.
NOZZLE_PROFILE = (
    (0.068, 0.025, "sleeve"), (0.020, 0.028, "sleeve"),                  # metal sleeve, a short cone
    (0.020, 0.028, "ring"), (0.014, 0.031, "ring"), (0.008, 0.0335, "ring"),
    (0.003, 0.0335, "ring"), (0.000, 0.031, "ring"), (-0.001, 0.027, "ring"),
    (0.000, 0.024, "ring"), (0.004, 0.0225, "ring"), (0.025, 0.021, "ring"),  # outer ring, rounded lip, inside
    (0.025, 0.021, "dark"), (0.025, 0.0155, "dark"),                     # floor between the rings
    (0.025, 0.0155, "inner"), (0.0115, 0.0155, "inner"), (0.0095, 0.0145, "inner"),
    (0.0095, 0.0130, "inner"), (0.0115, 0.0120, "inner"),                # inner tube with its rim
    (0.0115, 0.0120, "core"), (0.040, 0.0120, "core"), (0.040, 0.0, "core"),  # inside of the inner tube
)
NOZZLE_SEGMENTS = 24
# Grille: bars across GRILLE_WIDTH, as tall as both nozzle rows, from BAR_FRONT behind the panel to the back wall of
# the recess. Their edges are rounded, except at the back, where they sit on the wall and are open.
BARS, BAR_HEIGHT, BAR_FRONT, BAR_ROUND = 5, 0.016, 0.003, 0.004

# Materials: base color (linear), roughness, metallic
MATERIALS = {
    "Nozzle_Chrome": ((0.9, 0.9, 0.9), 0.15, 1.0),
    "Nozzle_Sleeve": ((0.6, 0.6, 0.6), 0.35, 1.0),
    "Nozzle_Red": ((0.45, 0.02, 0.02), 0.35, 0.0),
    "Nozzle_Dark": ((0.01, 0.01, 0.01), 0.7, 0.0),
}
PARTS = {"sleeve": "Nozzle_Sleeve", "ring": "Nozzle_Red", "dark": "Nozzle_Dark", "inner": "Nozzle_Red",
         "core": "Nozzle_Dark"}
PAINT = "CarPaint_Black"  # the body paint of kitt.edm
GLOW_PARTS = ("inner", "core")  # only the inner tube and its inside glow; the outer ring stays unlit
GLOW = (0.25, (1.0, 0.03, 0.01))  # Emissive Value and color at argument 1; at night 2.0 burns out to white
GLOW_OFFSET = 0.0003             # metres along the normals, so that the copy does not flicker against the nozzle
TEST_GLOW_ARG = 634


def material(name):
    """Default EDM material with one base color, roughness and metallic (MATERIALS)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    color, roughness, metallic = MATERIALS[name]
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    tree = result.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(result)
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    shader.inputs["Base Color"].default_value = (*color, 1)
    file = f"kitt_rm_{name.lower()}.png"
    textures.write_color(file, (1.0, roughness, metallic, 1.0))
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(str(textures.TEXTURES / file), check_existing=True)
    node.image.colorspace_settings.name = "Non-Color"
    tree.links.new(node.outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
    return result


def glow_material(name="Nozzle_Glow"):
    """Additive material: the glow rises evenly from argument 0 to 1 (GLOW)."""
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    tree = result.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(result)
    shader.transparency = "SUM_BLENDING_SI"
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    strength, color = GLOW
    shader.inputs["Emissive"].default_value = (1, 0, 0, 1)  # not visible; black selects another shader
    # Value and color keyed on the same argument, as the scanner glow (glow_material in build_kitt_animations.py)
    value, base = shader.inputs["Emissive Value"], shader.inputs["Base Color"]
    for frame, level in ((0, 0.0), (100, 0.0), (200, strength)):
        value.default_value = level
        base.default_value = (*color, 1)
        value.keyframe_insert("default_value", frame=frame)
        base.keyframe_insert("default_value", frame=frame)
    for layer in tree.animation_data.action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for key in curve.keyframe_points:
                        key.interpolation = "LINEAR"
    return result


def new_object(export, name, data, materials):
    """Mesh object from a bmesh with a UV layer."""
    uv = data.loops.layers.uv.active or data.loops.layers.uv.new("UVMap")
    for face in data.faces:
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co.y, loop.vert.co.z)  # the exporter needs UVs
    obj = bpy.data.objects.new(name, bpy.data.meshes.new(name))
    data.to_mesh(obj.data)
    data.free()
    for item in materials:
        obj.data.materials.append(item)
    export.objects.link(obj)
    return obj


def nozzle_centers():
    """Centers (y, z) of the 16 nozzles: two groups of 4 x 2, each in the middle between the side wall of the recess
    and the end of the grille."""
    middle = (RECESS[0] + GRILLE_WIDTH) / 4
    return [(side * (middle + (column - 1.5) * PITCH), row * PITCH)
            for side in (1, -1) for column in range(4) for row in (0.5, -0.5)]


def nozzle_mesh(parts, slots=None):
    """bmesh of the 16 nozzles, only the given parts of NOZZLE_PROFILE, turned around each nozzle's axis (x). Faces
    face out of the material; material index: slots[part], or the position of the part in parts."""
    slots = slots or {part: index for index, part in enumerate(parts)}
    data = bmesh.new()
    for cy, cz in nozzle_centers():
        rings = []
        for depth, radius, _ in NOZZLE_PROFILE:
            ring = []
            for step in range(NOZZLE_SEGMENTS):
                angle = 2 * math.pi * step / NOZZLE_SEGMENTS
                ring.append(data.verts.new((depth, cy + radius * math.cos(angle), cz + radius * math.sin(angle))))
            rings.append(ring)
        for index in range(len(NOZZLE_PROFILE) - 1):
            a, b = NOZZLE_PROFILE[index], NOZZLE_PROFILE[index + 1]
            if b[2] != a[2] or a[2] not in parts:
                continue  # a new part starts at the same point: its own vertices, a sharp edge
            for step in range(NOZZLE_SEGMENTS):
                following = (step + 1) % NOZZLE_SEGMENTS
                face = data.faces.new((rings[index][step], rings[index][following],
                                       rings[index + 1][following], rings[index + 1][step]))
                face.material_index = slots[a[2]]
                face.smooth = True
    bmesh.ops.delete(data, geom=[v for v in data.verts if not v.link_faces], context="VERTS")
    # The profile turns the same way everywhere. Its lip (depth -0.001, the point nearest the viewer) must face -x.
    data.normal_update()
    lip = min(data.faces, key=lambda face: face.calc_center_median().x)
    if lip.normal.x > 0:
        for face in data.faces:
            face.normal_flip()
        data.normal_update()  # the vertex normals too: the glow copy moves along them
    return data


def add_nozzles(export, name="Nozzles"):
    parts = list(dict.fromkeys(part for _, _, part in NOZZLE_PROFILE))
    names = list(dict.fromkeys(PARTS[part] for part in parts))  # one slot per material
    slots = {part: names.index(PARTS[part]) for part in parts}
    return new_object(export, name, nozzle_mesh(parts, slots), [material(item) for item in names])


def add_glow(export, argument, name="Nozzle_Glow"):
    """Additive copy of the GLOW_PARTS, GLOW_OFFSET in front of them."""
    data = nozzle_mesh(list(GLOW_PARTS))
    normals = {vert: vert.normal.copy() for vert in data.verts}
    for vert, normal in normals.items():
        vert.co += normal * GLOW_OFFSET
    for face in data.faces:
        face.material_index = 0
    obj = new_object(export, name, data, [glow_material()])
    obj.EDMProps.EMISSIVE_ARG = obj.EDMProps.COLOR_ARG = argument
    return obj


def add_grille(export, name="Grille"):
    """BARS chrome bars from BAR_FRONT behind the panel to the back wall of the recess, rounded except at the back."""
    data = bmesh.new()
    pitch = 2 * PITCH / BARS
    back = RECESS[2]
    depth = back - BAR_FRONT
    for index in range(BARS):
        z = PITCH - pitch * (index + 0.5)
        box = bmesh.ops.create_cube(data, size=1.0)["verts"]
        bmesh.ops.scale(data, vec=(depth, GRILLE_WIDTH, BAR_HEIGHT), verts=box)
        bmesh.ops.translate(data, vec=(BAR_FRONT + depth / 2, 0, z), verts=box)
    rounded = [edge for edge in data.edges if not all(abs(vert.co.x - back) < 1e-6 for vert in edge.verts)]
    bmesh.ops.bevel(data, geom=rounded, offset=BAR_ROUND, segments=3, affect="EDGES", profile=0.5)
    # No back faces: they would lie in the plane of the two-sided back wall and flicker through it from the trunk
    on_wall = [face for face in data.faces if all(abs(vert.co.x - back) < 1e-6 for vert in face.verts)]
    bmesh.ops.delete(data, geom=on_wall, context="FACES_ONLY")
    data.normal_update()
    for face in data.faces:
        face.smooth = max(abs(value) for value in face.normal) < 0.999  # only the rounded edges
    return new_object(export, name, data, [material("Nozzle_Chrome")])


def rounded_rectangle(width, height):
    """Points (y, z) around a rectangle with RECESS_ROUND corners, by corner: [[points of corner 1], ...]."""
    corners = []
    for sy, sz, start in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        cy, cz = sy * (width / 2 - RECESS_ROUND), sz * (height / 2 - RECESS_ROUND)
        corners.append([(cy + RECESS_ROUND * math.cos(math.radians(start + 90 * i / RECESS_SEGMENTS)),
                         cz + RECESS_ROUND * math.sin(math.radians(start + 90 * i / RECESS_SEGMENTS)))
                        for i in range(RECESS_SEGMENTS + 1)])
    return corners


def add_panel(export, size, name="Nozzle_Panel"):
    """The rear panel (size: width, height) with the RECESS: a frame around the opening and a box behind it with
    rounded corners. Two-sided: from the trunk, the box is closed."""
    width, height = size
    rw, rh, depth = RECESS
    data = bmesh.new()
    outer = [data.verts.new((0, sy * width / 2, sz * height / 2)) for sy, sz in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    corners = rounded_rectangle(rw, rh)
    front = [[data.verts.new((0, y, z)) for y, z in corner] for corner in corners]
    back = [[data.verts.new((depth, y, z)) for y, z in corner] for corner in corners]
    for k in range(4):
        following = (k + 1) % 4
        for a, b in zip(front[k], front[k][1:]):  # frame: a fan from the outer corner around the round corner
            data.faces.new((outer[k], a, b))
        data.faces.new((outer[k], front[k][-1], front[following][0], outer[following]))
    ring_front = [vert for corner in front for vert in corner]
    ring_back = [vert for corner in back for vert in corner]
    for i in range(len(ring_front)):  # walls
        j = (i + 1) % len(ring_front)
        face = data.faces.new((ring_front[i], ring_front[j], ring_back[j], ring_back[i]))
        face.smooth = True
    data.faces.new(ring_back)
    # The frame and the back face the viewer behind the car (-x), the walls the middle of the recess
    data.normal_update()
    for face in data.faces:
        center = face.calc_center_median()
        wanted = Vector((-1, 0, 0)) if abs(face.normal.x) > 0.5 else Vector((0, -center.y, -center.z))
        if face.normal.dot(wanted) < 0:
            face.normal_flip()
    obj = new_object(export, name, data, [bpy.data.materials[PAINT]])
    obj.EDMProps.TWO_SIDED = True
    return obj


def add_rear(export, size, placement, glow_argument):
    """Panel, nozzles, glow and grille, placed with a matrix from the panel frame."""
    objects = [add_panel(export, size), add_nozzles(export), add_glow(export, glow_argument), add_grille(export)]
    for obj in objects:
        obj.data.transform(placement)
    return objects


def build_test(folder):
    bpy.ops.wm.read_homefile(use_empty=True)
    with bpy.data.libraries.load(str(textures.WORK / "kitt.blend")) as (source, target):
        target.materials = [PAINT]
    export = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(export)
    # The panel tilted as at the hatch opening 0.15 in kitt.edm, at the origin: x forward, z up
    objects = add_rear(export, (1.368, 0.202), Matrix.Rotation(math.radians(-7.7), 4, "Y"), TEST_GLOW_ARG)
    bpy.context.view_layer.update()
    meshes = [obj for obj in objects if obj.type == "MESH"]
    edm.scaffold_bounds(export, "Nozzles_Test_Bounds", edm.plan_swept_bounds(meshes, [100], padding=0.02))
    folder.mkdir(parents=True, exist_ok=True)
    result = edm.smoke_test_export(str(folder / "kitt_nozzles_test.edm"), overwrite=True)
    for issue in result["preflight"]["issues"]:
        print("Preflight:", issue["level"], issue["code"], issue["message"])
    if result["result"] != "FINISHED" or not result["modified"]:
        raise RuntimeError(f"Export {result['result']}: {result.get('error', '')}")
    print(f"Exported {result['filepath']} ({result['size']} bytes)")


if __name__ == "__main__":
    build_test(Path(sys.argv[sys.argv.index("--") + 1]).resolve())
