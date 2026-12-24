"""Argument animations of kitt.edm. build_kitt.py calls add_animations() after the materials are ready,
and write_keys() after the collision objects are parented.

ARGS: the exterior arguments by name, from build_kitt_args.py.

Every control is an Empty at its pivot. All Empties are created and parented in the source pose first;
the keys follow at the end, so that a key cannot move something that is parented later.
Coordinates: metres, +X forward, +Y left, +Z up.
"""

import math

import bmesh
import bpy
import build_kitt_args as registry
import build_kitt_nozzles as nozzles
import build_kitt_textures as textures
import edm_snippets as edm
import numpy as np
from mathutils import Matrix, Quaternion, Vector

ARGS = {**registry.DCS, **registry.EXTERIOR, **registry.SURFACES}  # exterior arguments by name (build_kitt_args.py)

# Travel in metres from the source pose: down, up. Up ends before the tire touches the painted body
# (front, 21 mm) or the underbody (rear, 49 mm). The front tires touch the hidden wheel wells from 18 mm
# and when steered from about 15 degrees.
SUSPENSION = {"F": (0.08, 0.020), "R": (0.08, 0.048)}
REST = {axle: down / (down + up) for axle, (down, up) in SUSPENSION.items()}
STEER_ANGLE = 35  # the V-Ray scene's pose; use the same value for wheel_steering_angle_max

DOOR_ANGLE = 62
# Left door axis (vertical, right door mirrored), a few millimetres from the tips of the hinge brackets in
# Door_Body_Sub (0.485, 0.860): with an axis further away, the open door leaves a gap at the brackets or
# the brackets show through its skin. The overlap with the body near the hinge is hidden by the fender.
# The pivots of the source files are at the outer edge of the door and leave a gap of 8 cm.
DOOR_PIVOT = (0.490, 0.855)
# Left window (right one mirrored): a turn around a slightly tilted axis, fitted so that the glass always
# passes the same slot at the top of the door (within 3.3 mm) and ends completely inside the door.
WINDOW_PIVOT = (-0.2750, -0.2706, 0.4173)
WINDOW_AXIS, WINDOW_ANGLE = (1.0, -0.02081, 0.04999), math.degrees(-0.36255)
# HeadLight_Left and HeadLight_Right of the V-Ray scene
HEADLIGHT_PIVOTS = {"L": (1.8554, 0.6197, 0.6487), "R": (1.8517, -0.6150, 0.6467)}
HEADLIGHT_ANGLE = -66  # around +Y: points the lens straight ahead
HOOD_PIVOT, HOOD_ANGLE = (0.56, 0.0, 0.89), -40
# Hatch hinge at the front edge of its black border, as high as its corners (1.18; 1.20 in the middle): the corners
# stay on the roof when it opens, the middle goes a little into the roof
HATCH_PIVOT, HATCH_ANGLE = (-1.06, 0.0, 1.18), 50
# The black border of the rear window lies inside the 4.6 mm thick glass. It has only 38 faces, so its outer edge
# cut through the curved glass and left jagged dark patches (also in the download). With 1.25 mm, 0.007 % of its
# area is still above the glass instead of 6.8 %; from 2 mm, it comes out at the bottom.
HATCH_BORDER_LOWER = 0.00125  # metres along the normals
# Hatch sides (SPM): a panel on each side fills the gap between the open hatch and the body. Its top edge follows the
# lower side edge of the hatch (left side, from the hinge to the rear; measured on the model: the outer edge of the
# black border of the glass until x -1.98, then the tailboard). Its bottom edge follows the inner edge of the body
# opening that the hatch rests on (HATCH_SIDE_BODY, y and z at the same x), moved out and down by HATCH_SIDE_UNDER so
# that it ends under the body skin, at the opening HATCH_SIDE_OPEN: an edge only turned with the hatch hangs inside the
# opening, and you can see past it into the car. The top is moved in by HATCH_SIDE_INSET, under the hatch. Between
# their rear edges, the rear panel with the nozzles and the grille closes the rear (build_kitt_nozzles.py). Their
# inside and the rear panel have the body paint. Hidden while the hatch is closed.
HATCH_SIDE_EDGE = ((-1.063, 0.541, 1.179), (-1.085, 0.596, 1.155), (-1.101, 0.615, 1.136), (-1.143, 0.654, 1.093),
                   (-1.191, 0.689, 1.048), (-1.262, 0.735, 0.984), (-1.301, 0.754, 0.953), (-1.329, 0.767, 0.935),
                   (-1.359, 0.775, 0.923), (-1.402, 0.776, 0.917), (-1.528, 0.765, 0.912), (-1.692, 0.747, 0.902),
                   (-1.834, 0.731, 0.893), (-1.977, 0.715, 0.884), (-2.12, 0.710, 0.866), (-2.30, 0.689, 0.850))
HATCH_SIDE_BODY = ((0.588, 1.155), (0.613, 1.131), (0.628, 1.115), (0.663, 1.073), (0.697, 1.028), (0.740, 0.964),
                   (0.758, 0.934), (0.768, 0.918), (0.772, 0.908), (0.773, 0.903), (0.765, 0.897), (0.751, 0.889),
                   (0.738, 0.881), (0.725, 0.872), (0.711, 0.863), (0.690, 0.847))
