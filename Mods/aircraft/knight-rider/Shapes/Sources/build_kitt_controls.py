"""Moving controls and clickable points of the cockpit, only in Cockpit_KITT.edm. build_kitt.py calls add_controls()
after the lights, before the origin of the cockpit is moved.

- Buttons: every button becomes its own object below an Empty that moves it along its normal, argument 0 to 1. It
  moves only part of the way that it stands out of its panel, so that its light never sinks into the panel. Its
  light layers (build_kitt_dash_lights.py) move with it.
- Steering wheel with its logo, both pedals, gear selector, window switches and the flaps of the inner door handles
  turn around an Empty each. The steering wheel also slides out for pitch (flying mode), with a bar to its column
  and a plate that closes the open front of its hub.
- A clickable point is a connector PNT_<name>. Its scale is half the size of the part. The ones on the doors, the
  steering wheel and the gear selector move with them.
add_controls() returns the button arguments by name; build_kitt_args.py writes them to argument_defs.lua.
"""

import math

import bmesh
import bpy
import build_kitt_animations as animations
import build_kitt_args as registry
import build_kitt_dash_lights as dash_lights
import build_kitt_textures as textures
import edm_snippets as edm
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

# horn and mirrors only store the state of their clickable point: nothing in the model moves with them.
ARGS = registry.CONTROLS  # build_kitt_args.py; the buttons get the numbers of registry.BUTTONS

# Steering wheel: the axis points forward and down, as the logo and the front of the wheel face. 1 = right. Tested up
# to this angle: it only touches its own column, also in the middle position.
WHEEL_AXIS, WHEEL_CENTER, WHEEL_ANGLE = Vector((0.775, 0, -0.632)), (0.015, 0.385, 0.73), 120
WHEEL_KEYS = 8  # steps from -1 to 1
# Pitch (flying mode): the whole wheel slides horizontally out of its column towards the driver (-X), like a yoke, so
# its top stays level. 0 = in (driving), 1 = WHEEL_PULL metres out. A horizontal round bar in the black of the wheel
# moves with it and fills the gap: it starts in the hub (on the wheel's axis, BAR_HUB from WHEEL_CENTER) and is
# BAR_LENGTH long. Along this line the hub's back is 3.4 cm and the column 3.6 to 10.4 cm forward of its start: fully
# out, the bar still reaches 1.5 cm into the column, and at rest it stays inside.
WHEEL_PULL = 0.035
BAR_RADIUS, BAR_HUB, BAR_LENGTH, BAR_SEGMENTS = 0.022, 0.03, 0.086, 32
# Pedals: pivot at the upper end of the lever, degrees. They reach the floor only above 14 degrees.
PEDAL_PIVOTS = {"gas": (0.711, 0.215, 0.500), "brake": (0.705, 0.352, 0.502)}
PEDAL_SPLIT, PEDAL_ANGLE = 0.255, 12  # y between the gas pedal (right) and the brake pedal
# The floor of the slot is an arc of 15 cm around this pivot: the end of the selector moves along it. 15 degrees reach
# almost both ends of the slot; the selector uses 80% of that. Positions from the front: R N D 2 1, argument -1 to 1
# in steps of 0.5 (build_kitt_keypad.GEAR_LETTERS).
GEAR_PIVOT, GEAR_ANGLE = (-0.0456, -0.0058, 0.31), 12
# Letters left of the slot: on the console surface (z), beside the slot (y), where the selector crosses that surface.
GEAR_SURFACE, GEAR_LETTERS_Y, GEAR_LETTER_SIZE = 0.468, 0.021, 0.006  # metres; the size of a cell of the image
GEAR_LETTERS_ROUGHMET = (1.0, 0.6, 0.0, 0.5)
# Painted letters gray, so that the lit one stands out also by day. The letter of the selected gear glows with the
# dashboard brightness: Emissive Value GEAR_GLOW at argument 1 of dash_brightness, in GEAR_GLOW_COLOR (sRGB).
GEAR_LETTERS_GRAY = 0.25
GEAR_GLOW, GEAR_GLOW_COLOR = 4.0, (190, 220, 255)
LAYER_OFFSET = 0.0003  # above the surface
WINDOW_ANGLE = 8  # 1 = down: the rear edge goes down, -1 = up
WINDOW_SWITCH_RIM = 0.0013  # the frame of a window switch is lower than this above its lowest point, the rocker higher
WINDOW_SWITCH_COLOR = (40, 40, 42)  # sRGB
WINDOW_SWITCH_ROUGHMET = (1.0, 0.35, 0.0, 1.0)  # roughness 0.35, normal plastic reflection (the panel has 6% of it)
HANDLE_FACES, HANDLE_HINGE, HANDLE_ANGLE = 868, -0.146, 20  # faces and x of the hinge of the flap

