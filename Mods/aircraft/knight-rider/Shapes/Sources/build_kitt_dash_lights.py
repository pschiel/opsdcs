"""Lights of the dashboard, the steering wheel and the roof console, only in Cockpit_KITT.edm: bars, rows of red lamps,
groups of small lamps, buttons, backlights and the voice box, also on the center console. build_kitt.py calls add_dash_lights() before the origin of the cockpit is
moved, and fix_cruise_buttons(), fix_startup_lights() and raise_keys() before it exports kitt.edm.

Every gauge (a bar, a row or a group of lamps) has one argument and two layers in front of the printed cells or lamps:
- Paint: normal material, with the gray of the unlit cells, or a dark red, green or yellow when lit. Additive glow
  cannot cover what is behind it: on the gray alone, red looks pink in daylight. Unlit lamps in groups have a dull
  tint of their color instead of gray (UNLIT_LENS): their lenses are colored.
- Glow: additive material. One argument sets the brightness of all gauges.

How one argument switches the parts of a gauge:
- All corners of a cell or lamp have the same UV, so it shows one point of a small image. The argument moves the image.
- Bars and rows (STEPS): unlit on the left, lit on the right. Every cell starts a bit further left than the one before,
  so they reach the lit half one after another, and each one is lit completely, never partly.
- Groups of up to 3 lamps (STATES): 8 columns, one for every combination: 1 = left, 2 = middle, 4 = right lamp, seen by
  the driver. The argument is the state / 7. The row is the lamp and its color.
- The glow image must be linked to Emissive: the exporter then also uses it, with its movement, as the base texture,
  and DCS takes the glow of additive materials from there. The argument is in the label of the Mapping node, so every
  gauge needs its own materials.

Startup lights also have paint and glow, but only one argument and shared materials: they show a part of the download's
dashboard image, where they are lit. The argument is 0 = off, or LIGHT_START (dark) to 1 (brightest). The paint is
visible from LIGHT_START / 2. The unlit colors are in the base image (build_kitt_textures.py).

Buttons are mostly off, with a dim backlight, and brighter when they are pressed: the argument is 0 to BUTTON_OFF for
the backlight, and BUTTON_START (dark) to 1 (brightest) when pressed. The paint is visible from BUTTON_PAINT. Values
between BUTTON_OFF and BUTTON_START are not used. Some have other lit colors than the download (LIT_COLORS,
CONSOLE_LIT). The buttons of the consoles (CONSOLE_BUTTONS) have their own images. The buttons of the steering wheel
have only glow, with the dashboard image, because their unlit colors are already bright. A key of the keypad has one argument for
its label (only glow) and the colored bar above it. The Coding Spacemap around them only has the same backlight, with
its own argument.

Backlight (LOGO_ARG): the logo of the steering wheel has a weak glow with its own image. Labels (LABELS): the signs MPH
and kRPM are painted darker in the dashboard image (unlit); their glow layer, with one argument each, shows them as in
the download. Normal Self Illumination is too dark for them: DCS cuts it off at 0.1, which is gray at night.
Lit labels (LIT_LABELS): GUIDANCE and SYST. RDY are large bars, and glow alone hardly changes them. Like the buttons, the
argument is 0 to BUTTON_OFF for the dim stage (glow only), and BUTTON_START to 1 when lit: then a paint layer shows the
bar as in the download (visible from BUTTON_PAINT), and the glow follows the dashboard brightness.

Voice box: only glow, so that every cell can have any brightness. The display is the same above and below its middle,
and the side columns are the same. So there are 7 arguments for the middle column and 7 for the side columns, each from
the middle to the ends. Cockpit/Scripts/Systems/Voice.lua sets them.

add_dash_lights() returns the arguments by name; build_kitt_args.py writes them to argument_defs.lua.
"""

import math
from pathlib import Path

import bpy
import build_kitt_animations as animations
import build_kitt_args as registry
import build_kitt_dashboard as dashboard
import build_kitt_roof_panel as roof_panel
import build_kitt_textures as textures
import edm_snippets as edm
import numpy as np
from mathutils import Vector

# Arguments: build_kitt_args.py. The gauges, lamps and voice box cells get the numbers of registry.DASH in order.
BRIGHTNESS_ARG = registry.INTERIOR["dash_brightness"]
LOGO_ARG = registry.INTERIOR["logo_backlight"]
# Labels that light up: the signs MPH and kRPM (boxes: textures.DASH_LABEL_BOXES). The dashboard image has them darker;
# their glow layer shows the download's image there. Argument 0 = dark (no power), 1 = lit; the dim value of the
# device in between. Emissive Value at argument 1, the former backlight.
LABELS = {
    "MPH": (registry.INTERIOR["label_mph"], 0.01),
    "kRPM": (registry.INTERIOR["label_krpm"], 0.01),
}
# Lit labels GUIDANCE and SYST. RDY: Emissive Value of the dim stage at BUTTON_OFF, and when lit at argument 1. The
# devices set an argument from BUTTON_START when lit.
LIT_LABELS = {
    "Guidance": registry.INTERIOR["label_guidance"],
    "Syst_Rdy": registry.INTERIOR["label_syst_rdy"],
}
LIT_LABEL_DIM = 0.005
LABEL_IMAGE = "kitt_dash_labels.png"
KEYPAD_ARG = registry.INTERIOR["keypad"]
# Interior lights (Systems/Lights.lua), argument 0 = off to 1 = brightest. The dome light is the single lamp on the roof
# console, at TRAJECTORY GUIDE: it keeps the argument of that gauge, but it is white, with its own brightness, and a Spot
# light shines down from it. The footwell lights are Spot lights under the dashboard, without a visible lamp.
FOOTWELL_ARG = registry.INTERIOR["footwell"]
DOME_LENS, DOME_LENS_ROUGHMET = (215, 215, 205), (1.0, 0.3, 0.0, 1.0)  # sRGB, frosted lens when off
DOME_GLOW, DOME_GLOW_VALUE = (255, 240, 220), 2.0  # sRGB, Emissive Value at argument 1
INTERIOR_COLOR = (1.0, 0.92, 0.82)  # warm white of the Spot lights
# Spot lights: position, direction, watts at argument 1, range in metres, cone in degrees
DOME_SPOT = 0.01, 400, 1.6, 150  # below the lamp, pointing down
FOOTWELL_SPOTS = {"L": ((0.35, 0.40, 0.66), (0.3, 0, -1)), "R": ((0.35, -0.40, 0.66), (0.3, 0, -1))}
FOOTWELL_SPOT = 300, 0.7, 100  # forward and down: the floor and the pedals, not the seats
GLOW = 1.0  # Emissive Value at brightness 1
PAINT_OFFSET, GLOW_OFFSET = 0.0002, 0.0004  # metres in front of the printed cells and the lamps