HATCH_SIDE_UNDER = (0.01, 0.03)  # metres out and down
# The bottom edge of the rear panel (and the rear bottom corners of the side panels), x and z where it is at the
# opening HATCH_SIDE_OPEN: just under the flat plastic top of the tail lights (z 0.837 in the middle, 0.824 at the
# sides), in front of their round glass corner (from x -2.34): deeper or further back, it shows through the glass.
HATCH_SIDE_OPEN, HATCH_REAR_BOTTOM = 0.15, (-2.305, 0.815)
HATCH_SIDE_INSET = 0.005   # metres towards the middle
HATCH_SIDE_BACK = 0.001    # metres between the white outside and the black inside
# White outside: base color, roughness, cavity (strength of the reflections, 1 = normal)
HATCH_SIDE_WHITE = ("Hatch_Side_White", 0.8, 0.5, 0.5)
HATCH_SIDE_HIDDEN = {-1: False, 0: False, 0.01: True, 1: True}  # VISIBLE keys on the hatch argument
# Pivot, axis (tilted so that the blade stays above the curved windshield) and angle
WIPERS = {"L": ((0.646, 0.628, 0.834), (0.520, 0.119, 0.846), -80),
          "R": ((0.708, -0.100, 0.850), (0.578, -0.028, 0.815), -90)}

SCANNER_EDGES = (0.1965, 0.1335, 0.0685, 0.0, -0.0685, -0.1335, -0.1965)  # between the cells, Y
# Scanner glow: additive copies of the bulbs (lamp) and of the reflectors and lamp bases (reflector).
# Additive Self Illumination (Bazar/shaders/model/functions/forward_def_ps.hlsl, emissivePS):
#     glow = Base Color (linear) * Emissive Value * 5
# The Emissive color and the Emissive Mask are not used.
# {argument: (value, color)}. At night, 0.01 is already bright, so the values grow by a factor, not by a fixed
# step. Both parts start red and end with the same warm color and value; the lamp starts first and goes out
# last. More green = more yellow, more blue = more pink.
SCANNER_FULL = (3.0, (1.0, 0.015, 0.004))
# The lamp's color has only four real steps (0, 0.6, 0.8, 1), the rest is on straight lines between them: the
# exporter would drop smaller steps. From 0.6, the green is bright enough to turn the lamp yellow before the
# reflector, so it goes down there, close to the reflector's.
SCANNER_LAMP = {
    0: (0, (1.0, 0.004, 0.001)), 0.1: (0.0004, (1.0, 0.00555, 0.00133)),
    0.2: (0.0015, (1.0, 0.0071, 0.00167)), 0.35: (0.007, (1.0, 0.00943, 0.00217)),
    0.5: (0.03, (1.0, 0.01175, 0.00267)), 0.6: (0.085, (1.0, 0.0133, 0.003)),
    0.65: (0.11, (1.0, 0.01185, 0.003)), 0.7: (0.185, (1.0, 0.0104, 0.003)),
    0.8: (0.41, (1.0, 0.0075, 0.003)), 0.9: (1.28, (1.0, 0.01125, 0.0035)), 1: SCANNER_FULL}
SCANNER_REFLECTOR = {
    0: (0, (1.0, 0.002, 0.0005)), 0.2: (0, (1.0, 0.002, 0.0005)), 0.35: (0.0012, (1.0, 0.002, 0.0005)),
    0.5: (0.01, (1.0, 0.003, 0.0005)), 0.65: (0.06, (1.0, 0.004, 0.001)), 0.8: (0.35, (1.0, 0.007, 0.002)),
    0.9: (1.2, (1.0, 0.011, 0.003)), 1: SCANNER_FULL}
# The exporter drops keys that are less than about 0.001 away from a straight line, also the small values that
# matter at night. So value * scale and color / scale are exported, which gives the same glow. From about 10,
# the color keys get lost instead. Compare the keys in the EDM after changing the tables.
SCANNER_LAMP_SCALE, SCANNER_REFLECTOR_SCALE = 3, 2
SCANNER_GLOW_OFFSET = 0.0003  # metres along the normals, so that the copies do not flicker against the originals
# No glass near the glow: glass multiplies what is already drawn behind it, and that order changes with the
# camera angle. So the cover (Kitt_Glass) is left out, the reflectors get its filter color, and the bulbs
# (Kitt_Res_Glass) are solid. DecalId does not help: the glow loses its bloom and hides the parts when off.
SCANNER_COVER_FILTER = (0.408, 0.04, 0.04)
SCANNER_BULB = (0.03, 0.001, 0.001)
# RoughMet of the reflectors: AO, roughness, metallic, cavity. Only the cavity differs from the V-Ray conversion
# (1.0). It weakens the reflected sunlight, which made red triangles in the cells; the glow copies do not use it.
# A darker base color alone helped less. AO (only reflected sky) and the cover as ONLY_SHADOW had almost no effect.
SCANNER_REFLECTOR_ROUGHMET = (1.0, 0.5, 1.0, 0.15)