# Movement of a button: part of the height above its panel at its lowest edge, but at most this many metres. The
# height is measured beside the button (PANEL_GAP) from above it (PANEL_ABOVE).
PRESS_PART, PRESS_MAX, PANEL_GAP, PANEL_ABOVE = 0.6, 0.003, 0.001, 0.01
# Touch keys: parts with this prefix (the keypad, CODING SPACEMAP) keep their control and clickable, but do not move;
# their light shows the press (Systems/Center_Console.lua)
TOUCH_PREFIX = "KEY_"
PANELS = ("Steer_Bottom", "Coding_Spacemap", "Console_Center", "Console_Roof", "Dash_Panel", "Dashboard")
MATCH = 0.003  # metres between the middles of a button and its light
MIN_POINT, POINT_MARGIN = 0.004, 0.0005  # metres, half size of a clickable point


def points(obj):
    return np.array([obj.matrix_world @ vertex.co for vertex in obj.data.vertices])


def half_size(obj):
    return Vector(np.ptp(points(obj), axis=0) / 2)


def control(export, name, argument, pivot, prop, keys, children, parent=None):
    before = {child: child.matrix_world.copy() for child in children}
    edm.scaffold_argument(export, f"Control_{name}", argument, f"Control_{name}", prop, keys,
                          pivot_world=tuple(pivot), parent=parent, children=children)
    bpy.context.scene.frame_set(100)
    bpy.context.view_layer.update()
    for child, matrix in before.items():
        if max(abs(a - b) for old, new in zip(matrix, child.matrix_world) for a, b in zip(old, new)) > 1e-4:
            raise RuntimeError(f"{child.name} is not at its place below Control_{name}")
    return bpy.data.objects[f"Control_{name}"]


def turn(axis, degrees, values):
    return {value: tuple(Quaternion(axis, math.radians(value * degrees))) for value in values}


def clickable(export, name, position, size, parent=None):
    connector = bpy.data.objects.new(f"PNT_{name}", None)
    export.objects.link(connector)
    connector.empty_display_type = "CUBE"
    connector.empty_display_size = 1
    connector.EDMProps.SPECIAL_TYPE = "CONNECTOR"
    connector.location = position
    connector.scale = [max(value + POINT_MARGIN, MIN_POINT) for value in size]
    bpy.context.view_layer.update()
    if parent:
        animations.parent_keep(connector, parent)
        bpy.context.view_layer.update()


def button_parts():
    """Return all buttons as (name, object, light layers), in the order of their arguments."""
    objects = bpy.data.objects
    groups = (  # object, prefix of the names, names of the lights, names of the layers that move with them
        ("Steer_Panel_Buttons", "Wheel_", dash_lights.BUTTONS, ("Wheel_Button_{}_Glow",)),
        ("Console_Center_Buttons_001", "", [name for name in dash_lights.CONSOLE_BUTTONS if name.startswith("Center_")],
         ("Console_Button_{}_Paint", "Console_Button_{}_Glow")),
        ("Console_Roof_Buttons", "", [name for name in dash_lights.CONSOLE_BUTTONS if name.startswith("Roof_")],
         ("Console_Button_{}_Paint", "Console_Button_{}_Glow")),
        ("Dash_Panel_Button", "", dash_lights.MODE_BUTTONS, ("Dash_Light_{}_Paint", "Dash_Light_{}_Glow")),
        ("Console_Center_Buttons_001", "Key_", dash_lights.KEYS, ("Console_Key_{}_Glow",)),
    )
    result = []
    sources = {source: animations.split_loose(source) for source in dict.fromkeys(group[0] for group in groups)}
    for source, prefix, names, layers in groups:
        pieces = sources[source]
        for name in names:
            lights = [objects[layer.format(name)] for layer in layers]
            middle = animations.world_center(lights[0])
            piece = min(pieces, key=lambda item: (animations.world_center(item) - middle).length)
            if (animations.world_center(piece) - middle).length > MATCH:
                raise RuntimeError(f"No button for the light {name}")
            pieces.remove(piece)
            result.append(((prefix + name).upper(), piece, lights))
    rest = {source: len(pieces) for source, pieces in sources.items() if pieces}
    if rest:
        raise RuntimeError(f"Buttons without a light: {rest}")
    return result


