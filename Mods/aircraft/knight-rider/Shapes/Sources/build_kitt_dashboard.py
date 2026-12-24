"""Positions of the bars and lamps in the dashboard image, and a test model. build_kitt_dash_lights.py uses the positions
for the lights of Cockpit_KITT.edm.

The test model was the first version of these lights, only with glow, and has a darker unlit image.
Alone, it builds a test model with all bars and rows from <KITT_WORK>/kitt.blend, which it does not save:
    blender -b <KITT_WORK>/kitt.blend --python-exit-code 1 --python build_kitt_dashboard.py -- <folder> [preview] [turn=<degrees>]
Writes  <folder>/kitt_dashboard_test.edm and <folder>/textures/. "preview" gives every bar another value
        at argument 0, to see all steps in one picture. "turn" turns the model for the camera of ModelViewer.

Unlit image: Dashboard_OFF.jpg shows unlit cells and lamps in a bright gray. In sunlight, the glow in front of it
is hardly visible. Their brightness is multiplied by a darker color, so the gaps and soft edges stay. Photos of real
dashboards show colorless unlit cells, so they stay gray. Their yellow lamps are dull yellow when off. The voice box
and the red number windows are not changed yet.

How one argument switches the cells:
- All corners of a cell have the same UV, so the cell shows one point of a small image: black on the left,
  the lit color on the right. Every cell of a bar starts a bit further left than the one before.
- The argument moves the image. Cell after cell reaches the right half and is lit completely, never partly.
  The row of the image is the color, so red and green cells share the argument and the material.
- The image must be linked to Emissive of an additive material: the exporter then also uses it, with its
  movement, as the base texture, and DCS takes the glow of additive materials from there. An opaque material
  ignores the movement: its shader reads the emissive image without it (model/functions/matParams.hlsl).
- A bar is one material, because the argument is in the label of its Mapping node.
"""

import math
import os
import shutil
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import barycentric_transform

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCE.parents[4])))
sys.path[:0] = [str(SOURCE), str(ROOT / "skills/dcs-edm/scripts/blender")]
import build_kitt_textures as textures
import edm_snippets as edm

IMAGE_SIZE = 4096  # Dashboard_OFF.jpg and Dashboard_ON.jpg; all positions below are in its pixels
CELL_WIDTH, CELL_HEIGHT, CELL_PITCH, CELLS = 31, 15, 34, 12  # one printed group has 12 cells
GLOW_OFFSET = 0.0003  # metres in front of the panel, like the scanner

# Left edges of the groups, top edge, color of every cell (r red, g green). Low values are on the left.
RED, GREEN_RED, RED_GREEN = "r" * 12, "g" * 8 + "r" * 4, "r" * 4 + "g" * 8
BARS = {
    "Inlet_Temp": ([126], 1796, GREEN_RED),
    "Mass_Flow": ([126], 1897, GREEN_RED),
    "Fuel_Flow": ([126], 1998, GREEN_RED),
    "Free_Turbine": ([739], 1796, GREEN_RED),
    "EGT": ([739], 1897, GREEN_RED),
    "Main_Oil_Press": ([739], 1998, GREEN_RED),
    "Compressor_Temp": ([1359, 1805], 1461, RED + GREEN_RED),
    "Hyd_Syst_Stress": ([1359, 1805], 1562, RED + GREEN_RED),
    "Volts_DC": ([1359, 1805], 1663, RED + GREEN_RED),
    "Capacity_Status": ([1359, 1805], 1800, RED + RED),
    "Propagation_Delay": ([1359, 1805], 1901, RED + RED),
    "Access": ([1359, 1805], 2002, RED + RED),
    "Approach_Warning": ([492, 938], 3298, RED + RED),
    "Radar_Watts": ([492, 938], 3399, RED + RED),
    "Sensor_Range": ([492, 938], 3500, RED + RED),
    "Fuel_Gallons": ([1563, 2009], 3298, RED_GREEN + GREEN_RED),
    "Mi_Gallons": ([1563, 2009], 3399, RED_GREEN + GREEN_RED),
    "Range_Estimates": ([1563, 2009], 3500, RED_GREEN + GREEN_RED),
}

# Unlit colors (sRGB) instead of the printed gray. First values, to compare in the cockpit.
PRINTED_GRAY = 170
UNLIT = {"cell": (72, 69, 63), "yellow": (78, 66, 22), "text": (14, 46, 50)}
UNLIT_IMAGE = "kitt_dashboard_unlit.png"
# Three lamps above every button of the steering wheel panels.
LAMP_COLUMNS, LAMP_ROWS, LAMPS = (2540, 2761, 3386, 3607), (287, 440, 594, 747, 900), 3
LAMP_PITCH, LAMP_WIDTH, LAMP_HEIGHT = 52.5, 36, 33
# Text display, and the two color fields that the 131 small lamps (Dash_Panel_Lights) use.
YELLOW_FIELD, RED_FIELD = (2835, 2360, 3022, 2550), (3025, 2360, 3212, 2550)
OTHER_UNLIT = (((1050, 780, 1780, 860), "text"), (YELLOW_FIELD, "yellow"), (RED_FIELD, "cell"))