WHITE = (1.0, 0.86, 0.65)
# Normal emission of the other lamps at argument 1. DCS cuts it off at 0.1, so it cannot make a lamp bright. The
# reflectors behind the lenses only get a little: with more, they are a flat white surface that hides the lens.
EMISSION = 10.0
REFLECTOR_EMISSION = 0.02
# Bright lamps: additive copies with an image (add_lamp_glow). Glow = image (linear) * alpha^2 * value * 5. The
# values are for argument 1 and rise evenly from 0.
GLOW_FRONT, GLOW_REAR, GLOW_MARKER = 2.0, 0.5, 0.3
GLOW_SIZE = 2048
RED = (1.0, 0.02, 0.008)
# Underglow lamps, inside each wheel house: metres above the tire center (radius 0.33: just above the tread) and
# behind it, the direction (forward per metre down), watts at argument 1, range in metres, cone in degrees, and the
# soft edge of the cone (0..1)
UNDERGLOW_ABOVE, UNDERGLOW_BACK, UNDERGLOW_FORWARD = 0.37, 0.12, 0.3
UNDERGLOW_POWER, UNDERGLOW_RANGE, UNDERGLOW_ANGLE, UNDERGLOW_BLEND = 400, 1.6, 140, 1.0
# Exhaust pipes (mesh Exhaust): the middle of each pipe's end and its direction, measured on the model. A connector there
# for the EFM's startup flame (JetEngineStartup): subtype 0 = EXHAUST_1_1 (left), 1 = EXHAUST_2_1 (right); local +X
# along the pipe, out of it.
EXHAUST_TIP, EXHAUST_DIRECTION = (-2.2782, 0.4548, 0.2713), (-0.953, 0.01, -0.301)
# Look of each lamp in the glow images: color, strength of the hot centre, brightness of the edge (part of the centre),
# how fast it falls off, brightness of the dark parts of the lens pattern.
GLOW_HEADLIGHT = (WHITE, 1.0, 0.10, 4.0, 0.35)
GLOW_FOG = (WHITE, 0.5, 0.15, 3.0, 0.35)
GLOW_RED = (RED, 1.0, 0.35, 1.5, 0.80)
GLOW_REVERSE = (WHITE, 0.8, 0.30, 2.0, 0.50)

_pending = []


def mesh(name):
    return bpy.data.objects[name]


def world_center(obj):
    points = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
    return Vector([(min(p[i] for p in points) + max(p[i] for p in points)) / 2 for i in range(3)])


def split_loose(name):
    """Separate a mesh into its connected pieces (custom normals stay) and return them."""
    obj = mesh(name)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    pieces = list(bpy.context.selected_objects)
    bpy.context.view_layer.update()
    return pieces


def join(pieces, name):
    """Join pieces again into one object called name."""
    bpy.ops.object.select_all(action="DESELECT")
    for piece in pieces:
        piece.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    if len(pieces) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = obj.data.name = name
    return obj


def parent_keep(obj, parent):
    world = obj.matrix_world.copy()
    obj.parent = parent
    obj.matrix_parent_inverse = Matrix.Identity(4)
    obj.matrix_basis = parent.matrix_world.inverted() @ world


def control(export, name, pivot, children=(), parent=None):
    """Create an unrotated Empty at a world position and parent the children to it."""
    empty = bpy.data.objects.new(name, None)
    empty.empty_display_size = 0.12
    export.objects.link(empty)
    empty.matrix_world = Matrix.Translation(pivot)
    bpy.context.view_layer.update()
    if parent:
        parent_keep(empty, parent)
        bpy.context.view_layer.update()
    for item in children:
        parent_keep(item, empty)
    bpy.context.view_layer.update()
    return empty


def rotate(obj, key, axis, angles):
    """angles: {argument value: degrees}. Adds keys so that no step is larger than 45 degrees."""
    values = sorted(angles.items())
    keys = {}
    for (start, a), (end, b) in zip(values, values[1:]):
        steps = max(1, math.ceil(abs(b - a) / 45))
        for step in range(steps + 1):
            part = step / steps
            keys[start + (end - start) * part] = tuple(
                Quaternion(Vector(axis).normalized(), math.radians(a + (b - a) * part)))
    _pending.append((obj, key, "rotation_quaternion", keys))


def move(obj, key, offsets):
    """offsets: {argument value: offset from the source pose in the parent's axes}."""
    rest = obj.location.copy()
    _pending.append((obj, key, "location", {value: tuple(rest + Vector(offset))
                                            for value, offset in offsets.items()}))


def write_keys():
    for obj, key, prop, keys in _pending:
        edm.key_argument(obj, ARGS[key], f"{key}_{obj.name}", prop, keys)
    print(f"Animated {len(_pending)} objects with {len({key for _, key, _, _ in _pending})} arguments")
    _pending.clear()
    bpy.context.scene.frame_start, bpy.context.scene.frame_end = 0, 200
    bpy.context.scene.frame_set(100)


def add_doors(export):
    for side, sign in (("L", 1), ("R", -1)):
        door = mesh(f"Door_F{side}")
        parts = list(door.children)
        worlds = {part: part.matrix_world.copy() for part in parts}
        door.location.x, door.location.y = DOOR_PIVOT[0], sign * DOOR_PIVOT[1]
        bpy.context.view_layer.update()
        for part in parts:
            part.matrix_basis = door.matrix_world.inverted() @ worlds[part]
        bpy.context.view_layer.update()
        rotate(door, f"door_{side}", (0, 0, 1), {0: 0, 1: -sign * DOOR_ANGLE})

        x, y, z = WINDOW_PIVOT
        window = control(export, f"Window_{side}", (x, sign * y, z), [mesh(f"Door_Glass_F{side}")], parent=door)
        # A mirrored turn has the mirrored axis with the opposite sign and the same angle.
        axis = WINDOW_AXIS if side == "L" else (-WINDOW_AXIS[0], WINDOW_AXIS[1], -WINDOW_AXIS[2])
        rotate(window, f"window_{side}", axis, {0: 0, 1: WINDOW_ANGLE})