def panel_trees():
    trees = []
    for name in PANELS:
        obj = bpy.data.objects[name]
        trees.append(BVHTree.FromPolygons([obj.matrix_world @ vertex.co for vertex in obj.data.vertices],
                                          [tuple(face.vertices) for face in obj.data.polygons]))
    return trees


def height(piece, normal, trees):
    """Smallest height of the front of a button above its panel, or None if there is no panel beside it."""
    places = [Vector(point) for point in points(piece)]
    top = max(point.dot(normal) for point in places)
    middle = sum(places, Vector()) / len(places)
    heights = []
    for point in places:
        outward = point - middle
        outward -= normal * outward.dot(normal)
        if outward.length < 1e-4:
            continue
        start = point + outward.normalized() * PANEL_GAP
        start += normal * (top + PANEL_ABOVE - start.dot(normal))
        hits = [hit[3] for hit in (tree.ray_cast(start, -normal, 2 * PANEL_ABOVE) for tree in trees) if hit[0]]
        if hits:
            heights.append(min(hits) - PANEL_ABOVE)
    return min(heights) if heights else None


def add_buttons(export):
    arguments, trees, report = {}, panel_trees(), {}
    parts = button_parts()
    numbers = registry.take(registry.BUTTONS, len(parts), "buttons")
    for index, (name, piece, lights) in enumerate(parts):
        rotation = piece.matrix_world.to_3x3()
        normal = sum(((rotation @ face.normal).normalized() * face.area for face in piece.data.polygons),
                     Vector()).normalized()
        depth = float(np.ptp(points(piece) @ np.array(normal)))
        center, size = animations.world_center(piece), half_size(piece)
        above = height(piece, normal, trees)
        if above is not None and above <= 0:
            raise RuntimeError(f"{name} is {-above * 1000:.2f} mm below its panel")
        press = min((depth if above is None else min(above, depth)) * PRESS_PART, PRESS_MAX)
        if name.startswith(TOUCH_PREFIX):
            press = 0.0
        report.setdefault(name.split("_")[0], []).append((press, above))
        argument = numbers[index]
        piece.name = piece.data.name = f"Button_{name}"
        control(export, name, argument, center, "location",
                {-1: (0, 0, 0), 0: (0, 0, 0), 1: tuple(-normal * press)},
                [piece, *lights])
        clickable(export, name, center + normal * depth / 2, size)
        arguments[name] = argument
    for group, values in report.items():
        presses = [press * 1000 for press, _ in values]
        print(f"Buttons {group}: {len(values)}, movement {min(presses):.2f} to {max(presses):.2f} mm, "
              f"{sum(above is None for _, above in values)} without a panel beside them")
    return arguments


def hub_uv(mesh, wheel):
    """Give every corner of mesh the UV of the wheel's vertex nearest to its hub (where the bar starts), in each of
    the wheel's UV layers: it gets the wheel's color there."""
    hub = Vector(WHEEL_CENTER) + WHEEL_AXIS.normalized() * BAR_HUB
    world = wheel.matrix_world
    nearest = min(wheel.data.loops, key=lambda loop: (world @ wheel.data.vertices[loop.vertex_index].co - hub).length)
    for source in wheel.data.uv_layers:
        uv = tuple(source.data[nearest.index].uv)
        layer = mesh.uv_layers.new(name=source.name)
        for item in layer.data:
            item.uv = uv