# Rows of red lamps in Dash_Panel_Lights: number of lamps, from the left side of the car to the right.
LAMP_ROW_COUNTS = {"Number": 15, "MPH": 20, "RPM": 30}

# The glow image: one row per color (sRGB, from Dashboard_ON.jpg).
STEP_IMAGE = "kitt_dash_steps.png"
STEP_COLORS = {"r": (232, 8, 8), "g": (16, 232, 48)}
STEP_WIDTH, STEP_ROW = 256, 16
STEP_RANGE = 0.45  # how far the image moves from argument 0 to 1; below 0.5, so that it never wraps

# Only for the test model.
TEST_FIRST_ARG = 100
TEST_BRIGHTNESS_ARG = 99
TEST_GLOW = (0.1, 1.0)  # Emissive Value at brightness argument 0 and 1


def write_png(folder, name, pixels):
    previous, textures.TEXTURES = textures.TEXTURES, folder
    try:
        textures.write_png(name, pixels)
    finally:
        textures.TEXTURES = previous
    return folder / name


def unlit_regions():
    for groups, top, _ in BARS.values():
        yield from ((box, "cell") for box in cell_boxes(groups, top))
    for left in LAMP_COLUMNS:
        for top in LAMP_ROWS:
            for index in range(LAMPS):
                x = left + index * LAMP_PITCH
                yield (x, top, x + LAMP_WIDTH, top + LAMP_HEIGHT), "cell"
    yield from OTHER_UNLIT


def write_unlit_image(folder):
    source = (textures.read_image("Dashboard_OFF.jpg") * 255).round()
    pixels = source.copy()
    for box, color in unlit_regions():
        x0, y0, x1, y1 = (round(value) for value in box)
        part = slice(y0 - 2, y1 + 2), slice(x0 - 2, x1 + 2), slice(3)  # with the soft edge
        pixels[part] = np.minimum(source[part].mean(axis=2, keepdims=True) / PRINTED_GRAY, 1) * UNLIT[color]
    return write_png(folder, UNLIT_IMAGE, pixels.astype(np.uint8))