def add_body_parts(export):
    # The two buckets around the headlights are part of the hood mesh, but stay on the body.
    pieces = sorted(split_loose("Body_Hood"), key=lambda piece: len(piece.data.polygons))
    for piece in pieces[:-1]:
        side = "L" if world_center(piece).y > 0 else "R"
        piece.name = piece.data.name = f"Headlight_Bucket_{side}"
    hood = pieces[-1]
    hood.name = hood.data.name = "Body_Hood"
    rotate(control(export, "Hood", HOOD_PIVOT, [hood]), "hood", (0, 1, 0), {0: 0, 1: HOOD_ANGLE})

    for side in "LR":
        chrome = "HeadLight_Chrome_L" if side == "L" else "Headlight_Chrome_R"
        parts = [mesh(name) for name in (f"Headlight_Body_{side}", f"Headlight_Glass_{side}", chrome)]
        rotate(control(export, f"Headlight_{side}", HEADLIGHT_PIVOTS[side], parts),
               f"headlight_{side}", (0, 1, 0), {0: 0, 1: HEADLIGHT_ANGLE})

    # Black_Glass contains the black borders of the windshield and of the hatch.
    pieces = split_loose("Black_Glass")
    rear = [piece for piece in pieces if world_center(piece).x < -0.9]
    # The largest rear piece is the border, the others are the four buttons.
    border = max(rear, key=lambda piece: sum(face.area for face in piece.data.polygons))
    normals = [vertex.normal.copy() for vertex in border.data.vertices]
    for vertex, normal in zip(border.data.vertices, normals):
        vertex.co -= normal * HATCH_BORDER_LOWER
    border.data.update()
    join([piece for piece in pieces if piece not in rear], "Black_Glass_Front")
    parts = [join(rear, "Black_Glass_Hatch")]
    parts += [mesh(name) for name in ("Back_Glass", "Back_Glass_Plastic", "Body_TailBoard", "Body_Wing")]
    hatch = control(export, "Hatch", HATCH_PIVOT, parts)
    rotate(hatch, "hatch", (0, 1, 0), {0: 0, 1: HATCH_ANGLE})
    add_hatch_sides(export, hatch)

    for side, (pivot, axis, angle) in WIPERS.items():
        parts = [mesh(f"Wiper_{side}"), mesh(f"Wiper_Plastic_{side}")]
        rotate(control(export, f"Wiper_Arm_{side}", pivot, parts), "wipers", axis, {0: 0, 1: angle})