# sRGB: glow, and paint of the lit parts. Pure red and green: with some blue, bright green becomes turquoise.
COLORS = {"r": ((255, 0, 0), (150, 2, 2)), "g": ((0, 240, 0), (2, 110, 2)), "y": ((255, 225, 0), (150, 130, 0))}
UNLIT = (0, 0, 0), (170, 170, 170)  # glow, paint as in Dashboard_OFF.jpg: the clear cells of bars and rows
# Paint of unlit lamps in groups (STATES): they have colored lenses (photos of the car), so a dull tint of their color
UNLIT_LENS = {"r": (110, 35, 30), "g": (40, 90, 40), "y": (140, 120, 45)}
LAYERS = "glow", "paint"
IMAGE_WIDTH, ROW = 256, 16
STEP_RANGE = dashboard.STEP_RANGE
STATE_COUNT, LAMPS = 8, 3
STATE_ROWS = [(lamp, color) for lamp in range(LAMPS) for color in COLORS]
STATE_HEIGHT = 16  # rows, so that the image height is a power of 2

ROOF_COLORS = "g" * 12 + "r" * 12  # as they were painted

# Groups of yellow lamps that do not belong to a bar, with the position of their middle lamp.
OTHER_LAMPS = {"Speed": (0.220, 0.563, 0.823), "Guidance": (0.210, 0.605, 0.804),
               "Message": (0.205, 0.560, 0.767), "Number": (0.192, 0.659, 0.765)}
TRAJECTORY = "Trajectory_Guide"
# Buttons on the steering wheel with three lamps above each, from the top left.
BUTTONS = ("5F", "P_Aux", "Turbo_Boost", "6RM", "Ski_Mode", "Laser", "7DLA", "P_Eng",
           "Auto_Roof_L", "Micro_Jam", "8PL1", "Auto_Roof_R", "Silent_Mode", "H6", "Grplg_Hook", "Oil_Slick",
           "Eject_L", "Lic_Plate", "P_Ind", "Eject_R")
BUTTON_LAMP_COLORS = "ryg"  # in the order of the image, which is mirrored on the model: green, yellow, red from the left
# Startup lights and buttons: POWER, AUTO, NORM and PURSUIT below the TVs from the left, and all DASH_LABELS.
MODE_BUTTONS = ("Mode_Power", "Mode_Auto", "Mode_Norm", "Mode_Pursuit")
LIGHTS = (*textures.DASH_LABELS, *MODE_BUTTONS)
LIGHT_OBJECTS = ("Dash_Power_Light", "Kitt_Voice_Button_1", "Kitt_Voice_Button_2")
LIGHT_PAINT_IMAGE, LIGHT_GLOW_IMAGE = "kitt_dash_buttons_paint.png", "kitt_dash_buttons_glow.png"
# Lit colors from pictures of the series: paint, glow (sRGB 0-255). The other lights keep the colors of the download.
# The glow is brighter than the screen can show at night, which turns red with some green into orange, and orange into
# yellow. So the glow has less green than the paint.
LIT_RED, LIT_SOFT_YELLOW = ((200, 8, 4), (255, 0, 0)), ((255, 205, 105), (255, 155, 64))
LIT_COLORS = {**dict.fromkeys(("Voice_P1", "Voice_P2", "Voice_P3", "Voice_P4", "Cruise_Auto",
                               "Startup_Ignitors"), LIT_RED),
              **dict.fromkeys(("Voice_Air", "Voice_Oil", "Voice_S1", "Voice_S2", "Cruise_Normal", "Startup_Power",
                               "Startup_Fuel_On", "Startup_Min_RPM"), LIT_SOFT_YELLOW)}
TEXT_BLACK, TEXT_FULL = 0.25, 0.75  # glow: text darker than the first is black, full color from the second
LIGHT_LEFT, LIGHT_TOP, LIGHT_WIDTH, LIGHT_HEIGHT = 200, 2300, 2048, 1024  # part of the dashboard image
LIGHT_START = 0.02
BUTTON_GLOW = 0.3  # Emissive Value at argument 1
BUTTON_OFF, BUTTON_PAINT, BUTTON_START = 0.1, 0.11, 0.12
BUTTON_BACKLIGHT = 0.02  # Emissive Value at BUTTON_OFF, and of the keypad at argument 1
LIGHT_KEYS = {0: 0.0, LIGHT_START: 0.0, 1: BUTTON_GLOW}
BUTTON_KEYS = {0: 0.0, BUTTON_OFF: BUTTON_BACKLIGHT, BUTTON_START: 0.0, 1: BUTTON_GLOW}
WHEEL_COLUMNS, WHEEL_ROWS = (2610, 2831, 3454, 3675), (380, 535, 687, 840, 994)  # middles of the steering wheel buttons
WHEEL_BOTTOM = 1200  # y in the dashboard image: below it are only the color fields for their sides
WHEEL_MATCH = 30  # pixels: largest distance from the middle
SWATCHES = 2060  # x in the dashboard image: from here, color fields for the sides of buttons

BACKLIGHT_GLOW = 0.1  # Emissive Value at argument 1

