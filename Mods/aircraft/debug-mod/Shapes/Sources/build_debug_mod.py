"""Build the Debug Mod box-plane; this script is its only source.

Skills: dcs-edm (references/damage-textures.md, references/lights-emission.md), dcs-aircraft (damage cells, DamageParts), dcs-suspension (COLLISION_LINE contacts).

Run from the repository root with Blender 4.5 and the ED exporter enabled:
    blender -b --python Mods/aircraft/debug-mod/Shapes/Sources/build_debug_mod.py

Overwrites Shapes/debug-mod.edm, the over-wing vapor spawn points
Shapes/debug-mod_vapor.owv, the wing breakoff debris
Shapes/debug-mod_oblomok_wing_l.edm / _r.edm, and the Textures/debug-mod_light-*.png
fake-light textures. Build the wing damage DDS textures first
(build_debug_wing_damage_textures.py). Copy the EDMs and textures to the
installed mod after building; DCS must restart to pick up an update.

Wing breakoff fixture: each wing is an inner quarter (stump) on the inner-wing
cell argument (right WING_R_IN 215, left WING_L_IN 225) and an outer 3/4 on the
outer-wing cell argument (right WING_R_OUT 213, left WING_L_OUT 223). Both
pieces use the diagnostic damage material and are hidden from their argument
0.99. COLLISION_SHELL objects named after the four cells bind hits to them. The debris EDMs are the outer 3/4 in place, without a
hide key, so their stage counter shows the argument DCS gives the debris.
debug-mod.lua spawns the left debris through DamageParts slot [2] and the
right debris through the WING_R_OUT cell's droppable_shape.
Coordinates: Blender +X forward, +Y left, +Z up; units are metres.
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

EDM = SHAPES / "debug-mod.edm"
VAPOR_OWV = SHAPES / "debug-mod_vapor.owv"
# Each wheel COLLISION_LINE runs, gear down, from the fully extended tire bottom up
# to its mount and swings with the leg; the EFM contacts use these lines. Keep the body collision floor ABOVE
# the tire-contact ends. The tire bottom sits 0.04 m below the model origin and
# equals the descriptor's *_gear_pos y (debug-mod.lua), so AI, statics and the
# player SFM, which place the aircraft from the descriptor, show the wheels on
# the ground too.
GEAR_GROUND_Z = -0.04
GEAR_MOUNT_Z = 1.13  # body collision floor is 1.11 m
# Body contact lines: the 12 edges of the body box, split at the edge middles into four damage
# cells (debug-mod.lua Damage). DCS keeps one ground contact per cell, so lines that all share
# one cell hold the body up at a single point: it tips, sinks in and never comes to rest.
BODY_LINES = {"NOSE_LEFT_SIDE": (1, 1), "NOSE_RIGHT_SIDE": (1, -1),
              "TAIL_LEFT_SIDE": (-1, 1), "TAIL_RIGHT_SIDE": (-1, -1)}  # name: X and Y sign of its corner
# Blender {X,Y,Z} -> DCS body {X,Z,-Y}. Keep X/Y stations matched to the
# aircraft descriptor and FM collision_shell_name entries.
CONTACTS = {
    # The folded nose tire and its shell (to X 2.194) stay behind the body front (2.225).
    "WHEEL_F": (1.90, 0.0),
    # Main wheels inboard of their struts (|Y| 1.225), so the legs fold them into the body.
    "WHEEL_L": (-1.4875, 1.055),
    "WHEEL_R": (-1.4875, -1.055),
}
# Tire radii from FM/config.lua. Each wheel also gets an octagonal
# COLLISION_SHELL around the tire; the exporter drops the ".001" suffix, so
# the shell carries the same name as the wheel's COLLISION_LINE.
WHEEL_RADIUS = {"WHEEL_F": 0.2935, "WHEEL_L": 0.38, "WHEEL_R": 0.38}
# Main radius 0.38: the fully compressed tire top (1.07) stays below the body floor (1.11).
WHEEL_WIDTH = 0.20
# Visible gear. The wheel is centred on its collision line; the strut stands
# beside it on a short axle: left of the nose wheel, outboard of the main wheels. Arguments per leg:
# - extension: 0 = folded, 1 = down. The leg swings sideways about the
#   sleeve top (Blender X axis) and lies along the body floor when folded, wheel inside the body.
# - compression (FM/config.lua arg_amortizer): 0 = fully extended (wheel
#   bottom at Z=GEAR_GROUND_Z) .. 1 = piston, axle and wheel up by GEAR_TRAVEL.
# - wheel spin (arg_wheel_rotation): 0..1 = one forward turn.
# - nose steering, arg 2 (EFM: written by DCS from the wheel yaw; player SFM: stays 0): -1 = clockwise
#   from above, 1 = counterclockwise, NOSE_STEER_DEG at the ends.
# name: (extension arg, compression arg, wheel rotation arg, fold degrees about +X)
GEAR_ARGS = {
    "WHEEL_F": (0, 1, 101, -90),
    "WHEEL_L": (5, 6, 102, -90),
    "WHEEL_R": (3, 4, 103, 90),
}
GEAR_TRAVEL = 0.35
NOSE_STEER_ARG = 2
NOSE_STEER_DEG = 25.8  # EFM gear_yaw_limit 0.45 rad
SLEEVE_SIZE = 0.14
PISTON_SIZE = 0.08
STRUT_GAP = 0.03  # between the tire side and the piston
# The canopy cockpit has a lower opaque tub beneath the exterior roof at
# Blender Z=2.13. Remove the exterior roof only inside the tub's inner rim.
# Its render cavity ends above the unchanged physical collision-shell floor.
COCKPIT_OPEN_X = (-1.44, 2.0)
COCKPIT_OPEN_Y = (-1.12, 1.12)
COCKPIT_CAVITY_FLOOR_Z = 1.14
# FM/config.lua: line length = 1.17 m; max strut length = line length
# minus wheel radius (.2935 m nose, .38 m mains). Travel is 0.35 m.
# At argument 1 the connector is at Blender (3.42, 0.95, 2.24),
# corresponding to DCS aircraft {3.42, 2.24, -0.95}.
PROBE_TIP = (2.52, 0.95, 2.24)
PROBE_TRAVEL = 0.90
# Wings span Blender Y=+-0.90..4.20 and their lower surface is Z=1.655.
# Pylon numbering follows the existing aircraft descriptor: right (negative
# Blender Y) outboard/inboard, then left inboard/outboard.
PYLON_CONNECTORS = {
    "Pylon1": (-0.1, -3.85, 1.60),
    "Pylon2": (-0.1, -2.55, 1.60),
    "Pylon3": (-0.1, 2.55, 1.60),
    "Pylon4": (-0.1, 3.85, 1.60),
}
# Wingtip trail connectors. Blender +Y is left.
FLOW_CONNECTORS = {
    "FLOW_001": (-0.1, 4.2, 1.72),
    "FLOW_002": (-0.1, -4.2, 1.72),
}
# Startup-effect connectors (ED_FM_EVENT_EFFECT "JetEngineStartup"):
# subtype -1 spawns at EXHAUST_1 (roof, behind the fin), subtype n at
# EXHAUST_<n+1>_1: left/right engines_nozzles exits, belly. The flame
# emits along connector +X, so these are yawed 180 degrees to point aft.
EXHAUST_CONNECTORS = {
    "EXHAUST_1": (-2.15, 0.0, 2.18),
    "EXHAUST_2_1": (-2.225, -0.6, 1.62),
    "EXHAUST_3_1": (-2.225, 0.0, 1.25),  # belly, rear centre
}
# Piston exhaust stacks (DebugMod-Piston, 12 cylinders): DCS draws pistonEnginePipeFire at
# EXHAUST_1_1..EXHAUST_1_12, phased by cylinder_firing_order. Two banks of six on the forward
# fuselage sides, 1..6 left, 7..12 right, pointing aft; a dark plate marks each stack.
# EXHAUST_1_1 is also startup-flame subtype 0, EXHAUST_1_2 the native piston sink key.
PISTON_STACK_X = [1.70 - 0.20 * i for i in range(6)]
PISTON_STACK_Y, PISTON_STACK_Z = 1.30, 1.85
PISTON_CONNECTORS = {
    f"EXHAUST_1_{i + 1 + 6 * bank}": (x, side * PISTON_STACK_Y, PISTON_STACK_Z)
    for bank, side in enumerate((1, -1)) for i, x in enumerate(PISTON_STACK_X)
}
# Wing boxes: X -0.30..0.10, |Y| 0.90..4.20, Z 1.655..1.785. The outer 3/4
# breaks off; the inner quarter stays as the stump.
WING_X = (-0.30, 0.10)
WING_Y = (0.90, 4.20)
WING_Z = (1.655, 1.785)
WING_BREAK_Y = WING_Y[0] + (WING_Y[1] - WING_Y[0]) / 4
WING_UV_TILE = WING_BREAK_Y - WING_Y[0]  # one texture tile per 0.825 m of span
WING_CELLS = {"R": ("WING_R_OUT", 213, -1), "L": ("WING_L_OUT", 223, 1)}
# Inner-wing cells on the stump (fire/deps_cells fixture): shell from the body
# shell side to the break line; the stump is hidden from its argument 0.99.
WING_IN_CELLS = {"R": ("WING_R_IN", 215), "L": ("WING_L_IN", 225)}
BODY_SHELL_HALF_Y = 1.275
# Arresting hook on argument 25 (EFM API: connector "hook_point" at the hook
# end, collision segment "HOOK"). A square stick stowed flat under the belly
# (Z=1.11), pivoting at its front end; argument 1 swings it down by
# HOOK_DOWN_DEG, putting the tip behind the main wheels just below deck level.
# The stowed stick is 3 cm below the body floor, so its collision line is raised by
# HOOK_LINE_LIFT at argument 0: a belly landing must not hit the hook line first.
HOOK_PIVOT = (-0.40, 0.0, 1.08)
HOOK_LINE_LIFT = 0.5
HOOK_LENGTH = 1.80
HOOK_SECTION = 0.06
HOOK_DOWN_DEG = 40  # tip at X -1.78, Z -0.08: 0.04 m below the tire bottoms (GEAR_GROUND_Z)
CHUTE_STOW_X = 0.20
CHUTE_TRAVEL = 3.10  # twice the previous 1.55 m extraction
CHUTE_TETHER_LENGTH = CHUTE_TRAVEL - CHUTE_STOW_X
# Visible light fixtures: one FAKE_LIGHT sprite per lights_data argument, placed in
# open space a few cm off the surface. Brightness 0..1 follows the argument.
# name: (argument, Blender position, RGB)
FAKE_LIGHTS = {
    "Nav_Left_Red":         (190, (-0.10, 4.20, 1.72), (1.0, 0.05, 0.02)),   # left wingtip face
    "Nav_Right_Green":      (191, (-0.10, -4.20, 1.72), (0.05, 1.0, 0.15)),  # right wingtip face
    "Nav_Tail_White":       (192, (-1.90, 0.0, 3.20), (1.0, 1.0, 1.0)),      # fin trailing edge, top
    "Beacon_Blue":          (193, (-1.68, 0.0, 3.285), (0.1, 0.3, 1.0)),      # fin top
    "Formation_Purple":     (200, (-2.10, 0.0, 2.13), (0.7, 0.1, 1.0)),      # rear fuselage top, behind the fin
    "Landing_Orange":       (208, (2.225, 0.40, 1.35), (1.0, 0.45, 0.0)),     # nose face, lower left
    "Taxi_Yellow":          (209, (2.225, -0.40, 1.35), (1.0, 0.9, 0.1)),     # nose face, lower right
}
# Wingtip sprites are children of the outer wing piece, so its breakoff VISIBLE
# key (outer-wing cell argument at 0.99) hides them with the wing.
FAKE_LIGHT_WING = {"Nav_Left_Red": "L", "Nav_Right_Green": "R"}
FAKE_LIGHT_SIZE = 0.2       # sprite half-extent, m
FAKE_LIGHT_LUMINANCE = 200.0


# Geometry helpers.
def mesh_object(collection, name, verts, edges, faces, mat=None, special=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, edges, faces)
    if mat:
        mesh.uv_layers.new(name="UVMap")
        mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if special:
        obj.EDMProps.SPECIAL_TYPE = special
    return obj


def box(collection, name, center, size, mat=None, special=None):
    x, y, z = center
    dx, dy, dz = (dimension / 2 for dimension in size)
    vertices = [(x + a * dx, y + b * dy, z + c * dz)
                for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1),
             (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return mesh_object(collection, name, vertices, [], faces, mat, special)


def wheel_shell(collection, name, x, y, radius):
    """Octagonal tire prism, axle along Blender Y, bottom flat at GEAR_GROUND_Z."""
    z = GEAR_GROUND_Z + radius
    corner = radius / math.cos(math.radians(22.5))  # flat sides touch the tire circle
    angles = [math.radians(22.5 + 45 * i) for i in range(8)]
    ring = [(x + corner * math.cos(a), z + corner * math.sin(a)) for a in angles]
    half = WHEEL_WIDTH / 2
    vertices = [(px, y + side, pz) for side in (-half, half) for px, pz in ring]
    faces = [tuple(range(8)), tuple(range(15, 7, -1))]
    faces += [(i, (i + 1) % 8, 8 + (i + 1) % 8, 8 + i) for i in range(8)]
    obj = mesh_object(collection, name + ".001", vertices, [], faces,
                      special="COLLISION_SHELL")
    obj.data.validate()
    return obj


# Visible landing gear: sleeve, sliding piston, axle, spinning wheel.
def wheel_mesh(collection, name, center, radius, width, mat, sides=20):
    """Cylinder with its axle along Blender Y."""
    x, y, z = center
    vertices = [(x + radius * math.sin(2 * math.pi * i / sides), y + side,
                 z + radius * math.cos(2 * math.pi * i / sides))
                for side in (-width / 2, width / 2) for i in range(sides)]
    faces = [tuple(reversed(range(sides))), tuple(range(sides, 2 * sides))]
    faces += [(i, (i + 1) % sides, (i + 1) % sides + sides, i + sides) for i in range(sides)]
    obj = mesh_object(collection, name, vertices, [], faces, mat)
    obj.data.validate()
    return obj


def landing_gear(collection, name, sleeve_mat, piston_mat, tire_mat, marker_mat, line, shell):
    from mathutils import Quaternion, Vector

    x, y = CONTACTS[name]
    radius = WHEEL_RADIUS[name]
    extension_arg, amortizer_arg, rotation_arg, fold_deg = GEAR_ARGS[name]
    axle_z = GEAR_GROUND_Z + radius
    body_z = 1.11
    # Side of the wheel its strut stands on: nose left (+Y), mains outboard.
    strut_side = -1 if y < 0 else 1
    strut_y = y + strut_side * (WHEEL_WIDTH / 2 + STRUT_GAP + PISTON_SIZE / 2)
    # The compressed piston rises into the body: keep it 1 cm inside the body
    # side (|Y| 1.275); the axle bridges the extra gap to the wheel.
    strut_limit = 1.275 - PISTON_SIZE / 2 - 0.01
    strut_y = max(-strut_limit, min(strut_limit, strut_y))
    # Fixed sleeve from the belly down to just above the compressed axle; the
    # piston runs from the axle up into the sleeve and body.
    sleeve_bottom = axle_z + GEAR_TRAVEL + 0.10
    sleeve = box(collection, f"Gear_{name}_Sleeve", (x, strut_y, (body_z + sleeve_bottom) / 2),
                 (SLEEVE_SIZE, SLEEVE_SIZE, body_z - sleeve_bottom), sleeve_mat)
    piston_top = body_z - 0.01
    piston = box(collection, f"Gear_{name}_Piston", (x, strut_y, (piston_top + axle_z) / 2),
                 (PISTON_SIZE, PISTON_SIZE, piston_top - axle_z), piston_mat)
    axle_from = strut_y - strut_side * PISTON_SIZE / 2
    axle_to = y - strut_side * (WHEEL_WIDTH / 2 + 0.03)
    axle = box(collection, f"Gear_{name}_Axle", (x, (axle_from + axle_to) / 2, axle_z),
               (0.05, abs(axle_to - axle_from), 0.05), piston_mat)
    tire = wheel_mesh(collection, f"Gear_{name}_Tire", (x, y, axle_z), radius, WHEEL_WIDTH, tire_mat)
    # A light bar across both tire faces shows the spin.
    markers = [box(collection, f"Gear_{name}_Marker_{side}",
                   (x, y + sign * (WHEEL_WIDTH / 2 + 0.005), axle_z),
                   (0.06, 0.01, 2 * radius * 0.85), marker_mat)
               for side, sign in (("L", 1), ("R", -1))]

    # Unrotated control Empties, parented while nothing is keyed, then keyed:
    # fold -> compression -> (nose) steering -> wheel spin.
    def control(argument, label, position):
        obj = bpy.data.objects.new(f"ARG_{argument}_{name}_{label}", None)
        collection.objects.link(obj)
        obj.empty_display_size = 0.12
        obj.rotation_mode = "QUATERNION"
        obj.location = position
        return obj

    def attach(parent, *children):
        bpy.context.view_layer.update()
        for child in children:
            world = child.matrix_world.copy()
            child.parent = parent
            child.matrix_world = world

    def quaternions(axis, degrees):
        return {v: tuple(Quaternion(Vector(axis), math.radians(d))) for v, d in degrees.items()}

    fold = control(extension_arg, "Extension", (x, strut_y, body_z))
    strut = control(amortizer_arg, "Strut", (x, strut_y, axle_z))
    wheel = control(rotation_arg, "Wheel", (x, y, axle_z))
    attach(fold, sleeve, strut)
    if name == "WHEEL_F":
        # Steering turns the lower leg about the strut axis.
        steer = control(NOSE_STEER_ARG, "Steering", (x, strut_y, axle_z))
        attach(strut, steer)
        attach(steer, piston, axle, wheel)
    else:
        attach(strut, piston, axle, wheel)
    attach(wheel, tire, *markers)
    # The contact line swings with the leg only (the FM strut models compression along it). Folded,
    # it lies 0.17 m above the body floor. The tire shell also follows compression and steering.
    # Attach both before keying: a keyed, folded parent would reverse their poses.
    attach(fold, line)
    attach(steer if name == "WHEEL_F" else strut, shell)

    edm_snippets.key_argument(fold, extension_arg, f"{name}_Extension", "rotation_quaternion",
                              quaternions((1, 0, 0), {-1: fold_deg, 0: fold_deg, 1: 0}))
    rest = tuple(strut.location)
    edm_snippets.key_argument(strut, amortizer_arg, f"{name}_Strut", "location",
                              {-1: rest, 0: rest, 1: (rest[0], rest[1], rest[2] + GEAR_TRAVEL)})
    if name == "WHEEL_F":
        edm_snippets.key_argument(steer, NOSE_STEER_ARG, f"{name}_Steering", "rotation_quaternion",
                                  quaternions((0, 0, 1), {v: v * NOSE_STEER_DEG for v in (-1, 0, 1)}))
    # Forward roll turns the tire top toward +X: positive rotation about +Y.
    # Key every 90 degrees; 0 and 360 alone collapse to no rotation.
    edm_snippets.key_argument(wheel, rotation_arg, f"{name}_Wheel_Rotation", "rotation_quaternion",
                              quaternions((0, 1, 0), {v: 360 * max(v, 0)
                                                      for v in (-1, 0, .25, .5, .75, 1)}))


# Wing breakoff: damage material, stump and outer pieces, collision shells, debris EDMs.
def wing_damage_material():
    """Green base color plus the diagnostic Damage Base / Damage Map textures."""
    textures = SHAPES.parent / "Textures"
    mat = bpy.data.materials.new("Debug_Wing_Damage")
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(mat)
    shader.inputs["Base Color"].default_value = (0.075, 0.48, 0.085, 1)
    for socket, name, colorspace in (("Damage Base", "debug-mod_wing-damage-base", "sRGB"),
                                     ("Damage Map (Non-Color)", "debug-mod_wing-damage-mask",
                                      "Non-Color")):
        image = bpy.data.images.load(str(textures / f"{name}.dds"), check_existing=True)
        image.colorspace_settings.name = colorspace
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        mat.node_tree.links.new(node.outputs["Color"], shader.inputs[socket])
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    mat.diffuse_color = (0.075, 0.48, 0.085, 1)
    return mat


def wing_piece(collection, name, side_sign, y_from, y_to, mat, argument):
    """Wing box segment with planar UVs: u along span, v across chord."""
    obj = box(collection, name, ((WING_X[0] + WING_X[1]) / 2,
                                 side_sign * (y_from + y_to) / 2,
                                 (WING_Z[0] + WING_Z[1]) / 2),
              (WING_X[1] - WING_X[0], y_to - y_from, WING_Z[1] - WING_Z[0]), mat)
    mesh = obj.data
    uv = mesh.uv_layers["UVMap"]
    for loop in mesh.loops:
        x, y, _ = mesh.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = ((abs(y) - WING_Y[0]) / WING_UV_TILE,
                                  (x - WING_X[0]) / (WING_X[1] - WING_X[0]))
    obj.EDMProps.DAMAGE_ARG = argument
    return obj


def wing(collection, side, mat):
    cell, argument, sign = WING_CELLS[side]
    in_cell, in_argument = WING_IN_CELLS[side]
    stump = wing_piece(collection, f"Wing_{side}_Stump", sign, WING_Y[0], WING_BREAK_Y, mat,
                       in_argument)
    edm_snippets.key_argument(stump, in_argument, f"Wing_{side}_Stump_Break", "VISIBLE",
                              {-1: True, 0.98: True, 0.99: False, 1: False})
    box(collection, in_cell, ((WING_X[0] + WING_X[1]) / 2,
                              sign * (BODY_SHELL_HALF_Y + WING_BREAK_Y) / 2,
                              (WING_Z[0] + WING_Z[1]) / 2),
        (WING_X[1] - WING_X[0] + 0.04, WING_BREAK_Y - BODY_SHELL_HALF_Y,
         WING_Z[1] - WING_Z[0] + 0.04),
        special="COLLISION_SHELL")
    outer = wing_piece(collection, f"Wing_{side}_Outer", sign, WING_BREAK_Y, WING_Y[1],
                       mat, argument)
    edm_snippets.key_argument(outer, argument, f"Wing_{side}_Outer_Break", "VISIBLE",
                              {-1: True, 0.98: True, 0.99: False, 1: False})
    box(collection, cell, ((WING_X[0] + WING_X[1]) / 2,
                           sign * (WING_BREAK_Y + WING_Y[1]) / 2,
                           (WING_Z[0] + WING_Z[1]) / 2),
        (WING_X[1] - WING_X[0] + 0.04, WING_Y[1] - WING_BREAK_Y, WING_Z[1] - WING_Z[0] + 0.04),
        special="COLLISION_SHELL")
    return outer


def build_debris(side):
    """Export the outer 3/4 of one wing in aircraft coordinates as breakoff debris."""
    cell, argument, sign = WING_CELLS[side]
    path = SHAPES / f"debug-mod_oblomok_wing_{side.lower()}.edm"
    bpy.ops.wm.read_homefile(use_empty=True)
    collection = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(collection)
    wing_piece(collection, f"Debris_Wing_{side}", sign, WING_BREAK_Y, WING_Y[1],
               wing_damage_material(), argument)
    bounds = bpy.data.objects.new("Debris_Bounds", None)
    collection.objects.link(bounds)
    bounds.empty_display_type = "CUBE"
    bounds.location = ((WING_X[0] + WING_X[1]) / 2, sign * (WING_BREAK_Y + WING_Y[1]) / 2,
                       (WING_Z[0] + WING_Z[1]) / 2)
    bounds.scale = (0.6, WING_Y[1] - WING_BREAK_Y + 0.2, 0.4)
    bounds.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"
    result = bpy.ops.edm.export(filepath=str(path), check_existing=False)
    if result != {"FINISHED"} or not path.is_file() or not path.stat().st_size:
        raise RuntimeError(f"Debris export failed: {path}")
    print(f"Exported {path} ({path.stat().st_size} bytes)")


# Fuselage shell with a roof opening for the cockpit.
def hollow_fuselage(collection, mat):
    """Closed exterior shell with a real roof aperture and inset cavity floor."""
    left, right = -2.225, 2.225
    near, far = -1.275, 1.275
    bottom, top = 1.11, 2.13
    assert bottom < COCKPIT_CAVITY_FLOOR_Z < top
    xi0, xi1 = COCKPIT_OPEN_X
    yi0, yi1 = COCKPIT_OPEN_Y
    assert left < xi0 < xi1 < right and near < yi0 < yi1 < far
    outer = ((left, near), (right, near), (right, far), (left, far))
    inner = ((xi0, yi0), (xi1, yi0), (xi1, yi1), (xi0, yi1))
    vertices = ([(x, y, bottom) for x, y in outer] +
                [(x, y, top) for x, y in outer] +
                [(x, y, top) for x, y in inner] +
                [(x, y, COCKPIT_CAVITY_FLOOR_Z) for x, y in inner])
    faces = [(0, 3, 2, 1)]  # exterior bottom
    for i in range(4):
        j = (i + 1) % 4
        faces.append((i, j, 4 + j, 4 + i))  # exterior sides
        faces.append((4 + i, 4 + j, 8 + j, 8 + i))  # roof rim
        faces.append((8 + i, 8 + j, 12 + j, 12 + i))  # recess walls
    faces.append((12, 13, 14, 15))  # cavity bottom; never cap the roof
    return mesh_object(collection, "Fuselage", vertices, [], faces, mat)


# Cylinder along +X; used by the probe and the chute tether.
def pipe(collection, name, x_start, x_end, y, z, radius, mat):
    sides = 12
    vertices = [(x, y + radius * math.cos(i * 2 * math.pi / sides),
                 z + radius * math.sin(i * 2 * math.pi / sides))
                for x in (x_start, x_end) for i in range(sides)]
    faces = [tuple(reversed(range(sides))), tuple(range(sides, 2 * sides))]
    faces.extend((i, (i + 1) % sides, (i + 1) % sides + sides, i + sides)
                 for i in range(sides))
    return mesh_object(collection, name, vertices, [], faces, mat=mat)


# Set linear interpolation on every key of the object's active Action.
def linear_keys(obj):
    action = obj.animation_data.action
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for key in curve.keyframe_points:
                        key.interpolation = "LINEAR"


# FAKE_LIGHT sprites, one per lights_data argument.
def fake_lights(collection, wing_outers):
    """One single-vertex FAKE_LIGHT per FAKE_LIGHTS entry, with its own glow texture.

    Wingtip lights (FAKE_LIGHT_WING) are parented to wing_outers[side]; the
    outer piece and the sprite both have identity transforms at the origin.
    """
    textures = SHAPES.parent / "Textures"
    for name, (argument, position, rgb) in FAKE_LIGHTS.items():
        light_texture = "debug-mod_light-" + name.lower().replace("_", "-")
        image = bpy.data.images.new(light_texture, width=64, height=64, alpha=True)
        pixels = []
        for row in range(64):
            for col in range(64):
                r2 = ((col + .5) / 32 - 1) ** 2 + ((row + .5) / 32 - 1) ** 2
                glow = math.exp(-r2 / .12) * max(0.0, 1.0 - r2) ** 2  # RGB fades to black
                pixels.extend((rgb[0] * glow, rgb[1] * glow, rgb[2] * glow, 1.0))
        image.pixels[:] = pixels
        image.filepath_raw = str(textures / f"{light_texture}.png")
        image.file_format = "PNG"
        image.save()

        mat = bpy.data.materials.new(f"Debug_Light_{name}")
        mat.use_nodes = True
        mat.node_tree.nodes.clear()
        shader = edm_snippets.create_material_node(mat, "EDM_Fake_Omni_Material")
        tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        mat.node_tree.links.new(tex.outputs["Color"], shader.inputs["Emissive"])
        shader.inputs["Luminance"].default_value = FAKE_LIGHT_LUMINANCE
        shader.inputs["MinSizePixels"].default_value = 4.0
        shader.inputs["MaxDistance"].default_value = 3000.0
        shader.inputs["ShiftToCamera"].default_value = -0.05
        output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
        mat.node_tree.links.new(shader.outputs["Surface"], output.inputs["Surface"])

        obj = mesh_object(collection, f"Light_{argument}_{name}", [position], [], [], special="FAKE_LIGHT")
        obj.data.materials.append(mat)
        obj.EDMProps.SIZE = FAKE_LIGHT_SIZE
        if name in FAKE_LIGHT_WING:
            obj.parent = wing_outers[FAKE_LIGHT_WING[name]]
        for frame, value in ((0, 0.0), (100, 0.0), (200, 1.0)):
            bpy.context.scene.frame_set(frame)
            obj.EDMProps.ANIMATED_BRIGHTNESS = value
            obj.keyframe_insert(data_path="EDMProps.ANIMATED_BRIGHTNESS", frame=frame)
        obj.animation_data.action.name = f"{argument}_{name}"
        linear_keys(obj)


# Arresting hook on argument 25: stick, HOOK collision line, hook_point connector.
def tail_hook(collection, mat):
    from mathutils import Quaternion, Vector

    px, py, pz = HOOK_PIVOT
    tip = (px - HOOK_LENGTH, py, pz)
    arm = box(collection, "Tail_Hook_Arm", (px - HOOK_LENGTH / 2, py, pz),
              (HOOK_LENGTH, HOOK_SECTION, HOOK_SECTION), mat)
    line = mesh_object(collection, "HOOK", [HOOK_PIVOT, tip], [(0, 1)], [],
                       special="COLLISION_LINE")
    point = bpy.data.objects.new("hook_point", None)
    collection.objects.link(point)
    point.location = tip
    point.empty_display_type = "ARROWS"
    point.empty_display_size = 0.15
    point.EDMProps.SPECIAL_TYPE = "CONNECTOR"
    # Negative rotation about +Y lowers an arm that points aft (-X).
    keys = {v: tuple(Quaternion(Vector((0, 1, 0)), math.radians(-HOOK_DOWN_DEG * max(v, 0))))
            for v in (-1, 0, 1)}
    edm_snippets.scaffold_argument(collection, "ARG_25_Tail_Hook", 25, "Tail_Hook",
                                   "rotation_quaternion", keys, pivot_world=HOOK_PIVOT,
                                   children=(arm, point))
    edm_snippets.scaffold_argument(collection, "ARG_25_Hook_Line", 25, "Hook_Line", "location",
                                   {v: (0, 0, HOOK_LINE_LIFT * (1 - max(v, 0))) for v in (-1, 0, 1)},
                                   pivot_world=HOOK_PIVOT, parent=bpy.data.objects["ARG_25_Tail_Hook"],
                                   children=(line,))


# Brake chute on arguments 35 (deploy), 36 (pitch), and 37 (yaw).
def chute(collection, fabric, trim, cord):
    """Rigid gores pivot like umbrella spokes; all deployment keys use arg 35."""
    from mathutils import Quaternion, Vector

    yaw = bpy.data.objects.new("ARG_37_Chute_Yaw", None)
    pitch = bpy.data.objects.new("ARG_36_Chute_Pitch", None)
    deploy = bpy.data.objects.new("ARG_35_Chute_Extend", None)
    for obj in (yaw, pitch, deploy):
        collection.objects.link(obj)
        obj.rotation_mode = "QUATERNION"
        obj.empty_display_size = 0.18
    yaw.location = (-2.05, 0, 1.63)
    pitch.parent = yaw
    deploy.parent = pitch
    deploy.location.x = CHUTE_STOW_X  # folded crown is inside the rear fuselage

    for obj, axis, action_name in ((yaw, "Z", "37_Chute_Yaw"),
                                   (pitch, "Y", "36_Chute_Pitch")):
        for frame, angle in ((0, -10), (100, 0), (200, 10)):
            obj.rotation_quaternion = Quaternion(
                Vector((0, 0, 1)) if axis == "Z" else Vector((0, 1, 0)),
                math.radians(angle))
            obj.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        obj.animation_data.action.name = action_name
        linear_keys(obj)

    for frame, distance in ((0, CHUTE_STOW_X), (100, CHUTE_STOW_X),
                            (150, CHUTE_STOW_X - CHUTE_TRAVEL),
                            (200, CHUTE_STOW_X - CHUTE_TRAVEL)):
        deploy.location.x = distance
        deploy.keyframe_insert(data_path="location", frame=frame)
    deploy.animation_data.action.name = "35_Chute_Extend"
    linear_keys(deploy)

    # Twelve separate scalloped panels make the radial unfold legible in both
    # Blender and the exported EDM; each is hinged at the canopy crown.
    count = 12
    for i in range(count):
        a = 2 * math.pi * i / count
        b = 2 * math.pi * (i + 1) / count
        mid = (a + b) / 2
        hinge = bpy.data.objects.new(f"ARG_35_Chute_Gore_{i:02d}", None)
        collection.objects.link(hinge)
        hinge.parent = deploy
        hinge.rotation_mode = "QUATERNION"
        axis = Vector((0, -math.sin(mid), math.cos(mid)))
        # The canopy's +X is forward; a negative hinge rotation folds its rim
        # toward the nose, close to the centreline.
        for frame, angle in ((0, -74), (100, -74), (150, -74), (200, 0)):
            hinge.rotation_quaternion = Quaternion(
                axis, math.radians(angle))
            hinge.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        hinge.animation_data.action.name = f"35_Chute_Gore_{i:02d}"
        linear_keys(hinge)

        def ring(x, radius, angle):
            return (x, radius * math.cos(angle), radius * math.sin(angle))

        # Tapered, curved canopy wedge with a small vent at the crown.
        angles = (a, (2 * a + b) / 3, (a + 2 * b) / 3, b)
        vertices = [ring(.04, .10, t) for t in angles]
        vertices += [ring(.21, .72, t) for t in angles]
        vertices += [ring(.40, 1.24 if j in (0, 3) else 1.32, t)
                     for j, t in enumerate(angles)]
        faces = [(r * 4 + j, r * 4 + j + 1,
                  (r + 1) * 4 + j + 1, (r + 1) * 4 + j)
                 for r in range(2) for j in range(3)]
        panel = mesh_object(collection, f"Chute_Canopy_{i:02d}", vertices, [], faces,
                            fabric if i % 2 == 0 else trim)
        panel.parent = hinge
        panel.EDMProps.TWO_SIDED = True
        # A thin rib along the centre of each fabric gore.
        rib_verts = [ring(x, r, mid + delta)
                     for x, r in ((.055, .11), (.22, .73), (.41, 1.31))
                     for delta in (-.009, .009)]
        rib = mesh_object(collection, f"Chute_Rib_{i:02d}", rib_verts, [],
                          [(0, 2, 3, 1), (2, 4, 5, 3)], cord)
        rib.parent = hinge
        rib.EDMProps.TWO_SIDED = True

    # The tether grows from the tail during the first half of arg 35, while
    # the folded canopy moves out. It stays taut once the canopy opens.
    tether = pipe(collection, "Chute_Tether", 0, CHUTE_TETHER_LENGTH,
                  0, 0, .012, cord)
    tether.parent = deploy
    for frame, scale in ((0, .02), (100, .02), (150, 1), (200, 1)):
        tether.scale.x = scale
        tether.keyframe_insert(data_path="scale", frame=frame)
    tether.animation_data.action.name = "35_Chute_Tether"
    linear_keys(tether)


def build():
    if not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError("Enable the official ED EDM exporter in Blender")

    bpy.ops.wm.read_homefile(use_empty=True)
    scene = bpy.context.scene
    scene.name = "Debug_Mod_Rebuilt"
    scene.unit_settings.system = "METRIC"
    collection = bpy.data.collections.new("EXPORT")
    scene.collection.children.link(collection)

    # Materials.
    mat = bpy.data.materials.new("Debug_Green")
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(mat)
    shader.inputs["Base Color"].default_value = (0.075, 0.48, 0.085, 1)
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    mat.diffuse_color = (0.075, 0.48, 0.085, 1)
    metal = bpy.data.materials.new("Probe_Metal")
    metal.use_nodes = True
    metal.node_tree.nodes.clear()
    metal_shader = edm_snippets.create_material_node(metal)
    metal_shader.inputs["Base Color"].default_value = (0.65, 0.72, 0.68, 1)
    metal_output = metal.node_tree.nodes.new("ShaderNodeOutputMaterial")
    metal.node_tree.links.new(metal_shader.outputs["BSDF"], metal_output.inputs["Surface"])
    metal.diffuse_color = (0.65, 0.72, 0.68, 1)

    def chute_material(name, color):
        material = bpy.data.materials.new(name)
        material.use_nodes = True
        material.node_tree.nodes.clear()
        node = edm_snippets.create_material_node(material)
        node.inputs["Base Color"].default_value = (*color, 1)
        output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
        material.node_tree.links.new(node.outputs["BSDF"], output.inputs["Surface"])
        material.diffuse_color = (*color, 1)
        return material

    fabric = chute_material("Chute_Orange", (.83, .19, .04))
    trim = chute_material("Chute_Cream", (.82, .77, .57))
    cord = chute_material("Chute_Cord", (.18, .16, .12))
    tire = chute_material("Gear_Tire", (.035, .035, .04))

    # Screenshot silhouette: rectangular fuselage, straight plank wings, small
    # vertical tail and three landing legs with sliding pistons and wheels.
    hollow_fuselage(collection, mat)
    wing_mat = wing_damage_material()
    wing_outers = {side: wing(collection, side, wing_mat) for side in WING_CELLS}
    # Pylon, wingtip-trail and exhaust connectors.
    for name, position in {**PYLON_CONNECTORS, **FLOW_CONNECTORS, **EXHAUST_CONNECTORS, **PISTON_CONNECTORS}.items():
        connector = bpy.data.objects.new(name, None)
        collection.objects.link(connector)
        connector.location = position
        connector.empty_display_type = "ARROWS"
        connector.empty_display_size = 0.25
        connector.EDMProps.SPECIAL_TYPE = "CONNECTOR"
        # Identity rotation points the connector's local +X along aircraft forward.
        if name in EXHAUST_CONNECTORS or name in PISTON_CONNECTORS:
            connector.rotation_euler = (0.0, 0.0, math.pi)
    stack_mat = chute_material("Exhaust_Stack", (.04, .04, .045))
    for name, (x, y, z) in PISTON_CONNECTORS.items():
        box(collection, f"Stack_{name}", (x, y - 0.02 * (1 if y > 0 else -1), z), (0.12, 0.04, 0.07), stack_mat)
    box(collection, "Vertical_Tail", (-1.68, 0, 2.56), (0.44, 0.38, 1.45), mat)
    # One animated gear leg with its COLLISION_LINE (on the wheel centre plane) and tire shell per wheel.
    for name, (x, y) in CONTACTS.items():
        line = mesh_object(collection, name, [(x, y, GEAR_GROUND_Z), (x, y, GEAR_MOUNT_Z)],
                           [(0, 1)], [], special="COLLISION_LINE")
        shell = wheel_shell(collection, name, x, y, WHEEL_RADIUS[name])
        landing_gear(collection, name, mat, metal, tire, trim, line, shell)

    # Catapult shuttle hookup point (EFM API: "launch_bar_point" on the nose
    # gear): just ahead of the nose tire, near deck level.
    nose_x, nose_y = CONTACTS["WHEEL_F"]
    launch_bar = bpy.data.objects.new("launch_bar_point", None)
    collection.objects.link(launch_bar)
    launch_bar.location = (nose_x + WHEEL_RADIUS["WHEEL_F"] + 0.15, nose_y, GEAR_GROUND_Z + 0.10)
    launch_bar.empty_display_type = "ARROWS"
    launch_bar.empty_display_size = 0.2
    launch_bar.EDMProps.SPECIAL_TYPE = "CONNECTOR"

    # A fixed mount and a sliding rod on the left/front shoulder. The rod
    # already peeks out at arg 0; arg 22 moves it a further 0.9 m forward.
    pipe(collection, "Probe_Socket", 1.64, 2.00, PROBE_TIP[1], PROBE_TIP[2], 0.15, mat)
    control = bpy.data.objects.new("ARG_22_Refueling_Probe", None)
    collection.objects.link(control)
    control.empty_display_size = 0.15
    rod = pipe(collection, "Refueling_Probe", 1.0, PROBE_TIP[0],
               PROBE_TIP[1], PROBE_TIP[2], 0.09, metal)
    rod.parent = control
    tip = bpy.data.objects.new("AIR_REFUELING_RECEPTACLE", None)
    collection.objects.link(tip)
    tip.empty_display_size = 0.12
    tip.location = PROBE_TIP
    tip.parent = control
    tip.EDMProps.SPECIAL_TYPE = "CONNECTOR"
    for frame, x in ((0, 0.0), (100, 0.0), (200, PROBE_TRAVEL)):
        control.location.x = x
        control.keyframe_insert(data_path="location", frame=frame, group="Probe")
    action = control.animation_data.action
    action.name = "22_Refueling_Probe"
    linear_keys(control)

    tail_hook(collection, metal)
    chute(collection, fabric, trim, cord)
    fake_lights(collection, wing_outers)

    # Body shell named after damage cell 82 (FUSELAGE_BOTTOM); see debug-mod.lua.
    box(collection, "FUSELAGE_BOTTOM", (0, 0, 1.62), (4.45, 2 * BODY_SHELL_HALF_Y, 1.02),
        special="COLLISION_SHELL")
    # Body contact lines (BODY_LINES): per corner, half of each adjoining bottom and roof edge, then
    # the upright edge.
    z0, z1 = 1.62 - 1.02 / 2, 1.62 + 1.02 / 2
    for name, (sx, sy) in BODY_LINES.items():
        cx, cy = sx * 4.45 / 2, sy * BODY_SHELL_HALF_Y
        points = [(cx, cy, z0), (cx, cy, z1)]
        for z in (z0, z1):
            points += [(0.0, cy, z), (cx, 0.0, z)]
        mesh_object(collection, name, points, [(0, 2), (0, 3), (1, 4), (1, 5), (0, 1)], [],
                    special="COLLISION_LINE")
    # BOUNDING_BOX Empty: unit cube scaled to the model's extents.
    bounds = bpy.data.objects.new("Model_Bounds", None)
    collection.objects.link(bounds)
    bounds.empty_display_type = "CUBE"
    bounds.location = (0, 0, 1.8)
    bounds.scale = (8.0, 9.4, 4.0)
    bounds.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"
    assert {obj.name for obj in collection.objects if obj.type == "MESH" and
            obj.EDMProps.SPECIAL_TYPE == "COLLISION_LINE"} == {*CONTACTS, *BODY_LINES, "HOOK"}

    # Wing render pieces must carry exactly the four wing-cell damage arguments.
    wing_pieces = [obj for obj in collection.objects if obj.name.startswith("Wing_")]
    damage = edm_snippets.audit_damage_setup(
        objects=wing_pieces, require_damage=True,
        expected_arguments=[arg for _, arg, _ in WING_CELLS.values()] +
                           [arg for _, arg in WING_IN_CELLS.values()])
    print("Damage audit:", damage["counts"], damage["issues"])
    if damage["counts"]["error"] or damage["counts"]["warning"]:
        raise RuntimeError("Wing damage audit failed")

    # Export at the neutral pose (frame 100 = argument 0).
    scene.frame_set(100)
    result = bpy.ops.edm.export(filepath=str(EDM), check_existing=False)
    if result != {"FINISHED"} or not EDM.is_file() or not EDM.stat().st_size:
        raise RuntimeError(f"EDM export failed: {result}")
    print(f"Exported {EDM} ({EDM.stat().st_size} bytes)")

    # Over-wing vapor spawn points (Effects/debug-mod_overwingVapor.lua
    # SpawnLocationsFile): wing top surfaces; vapor starts at the roots and
    # spreads to the tips as vapor power rises. DCS axes: z right.
    def vapor_onset(x, y, z):
        return 0.05 + 0.15 * (abs(z) - WING_Y[0]) / (WING_Y[1] - WING_Y[0])
    vapor = edm_snippets.plan_overwing_vapor(wing_pieces, spacing=0.08, onset=vapor_onset)
    edm_snippets.write_overwing_vapor(vapor, VAPOR_OWV)
    print(f"Wrote {VAPOR_OWV} ({vapor['points']} points, slices {vapor['counts']})")
    for side in WING_CELLS:
        build_debris(side)


if __name__ == "__main__":
    build()