def side_material():
    """Default EDM material with one base color, roughness and cavity (HATCH_SIDE_WHITE)."""
    name, color, roughness, cavity = HATCH_SIDE_WHITE
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    shader.inputs["Base Color"].default_value = (color, color, color, 1)
    file = f"kitt_rm_{name.lower()}.png"
    textures.write_color(file, (1.0, roughness, 0.0, cavity))
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(str(textures.TEXTURES / file))
    node.image.colorspace_settings.name = "Non-Color"
    tree.links.new(node.outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
    return material


def hatch_panel(export, hatch, name, strip, outward, materials):
    """A two-layer panel under the hatch, hidden while it is closed. strip: (top, bottom) point lists; outward: the
    direction its outside faces; materials: of the outside and of the inside, HATCH_SIDE_BACK apart."""
    top, bottom = strip
    data = bmesh.new()
    uv = data.loops.layers.uv.new("UVMap")  # the exporter needs one; a projection in metres
    for layer, offset in enumerate((Vector(), -outward * HATCH_SIDE_BACK)):  # layer = material index
        upper = [data.verts.new(point + offset) for point in top]
        lower = [data.verts.new(point + offset) for point in bottom]
        for i in range(len(top) - 1):
            face = data.faces.new((upper[i], lower[i], lower[i + 1], upper[i + 1]))
            face.material_index = layer
            face.smooth = True  # smooth over the bends; each layer has its own vertices
            face.normal_update()
            if (face.normal.dot(outward) > 0) != (layer == 0):  # outside faces out, inside faces in
                face.normal_flip()
            for loop in face.loops:
                co = loop.vert.co
                loop[uv].uv = (co.x + co.y, co.z)
    obj = bpy.data.objects.new(name, bpy.data.meshes.new(name))
    data.to_mesh(obj.data)
    data.free()
    for material in materials:
        obj.data.materials.append(material)
    export.objects.link(obj)
    bpy.context.view_layer.update()
    parent_keep(obj, hatch)
    edm.key_argument(obj, ARGS["hatch"], name, "VISIBLE", HATCH_SIDE_HIDDEN)


def add_hatch_rear(export, hatch, corners):
    """The rear panel with the nozzles and the grille (build_kitt_nozzles.py) between the rear edges of the side
    panels. corners: top left, top right, bottom left, bottom right. All parts are under one Empty, Hatch_Rear, that
    hides them while the hatch is closed."""
    top_l, top_r, bottom_l, bottom_r = corners
    center = (top_l + top_r + bottom_l + bottom_r) / 4
    up = ((top_l + top_r) - (bottom_l + bottom_r)).normalized()
    left = (top_l - top_r).normalized()
    # Frame of the panel: x into the car, y to the left, z up along the panel
    axes = Matrix((left.cross(up), left, up)).transposed()
    placement = Matrix.Translation(center) @ axes.to_4x4()
    size = ((top_l - top_r).length, ((top_l + top_r) - (bottom_l + bottom_r)).length / 2)
    parts = nozzles.add_rear(export, size, placement, ARGS["nozzles"])
    bpy.context.view_layer.update()
    rear = control(export, "Hatch_Rear", center, parts, parent=hatch)
    edm.key_argument(rear, ARGS["hatch"], "Hatch_Rear", "VISIBLE", HATCH_SIDE_HIDDEN)


def add_hatch_sides(export, hatch):
    """A panel on each side of the hatch (HATCH_SIDE_EDGE): white outside, body paint inside. The rear panel closes
    the gap between their rear edges."""
    materials = [side_material(), mesh_material(nozzles.PAINT)]
    pivot = Vector(HATCH_PIVOT)
    # From the opening HATCH_SIDE_OPEN into the closed hatch
    closed = Matrix.Rotation(math.radians(-HATCH_ANGLE * HATCH_SIDE_OPEN), 3, "Y")
    def close(point):
        return pivot + closed @ (point - pivot)
    out, down = HATCH_SIDE_UNDER
    rear = []
    for side, sign in (("L", 1), ("R", -1)):
        top = [Vector((x, sign * (y - HATCH_SIDE_INSET), z)) for x, y, z in HATCH_SIDE_EDGE]
        bottom = [close(Vector((x, sign * (y + out), z - down)))
                  for (x, _, _), (y, z) in zip(HATCH_SIDE_EDGE, HATCH_SIDE_BODY)]
        rear_bottom = close(Vector((HATCH_REAR_BOTTOM[0], 0, HATCH_REAR_BOTTOM[1])))
        bottom[-1] = Vector((rear_bottom.x, top[-1].y, rear_bottom.z))
        hatch_panel(export, hatch, f"Hatch_Side_{side}", (top, bottom), Vector((0, sign, 0)), materials)
        rear.append((top[-1], bottom[-1]))
    (top_l, bottom_l), (top_r, bottom_r) = rear
    add_hatch_rear(export, hatch, (top_l, top_r, bottom_l, bottom_r))


def add_wheels(export):
    """suspension > steering (front) > rotation > tire, rim, cover and disk"""
    for wheel in ("FL", "FR", "RL", "RR"):
        parts = [mesh(f"{part}_{wheel}") for part in ("Tire", "Rim", "Rim_Cover", "Disk")]
        pivot = world_center(parts[0])
        strut = control(export, f"Strut_{wheel}", pivot)
        parent = strut
        if wheel[0] == "F":
            parent = control(export, f"Steer_{wheel}", pivot, parent=strut)
            rotate(parent, f"steer_{wheel}", (0, 0, 1), {-1: -STEER_ANGLE, 0: 0, 1: STEER_ANGLE})
        spin = control(export, f"Spin_{wheel}", pivot, parts, parent=parent)
        rotate(spin, f"spin_{wheel}", (0, 1, 0), {0: 0, 1: 360})  # forward: the top moves to +X
        down, up = SUSPENSION[wheel[0]]
        move(strut, f"strut_{wheel}", {0: (0, 0, -down), 1: (0, 0, up)})
    print("Strut argument of the source pose:", {axle: round(value, 3) for axle, value in REST.items()})


def emissive(name, source, strength=EMISSION):
    """Let a material glow in a color or with an image of the mod. The value is keyed once; every object
    that uses the material sets its own argument with EMISSIVE_ARG."""
    tree = mesh_material(name).node_tree
    shader = edm.find_edm_nodes(mesh_material(name))[0]
    if isinstance(source, str):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.get(source) or bpy.data.images.load(str(textures.TEXTURES / source))
        tree.links.new(node.outputs["Color"], shader.inputs["Emissive"])
    else:
        shader.inputs["Emissive"].default_value = (*source, 1.0)
    for frame, value in ((0, 0.0), (100, 0.0), (200, strength)):
        shader.inputs["Emissive Value"].default_value = value
        shader.inputs["Emissive Value"].keyframe_insert("default_value", frame=frame)
    make_linear(tree.animation_data.action)


def uv_box(obj):
    uvs = [item.uv for item in obj.data.uv_layers.active.data]
    return [limit(uv[i] for uv in uvs) for limit in (min, max) for i in (0, 1)]


def write_glow_image(name, source, lamps):
    """Write a glow image for the UVs of the lamps. lamps: [(uv_box, look)], see GLOW_HEADLIGHT. The lens pattern
    comes from the source image. Everything else is black."""
    pattern = textures.read_image(source, GLOW_SIZE)[..., :3].max(axis=2)
    pixels = np.zeros((GLOW_SIZE, GLOW_SIZE, 4), dtype=np.float32)
    pixels[..., 3] = 1
    for (left, bottom, right, top), (color, strength, edge, falloff, dark) in lamps:
        x0, x1 = round(left * GLOW_SIZE), round(right * GLOW_SIZE)
        y0, y1 = round((1 - top) * GLOW_SIZE), round((1 - bottom) * GLOW_SIZE)  # top row first
        y, x = np.mgrid[y0:y1, x0:x1]
        distance = ((2 * x - x0 - x1) / (x1 - x0)) ** 2 + ((2 * y - y0 - y1) / (y1 - y0)) ** 2
        lens = pattern[y0:y1, x0:x1]
        lens = np.clip(lens / max(np.percentile(lens, 98), 0.01), 0, 1)
        glow = strength * (edge + (1 - edge) * np.exp(-falloff * distance)) * (dark + (1 - dark) * lens)
        linear = glow[..., None] * np.array(color)
        pixels[y0:y1, x0:x1, :3] = np.where(linear <= 0.0031308, linear * 12.92,
                                            1.055 * np.maximum(linear, 1e-9) ** (1 / 2.4) - 0.055)
    textures.write_pixels(name, pixels)
    return name


def image_glow_material(name, image, strength):
    """Create an additive material that glows with an image of the mod."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    shader.transparency = "SUM_BLENDING_SI"
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(str(textures.TEXTURES / image), check_existing=True)
    tree.links.new(node.outputs["Color"], shader.inputs["Emissive"])
    value = shader.inputs["Emissive Value"]
    for frame, level in ((0, 0.0), (100, 0.0), (200, strength)):
        value.default_value = level
        value.keyframe_insert("default_value", frame=frame)
    make_linear(tree.animation_data.action)
    return material


def mesh_material(name):
    return bpy.data.materials[name]


def make_linear(action):
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for key in curve.keyframe_points:
                        key.interpolation = "LINEAR"


def spot(export, name, key, position, direction, energy, distance, angle, color=WHITE, parent=None, blend=0.5):
    """Create a Spot light. key: name in ARGS, or the number of a cockpit argument. Energy in watts at argument 1,
    direction in world axes of the source pose, blend: the soft edge of the cone (0..1)."""
    data = bpy.data.lights.new(name, "SPOT")
    data.color = color
    data.use_custom_distance, data.cutoff_distance = True, distance
    data.spot_size, data.spot_blend = math.radians(angle), blend
    obj = bpy.data.objects.new(name, data)
    export.objects.link(obj)
    obj.matrix_world = (Matrix.Translation(position)
                        @ Vector(direction).to_track_quat("-Z", "Y").to_matrix().to_4x4())
    bpy.context.view_layer.update()
    if parent:
        parent_keep(obj, parent)
    obj.EDMProps.LIGHT_POWER_ARG = ARGS[key] if isinstance(key, str) else key
    for frame, value in ((0, 0.0), (100, 0.0), (200, energy)):
        data.energy = value
        data.keyframe_insert("energy", frame=frame)
    make_linear(data.animation_data.action)


def split_by_y(name, edges):
    """Cut a mesh into parts at Y values (faces stay whole). Returns the parts from +Y to -Y."""
    parts, rest = [], mesh(name)
    for edge in edges:
        bpy.ops.object.select_all(action="DESELECT")
        rest.select_set(True)
        bpy.context.view_layer.objects.active = rest
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_mode(type="FACE")
        bpy.ops.mesh.select_all(action="DESELECT")
        data = bmesh.from_edit_mesh(rest.data)  # a selection made in Object Mode gets lost
        for face in data.faces:
            face.select_set((rest.matrix_world @ face.calc_center_median()).y > edge)
        bmesh.update_edit_mesh(rest.data)
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        parts.append(next(obj for obj in bpy.context.selected_objects if obj != rest))
    return parts + [rest]


def add_lights(export):
    # Headlights and fog lights: the lenses glow, the reflectors only a little, Spot lights light the road.
    emissive("Light_Chrome", WHITE, REFLECTOR_EMISSION)
    for side in "LR":
        chrome = mesh("HeadLight_Chrome_L" if side == "L" else "Headlight_Chrome_R")
        chrome.EDMProps.EMISSIVE_ARG = ARGS[f"headlamp_{side}"]
        unit = mesh(f"Headlight_{side}")
        lens = world_center(mesh(f"Headlight_Glass_{side}"))
        # Direction in the closed pose that points forward and 2 degrees down when the unit is up.
        raised = Matrix.Rotation(math.radians(HEADLIGHT_ANGLE), 3, "Y")
        direction = raised.inverted() @ Vector((math.cos(math.radians(2)), 0, -math.sin(math.radians(2))))
        spot(export, f"Headlight_Spot_{side}", "headlight_beams", lens + direction * 0.06, direction,
             2500, 65, 38, parent=unit)
    mesh("Headlight_Three_Chrome").EDMProps.EMISSIVE_ARG = ARGS["grille_lamps"]
    # Fog lights: wide and short. If the ground gets too bright, the paint beside the grille reflects it.
    for side, sign in (("L", 1), ("R", -1)):
        spot(export, f"Grille_Spot_{side}", "grille_beams", (2.40, sign * 0.46, 0.37), (1, sign * 0.1, -0.08),
             500, 18, 100)

    # Side markers: the brighter version of the same texture is the lit state. Orange in front, red at the rear.
    lit_markers = textures.copy_image("Light_Blinker_Diffuse.png")
    emissive("Light_Blinker", lit_markers)
    lamps = split_loose("Light_Blinker")
    rear = [piece for piece in lamps if world_center(piece).x < 0]
    markers = {"rear": join(rear, "Marker_Rear")}
    for piece in [piece for piece in lamps if piece not in rear]:
        side = "FL" if world_center(piece).y > 0 else "FR"
        markers[side] = join([piece], f"Marker_{side}")
    if set(markers) != {"rear", "FL", "FR"}:
        raise RuntimeError(f"Unexpected side markers: {sorted(markers)}")

    # Rear panels: the two inner ones are white (reverse), then 3 red ones on each side. As on the real car, the two
    # inner red ones are also the brake lights and turn signals, the outer one is only a dim parking light.
    emissive("Back_Light_Flasher", textures.file_name("Back_Light_Flasher_Diffuse.png"))
    panels = split_loose("Back_Light_Flasher")
    inner = [piece for piece in panels if abs(world_center(piece).y) < 0.32]
    red = {"L": [piece for piece in panels if piece not in inner and world_center(piece).y > 0],
           "R": [piece for piece in panels if piece not in inner and world_center(piece).y < 0]}
    if sorted(len(pieces) for pieces in red.values()) != [3, 3]:
        raise RuntimeError(f"Expected 3 red rear lamps on each side: {[len(pieces) for pieces in red.values()]}")
    outer = [max(pieces, key=lambda piece: abs(world_center(piece).y)) for pieces in red.values()]
    rear_boxes = [(uv_box(piece), GLOW_REVERSE if piece in inner else GLOW_RED) for piece in panels]
    rear_lamps = {f"rear_{side}": join([piece for piece in pieces if piece not in outer], f"Rear_Lamps_Red_{side}")
                  for side, pieces in red.items()}
    rear_lamps["rear_outer"] = join(outer, "Rear_Lamps_Red_Outer")
    rear_lamps["reverse"] = join(inner, "Rear_Lamps_Reverse")
    for side, sign in (("L", 1), ("R", -1)):
        spot(export, f"Reverse_Spot_{side}", "reverse", (-2.42, sign * 0.263, 0.755), (-1, 0, -0.25), 400, 12, 90)
        # A faint red light on the ground; with the tail lights, it is hardly visible.
        spot(export, f"Rear_Spot_{side}", f"rear_{side}", (-2.42, sign * 0.53, 0.755), (-1, 0, -0.35), 60, 5, 110,
             color=RED)

    # Underglow (SPM): one red Spot light in each wheel house, above the back of the tire, pointing down and a little
    # forward. It lights the top of the tire, the wheel house and the ground around the wheel; the outer body faces
    # away, and a Spot light pointing down does not reach the trunk above it.
    for wheel in ("FL", "FR", "RL", "RR"):
        position = world_center(mesh(f"Tire_{wheel}")) + Vector((-UNDERGLOW_BACK, 0, UNDERGLOW_ABOVE))
        spot(export, f"Underglow_Spot_{wheel}", "underglow", position, (UNDERGLOW_FORWARD, 0, -1),
             UNDERGLOW_POWER, UNDERGLOW_RANGE, UNDERGLOW_ANGLE, color=RED, blend=UNDERGLOW_BLEND)

    # License plate: lit from above and behind it. The short range keeps the light off the ground, but in DCS, the
    # brightness grows with range^2 and only with power^(1/2.9) (exporter). So it needs a lot of power.
    emissive("Plate_Light", WHITE)
    mesh("Plate_Light").EDMProps.EMISSIVE_ARG = ARGS["plate_lamps"]
    for side, sign in (("L", 1), ("R", -1)):
        spot(export, f"Plate_Spot_{side}", "plate_lamps", (-2.52, sign * 0.087, 0.56), (0.105, 0, -0.11),
             1000, 0.6, 110)

    add_lamp_glow(export, rear_lamps, rear_boxes, markers, lit_markers)


def add_lamp_glow(export, rear_lamps, rear_boxes, markers, lit_markers):
    """Additive copies, like those of the scanner, because normal emission is too weak for bloom (EMISSION).
    The front ones are in front of the lens glass, the rear ones behind the grid and the tinted glass, which
    takes away only a tenth of the light."""
    fog = split_loose("Headlight_Three_Glass")
    boxes = [(uv_box(piece), GLOW_FOG) for piece in fog]
    join(fog, "Headlight_Three_Glass")
    boxes += [(uv_box(mesh(f"Headlight_Glass_{side}")), GLOW_HEADLIGHT) for side in "LR"]
    if len(boxes) != 8 or len(rear_boxes) != 8:
        raise RuntimeError(f"Expected 8 front and 8 rear lamps: {len(boxes)}, {len(rear_boxes)}")
    image = write_glow_image("kitt_glow_front.png", textures.VRAY["materials"]["Light_Glass"]["diffuse_map"]["file"],
                             boxes)
    front = image_glow_material("Lamp_Glow_Front", image, GLOW_FRONT)
    image = write_glow_image("kitt_glow_rear.png", "Back_Light_Flasher_Diffuse.png", rear_boxes)
    rear = image_glow_material("Lamp_Glow_Rear", image, GLOW_REAR)
    marker = image_glow_material("Lamp_Glow_Marker", lit_markers, GLOW_MARKER)

    copies = [(mesh(f"Headlight_Glass_{side}"), front, f"headlamp_{side}") for side in "LR"]
    copies.append((mesh("Headlight_Three_Glass"), front, "grille_lamps"))
    copies += [(obj, rear, key) for key, obj in rear_lamps.items()]
    copies += [(obj, marker, f"marker_{key}") for key, obj in markers.items()]
    for source, material, key in copies:
        source.EDMProps.EMISSIVE_ARG = ARGS[key] if material is not front else -1  # the lens itself is glass
        glow_copy(export, source, f"Lamp_Glow_{source.name}", material, ARGS[key], keyed_color=False)
    print(f"Lamp glow: {len(copies)} copies")


def glow_material(name, keys, scale):
    """Create an additive material with a keyed value and color, see SCANNER_LAMP."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    shader.inputs["Emissive"].default_value = (1, 0, 0, 1)  # not visible; black selects another shader
    shader.transparency = "SUM_BLENDING_SI"
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    value, base = shader.inputs["Emissive Value"], shader.inputs["Base Color"]
    for argument, (strength, color) in keys.items():
        value.default_value = strength * scale
        base.default_value = (*(part / scale for part in color), 1)
        for socket in (value, base):
            socket.keyframe_insert("default_value", frame=edm.argument_frame(argument))
    make_linear(tree.animation_data.action)
    return material


def glow_copy(export, source, name, material, argument, keyed_color=True):
    """Add an exact copy of a mesh that glows, moved out by SCANNER_GLOW_OFFSET."""
    obj = source.copy()
    obj.data = source.data.copy()
    obj.name = obj.data.name = name
    export.objects.link(obj)
    bpy.context.view_layer.update()
    obj.data.materials.clear()
    obj.data.materials.append(material)
    obj.data.polygons.foreach_set("material_index", [0] * len(obj.data.polygons))
    normals = [vertex.normal.copy() for vertex in obj.data.vertices]
    for vertex, normal in zip(obj.data.vertices, normals):
        vertex.co += normal * SCANNER_GLOW_OFFSET
    obj.data.update()
    obj.EDMProps.EMISSIVE_ARG = argument
    obj.EDMProps.COLOR_ARG = argument if keyed_color else -1


def add_scanner(export):
    """Each cell has a reflector, a lamp base and a bulb. All three get a copy that glows."""
    bpy.data.objects.remove(mesh("Kitt_Glass"))
    solid = mesh_material("Kitt_Scanner").copy()
    solid.name = "Scanner_Bulb"
    edm.find_edm_nodes(solid)[0].inputs["Base Color"].default_value = (*SCANNER_BULB, 1)
    mesh("Kitt_Res_Glass").data.materials[0] = solid
    shader = edm.find_edm_nodes(mesh_material("Kitt_Scanner"))[0]
    base = shader.inputs["Base Color"]
    base.default_value = (*(a * b for a, b in zip(base.default_value, SCANNER_COVER_FILTER)), 1)
    # Own texture: the bulbs and lamp bases keep the shared one.
    roughmet = "kitt_rm_scanner_reflector.png"
    textures.write_color(roughmet, SCANNER_REFLECTOR_ROUGHMET)
    node = shader.inputs["RoughMet (Non-Color)"].links[0].from_node
    settings = node.image.colorspace_settings.name, node.image.alpha_mode
    node.image = bpy.data.images.load(str(textures.TEXTURES / roughmet))
    node.image.colorspace_settings.name, node.image.alpha_mode = settings

    parts = {"Cell": split_by_y("Kitt_Chrome", SCANNER_EDGES)}
    for part, name in (("Lamp", "Kitt_Chrome_Sub"), ("Bulb", "Kitt_Res_Glass")):
        parts[part] = sorted(split_loose(name), key=lambda piece: -world_center(piece).y)
    if any(len(pieces) != 8 for pieces in parts.values()):
        raise RuntimeError(f"Expected 8 scanner cells: { {part: len(p) for part, p in parts.items()} }")

    # The lamp bases glow like the reflectors: unlit, they are dark patches behind the bulbs; like the bulbs,
    # they would light up before the cell.
    reflector = glow_material("Scanner_Glow_Reflector", SCANNER_REFLECTOR, SCANNER_REFLECTOR_SCALE)
    lamp = glow_material("Scanner_Glow_Lamp", SCANNER_LAMP, SCANNER_LAMP_SCALE)
    for part, material in (("Cell", reflector), ("Lamp", reflector), ("Bulb", lamp)):
        for index, obj in enumerate(parts[part]):
            obj.name = obj.data.name = f"Scanner_{part}_{index}"
            glow_copy(export, obj, f"Scanner_Glow_{part}_{index}", material, ARGS[f"scanner_{index}"])
        print(f"Scanner {part} faces:", [len(obj.data.polygons) for obj in parts[part]])


def add_exhaust_connectors(export):
    """EXHAUST_1_1 and EXHAUST_2_1 at the ends of the left and right exhaust pipe (EXHAUST_TIP)."""
    for index, sign in enumerate((1, -1), start=1):
        x, y, z = EXHAUST_TIP
        dx, dy, dz = EXHAUST_DIRECTION
        connector = bpy.data.objects.new(f"EXHAUST_{index}_1", None)
        connector.empty_display_size = 0.05
        connector.EDMProps.SPECIAL_TYPE = "CONNECTOR"
        export.objects.link(connector)
        turn = Vector((dx, sign * dy, dz)).to_track_quat("X", "Z").to_matrix().to_4x4()
        connector.matrix_world = Matrix.Translation((x, sign * y, z)) @ turn


def add_animations(export):
    add_exhaust_connectors(export)
    add_doors(export)
    add_body_parts(export)
    add_wheels(export)
    add_lights(export)
    add_scanner(export)