# Buttons of the consoles: middle in pixels of the console image, and area of textures.CONSOLE_AREAS.
CONSOLE_SIZE = 2048
CONSOLE_OBJECTS = "Console_Center_Buttons_001", "Console_Roof_Buttons"
KEYPAD_RIGHT = 305  # the buttons left of this pixel are the keypad of the center console
# Keypad (build_kitt_keypad.py): middles of the keys in pixels of the console image.
KEYS = {name: (154 + 42 * (index % 4), 189 + 38 * (index // 4)) for index, name in enumerate(textures.keypad.KEYPAD)}
KEY_RAISE = 0.0012  # metres: the keys are almost flat in the download, too flat to press them visibly
CONSOLE_BUTTONS = {
    "Center_Mode": (343, 285, "white"), "Center_Set": (411, 285, "white"),
    "Center_Syst": (343, 346, "white"), "Center_Init": (411, 346, "white"),
    **{f"Center_{name}": (488, 194 + 61 * i, "green") for i, name in enumerate(("D", "C", "B", "Question", "A"))},
    **{f"Center_{name}": (560, 194 + 61 * i, "red") for i, name in enumerate(("D1", "C1", "B1", "Question_1", "R1"))},
    **{f"Roof_{name}": (1633, 874 + 65.5 * i, "roof_left")
       for i, name in enumerate(("Scan", "Stop", "Rew", "Comm", "Test"))},
    **{f"Roof_{name}": (1803, 874 + 65.5 * i, "roof_right")
       for i, name in enumerate(("Select", "Reset", "Fwd", "Data", "Run"))},
    "Roof_White": (1719, 1343, "roof_white"), "Roof_Red": (1719, 1557, "roof_red"),
}
CONSOLE_MATCH = 12  # pixels: largest distance from the middle above
# Printed labels on the small panel of the roof console, row by row.
ROOF_LABELS = dict(zip(("Roof_Integrity", "Roof_Ramjet", "Roof_Scanning", "Roof_Parameters", "Roof_Knight_2000",
                        "Roof_Reset_Scan"),
                       [(left, top, right, bottom) for top, bottom in roof_panel.LABEL_ROWS
                        for left, right in roof_panel.LABEL_COLUMNS]))
LIT_GREEN, LIT_WHITE = ((10, 190, 10), (0, 240, 0)), ((255, 255, 255), (255, 255, 255))
CONSOLE_LIT = {"white": LIT_WHITE, "green": LIT_GREEN, "red": LIT_RED, "roof_left": LIT_RED, "roof_right": LIT_RED,
               "roof_white": LIT_WHITE, "roof_red": LIT_RED}
BAR_LIT = {textures.keypad.GREEN: LIT_GREEN, textures.keypad.RED: LIT_RED,
           textures.keypad.BLUE: ((80, 100, 255), (30, 50, 255))}
CONSOLE_LIT.update({f"bar_{name}": BAR_LIT[bar] for name, (_, _, bar) in textures.keypad.KEYPAD.items()})
# Images of the lit buttons: parts of the console image and the roof panel image, and where they are in the new image.
CONSOLE_PAINT_IMAGE, CONSOLE_GLOW_IMAGE = "kitt_console_buttons_paint.png", "kitt_console_buttons_glow.png"
CONSOLE_IMAGE_SIZE = 2048, 1024
CONSOLE_PARTS = {"labels": ((236, 256, 1696, 836), (0, 0)), "center": ((300, 140, 610, 490), (0, 620)),
                 "roof": ((1580, 825, 1870, 1609), (1500, 0)), "bars": ((130, 710, 304, 1003), (340, 620))}

VOICE_GLOW = 1.0  # Emissive Value at argument 1
VOICE_COLUMNS = {"Center": (564,), "Side": (466, 662)}  # left edges of the cells in the dashboard image
VOICE_TOP, VOICE_STEP, VOICE_WIDTH, VOICE_HEIGHT = 2232, 30, 60, 26
VOICE_HALF = 7  # cells from the middle to each end

LAMP_GAP = 0.0075  # metres: lamps that are closer belong to the same group


def gauges():
    """(kind, name) of all gauges in the order of their arguments. Add new ones only at the end."""
    bars = [*dashboard.BARS, *roof_panel.BARS]
    return ([("Bar", name) for name in bars] + [("Row", name) for name in dashboard.LAMP_ROW_COUNTS]
            + [("Lamps", name) for name in (*bars, *OTHER_LAMPS, TRAJECTORY)]
            + [("Button", name) for name in BUTTONS] + [("Light", name) for name in LIGHTS]
            + [("Voice", (column, index)) for column in VOICE_COLUMNS for index in range(VOICE_HALF)]
            + [("Console", name) for name in (*CONSOLE_BUTTONS, *ROOF_LABELS)] + [("Wheel", name) for name in BUTTONS]
            + [("Key", name) for name in KEYS])


def write_images():
    """Write the images and return their paths as {(kind, layer): path}."""
    paths = {}
    for index, layer in enumerate(LAYERS):
        steps = np.full((ROW * len(COLORS), IMAGE_WIDTH, 4), 255, dtype=np.uint8)
        states = np.full((ROW * STATE_HEIGHT, IMAGE_WIDTH, 4), 255, dtype=np.uint8)
        steps[..., :3] = states[..., :3] = UNLIT[index]
        for row, color in enumerate(COLORS.values()):
            steps[row * ROW:(row + 1) * ROW, IMAGE_WIDTH // 2:, :3] = color[index]
        column = IMAGE_WIDTH // STATE_COUNT
        for row, (lamp, color) in enumerate(STATE_ROWS):
            for state in range(STATE_COUNT):
                lit = state >> lamp & 1
                if lit or layer == "paint":
                    states[row * ROW:(row + 1) * ROW, state * column:(state + 1) * column, :3] = \
                        COLORS[color][index] if lit else UNLIT_LENS[color]
        for kind, pixels in (("steps", steps), ("states", states)):
            name = f"kitt_dash_{kind}_{layer}.png"
            textures.write_png(name, pixels)
            paths[kind, layer] = textures.TEXTURES / name
    return paths


def step_uv(index, count, color):
    """UV of a cell. It lights up halfway between the values index / count and (index + 1) / count."""
    return 0.5 - STEP_RANGE * (index + 0.5) / count, 1 - (list(COLORS).index(color) + 0.5) / len(COLORS)


def state_uv(lamp, color):
    return 0.5 / STATE_COUNT, 1 - (STATE_ROWS.index((lamp, color)) + 0.5) / STATE_HEIGHT


def slide(tree, image, label, distance):
    """Move an image node by distance from argument 0 to 1."""
    uv = tree.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "UVMap"
    mapping = tree.nodes.new("ShaderNodeMapping")
    mapping.label = label
    tree.links.new(uv.outputs["UV"], mapping.inputs["Vector"])
    tree.links.new(mapping.outputs["Vector"], image.inputs["Vector"])
    location = mapping.inputs["Location"]
    for frame, value in ((0, 0.0), (100, 0.0), (200, distance)):
        location.default_value = (value, 0, 0)
        location.keyframe_insert("default_value", frame=frame)


def make_linear(tree):
    for curve in tree.animation_data.action.fcurves:
        for key in curve.keyframe_points:
            key.interpolation = "LINEAR"


def paint_material(name, source, path, arg, distance):
    """Copy of the material behind the gauge, so that the unlit parts look the same."""
    material = source.copy()
    material.name = f"{name}_Paint"
    tree = material.node_tree
    image = edm.find_edm_nodes(material)[0].inputs["Base Color"].links[0].from_node
    image.image = bpy.data.images.load(str(path), check_existing=True)
    slide(tree, image, f"{arg}_{name}_Paint", distance)
    make_linear(tree)
    return material


def glow_material(name, path, arg, distance):
    material = bpy.data.materials.new(f"{name}_Glow")
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    shader.transparency = "SUM_BLENDING_SI"
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    image = tree.nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(path), check_existing=True)
    tree.links.new(image.outputs["Color"], shader.inputs["Emissive"])
    slide(tree, image, f"{arg}_{name}_Glow", distance)
    value = shader.inputs["Emissive Value"]
    for frame, strength in ((0, 0.0), (100, 0.0), (200, GLOW)):
        value.default_value = strength
        value.keyframe_insert("default_value", frame=frame)
    make_linear(tree)
    return material


def add_layer(export, name, parts, offset, material):
    """parts: [(UV, faces)], a face is a list of (position, direction of the offset, normal, pixel). The pixel is only
    there if UV is a function that returns the UV of a pixel."""
    points, faces, normals, uvs = [], [], [], []
    for uv, polygons in parts:
        for polygon in polygons:
            faces.append(range(len(points), len(points) + len(polygon)))
            for position, direction, normal, *pixel in polygon:
                points.append(position + direction * offset)
                normals.append(normal)
                uvs.append(uv(*pixel) if callable(uv) else uv)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    for item, uv in zip(layer.data, uvs):
        item.uv = uv
    mesh.materials.append(material)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.normals_split_custom_set(normals)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    export.objects.link(obj)
    return obj


def cell_faces(surface, box):
    # The surface moves along its normals: the difference between two offsets is the normal.
    if abs(surface.covered(box) - 1) > 0.01:
        raise RuntimeError(f"Cell {box} covers {surface.covered(box):.3f} of its box")
    faces = []
    for low, high in zip(surface.patch(box, 0), surface.patch(box, 0.01)):
        faces.append([(a, (b - a).normalized(), (b - a).normalized()) for a, b in zip(low, high)])
    return faces


def middle(faces):
    points = [corner[0] for face in faces for corner in face]
    return sum(points, Vector()) / len(points)


def connected(mesh):
    """Return the faces of every connected piece."""
    root = list(range(len(mesh.vertices)))

    def find(vertex):
        while root[vertex] != vertex:
            root[vertex] = root[root[vertex]]
            vertex = root[vertex]
        return vertex

    for edge in mesh.edges:
        root[find(edge.vertices[0])] = find(edge.vertices[1])
    pieces = {}
    for face in mesh.polygons:
        pieces.setdefault(find(face.vertices[0]), []).append(face)
    return list(pieces.values())


def lamps(obj):
    """Return every lamp or button of an object as (middle, faces, middle of its UVs in pixels of the dashboard image)."""
    mesh, uvs = obj.data, obj.data.uv_layers.active.data
    turn = obj.matrix_world.to_3x3()
    result = []
    for piece in connected(mesh):
        faces = [[(obj.matrix_world @ mesh.vertices[mesh.loops[i].vertex_index].co,
                   (turn @ mesh.vertices[mesh.loops[i].vertex_index].normal).normalized(),
                   (turn @ mesh.corner_normals[i].vector).normalized(),
                   (uvs[i].uv.x * dashboard.IMAGE_SIZE, (1 - uvs[i].uv.y) * dashboard.IMAGE_SIZE))
                  for i in face.loop_indices] for face in piece]
        corners = [i for face in piece for i in face.loop_indices]
        pixel = [sum(values) / len(corners) * dashboard.IMAGE_SIZE
                 for values in zip(*((uvs[i].uv.x, 1 - uvs[i].uv.y) for i in corners))]
        result.append((middle(faces), faces, pixel))
    return result


def in_field(pixel, field):
    return field[0] <= pixel[0] <= field[2] and field[1] <= pixel[1] <= field[3]


def groups(items):
    """Sort lamps into groups. In a group, they are sorted from the driver's left to the right."""
    rest, result = list(items), []
    while rest:
        group = [rest.pop()]
        for lamp in group:  # grows while it is read
            near = [other for other in rest if (other[0] - lamp[0]).length < LAMP_GAP]
            group += near
            rest = [other for other in rest if not any(other is item for item in near)]
        result.append(sorted(group, key=lambda lamp: -lamp[0].y))
    return result


def group_middle(group):
    return sum((lamp[0] for lamp in group), Vector()) / len(group)


def take_nearest(rest, position, limit, name):
    """Remove the group that is nearest to a position from rest and return it."""
    best = min(range(len(rest)), key=lambda index: (group_middle(rest[index]) - position).length)
    distance = (group_middle(rest[best]) - position).length
    if distance > limit or len(rest[best]) != LAMPS:
        raise RuntimeError(f"Lamps of {name}: {len(rest[best])}, {distance * 1000:.1f} mm away")
    return rest.pop(best)


def lamp_groups(first_cells):
    """Return {(kind, name): [(lamp, color)]}."""
    result = {}
    dash = groups(lamp for lamp in lamps(bpy.data.objects["Dash_Panel_Lights"])
                  if in_field(lamp[2], dashboard.YELLOW_FIELD))
    roof = groups(lamps(bpy.data.objects["Console_Roof_Lamps"]))
    single = [group for group in roof if len(group) == 1]
    roof = [group for group in roof if len(group) != 1]
    for name in dashboard.BARS:
        result["Lamps", name] = take_nearest(dash, first_cells[name], 0.02, name)
    for name in roof_panel.BARS:
        result["Lamps", name] = take_nearest(roof, first_cells[name], 0.02, name)
    for name, position in OTHER_LAMPS.items():
        result["Lamps", name] = take_nearest(dash, Vector(position), 0.01, name)
    if dash or roof or len(single) != 1:
        raise RuntimeError(f"Lamps without a name: {len(dash)} dashboard, {len(roof)} roof, {len(single)} single")
    result["Lamps", TRAJECTORY] = single[0]
    result = {key: [(lamp, "g" if key[1] == TRAJECTORY else "y") for lamp in group] for key, group in result.items()}

    wheel = sorted(groups(lamps(bpy.data.objects["Steer_Panel_Lights"])), key=lambda group: -group_middle(group).z)
    if [len(group) for group in wheel] != [LAMPS] * len(BUTTONS):
        raise RuntimeError(f"Unexpected lamps on the steering wheel: {[len(group) for group in wheel]}")
    rows = [sorted(wheel[start:start + 4], key=lambda group: -group_middle(group).y) for start in range(0, 20, 4)]
    for name, group in zip(BUTTONS, (group for row in rows for group in row)):
        colors = []
        for lamp in group:
            column = max(x for x in dashboard.LAMP_COLUMNS if x <= lamp[2][0])
            colors.append(BUTTON_LAMP_COLORS[int((lamp[2][0] - column) / dashboard.LAMP_PITCH)])
        if sorted(colors) != sorted(BUTTON_LAMP_COLORS):
            raise RuntimeError(f"Unexpected colors of the lamps above {name}: {colors}")
        result["Button", name] = list(zip(group, colors))
    return result


def lamp_row_parts():
    """Return {name: parts} of the rows of red lamps."""
    red = [lamp for lamp in lamps(bpy.data.objects["Dash_Panel_Lights"]) if in_field(lamp[2], dashboard.RED_FIELD)]
    red.sort(key=lambda lamp: -lamp[0].y)
    rows = {name: [] for name in dashboard.LAMP_ROW_COUNTS}
    for lamp in red:  # the same rules as in dashboard.lamp_rows()
        rows["RPM" if lamp[0].y < 0.4 else "Number" if lamp[0].z < 0.79 else "MPH"].append(lamp)
    counts = {name: len(row) for name, row in rows.items()}
    if counts != dashboard.LAMP_ROW_COUNTS:
        raise RuntimeError(f"Lamp rows {counts}, expected {dashboard.LAMP_ROW_COUNTS}")
    return {name: [(step_uv(index, len(row), "r"), lamp[1]) for index, lamp in enumerate(row)]
            for name, row in rows.items()}


def label_at(pixel):
    """Name of the label that is nearest to a pixel."""
    def distance(name):
        left, top, right, bottom = textures.DASH_LABELS[name][0]
        return math.hypot(pixel[0] - (left + right) / 2, pixel[1] - (top + bottom) / 2)
    return min(textures.DASH_LABELS, key=distance)


def fix_cruise_buttons():
    """The sides of the cruise buttons show color fields of other buttons, which stay bright. Use their own color."""
    mesh = bpy.data.objects["Kitt_Voice_Button_2"].data
    uvs, size = mesh.uv_layers.active.data, dashboard.IMAGE_SIZE
    count, names = 0, []
    for piece in connected(mesh):
        corners = {face.index: [uvs[i].uv for i in face.loop_indices] for face in piece}
        sides = [face for face in piece if any(uv.x * size > SWATCHES for uv in corners[face.index])]
        front = [uv for face in piece if face not in sides for uv in corners[face.index]]
        if not sides or not front or any(uv.x * size < SWATCHES for face in sides for uv in corners[face.index]):
            raise RuntimeError("Unexpected UVs of the cruise buttons")
        names.append(label_at((sum(uv.x for uv in front) / len(front) * size,
                               (1 - sum(uv.y for uv in front) / len(front)) * size)))
        left, top, right, bottom = textures.DASH_LABELS[names[-1]][0]
        for face in sides:
            for i in face.loop_indices:
                uvs[i].uv = (left + 8) / size, 1 - (top + bottom) / 2 / size
        count += len(sides)
    if sorted(names) != ["Cruise_Auto", "Cruise_Normal", "Cruise_Pursuit"]:
        raise RuntimeError(f"Unexpected cruise buttons: {names}")
    print(f"Cruise buttons: {count} side faces have their own color")


def raise_keys():
    """Make the keys of the keypad higher. Their lower ends stay in place, so that there is no gap."""
    obj = bpy.data.objects[CONSOLE_OBJECTS[0]]
    mesh, count = obj.data, 0
    uvs = mesh.uv_layers.active.data
    for piece in connected(mesh):
        corners = [uvs[i].uv.x * CONSOLE_SIZE for face in piece for i in face.loop_indices]
        if (min(corners) + max(corners)) / 2 >= KEYPAD_RIGHT:
            continue
        vertices = [mesh.vertices[i] for i in {i for face in piece for i in face.vertices}]
        low, high = min(v.co.z for v in vertices), max(v.co.z for v in vertices)
        for vertex in vertices:
            vertex.co.z = low + (vertex.co.z - low) * (high - low + KEY_RAISE) / (high - low)
        count += 1
    if count != len(KEYS) or (obj.matrix_world.to_3x3() @ Vector((0, 0, 1)) - Vector((0, 0, 1))).length > 1e-4:
        raise RuntimeError(f"{obj.name}: {count} keys, or the mesh is turned or scaled")
    mesh.update()
    print(f"Keypad: {count} keys are {KEY_RAISE * 1000:.1f} mm higher")


def fix_startup_lights():
    """Swap POWER and IGNITORS. From the top: POWER, FUEL ON, MIN RPM, IGNITORS, the order of the intro of the series."""
    mesh = bpy.data.objects["Dash_Power_Light"].data
    uvs, size = mesh.uv_layers.active.data, dashboard.IMAGE_SIZE
    pieces = {}
    for piece in connected(mesh):
        corners = [i for face in piece for i in face.loop_indices]
        name = label_at((sum(uvs[i].uv.x for i in corners) / len(corners) * size,
                         (1 - sum(uvs[i].uv.y for i in corners) / len(corners)) * size))
        if name in pieces:
            raise RuntimeError(f"Two startup lights show {name}")
        pieces[name] = corners
    if set(pieces) != {name for name in textures.DASH_LABELS if not is_button(name)}:
        raise RuntimeError(f"Unexpected startup lights: {sorted(pieces)}")
    top = {name: textures.DASH_LABELS[name][0][1] for name in pieces}
    for name, other in (("Startup_Power", "Startup_Ignitors"), ("Startup_Ignitors", "Startup_Power")):
        for i in pieces[name]:
            uvs[i].uv.y -= (top[other] - top[name]) / size
    print("Startup lights: POWER and IGNITORS are swapped")


def is_button(name):
    """Returns False for the startup lights of LIGHTS."""
    return not name.startswith("Startup_")


def light_uv(pixel):
    return (pixel[0] - LIGHT_LEFT) / LIGHT_WIDTH, 1 - (pixel[1] - LIGHT_TOP) / LIGHT_HEIGHT


def blacken_text(pixels, box):
    """Make black text really black, for glow."""
    left, top, right, bottom = box
    part = pixels[top:bottom, left:right, :3]
    amount = part.max(axis=2, keepdims=True)
    amount = amount / np.percentile(amount, 90)
    part *= np.clip((amount - TEXT_BLACK) / (TEXT_FULL - TEXT_BLACK), 0, 1)


def write_light_images():
    """Write the images of the lit buttons, and return them as Blender images: paint, glow."""
    images = []
    for index, name in enumerate((LIGHT_PAINT_IMAGE, LIGHT_GLOW_IMAGE)):
        pixels = textures.read_image(textures.DASHBOARD).copy()
        for label, (box, _) in textures.DASH_LABELS.items():
            if label in LIT_COLORS:
                textures.recolor_label(pixels, box, LIT_COLORS[label][index])
            if name == LIGHT_GLOW_IMAGE:
                blacken_text(pixels, box)
        textures.write_pixels(name, pixels[LIGHT_TOP:LIGHT_TOP + LIGHT_HEIGHT, LIGHT_LEFT:LIGHT_LEFT + LIGHT_WIDTH])
        images.append(bpy.data.images.load(str(textures.TEXTURES / name)))
    return images


def add_lights(export, panel, args):
    """Add the lit buttons and startup lights, and return the number of faces."""
    paint_image, glow_image = write_light_images()
    paint = panel.copy()
    paint.name = "Dash_Light_Paint"
    edm.find_edm_nodes(paint)[0].inputs["Base Color"].links[0].from_node.image = paint_image
    light_glow = image_glow("Dash_Light_Glow", glow_image, LIGHT_KEYS)
    button_glow = image_glow("Dash_Button_Glow", glow_image, BUTTON_KEYS)

    pieces = {}
    for obj in LIGHT_OBJECTS:
        for lamp in lamps(bpy.data.objects[obj]):
            pieces[label_at(lamp[2])] = lamp[1]
    modes = sorted(lamps(bpy.data.objects["Dash_Panel_Button"]), key=lambda lamp: -lamp[0].y)
    pieces.update(zip(MODE_BUTTONS, (lamp[1] for lamp in modes), strict=True))
    if set(pieces) != set(LIGHTS):
        raise RuntimeError(f"Buttons without a mesh: {sorted(set(LIGHTS) ^ set(pieces))}")
    count = 0
    for name in LIGHTS:
        faces, arg = pieces[name], args["Light", name]
        glow, visible = (button_glow, BUTTON_PAINT) if is_button(name) else (light_glow, LIGHT_START / 2)
        uvs = [light_uv(corner[3]) for face in faces for corner in face]
        if not all(0 <= value <= 1 for uv in uvs for value in uv):
            raise RuntimeError(f"{name} uses more of the dashboard image than its images have")
        front = add_layer(export, f"Dash_Light_{name}_Paint", [(light_uv, faces)], PAINT_OFFSET, paint)
        edm.key_argument(front, arg, f"Dash_Light_{name}", "VISIBLE",
                         {-1: False, 0: False, visible: True, 1: True})
        front = add_layer(export, f"Dash_Light_{name}_Glow", [(light_uv, faces)], GLOW_OFFSET, glow)
        front.EDMProps.EMISSIVE_ARG = arg
        count += 2 * len(faces)
    return count


def image_glow(name, image, keys):
    """Return an additive material that shows an image. keys: {argument: Emissive Value}."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    shader.transparency = "SUM_BLENDING_SI"
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    tree.links.new(node.outputs["Color"], shader.inputs["Emissive"])
    value = shader.inputs["Emissive Value"]
    for argument, strength in {-1: 0.0, **keys}.items():
        value.default_value = strength
        value.keyframe_insert("default_value", frame=edm.argument_frame(argument))
    make_linear(tree)
    return material


def write_console_images():
    """Write the images of the lit console buttons, and return them as Blender images: paint, glow."""
    console_image = Path(textures.file_name(textures.CONSOLE)).with_suffix(".png")
    images = []
    for index, name in enumerate((CONSOLE_PAINT_IMAGE, CONSOLE_GLOW_IMAGE)):
        # The images of the mod: their labels are already turned or sharp.
        console = textures.read_image(textures.TEXTURES / console_image)
        labels = textures.read_image(textures.TEXTURES / roof_panel.IMAGE)
        for area, (box, _, white_text) in textures.CONSOLE_AREAS.items():
            textures.tint(console, box, CONSOLE_LIT[area][index], white_text)
            if name == CONSOLE_GLOW_IMAGE and not white_text:
                blacken_text(console, box)
        for box in ROOF_LABELS.values():
            textures.tint(labels, box, LIT_SOFT_YELLOW[index], False)
        pixels = np.zeros((CONSOLE_IMAGE_SIZE[1], CONSOLE_IMAGE_SIZE[0], 4), dtype=np.float32)
        pixels[..., 3] = 1
        for part, ((left, top, right, bottom), (x, y)) in CONSOLE_PARTS.items():
            source = labels if part == "labels" else console
            pixels[y:y + bottom - top, x:x + right - left] = source[top:bottom, left:right]
        textures.write_pixels(name, pixels)
        images.append(bpy.data.images.load(str(textures.TEXTURES / name)))
    return images


def console_uv(part, scale=1.0):
    """Return a function for add_layer(). scale: from its pixels to the pixels of the image in CONSOLE_PARTS."""
    (left, top, right, bottom), (x, y) = CONSOLE_PARTS[part]

    def uv(pixel):
        px, py = pixel[0] * scale, pixel[1] * scale
        if not (left <= px <= right and top <= py <= bottom):
            raise RuntimeError(f"Pixel {px:.1f}, {py:.1f} is not in the part {part}")
        return (px - left + x) / CONSOLE_IMAGE_SIZE[0], 1 - (py - top + y) / CONSOLE_IMAGE_SIZE[1]
    return uv


def surface_faces(surface, box):
    """Like cell_faces(), but with the pixels for add_layer()."""
    if abs(surface.covered(box) - 1) > 0.01:
        raise RuntimeError(f"{box} covers {surface.covered(box):.3f} of its box")
    return [[(a, (b - a).normalized(), (b - a).normalized(), pixel) for a, b, pixel in zip(low, high, pixels)]
            for (low, pixels), high in zip(surface.patch_with_pixels(box, 0), surface.patch(box, 0.01))]


def console_pieces():
    """Return the faces of every console button and of every key of the keypad as {name: faces}."""
    scale = CONSOLE_SIZE / dashboard.IMAGE_SIZE  # lamps() uses the size of the dashboard image
    buttons, keys = {}, {}
    for obj in CONSOLE_OBJECTS:
        for _, faces, _ in lamps(bpy.data.objects[obj]):
            corners = [corner[3] for face in faces for corner in face]
            x, y = ((min(values) + max(values)) / 2 * scale for values in zip(*corners))
            found, places = (keys, KEYS) if x < KEYPAD_RIGHT else (buttons, CONSOLE_BUTTONS)
            name = min(places, key=lambda item: math.dist((x, y), places[item][:2]))
            if name in found or math.dist((x, y), places[name][:2]) > CONSOLE_MATCH:
                raise RuntimeError(f"Unexpected console button at {x:.0f}, {y:.0f}, nearest: {name}")
            found[name] = faces
    missing = (set(CONSOLE_BUTTONS) - set(buttons)) | (set(KEYS) - set(keys))
    if missing:
        raise RuntimeError(f"Missing console buttons: {sorted(missing)}")
    return buttons, keys


def add_console_buttons(export, buttons, keys, roof_surface, args):
    """Add the lit buttons of the consoles, the labels of the roof panel, and the keys with their bars, and return the
    number of faces."""
    paint_image, glow_image = write_console_images()
    paint = bpy.data.objects[CONSOLE_OBJECTS[0]].data.materials[0].copy()
    paint.name = "Console_Button_Paint"
    edm.find_edm_nodes(paint)[0].inputs["Base Color"].links[0].from_node.image = paint_image
    glow = image_glow("Console_Button_Glow", glow_image, BUTTON_KEYS)
    scale = CONSOLE_SIZE / dashboard.IMAGE_SIZE
    parts = {name: (console_uv("center" if name.startswith("Center") else "roof", scale), faces)
             for name, faces in buttons.items()}
    parts.update({name: (console_uv("labels"), surface_faces(roof_surface, box)) for name, box in ROOF_LABELS.items()})
    layers = [(f"Console_Button_{name}", args["Console", name], part) for name, part in parts.items()]

    # The bar of a key is at the same place in its rows and columns.
    spacemap = dashboard.Surface(bpy.data.objects["Coding_Spacemap"], (CONSOLE_SIZE, CONSOLE_SIZE))
    for name, (left, top) in textures.BARS.items():
        box = left - 1, top - 1, left + textures.BAR_SIZE[0] + 1, top + textures.BAR_SIZE[1] + 1
        layers.append((f"Console_Bar_{name}", args["Key", name], (console_uv("bars"), surface_faces(spacemap, box))))

    count = 0
    for title, arg, part in layers:
        front = add_layer(export, f"{title}_Paint", [part], PAINT_OFFSET, paint)
        edm.key_argument(front, arg, title, "VISIBLE", {-1: False, 0: False, BUTTON_PAINT: True, 1: True})
        front = add_layer(export, f"{title}_Glow", [part], GLOW_OFFSET, glow)
        front.EDMProps.EMISSIVE_ARG = arg
        count += 2 * len(part[1])

    size = dashboard.IMAGE_SIZE  # of the pixels from lamps(), the UVs are the same in an image of another size
    image = edm.find_edm_nodes(bpy.data.objects[CONSOLE_OBJECTS[0]].data.materials[0])[0].inputs["Base Color"]
    letters = image_glow("Console_Key_Glow", image.links[0].from_node.image, BUTTON_KEYS)
    for name, faces in keys.items():
        front = add_layer(export, f"Console_Key_{name}_Glow",
                          [(lambda pixel: (pixel[0] / size, 1 - pixel[1] / size), faces)], GLOW_OFFSET, letters)
        front.EDMProps.EMISSIVE_ARG = args["Key", name]
        count += len(faces)
    return count


def add_wheel_buttons(export, panel, args):
    """Add the glow of the buttons on the steering wheel, and return the number of faces."""
    image = edm.find_edm_nodes(panel)[0].inputs["Base Color"].links[0].from_node.image
    material, size = image_glow("Wheel_Button_Glow", image, BUTTON_KEYS), dashboard.IMAGE_SIZE
    middles = dict(zip(BUTTONS, [(x, y) for y in WHEEL_ROWS for x in WHEEL_COLUMNS], strict=True))
    found, count = set(), 0
    for _, faces, _ in lamps(bpy.data.objects["Steer_Panel_Buttons"]):
        corners = [corner[3] for face in faces for corner in face if corner[3][1] < WHEEL_BOTTOM]
        center = [(min(values) + max(values)) / 2 for values in zip(*corners)]
        name = min(middles, key=lambda item: math.dist(center, middles[item]))
        if name in found or math.dist(center, middles[name]) > WHEEL_MATCH:
            raise RuntimeError(f"Unexpected steering wheel button at {center}, nearest: {name}")
        found.add(name)
        layer = add_layer(export, f"Wheel_Button_{name}_Glow",
                          [(lambda pixel: (pixel[0] / size, 1 - pixel[1] / size), faces)], GLOW_OFFSET, material)
        layer.EDMProps.EMISSIVE_ARG = args["Wheel", name]
        count += len(faces)
    if found != set(BUTTONS):
        raise RuntimeError(f"Missing steering wheel buttons: {sorted(set(BUTTONS) - found)}")
    return count


def add_backlight(export, panel, surface):
    image = edm.find_edm_nodes(panel)[0].inputs["Base Color"].links[0].from_node.image
    material = image_glow("Dash_Backlight", image, {0: 0.0, 1: BACKLIGHT_GLOW})
    size = dashboard.IMAGE_SIZE

    def add(name, faces, arg, source=material):
        # The UVs are the same in an image of another size.
        layer = add_layer(export, f"Dash_Backlight_{name}",
                          [(lambda pixel: (pixel[0] / size, 1 - pixel[1] / size), faces)], GLOW_OFFSET, source)
        layer.EDMProps.EMISSIVE_ARG = arg

    def all_faces(name):
        return [face for piece in lamps(bpy.data.objects[name]) for face in piece[1]]

    # The labels: the download's image, black outside the boxes
    source = textures.read_image(textures.DASHBOARD)
    labels = np.zeros_like(source)
    labels[..., 3] = 1
    for left, top, right, bottom in textures.DASH_LABEL_BOXES.values():
        labels[top:bottom, left:right] = source[top:bottom, left:right]
    textures.write_pixels(LABEL_IMAGE, labels)
    label_image = bpy.data.images.load(str(textures.TEXTURES / LABEL_IMAGE))
    for name, (arg, glow) in LABELS.items():
        add(name, surface_faces(surface, textures.DASH_LABEL_BOXES[name]), arg,
            image_glow(f"Dash_Label_{name}", label_image, {0: 0.0, 1: glow}))
    paint = panel.copy()
    paint.name = "Dash_Lit_Label_Paint"
    edm.find_edm_nodes(paint)[0].inputs["Base Color"].links[0].from_node.image = label_image
    glow = image_glow("Dash_Lit_Label_Glow", label_image, {0: 0.0, BUTTON_OFF: LIT_LABEL_DIM, BUTTON_START: 0.0, 1: GLOW})
    def uv(pixel):
        return pixel[0] / size, 1 - pixel[1] / size

    for name, arg in LIT_LABELS.items():
        faces = surface_faces(surface, textures.DASH_LABEL_BOXES[name])
        front = add_layer(export, f"Dash_Label_{name}_Paint", [(uv, faces)], PAINT_OFFSET, paint)
        edm.key_argument(front, arg, f"Dash_Label_{name}", "VISIBLE", {-1: False, 0: False, BUTTON_PAINT: True, 1: True})
        add(name, faces, arg, glow)
    add("Logo", all_faces("Steer_Logo"), LOGO_ARG)
    console = bpy.data.objects["Coding_Spacemap"].data.materials[0]
    image = edm.find_edm_nodes(console)[0].inputs["Base Color"].links[0].from_node.image
    add("Keypad", all_faces("Coding_Spacemap"), KEYPAD_ARG,
        image_glow("Console_Backlight", image, {0: 0.0, 1: BUTTON_BACKLIGHT}))


def add_voice(export, path, args):
    """Add the glow of the voice box cells, and return the number of faces."""
    surface = dashboard.Surface(bpy.data.objects["Kitt_Voice"])
    image = bpy.data.images.load(str(path), check_existing=True)
    material = image_glow("Dash_Voice_Glow", image, {0: 0.0, 1: VOICE_GLOW})
    red = 0.75, 1 - (list(COLORS).index("r") + 0.5) / len(COLORS)  # lit half of the steps image
    count = 0
    for column, lefts in VOICE_COLUMNS.items():
        for index in range(VOICE_HALF):
            faces = []
            for left in lefts:
                for row in (VOICE_HALF - 1 - index, VOICE_HALF + index):
                    top = VOICE_TOP + row * VOICE_STEP
                    faces += cell_faces(surface, (left, top, left + VOICE_WIDTH, top + VOICE_HEIGHT))
            layer = add_layer(export, f"Dash_Voice_{column}_{index + 1}", [(red, faces)], GLOW_OFFSET, material)
            layer.EDMProps.EMISSIVE_ARG = args["Voice", (column, index)]
            count += len(faces)
    return count


def add_dash_lights(export):
    paths = write_images()
    objects = bpy.data.objects
    panel = objects["Dash_Panel"].data.materials[0]
    surfaces = {"dash": (dashboard.Surface(objects["Dash_Panel"]), panel),
                "roof": (dashboard.Surface(objects[roof_panel.PANEL], roof_panel.SIZE),
                         objects[roof_panel.PANEL].data.materials[0])}
    parts, sources, first_cells = {}, {}, {}
    for name in (*dashboard.BARS, *roof_panel.BARS):
        if name in roof_panel.BARS:
            (surface, source), boxes, colors = surfaces["roof"], roof_panel.cell_boxes(name), ROOF_COLORS
        else:
            left, top, colors = dashboard.BARS[name]
            (surface, source), boxes = surfaces["dash"], dashboard.cell_boxes(left, top)
        if len(boxes) != len(colors):
            raise RuntimeError(f"{name}: {len(boxes)} cells, {len(colors)} colors")
        cells = [cell_faces(surface, box) for box in boxes]
        parts["Bar", name] = [(step_uv(index, len(cells), color), faces)
                              for index, (faces, color) in enumerate(zip(cells, colors))]
        sources["Bar", name] = source
        first_cells[name] = middle(cells[0])
    for name, row in lamp_row_parts().items():
        parts["Row", name] = row
    for key, group in lamp_groups(first_cells).items():
        parts[key] = [(state_uv(index, color), lamp[1]) for index, (lamp, color) in enumerate(group)]

    arguments, faces = {}, 0
    all_gauges = gauges()
    args = dict(zip(all_gauges, registry.take(registry.DASH, len(all_gauges), "dash")))
    for (kind, name), arg in args.items():
        if kind == "Light":
            arguments[f"light_{name}"] = arg
            continue
        if kind == "Voice":
            arguments[f"voice_{name[0]}_{name[1] + 1}"] = arg
            continue
        if kind in ("Console", "Wheel", "Key"):
            prefix = "" if kind == "Console" else f"{kind}_"
            arguments[f"light_{prefix}{name}"] = arg
            continue
        if (kind, name) == ("Lamps", TRAJECTORY):
            arguments["dome"] = arg
            faces += add_interior_lights(export, parts.pop((kind, name)), panel, arg)
            continue
        title = f"Dash_{kind}_{name}"
        image = "steps" if kind in ("Bar", "Row") else "states"
        distance = STEP_RANGE if image == "steps" else (STATE_COUNT - 1) / STATE_COUNT
        part = parts.pop((kind, name))
        add_layer(export, f"{title}_Paint", part, PAINT_OFFSET,
                  paint_material(title, sources.get((kind, name), panel), paths[image, "paint"], arg, distance))
        glow = add_layer(export, f"{title}_Glow", part, GLOW_OFFSET,
                         glow_material(title, paths[image, "glow"], arg, distance))
        glow.EDMProps.EMISSIVE_ARG = BRIGHTNESS_ARG
        faces += 2 * len(glow.data.polygons)
        arguments[f"{kind}_{name}"] = arg
    if parts:
        raise RuntimeError(f"Gauges without an argument: {sorted(parts)}")
    faces += add_lights(export, panel, args)
    faces += add_voice(export, paths["steps", "glow"], args)
    buttons, keys = console_pieces()
    faces += add_console_buttons(export, buttons, keys, surfaces["roof"][0], args)
    faces += add_wheel_buttons(export, panel, args)
    add_backlight(export, panel, surfaces["dash"][0])
    bpy.context.view_layer.update()
    print(f"Dash lights: {len(arguments)} arguments, {registry.DASH.start}-{max(arguments.values())}, {faces} faces")
    return arguments


def constant_glow(name, color, value):
    """Additive material in one color (sRGB), Emissive Value from 0 at argument 0 to value at 1."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    shader.transparency = "SUM_BLENDING_SI"
    shader.inputs["Emissive"].default_value = (1, 1, 1, 1)  # not visible; black selects another shader
    shader.inputs["Base Color"].default_value = (*((part / 255) ** 2.2 for part in color), 1)
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    emissive = shader.inputs["Emissive Value"]
    for argument, strength in ((-1, 0.0), (0, 0.0), (1, value)):
        emissive.default_value = strength
        emissive.keyframe_insert("default_value", frame=edm.argument_frame(argument))
    make_linear(tree)
    return material


def add_interior_lights(export, part, panel, dome):
    """Add the dome lamp (lens and glow on the faces of the lamp in part) and the Spot lights of the dome and the
    footwells. Return the number of faces."""
    lens = textures.plain_material(panel, "Dome_Lamp_Lens", DOME_LENS, DOME_LENS_ROUGHMET)
    flat = [((0.5, 0.5), faces) for _, faces in part]  # one color, no image
    add_layer(export, "Dome_Lamp_Lens", flat, PAINT_OFFSET, lens)
    glow = add_layer(export, "Dome_Lamp_Glow", flat, GLOW_OFFSET, constant_glow("Dome_Lamp_Glow", DOME_GLOW,
                                                                                DOME_GLOW_VALUE))
    glow.EDMProps.EMISSIVE_ARG = dome
    corners = [corner for _, faces in part for face in faces for corner in face]
    middle = sum((corner[0] for corner in corners), Vector()) / len(corners)
    down = sum((corner[2] for corner in corners), Vector()).normalized()
    offset, energy, distance, angle = DOME_SPOT
    animations.spot(export, "Dome_Spot", dome, middle + down * offset, down, energy, distance, angle, INTERIOR_COLOR)
    energy, distance, angle = FOOTWELL_SPOT
    for side, (position, direction) in FOOTWELL_SPOTS.items():
        animations.spot(export, f"Footwell_Spot_{side}", FOOTWELL_ARG, position, direction, energy, distance, angle,
                        INTERIOR_COLOR)
    return 2 * len(glow.data.polygons)