def wheel_bar(export, wheel):
    """Horizontal round bar from the hub forward into the column (BAR_HUB, BAR_LENGTH), with the material of the
    wheel. All its UVs are on one point of the wheel near its hub, so it has the wheel's color."""
    axis = WHEEL_AXIS.normalized()
    hub = Vector(WHEEL_CENTER) + axis * BAR_HUB
    data = bmesh.new()
    bmesh.ops.create_cone(data, cap_ends=True, cap_tris=False, segments=BAR_SEGMENTS, radius1=BAR_RADIUS,
                          radius2=BAR_RADIUS, depth=BAR_LENGTH)
    # Along Z, centred on 0: turn Z to +X, move its middle half its length forward of the hub
    middle = hub + Vector((BAR_LENGTH / 2, 0, 0))
    bmesh.ops.transform(data, verts=data.verts,
                        matrix=Matrix.Translation(middle) @ Matrix.Rotation(math.radians(90), 4, "Y"))
    for face in data.faces:
        face.smooth = len(face.verts) == 4  # the side round, the caps flat
    mesh = bpy.data.meshes.new("Steer_Bar")
    data.to_mesh(mesh)
    data.free()
    mesh.materials.append(wheel.data.materials[0])
    hub_uv(mesh, wheel)
    bar = bpy.data.objects.new("Steer_Bar", mesh)
    export.objects.link(bar)
    return bar


def wheel_backplate(export, wheel):
    """Close the open front of the wheel's hub (its only open edge loop, against the column at rest, visible when the
    wheel slides out): a two-sided plate on that loop, with the material and the UV of the bar (wheel_bar)."""
    world = wheel.matrix_world
    source = bmesh.new()
    source.from_mesh(wheel.data)
    border = [edge for edge in source.edges if edge.is_boundary]
    data = bmesh.new()
    verts = {vertex: data.verts.new(world @ vertex.co) for edge in border for vertex in edge.verts}
    edges = [data.edges.new((verts[edge.verts[0]], verts[edge.verts[1]])) for edge in border]
    source.free()
    faces = bmesh.ops.triangle_fill(data, use_beauty=True, use_dissolve=False, edges=edges)["geom"]
    faces = [item for item in faces if isinstance(item, bmesh.types.BMFace)]
    if len(border) < 3 or len(faces) != len(border) - 2:
        raise RuntimeError(f"Wheel backplate: {len(border)} open edges gave {len(faces)} triangles, expected one loop")
    mesh = bpy.data.meshes.new("Steer_Backplate")
    data.to_mesh(mesh)
    data.free()
    mesh.materials.append(wheel.data.materials[0])
    hub_uv(mesh, wheel)
    plate = bpy.data.objects.new("Steer_Backplate", mesh)
    export.objects.link(plate)
    plate.EDMProps.TWO_SIDED = True
    return plate


def add_wheel(export):
    objects = bpy.data.objects
    logo = objects["Steer_Logo"]
    axis = WHEEL_AXIS.normalized()
    bar = wheel_bar(export, objects["Steer"])
    # Pitch: the steering control and the bar slide out together, horizontally; the bar does not turn with the wheel
    pitch = control(export, "Pitch", ARGS["pitch"], WHEEL_CENTER, "location",
                    {-1: (0, 0, 0), 0: (0, 0, 0), 1: (-WHEEL_PULL, 0, 0)}, [bar])
    values = [step * 2 / WHEEL_KEYS - 1 for step in range(WHEEL_KEYS + 1)]
    wheel = control(export, "Steering", ARGS["steering"], WHEEL_CENTER, "rotation_quaternion",
                    turn(axis, WHEEL_ANGLE, values),
                    [objects["Steer"], wheel_backplate(export, objects["Steer"]), logo, objects["Dash_Backlight_Logo"]],
                    parent=pitch)
    clickable(export, "HORN", animations.world_center(logo), half_size(logo), wheel)


def add_pedals(export):
    pieces = {"gas": [], "brake": []}
    for piece in animations.split_loose("Gas_Pedal"):
        pieces["gas" if animations.world_center(piece).y < PEDAL_SPLIT else "brake"].append(piece)
    for name, parts in pieces.items():
        if len(parts) != 2:  # pad and lever
            raise RuntimeError(f"Pedal {name}: {len(parts)} parts")
        pedal = animations.join(parts, f"Pedal_{name.title()}")
        control(export, name.title(), ARGS[name], PEDAL_PIVOTS[name], "rotation_quaternion",
                turn(Vector((0, 1, 0)), -PEDAL_ANGLE, (0, 1)), [pedal])