def write_step_image(folder):
    pixels = np.zeros((STEP_ROW * len(STEP_COLORS), STEP_WIDTH, 4), dtype=np.uint8)
    pixels[..., 3] = 255
    for row, color in enumerate(STEP_COLORS.values()):
        pixels[row * STEP_ROW:(row + 1) * STEP_ROW, STEP_WIDTH // 2:, :3] = color
    return write_png(folder, STEP_IMAGE, pixels)


def step_uv(index, count, color):
    """UV of a cell. It lights up halfway between the values index / count and (index + 1) / count."""
    row = list(STEP_COLORS).index(color)
    return 0.5 - STEP_RANGE * (index + 0.5) / count, 1 - (row + 0.5) / len(STEP_COLORS)


def step_material(name, image_path, arg, start=0.0):
    """Additive material whose image moves with arg. start = value of the bar at argument 0."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    shader.transparency = "SUM_BLENDING_SI"
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    image = tree.nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(image_path), check_existing=True)
    mapping = tree.nodes.new("ShaderNodeMapping")
    mapping.label = f"{arg}_{name}"
    uv = tree.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "UVMap"
    tree.links.new(uv.outputs["UV"], mapping.inputs["Vector"])
    tree.links.new(mapping.outputs["Vector"], image.inputs["Vector"])
    tree.links.new(image.outputs["Color"], shader.inputs["Emissive"])
    location = mapping.inputs["Location"]
    for frame, value in ((0, start), (100, start), (200, 1.0)):
        location.default_value = (value * STEP_RANGE, 0, 0)
        location.keyframe_insert("default_value", frame=frame)
    emissive = shader.inputs["Emissive Value"]
    for frame, value in ((0, TEST_GLOW[0]), (100, TEST_GLOW[0]), (200, TEST_GLOW[1])):
        emissive.default_value = value
        emissive.keyframe_insert("default_value", frame=frame)
    for curve in tree.animation_data.action.fcurves:
        for key in curve.keyframe_points:
            key.interpolation = "LINEAR"
    return material


class Surface:
    """Finds the part of a mesh that shows a rectangle of its image. size = width and height of the image."""

    def __init__(self, obj, size=(IMAGE_SIZE, IMAGE_SIZE)):
        mesh = obj.data
        mesh.calc_loop_triangles()
        uvs, normals = mesh.uv_layers.active.data, mesh.corner_normals
        self.triangles = []
        for triangle in mesh.loop_triangles:
            image = [Vector((uvs[i].uv.x * size[0], (1 - uvs[i].uv.y) * size[1], 0)) for i in triangle.loops]
            points = [obj.matrix_world @ mesh.vertices[i].co for i in triangle.vertices]
            directions = [(obj.matrix_world.to_3x3() @ normals[i].vector).normalized() for i in triangle.loops]
            self.triangles.append((image, points, directions))

    def patch(self, box, offset):
        """Polygons (lists of points) of the surface inside box, moved along the normals by offset."""
        return [points for points, _ in self.patch_with_pixels(box, offset)]

    def patch_with_pixels(self, box, offset):
        """Like patch(), but as pairs of the points and their positions in the image."""
        polygons = []
        for image, points, directions in self.triangles:
            polygon = [point.copy() for point in image]
            for axis, limit, sign in ((0, box[0], 1), (0, box[2], -1), (1, box[1], 1), (1, box[3], -1)):
                polygon = clip(polygon, axis, limit, sign)
            if len(polygon) < 3 or area(polygon) < 1e-3:
                continue
            polygons.append(([
                barycentric_transform(p, *image, *points)
                + barycentric_transform(p, *image, *directions).normalized() * offset for p in polygon],
                [tuple(p.xy) for p in polygon]))
        return polygons

    def covered(self, box):
        """Share of box that is on the surface. Above 1: the image is used more than once."""
        total = 0.0
        for image, _, _ in self.triangles:
            polygon = [point.copy() for point in image]
            for axis, limit, sign in ((0, box[0], 1), (0, box[2], -1), (1, box[1], 1), (1, box[3], -1)):
                polygon = clip(polygon, axis, limit, sign)
            if len(polygon) >= 3:
                total += area(polygon)
        return total / ((box[2] - box[0]) * (box[3] - box[1]))


def clip(polygon, axis, limit, sign):
    result = []
    for index, point in enumerate(polygon):
        before = polygon[index - 1]
        a, b = sign * (before[axis] - limit), sign * (point[axis] - limit)
        if (a >= 0) != (b >= 0):
            result.append(before.lerp(point, a / (a - b)))
        if b >= 0:
            result.append(point)
    return result


def area(polygon):
    return abs(sum(a.x * b.y - b.x * a.y for a, b in zip(polygon, polygon[1:] + polygon[:1]))) / 2


def cell_boxes(groups, top):
    return [(left + i * CELL_PITCH, top, left + i * CELL_PITCH + CELL_WIDTH, top + CELL_HEIGHT)
            for left in groups for i in range(CELLS)]


def add_bar(collection, surface, name, material):
    groups, top, colors = BARS[name]
    return add_cells(collection, surface, name, cell_boxes(groups, top), colors, material)


def add_cells(collection, surface, name, boxes, colors, material):
    if len(boxes) != len(colors):
        raise RuntimeError(f"{name}: {len(boxes)} cells, {len(colors)} colors")
    points, faces, uvs = [], [], []
    for index, (box, color) in enumerate(zip(boxes, colors)):
        if abs(surface.covered(box) - 1) > 0.01:
            raise RuntimeError(f"{name}: cell {index} covers {surface.covered(box):.3f} of its box")
        for polygon in surface.patch(box, GLOW_OFFSET):
            faces.append(range(len(points), len(points) + len(polygon)))
            points += polygon
            uvs += [step_uv(index, len(boxes), color)] * len(polygon)
    return add_glow(collection, f"Dash_Bar_{name}", points, faces, uvs, material)


def add_glow(collection, name, points, faces, uvs, material):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        layer.data[loop.index].uv = uvs[loop.vertex_index]
    mesh.materials.append(material)
    mesh.update()
    obj = bpy.data.objects.new(mesh.name, mesh)
    collection.objects.link(obj)
    return obj


def lamp_rows(obj):
    """Return the red lamps of Dash_Panel_Lights by row; a lamp is a list of faces (lists of points and normals)."""
    mesh, uvs = obj.data, obj.data.uv_layers.active.data
    parent = list(range(len(mesh.vertices)))

    def root(vertex):
        while parent[vertex] != vertex:
            parent[vertex] = parent[parent[vertex]]
            vertex = parent[vertex]
        return vertex

    for edge in mesh.edges:
        parent[root(edge.vertices[0])] = root(edge.vertices[1])
    pieces = {}
    for face in mesh.polygons:
        pieces.setdefault(root(face.vertices[0]), []).append(face)
    turn = obj.matrix_world.to_3x3()
    lamps = []
    for faces in pieces.values():
        if not all(RED_FIELD[0] <= uvs[i].uv.x * IMAGE_SIZE <= RED_FIELD[2] for face in faces for i in face.loop_indices):
            continue
        polygons = [[(obj.matrix_world @ mesh.vertices[i].co, (turn @ mesh.vertices[i].normal).normalized())
                     for i in face.vertices] for face in faces]
        points = [point for polygon in polygons for point, _ in polygon]
        lamps.append((sum(points, Vector()) / len(points), polygons))
    lamps.sort(key=lambda lamp: -lamp[0].y)
    # The RPM arc is right of the steering column. Left of it, the row of the number is below the MPH row.
    rows = {"Number": [], "MPH": [], "RPM": []}
    for center, polygons in lamps:
        rows["RPM" if center.y < 0.4 else "Number" if center.z < 0.79 else "MPH"].append(polygons)
    counts = {name: len(row) for name, row in rows.items()}
    if counts != LAMP_ROW_COUNTS:
        raise RuntimeError(f"Lamp rows {counts}, expected {LAMP_ROW_COUNTS}")
    return rows


def add_lamp_row(collection, name, lamps, material):
    points, faces, uvs = [], [], []
    for index, polygons in enumerate(lamps):
        for polygon in polygons:
            faces.append(range(len(points), len(points) + len(polygon)))
            points += [point + normal * GLOW_OFFSET for point, normal in polygon]
            uvs += [step_uv(index, len(lamps), "r")] * len(polygon)
    return add_glow(collection, f"Dash_Row_{name}", points, faces, uvs, material)


def build_test(folder, preview, turn):
    image_folder = folder / "textures"
    image_folder.mkdir(parents=True, exist_ok=True)
    panel = bpy.data.objects["Dash_Panel"]
    bpy.data.collections["EXPORT"].name = "KITT"
    bpy.context.view_layer.layer_collection.children["KITT"].exclude = True
    export = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(export)
    export.objects.link(panel)

    unlit = write_unlit_image(image_folder)
    material = panel.data.materials[0]
    node = edm.find_edm_nodes(material)[0].inputs["Base Color"].links[0].from_node
    node.image = bpy.data.images.load(str(unlit))
    roughmet = "kitt_rm_dash_panel.png"
    shutil.copyfile(textures.TEXTURES / roughmet, image_folder / roughmet)

    steps = write_step_image(image_folder)
    surface = Surface(panel)
    lights = bpy.data.objects["Dash_Panel_Lights"]
    export.objects.link(lights)
    rows = lamp_rows(lights)
    objects = [panel, lights]
    names = [*BARS, *rows]
    for index, name in enumerate(names):
        start = (index + 1) / (len(names) + 1) if preview else 0.0
        arg = TEST_FIRST_ARG + index
        material = step_material(f"Dash_Step_{name}", steps, arg, start)
        if name in rows:
            obj, count = add_lamp_row(export, name, rows[name], material), len(rows[name])
        else:
            obj, count = add_bar(export, surface, name, material), len(BARS[name][2])
        obj.EDMProps.EMISSIVE_ARG = TEST_BRIGHTNESS_ARG
        objects.append(obj)
        print(f"STEPS {arg} {name}: {count} steps, {len(obj.data.polygons)} faces, "
              f"value at argument 0: {start:.3f} = {start * count:.2f} steps")

    # Center the panels at the origin, as ModelViewer turns around it.
    corners = [obj.matrix_world @ Vector(corner) for obj in objects for corner in obj.bound_box]
    middle = sum(corners, Vector()) / len(corners)
    move = Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Translation(-middle)
    for obj in objects:
        obj.data.transform(move @ obj.matrix_world)
        obj.matrix_world = Matrix.Identity(4)
    bpy.context.view_layer.update()
    edm.scaffold_bounds(export, "Dash_Test_Bounds", edm.plan_swept_bounds(objects, [100], padding=0.02))
    result = edm.smoke_test_export(str(folder / "kitt_dashboard_test.edm"), overwrite=True)
    for issue in result["preflight"]["issues"]:
        print("Preflight:", issue["level"], issue["code"], issue["message"])
    if result["result"] != "FINISHED" or not result["modified"]:
        raise RuntimeError(f"Export {result['result']}: {result.get('error', '')}")
    print(f"Exported {result['filepath']} ({result['size']} bytes)")


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:]
    angle = next((float(item[5:]) for item in arguments[1:] if item.startswith("turn=")), 0.0)
    build_test(Path(arguments[0]).resolve(), "preview" in arguments[1:], angle)