def add_gear(export):
    gear = bpy.data.objects["Gear"]
    center, size = animations.world_center(gear), half_size(gear)
    # -1 = R at the front: the end of the selector moves forward with a positive angle.
    selector = control(export, "Gear", ARGS["gear"], GEAR_PIVOT, "rotation_quaternion",
                       turn(Vector((0, 1, 0)), -GEAR_ANGLE, (-1, 0, 1)), [gear])
    clickable(export, "GEAR", center, size, selector)
    add_gear_letters(export)


def solid_material(name, image, roughmet):
    """EDM Default material with an image with alpha and a RoughMet of one color."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    shader.transparency = "ALPHA_BLENDING"
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(str(image))
    tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
    tree.links.new(node.outputs["Alpha"], next(i for i in shader.inputs if i.name.startswith("Base Alpha")))
    rm_name = f"kitt_rm_{name.lower()}.png"
    textures.write_color(rm_name, roughmet)
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(str(textures.TEXTURES / rm_name))
    node.image.colorspace_settings.name = "Non-Color"
    tree.links.new(node.outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
    return material


def add_gear_letters(export):
    """Gray letters R N D 2 1 left of the slot, one square per letter where the selector crosses the surface. The selected
    gear (the gear argument within 0.25 of its position) also shows its glow, one layer above its gray letter: the glow
    adds its light, and without power (brightness 0) only the gray letter is left, like the others."""
    letters = textures.keypad.GEAR_LETTERS
    image = textures.TEXTURES / "kitt_gear_letters.png"
    source = textures.read_image(textures.keypad.GEAR_IMAGE)  # white letters on transparent
    pixels = source.copy()
    pixels[..., :3] *= GEAR_LETTERS_GRAY
    textures.write_pixels(image.name, pixels)
    glow = source.copy()
    glow[..., :3] = np.array(GEAR_GLOW_COLOR) / 255 * source[..., 3:]
    glow[..., 3] = 1
    textures.write_pixels("kitt_gear_letters_glow.png", glow)
    glow_material = dash_lights.image_glow("Gear_Letters_Glow", bpy.data.images.load(
        str(textures.TEXTURES / "kitt_gear_letters_glow.png")), {0: 0.0, 1: GEAR_GLOW})
    height, half = GEAR_SURFACE - GEAR_PIVOT[2], GEAR_LETTER_SIZE / 2
    points, uvs = [], []
    for index in range(len(letters)):
        value = -1 + 2 * index / (len(letters) - 1)
        x = GEAR_PIVOT[0] + height * math.sin(math.radians(value * -GEAR_ANGLE))
        # Their tops point forward (+X), their left sides to +Y. The face points up.
        corners = [(x + half, GEAR_LETTERS_Y + half), (x - half, GEAR_LETTERS_Y + half),
                   (x - half, GEAR_LETTERS_Y - half), (x + half, GEAR_LETTERS_Y - half)]
        cell = [((index + u) / len(letters), v) for u, v in ((0, 1), (0, 0), (1, 0), (1, 1))]
        points += corners
        uvs += cell
    base = solid_material("Gear_Letters", image, GEAR_LETTERS_ROUGHMET)
    steps = [step / 20 for step in range(-20, 21)]
    for index in range(len(letters)):
        value = -1 + 2 * index / (len(letters) - 1)
        # The gray letter always; the glow one layer above it, only for the selected gear
        for kind, material, layer, lit in (("Gear_Letter", base, 1, False), ("Gear_Letter_Glow", glow_material, 2, True)):
            mesh = bpy.data.meshes.new(f"{kind}_{index}")
            mesh.from_pydata([(px, py, GEAR_SURFACE + layer * LAYER_OFFSET) for px, py in points[4 * index:4 * index + 4]],
                             [], [range(4)])
            for item, uv in zip(mesh.uv_layers.new(name="UVMap").data, uvs[4 * index:4 * index + 4]):
                item.uv = uv
            mesh.materials.append(material)
            obj = bpy.data.objects.new(f"{kind}_{index}", mesh)
            export.objects.link(obj)
            if lit:
                obj.EDMProps.EMISSIVE_ARG = dash_lights.BRIGHTNESS_ARG
                edm.key_argument(obj, ARGS["gear"], f"{kind}_{index}", "VISIBLE",
                                 {step: abs(step - value) < 0.25 for step in steps})


def add_window_switches(export):
    # Black on the black panel: dark gray plastic, so that their edges catch some light.
    switches = sorted(animations.split_loose("Console_Center_Buttons"), key=lambda piece: -animations.world_center(piece).y)
    material = textures.plain_material(switches[0].data.materials[0], "Window_Switch", WINDOW_SWITCH_COLOR,
                              WINDOW_SWITCH_ROUGHMET)
    for switch in switches:
        switch.data.materials[0] = material
    for side, switch in zip(("left", "right"), switches, strict=True):
        center, size = animations.world_center(switch), half_size(switch)
        rocker = split_rocker(switch, f"Window_Switch_{side.title()}")
        # The rocker turns around the middle of its lower edge, on the frame.
        pivot = animations.world_center(rocker) - Vector((0, 0, half_size(rocker).z))
        control(export, f"Window_{side.title()}", ARGS[f"window_{side}"], pivot, "rotation_quaternion",
                turn(Vector((0, 1, 0)), -WINDOW_ANGLE, (-1, 0, 1)), [rocker])
        clickable(export, f"WINDOW_{side.upper()}", center, size)


def split_rocker(switch, name):
    """Separate the rocker of a window switch from its frame, which stays in place. Return the rocker."""
    low = min((switch.matrix_world @ vertex.co).z for vertex in switch.data.vertices) + WINDOW_SWITCH_RIM
    bpy.ops.object.select_all(action="DESELECT")
    switch.select_set(True)
    bpy.context.view_layer.objects.active = switch
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.mesh.select_all(action="DESELECT")
    data = bmesh.from_edit_mesh(switch.data)  # a selection made in Object Mode gets lost
    count = 0
    for face in data.faces:
        face.select_set(min((switch.matrix_world @ vertex.co).z for vertex in face.verts) > low)
        count += face.select
    bmesh.update_edit_mesh(switch.data)
    if not 0 < count < len(data.faces):
        raise RuntimeError(f"{name}: {count} of {len(data.faces)} faces above the frame")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    rocker = next(obj for obj in bpy.context.selected_objects if obj != switch)
    rocker.name = rocker.data.name = name
    switch.name = switch.data.name = f"{name}_Frame"
    print(f"{name}: rocker {count} faces, frame {len(switch.data.polygons)} faces")
    return rocker


def add_doors(export):
    objects = bpy.data.objects
    for side, suffix, sign in (("left", "FL", 1), ("right", "FR", -1)):
        door = objects[f"Door_{suffix}"]
        pieces = animations.split_loose(f"Door_Handle_{suffix}")
        flaps = [piece for piece in pieces if len(piece.data.polygons) == HANDLE_FACES]
        if len(flaps) != 1:
            raise RuntimeError(f"Door handle {side}: {len(flaps)} flaps")
        flap = flaps[0]
        animations.join([piece for piece in pieces if piece != flap], f"Door_Handle_{suffix}")
        flap.name = flap.data.name = f"Door_Flap_{suffix}"
        center, size = animations.world_center(flap), half_size(flap)
        # The front edge moves into the cabin.
        control(export, f"Door_{side.title()}", ARGS[f"door_{side}"], (HANDLE_HINGE, center.y, center.z),
                "rotation_quaternion", turn(Vector((0, 0, 1)), -sign * HANDLE_ANGLE, (0, 1)), [flap], door)
        clickable(export, f"DOOR_{side.upper()}", center, size, door)
        glass = objects[f"Door_Mirror_{suffix}"]
        clickable(export, f"MIRROR_{side.upper()}", animations.world_center(glass), half_size(glass), door)


def add_controls(export):
    bpy.context.scene.frame_set(100)
    buttons = add_buttons(export)
    add_wheel(export)
    add_pedals(export)
    add_gear(export)
    add_window_switches(export)
    add_doors(export)
    print(f"Controls: {len(buttons)} buttons, arguments {min(buttons.values())}-{max(buttons.values())}, "
          f"{sum(obj.name.startswith('PNT_') for obj in export.all_objects)} clickable points")
    return buttons
