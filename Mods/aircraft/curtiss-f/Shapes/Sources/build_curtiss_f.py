"""Convert the downloaded Curtiss Model F flying boat (FlightGear model by helijah, "Curtiss Model F" from
Sketchfab) to the mod's exterior model.

Run in a separate Blender process; it replaces the open scene:
    blender -b --python-exit-code 1 --python build_curtiss_f.py

Reads   <CURTISS_WORK>/curtiss-model-f/source/*.zip (the Sketchfab source upload: modelf.obj, modelf.mtl
        and the textures, 76 objects). CURTISS_WORK defaults to D:/Blender/Aircraft/Curtiss Model F. The zip is
        extracted to a temporary folder; the download stays unchanged.
Writes  the mod's Textures/ (CMF_*.png: renamed copies and generated images; the folder is rebuilt),
          Shapes/Curtiss_Model_F.edm          exterior
          Shapes/Cockpit_Curtiss_Model_F.edm  cockpit: interior, seats, panel, instruments, wheels, columns and
                                              floor shaft, in exterior coordinates (Views.lua anchor {0, 0, 0})
          Cockpit/Scripts/cockpit_gauges.lua  cockpit gauge arguments and modelled needle poses
          Shapes/CMF_prop_blade.fbx           one propeller blade for DCS's blur disc (+ Textures/CMF_texture_flir)
        and <CURTISS_WORK>/Curtiss_Model_F.blend (the built scene, COCKPIT collection excluded) to look at;
        it is overwritten by every build, so keep own work in another file.

Axes: the OBJ nose points to Blender -X after import; the build turns it 180 deg about Z so the nose is
+X (DCS x forward), left +Y, up +Z. Metres (span 13.75 m, as the real 1914-1917 boat). The model origin is
moved to ORIGIN, the estimated centre of mass (about 30 % of the wing chord, between hull and engine).

Controls of the boat (Curtiss system, as modelled): both control wheels sit on columns fixed to one torque
shaft across the cockpit floor (OBJ "axesprof", the rod with a horn at each end); the shaft horns carry
the elevator cables, so pushing the wheels forward rocks the shaft and lowers the elevator. Turning a wheel
works the rudder. The interplane ailerons, hinged at their leading-edge rod, are worked by a mid-chord horn from the
Curtiss shoulder yoke (not modelled) and are interconnected: one up, the other down.

Arguments (0 = the OBJ pose everywhere):
  407  propeller: 0..1 = one turn, clockwise seen looking aft from the cockpit (pusher; Jane's 1919 for the MF)
  475  propeller speed (DCS, with the procedural blur disc): the model blades hide from PROP_BLUR_RPM, the hub stays
   11  right aileron, 12 left aileron: -1 = trailing edge down, 1 = up (AILERON_DEG)
   15  elevator: -1 = trailing edge down, 1 = up (ELEVATOR_DEG); the cockpit columns and wheels rock with it
       (COLUMN_DEG, push = down)
   17  rudder: -1 = trailing edge left, 1 = right (RUDDER_DEG; sign to verify in DCS)
       Both wheels turn with the roll on arg 11 (WHEEL_DEG, clockwise as the pilot sees them for roll right):
       the Deperdussin system of the 1917-18 boats (wheel = ailerons) rather than the 1914 Curtiss one
       (wheel = rudder, shoulder yoke = ailerons), so a stick's roll shows on the wheels.
  Control cables (CABLES) follow their horns on the same arguments: turned and stretched from their other end.
  Instruments (0 = the modelled pose; nothing writes the exterior ones yet):
  600  rev-counter needle, 601 altimeter needle, 602 speed needle, 603 vertical-speed needle:
       0..1 = 0..360 deg clockwise as the pilot sees it, -1 = 360 deg counter-clockwise
  604  compass card: 0..1 = one turn about the vertical (to calibrate against the card)
  605  inclinometer ball: -1 = left end of the tube .. 1 = right end
 1020  collision off: gear lines (WHEEL_F/L/R); 0 = in place, 1 = raised 20 m (EFM: FM/tuning.lua collision.gear)
 1022  collision off: body lines (hull box corners, float lines) (collision.body)
 1023  collision off: shells (hull box, wing box) (collision.shells)
  114  exterior cockpit parts (interior, seats, panel, instruments, wheels, columns) hidden from 0.95
       (DCS: 1 in the cockpit view, where the cockpit EDM replaces them)
Cockpit EDM arguments (Cockpit/Scripts/mainpanel_init.lua, Systems/Instruments.lua): 200 columns (as 15),
  201 wheels (as 11), 210..215 the instruments of 600..605.
Helpers:
  WHEEL_F, WHEEL_L, WHEEL_R   COLLISION_LINE contacts (no landing gear: a beaching cradle, so the boat can sit
                              and move on land): WHEEL_F under the forebody, WHEEL_L/R behind the centre of
                              mass and spread out; all end on one level plane below the keel
  NOSE_LEFT_SIDE, NOSE_RIGHT_SIDE, TAIL_LEFT_SIDE, TAIL_RIGHT_SIDE   body COLLISION_LINEs at the corners of a box
                              around the hull (upright edge plus half of each adjoining bottom and top edge)
  WING_L_OUT, WING_R_OUT      body COLLISION_LINEs: upright lines from the wingtip float bottoms
  FUSELAGE_BOTTOM, WING_L_IN  COLLISION_SHELL boxes around the hull and the wings
  CMF_Bounds                  BOUNDING_BOX over all animation states
"""
import math
import os
import re
import shutil
import sys
import tempfile
import zipfile
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parent
MOD = SOURCE.parents[1]
WORK = Path(os.environ.get("CURTISS_WORK", "D:/Blender/Aircraft/Curtiss Model F"))
ZIP_DIR = WORK / "curtiss-model-f" / "source"
SHAPES = MOD / "Shapes"
TEXTURES = MOD / "Textures"
EDM = SHAPES / "Curtiss_Model_F.edm"
BLEND = WORK / "Curtiss_Model_F.blend"

OPSDCS_ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCE.parents[4])))
sys.path.insert(0, str(OPSDCS_ROOT / "skills/dcs-edm/scripts/blender"))
for _name in [n for n in sys.modules if n.startswith("edm_snippets")]:
    del sys.modules[_name]
import edm_snippets  # noqa: E402

# ----------------------------------------------------------------------------------------- settings
OBJ_COUNT = 76
PREFIX = "CMF_"
# Model origin in the turned OBJ coordinates: wing leading edge x = 1.72, chord 1.54 m -> 30 % at x = 1.26;
# height between the hull (keel z = -1.71) and the engine (z ~ 0.5).
ORIGIN = Vector((1.26, 0.0, -0.35))
# Glass material of the .mtl (no image; d < 1): instrument glasses. (dirt RGBA 0..255, filter RGB 0..255)
GLASS = {"transparent": ((150, 155, 160, 18), (232, 236, 242))}
# Thin fabric and sheet parts drawn from both sides (OBJ object-name prefixes).
TWO_SIDED = ("ailestrans", "ailerontrans", "profondeurtrans", "directiontrans", "derivetrans", "ajoutstrans",
             "helice", "panel", "face", "needle", "interieur")

# Moving parts. Hinges were measured on the source (turned OBJ coordinates, before the ORIGIN shift):
#   ailerons: leading-edge rod at x 0.48 in the aileron plane (z = mean of the fabric), axis along Y. The
#             control horn stands at mid-chord (x 0.015), but nothing carries a pivot there; the rear struts
#             pass 4-6 cm ahead of the rod ("hinged at their front edge", Curtiss Aviation Book 1912)
#   elevator: spar along its leading edge at x -3.10, z -0.27, axis along Y
#   rudder:   hinge post at x -3.15, y 0, axis along Z
#   columns:  floor torque shaft (axesprof) at x 2.326, z -1.245, axis along Y
ARG_PROP = 407
PROP_SIGN = -1.0                 # about +X: clockwise seen looking aft
ARG_PROP_RPM = 475               # DCS: propeller speed with propellorShapeType "3ARG_PROC_BLUR" (not 0..1)
PROP_BLUR_RPM = 1.0              # model blades hidden from here: DCS draws its disc above 475 = 1 (0 below ~67 rpm)
PROP_BLADE_FBX = SHAPES / "CMF_prop_blade.fbx"   # one blade for the blur disc (curtiss-f.lua propellorShapeName)
PROP_TEXTURE = PREFIX + "texture"                # FBX material name = texture name
ARG_AILERON = {"G": 12, "D": 11}  # OBJ G = gauche (left, +Y), D = droite (right)
AILERON_DEG = 15.0               # the trailing edge is 0.93 m behind the hinge
AILERON_HINGE_X = 0.48           # leading-edge rod, just behind the rear interplane struts and their brackets
ARG_ELEVATOR = 15
ELEVATOR_DEG = 25.0
ELEVATOR_HINGE = (-3.10, -0.27)  # x, z
ARG_RUDDER = 17
RUDDER_DEG = 25.0
RUDDER_SIGN = 1.0                # +1: arg 1 = trailing edge to the right (-Y); flip if DCS shows it reversed
RUDDER_HINGE_X = -3.15
COLUMN_PIVOT = (2.326, -1.245)   # x, z
COLUMN_DEG = 15.0
WHEEL_DEG = 90.0
AILERON_PARTS = {s: (f"aileronbois{s}", f"ailerontrans{s}") for s in ("G", "D")}
ELEVATOR_PARTS = ("profondeurbois", "profondeurtrans")
RUDDER_PARTS = ("directionbois", "directiontrans")
COLUMN_PARTS = ("axesprof", "supportvolants")
WHEELS = ("volantG", "volantD")
# Instruments: name: (exterior argument, cockpit argument, needle part, dial part (centre = pivot), kind).
# The source's texture names do not match the dials: asi.png is a French rev counter ("compte-tours",
# x100 rpm, 400..1600) and tach.png a Phylax dial, taken here as the airspeed indicator.
GAUGES = {
    "RPM": (600, 210, "needle.001", "face.002", "needle"),       # asi.png
    "ALT": (601, 211, "needle", "face.001", "needle"),           # alt.png: m x 100, 0..4800 per turn
    "SPEED": (602, 212, "needle.002", "face.003", "needle"),     # tach.png
    "VSI": (603, 213, "needle.003", "face.004", "needle"),       # vsi.png
    "COMPASS": (604, 214, "compass", "compass", "card"),
    "BALL": (605, 215, "ball", "face", "ball"),
}
# Cockpit EDM (Shapes/Cockpit_Curtiss_Model_F.edm): the open cockpit's interior, seats, panel and instruments,
# wheels, columns and floor shaft, in exterior coordinates (Views.lua CockpitAnchorPoint {0, 0, 0}). The
# exterior hides its copies of these parts on argument 114 (1 in the cockpit view).
COCKPIT_EDM = SHAPES / "Cockpit_Curtiss_Model_F.edm"
GAUGES_LUA = MOD / "Cockpit" / "Scripts" / "cockpit_gauges.lua"
ARG_COCKPIT_HIDE = 114
COCKPIT_STATIC = ("interieur", "siege", "siege.001", "panel", "rebord", "fond", "fond.001", "fond.002", "fond.003",
                  "background", "barre", "bezel", "bezel.001", "edge", "edge.001", "face", "face.001", "face.002",
                  "face.003", "face.004", "visses", "vitre", "vitre.001", "vitre.002", "vitre.003", "vitre.004",
                  "vitre.005")
# Exterior argument -> cockpit argument for the cloned cockpit controls (mainpanel_init.lua, Instruments.lua).
ARG_COLUMN, ARG_WHEEL = 200, 201
COCKPIT_ARGS = {ARG_ELEVATOR: ARG_COLUMN, ARG_AILERON["D"]: ARG_WHEEL, **{g[0]: g[1] for g in GAUGES.values()}}
# Control cables (OBJ objects, one or two straight wires each) whose ends sit on moving horns: each wire is
# rebuilt under a control at its fixed (or other) end that turns and stretches it along its length, so both
# ends stay on their attachment points. Ends within CABLE_ATTACH_M of a moving part follow that part.
CABLES = ("cableaileronGH", "cableaileronGB", "cableaileronDH", "cableaileronDB", "cableprofondeurH",
          "cableprofondeurB", "cabledirectionG", "cabledirectionD")
CABLE_ATTACH_M = 0.05
# Wires that pass through a hole in the stabilizer fabric (OBJ "trous", the hole rings) on their way to the horn:
# split at their closest point to the hole; the front part stays with the airframe, only the part from the hole
# to the horn moves.
CABLE_SPLIT = {"cableprofondeurH": "trous"}
CABLE_SAMPLES = tuple(i / 4 for i in range(-4, 5))   # argument values keyed (-1..1); the arcs are short
BALL_RADIUS = 0.05               # m, curvature of the inclinometer tube
BALL_DEG = 28.0                  # ball travel to each end

# Collision helpers (model coordinates: x forward from the centre of mass, y left, z up). Three groups, each
# on an off-switch argument (0 = in place, 1 = raised COLLISION_OFF_LIFT out of reach; EFM: FM/tuning.lua
# collision.*).
ARG_GEAR_OFF = 1020             # gear lines WHEEL_F/L/R
ARG_BODY_OFF = 1022             # body lines: hull box corners, float lines
ARG_SHELLS_OFF = 1023           # shells: hull box, wing box
COLLISION_OFF_LIFT = 20.0       # m
# Gear (a beaching cradle; FM/config.lua, curtiss-f.lua gear positions): one contact under the forebody, two
# behind the centre of mass and spread out; all end on one level plane CONTACT_DROP below the keel.
GEAR_FRONT_X = 2.30
GEAR_REAR_X = -2.20
GEAR_REAR_Y = 0.45
WHEEL_LINE_UP = 1.0              # lines run from the contact point this far up (long spring travel)
CONTACT_DROP = 0.10              # m: the contact ends sit this far below the lowest keel point; on land the struts
                                 # rest compressed by this much (FM/config.lua rest_compression), keel at the ground
BODY_INSET_X = 0.30              # m: hull box corners this far inside the hull's ends
FLOAT_LINE_UP = 0.5              # m: float lines run up from the float bottom
SHELL_CLEARANCE = 0.12           # hull shell stays this far above the keel
# Water mask test: a plane inside the hull that should hide the sea surface there. The exporter writes it as a plain
# render node with material "water_mask_material" (its water-mask flag is not written); this build names the material
# WATER_MASK_MATERIAL instead, to test whether DCS keys on the name.
WATER_MASK_Z = -0.6              # m (model z): between the floating waterline (~-0.86) and the gunwale (-0.21)
WATER_MASK_MATERIAL = "water_mask"
# Hull outline for the mask (model x, half width; EFM/src/aircraft.cpp hull_stations), shrunk to stay inside the hull.
WATER_MASK_OUTLINE = [(2.94, 0.27), (2.64, 0.38), (2.34, 0.43), (2.04, 0.48), (1.74, 0.51), (1.44, 0.52),
                      (1.14, 0.54), (0.54, 0.56), (-0.06, 0.54), (-0.36, 0.52), (-0.96, 0.49), (-2.16, 0.30),
                      (-3.36, 0.15)]
WATER_MASK_INSET = 0.9


# ----------------------------------------------------------------------------------------- source
def extract_source(target):
    zips = sorted(ZIP_DIR.glob("*.zip"))
    if len(zips) != 1:
        raise RuntimeError(f"Expected one source zip in {ZIP_DIR}, found {len(zips)}")
    with zipfile.ZipFile(zips[0]) as z:
        z.extractall(target)
    return Path(target)


def read_mtl(path):
    """newmtl -> {"Kd": rgb, "d": alpha, "map": filename or None}."""
    mats, cur = {}, None
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = line.split(maxsplit=1)
        if not parts:
            continue
        if parts[0] == "newmtl":
            cur = mats.setdefault(parts[1].strip(), {"Kd": (0.8, 0.8, 0.8), "d": 1.0, "map": None})
        elif cur is not None and parts[0] == "Kd":
            cur["Kd"] = tuple(float(v) for v in parts[1].split()[:3])
        elif cur is not None and parts[0] == "d":
            cur["d"] = float(parts[1])
        elif cur is not None and parts[0] == "map_Kd":
            cur["map"] = parts[1].strip()
    return mats


# ----------------------------------------------------------------------------------------- materials
def texture_name(filename):
    return PREFIX + re.sub(r"[^A-Za-z0-9]", "_", Path(filename).stem)


def generated_image(name, rgba, colorspace="sRGB"):
    target = TEXTURES / f"{name}.png"
    image = bpy.data.images.new(target.name, width=4, height=4, alpha=True)
    image.colorspace_settings.name = colorspace
    image.pixels[:] = tuple(c / 255 for c in rgba) * 16
    image.filepath_raw = str(target)
    image.file_format = "PNG"
    image.save()
    return image


def image_node(material, image, x, y):
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    node.location = (x, y)
    return node


def new_edm_material(name, family):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    material.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(material, family)
    output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
    output.location = (400, 0)
    material.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    return material, shader


def build_materials(src_dir, used):
    """EDM material for every .mtl material in 'used'; returns {mtl name: material}."""
    if TEXTURES.is_dir():
        shutil.rmtree(TEXTURES)  # build output only
    TEXTURES.mkdir(parents=True, exist_ok=True)
    mtl = read_mtl(src_dir / "modelf.mtl")
    # RoughMet: R = AO 1, G = roughness 0.7 (wood, doped linen), B = metallic 0, A = cavity 1.
    roughmet = generated_image(PREFIX + "RoughMet_Wood", (255, 178, 0, 255), "Non-Color")
    images, result = {}, {}
    for src in sorted(used):
        info = mtl[src]
        if info["map"]:
            tex = texture_name(info["map"])
            if tex not in images:
                target = TEXTURES / f"{tex}.png"
                shutil.copyfile(src_dir / info["map"], target)
                image = bpy.data.images.load(str(target), check_existing=False)
                image.name = target.name  # the EDM texture name is the image name minus ".png"
                images[tex] = image
            material, shader = new_edm_material(PREFIX + re.sub(r"[^A-Za-z0-9]", "_", src), "EDM_Default_Material")
            links = material.node_tree.links
            base = image_node(material, images[tex], -500, 200)
            links.new(base.outputs["Color"], shader.inputs["Base Color"])
            links.new(image_node(material, roughmet, -500, -150).outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
            material.node_tree.nodes.active = base
        elif src in GLASS:
            dirt_rgba, filt = GLASS[src]
            material, shader = new_edm_material(f"{PREFIX}Glass", "EDM_Glass_Material")
            shader.glass_type = "GLASS_INSTRUMENTAL"
            shader.glass_transparency = "ALPHA_BLENDING"
            shader.glass_shadow_caster = "SHADOW_CASTER_NO"
            links = material.node_tree.links
            dirt = image_node(material, generated_image(f"{PREFIX}Glass_Dirt", dirt_rgba), -500, 200)
            links.new(dirt.outputs["Color"], shader.inputs["Diffuse Color (Dirt)"])
            links.new(dirt.outputs["Alpha"], shader.inputs["Diffuse Alpha*"])
            flt = image_node(material, generated_image(f"{PREFIX}Glass_Filter", (*filt, 255)), -500, 500)
            links.new(flt.outputs["Color"], shader.inputs["Glass Color (Color Filter)"])
        else:
            raise RuntimeError(f"No EDM mapping for material {src}: {info}")
        result[src] = material
    return result


# ----------------------------------------------------------------------------------------- objects
def key_name(obj):
    """OBJ object 'needle.001_needle.mesh.001' -> 'needle.001'."""
    return obj.name.split("_")[0]


def import_model(src_dir, collection):
    bpy.ops.wm.obj_import(filepath=str(src_dir / "modelf.obj"))
    imported = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    if len(imported) != OBJ_COUNT:
        raise RuntimeError(f"Expected {OBJ_COUNT} OBJ meshes, got {len(imported)}")
    # Nose -X -> +X, left -Y -> +Y, then the origin to ORIGIN.
    move = Matrix.Translation(-ORIGIN) @ Matrix.Rotation(math.pi, 4, "Z")
    by_key = {}
    for obj in imported:
        obj.data.transform(move @ obj.matrix_world)
        obj.matrix_world = Matrix.Identity(4)
        for c in list(obj.users_collection):
            c.objects.unlink(obj)
        collection.objects.link(obj)
        k = key_name(obj)
        if k in by_key:
            raise RuntimeError(f"Duplicate OBJ object key {k}")
        by_key[k] = obj
    return by_key


def join(objects, name):
    """Join meshes (identity transforms) into one object called name."""
    objects = list(objects)
    target = objects[0]
    if len(objects) > 1:
        with bpy.context.temp_override(active_object=target, object=target,
                                       selected_objects=objects, selected_editable_objects=objects):
            bpy.ops.object.join()
    target.name = target.data.name = name
    return target


def verts(objs):
    return np.array([tuple(o.matrix_world @ v.co) for o in objs for v in o.data.vertices])


def bounds(objs):
    p = verts(objs)
    return Vector(p.min(0)), Vector(p.max(0))


def src(x, y, z):
    """Turned OBJ coordinates (as measured on the source) -> model coordinates."""
    return Vector((x, y, z)) - ORIGIN


def r3(v):
    return tuple(round(c, 3) for c in v)


# ----------------------------------------------------------------------------------------- controls, keys
def control(collection, name, pivot, parent=None):
    empty = bpy.data.objects.new(name, None)
    collection.objects.link(empty)
    empty.empty_display_type = "ARROWS"
    empty.empty_display_size = 0.2
    empty.rotation_mode = "QUATERNION"
    empty.location = pivot
    if parent is not None:
        attach(empty, parent)
    return empty


def attach(child, parent):
    bpy.context.view_layer.update()
    world = child.matrix_world.copy()
    child.parent = parent
    child.matrix_world = world


def key(obj, argument, description, samples):
    """samples {arg value: {prop: value}} -> one linear Action named <arg>_<description>. The object is
    left at its arg-0 sample (every rig part is built in its OBJ pose = argument 0)."""
    obj.rotation_mode = "QUATERNION"
    previous = None
    for value in sorted(samples):
        for prop, data in samples[value].items():
            if prop == "rotation_quaternion":
                q = Quaternion(data).normalized()
                if previous is not None and previous.dot(q) < 0:
                    q.negate()  # neighbouring keys in one hemisphere
                previous = q
                data = q
            setattr(obj, prop, data)
            obj.keyframe_insert(data_path=prop, frame=100.0 + 100.0 * value)
    action = obj.animation_data.action
    action.name = f"{argument}_{description}"
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for kp in curve.keyframe_points:
                        kp.interpolation = "LINEAR"
    rest = samples.get(0.0)
    if rest:
        for prop, data in rest.items():
            setattr(obj, prop, data)


def turn_samples(axis, degrees, values=(-1.0, 0.0, 1.0)):
    """Rotation by value * degrees about axis, keyed at the given argument values."""
    return {v: {"rotation_quaternion": Quaternion(axis, math.radians(degrees * v))} for v in values}


def spin_samples(axis, sign=1.0, lo=0.0):
    """One turn per argument unit from lo to 1, a key every 90 deg."""
    steps = round(4 * (1.0 - lo))
    return {lo + i / 4: {"rotation_quaternion": Quaternion(axis, sign * math.radians(90 * (lo * 4 + i)))}
            for i in range(steps + 1)}


# ----------------------------------------------------------------------------------------- rig
def rig(collection, objs):
    """Moving parts under controls; returns (pending keys, report). Joins and renames the moved parts."""
    pending, report = [], {}
    x_axis, y_axis, z_axis = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

    # Propeller: hub centre, along X.
    # The hub turns on 407; the blades also hide once DCS draws the procedural blur disc (arg 475 = prop rpm).
    hub_lo, hub_hi = bounds([objs["bol"]])
    hub = (hub_lo + hub_hi) / 2
    blades = objs["helice"]
    blades.name = blades.data.name = PREFIX + "Propeller_Blades"
    hub_obj = objs["bol"]
    hub_obj.name = hub_obj.data.name = PREFIX + "Propeller_Hub"
    ctl = control(collection, PREFIX + "Propeller_Spin", hub)
    attach(hub_obj, ctl)
    show = control(collection, PREFIX + "Propeller_Blades_Show", hub, parent=ctl)
    attach(blades, show)
    pending.append((ctl, ARG_PROP, "Propeller", spin_samples(x_axis, PROP_SIGN)))
    pending.append((show, ARG_PROP_RPM, "Propeller_Blades_Show",
                    {0.0: {"VISIBLE": True}, PROP_BLUR_RPM - 0.01: {"VISIBLE": True},
                     PROP_BLUR_RPM: {"VISIBLE": False}, 1.0: {"VISIBLE": False}}))
    p_lo, p_hi = bounds([blades])
    report["propeller"] = {"hub": r3(hub), "diameter": round(p_hi.z - p_lo.z, 3)}

    # Ailerons: TE up = positive rotation about +Y (the trailing edge is at -X).
    for side, parts in AILERON_PARTS.items():
        fabric = verts([objs[parts[1]]])
        lo, hi = bounds([objs[k] for k in parts])
        pivot = Vector((AILERON_HINGE_X - ORIGIN.x, (lo.y + hi.y) / 2, float(fabric[:, 2].mean())))
        name = "Left" if side == "G" else "Right"
        surface = join([objs[k] for k in parts], f"{PREFIX}Aileron_{name}")
        ctl = control(collection, f"{PREFIX}Aileron_{name}_Ctl", pivot)
        attach(surface, ctl)
        pending.append((ctl, ARG_AILERON[side], f"Aileron_{name}", turn_samples(y_axis, AILERON_DEG)))
        report[f"aileron_{name}"] = {"hinge": r3(pivot)}

    # Elevator (one piece): TE up = positive about +Y.
    pivot = src(ELEVATOR_HINGE[0], 0.0, ELEVATOR_HINGE[1])
    surface = join([objs[k] for k in ELEVATOR_PARTS], PREFIX + "Elevator")
    elevator = control(collection, PREFIX + "Elevator_Ctl", pivot)
    attach(surface, elevator)
    pending.append((elevator, ARG_ELEVATOR, "Elevator", turn_samples(y_axis, ELEVATOR_DEG)))
    report["elevator"] = {"hinge": r3(pivot)}

    # Rudder: TE right (-Y) = positive about +Z.
    pivot = src(RUDDER_HINGE_X, 0.0, 0.0)
    surface = join([objs[k] for k in RUDDER_PARTS], PREFIX + "Rudder")
    rudder = control(collection, PREFIX + "Rudder_Ctl", pivot)
    attach(surface, rudder)
    pending.append((rudder, ARG_RUDDER, "Rudder", turn_samples(z_axis, RUDDER_SIGN * RUDDER_DEG)))
    report["rudder"] = {"hinge": r3(pivot)}

    # Cockpit: torque shaft with both columns rocks on the elevator argument (push = TE down = arg -1 =
    # column top forward = positive about +Y); each wheel turns with the roll on the right-aileron argument
    # (roll right = right aileron up = arg 1 = clockwise looking forward = positive about +X).
    pivot = src(COLUMN_PIVOT[0], 0.0, COLUMN_PIVOT[1])
    column = join([objs[k] for k in COLUMN_PARTS], PREFIX + "Columns")
    col_ctl = control(collection, PREFIX + "Columns_Ctl", pivot)
    attach(column, col_ctl)
    pending.append((col_ctl, ARG_ELEVATOR, "Columns", turn_samples(y_axis, -COLUMN_DEG)))
    for k in WHEELS:
        wheel = objs[k]
        pts = verts([wheel])
        centre = Vector(pts.mean(0))
        _, _, vt = np.linalg.svd(pts - pts.mean(0))
        axis = Vector(vt[2]).normalized()
        if axis.x < 0:
            axis = -axis
        name = "Left" if k.endswith("G") else "Right"
        wheel.name = wheel.data.name = f"{PREFIX}Wheel_{name}"
        ctl = control(collection, f"{PREFIX}Wheel_{name}_Ctl", centre, parent=col_ctl)
        attach(wheel, ctl)
        pending.append((ctl, ARG_AILERON["D"], f"Wheel_{name}", turn_samples(axis, WHEEL_DEG)))
        report[f"wheel_{name}"] = {"centre": r3(centre), "axis": r3(axis)}

    # Instruments.
    cockpit_tops = [col_ctl]
    gauge_records = []
    for name, (argument, cockpit_arg, part, dial, kind) in GAUGES.items():
        obj = objs[part]
        d_lo, d_hi = bounds([objs[dial]])
        centre = (d_lo + d_hi) / 2
        if kind == "needle":
            pivot = Vector((centre.x, centre.y, centre.z))
            samples = {v / 4: {"rotation_quaternion": Quaternion(x_axis, math.radians(90 * v))} for v in range(-4, 5)}
        elif kind == "card":
            pivot = centre
            samples = spin_samples(z_axis, 1.0, lo=-1.0)
        else:  # ball: swings on an arc below a pivot above it; right (-Y) at +1 = negative about +X
            b_lo, b_hi = bounds([obj])
            pivot = (b_lo + b_hi) / 2 + Vector((0, 0, BALL_RADIUS))
            samples = turn_samples(x_axis, -BALL_DEG, (-1.0, -0.5, 0.0, 0.5, 1.0))
        record = {"name": name, "arg": cockpit_arg, "kind": kind}
        if kind == "needle":
            # Modelled pose as a clock angle seen by the pilot (looking +X: right = -Y, up = +Z).
            pts = verts([obj])
            tip = pts[np.argmax(np.linalg.norm(pts[:, 1:] - np.array([pivot.y, pivot.z]), axis=1))]
            record["rest"] = round(math.degrees(math.atan2(-(tip[1] - pivot.y), tip[2] - pivot.z)) % 360, 1)
        elif kind == "ball":
            record["range"] = BALL_DEG
        gauge_records.append(record)
        obj.name = obj.data.name = f"{PREFIX}Gauge_{name}"
        ctl = control(collection, f"{PREFIX}Gauge_{name}_Ctl", pivot)
        attach(obj, ctl)
        cockpit_tops.append(ctl)
        pending.append((ctl, argument, f"Gauge_{name}", samples))
        report[f"gauge_{name}"] = {"arg": argument, "pivot": r3(pivot), **record}
    return pending, report, cockpit_tops, gauge_records


# ----------------------------------------------------------------------------------------- prop blur
def export_prop_blade(blades, hub):
    """CMF_prop_blade.fbx for DCS's procedural propeller (propellorShapeType "3ARG_PROC_BLUR"): the upper blade of
    the model's propeller, hub-local, along +Z from the hub, spinning about +X (as AI_Lancaster's Lanc_Prop.fbx).
    Material named after the texture; DCS also loads <texture>_flir (written here as a greyscale copy)."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(blades.data)
    world = blades.matrix_world
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if (world @ f.calc_center_median()).z <= hub.z], context="FACES")
    bmesh.ops.transform(bm, matrix=Matrix.Translation(-hub) @ world, verts=bm.verts)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("CMF_prop_blade")
    bm.to_mesh(mesh)
    bm.free()

    image = bpy.data.images.load(str(TEXTURES / f"{PROP_TEXTURE}.png"), check_existing=True)
    w, h = image.size
    px = np.empty(w * h * 4, dtype=np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    px[:, :3] = (px[:, :3] @ np.array([0.299, 0.587, 0.114], dtype=np.float32))[:, None]
    flir = bpy.data.images.new(f"{PROP_TEXTURE}_flir.png", w, h, alpha=True)
    flir.pixels.foreach_set(px.ravel())
    flir.filepath_raw = str(TEXTURES / f"{PROP_TEXTURE}_flir.png")
    flir.file_format = "PNG"
    flir.save()
    mat = bpy.data.materials.new(PROP_TEXTURE)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    mesh.materials.clear()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("CMF_prop_blade", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    # FBX_SCALE_UNITS: UnitScaleFactor 100, object scale 1 (FBX_SCALE_NONE draws 100x too large).
    bpy.ops.export_scene.fbx(filepath=str(PROP_BLADE_FBX), use_selection=True, object_types={"MESH"},
                             apply_scale_options="FBX_SCALE_UNITS", apply_unit_scale=True,
                             bake_space_transform=False, use_mesh_modifiers=True, path_mode="STRIP",
                             embed_textures=False)
    lo = np.array([tuple(v.co) for v in mesh.vertices]).min(0)
    hi = np.array([tuple(v.co) for v in mesh.vertices]).max(0)
    bpy.data.objects.remove(obj)
    print(f"Exported {PROP_BLADE_FBX}: {len(mesh.polygons)} triangles, {r3(lo)} .. {r3(hi)}")


# ----------------------------------------------------------------------------------------- cables
def split_islands(obj):
    """One object per connected part of obj's mesh (same materials and collections); obj is removed."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.faces.ensure_lookup_table()
    seen, islands = set(), []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, faces = [f], set()
        seen.add(f.index)
        while stack:
            g = stack.pop()
            faces.add(g.index)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        islands.append(faces)
    bm.free()
    parts = []
    for i, keep in enumerate(islands):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
        mesh = bpy.data.meshes.new(f"{PREFIX}Cable_{key_name(obj)}_{i}")
        bm.to_mesh(mesh)
        bm.free()
        for m in obj.data.materials:
            mesh.materials.append(m)
        part = bpy.data.objects.new(mesh.name, mesh)
        part.EDMProps.TWO_SIDED = obj.EDMProps.TWO_SIDED
        for c in obj.users_collection:
            c.objects.link(part)
        parts.append(part)
    bpy.data.objects.remove(obj)
    return parts


def long_axis_ends(obj):
    p = verts([obj])
    c = p.mean(0)
    _, _, vt = np.linalg.svd(p - c)
    t = (p - c) @ vt[0]
    return Vector(c + vt[0] * t.min()), Vector(c + vt[0] * t.max())


def split_wire_at(wire, point):
    """Two copies of a straight wire, cut at point on its axis: (part at the first end, part at the other end).
    The wire's vertices sit at its two ends; each copy's far ends are moved along the axis to the cut."""
    a, b = long_axis_ends(wire)
    axis = (b - a).normalized()
    t_cut = (point - a).dot(axis)
    parts = []
    for keep_low in (True, False):
        mesh = wire.data.copy()
        for v in mesh.vertices:
            t = (v.co - a).dot(axis)
            if (keep_low and t > t_cut) or (not keep_low and t < t_cut):
                v.co = v.co + axis * (t_cut - t)
        part = bpy.data.objects.new(f"{wire.name}_{'a' if keep_low else 'b'}", mesh)
        mesh.name = part.name
        part.EDMProps.TWO_SIDED = wire.EDMProps.TWO_SIDED
        for c in wire.users_collection:
            c.objects.link(part)
        parts.append(part)
    bpy.data.objects.remove(wire)
    return parts


def prepare_cables(objs):
    """Split the control-cable objects into single wires (before the static parts are joined); wires that pass
    through a surface in CABLE_SPLIT are cut there and only their part beyond it is returned (the other part
    stays a static mesh in the export collection)."""
    wires, report = [], {}
    for k in CABLES:
        for wire in split_islands(objs.pop(k)):
            hole = CABLE_SPLIT.get(k)
            if not hole:
                wires.append(wire)
                continue
            a, b = long_axis_ends(wire)
            o = objs[hole]
            bvh = BVHTree.FromPolygons([o.matrix_world @ v.co for v in o.data.vertices],
                                       [p.vertices for p in o.data.polygons])
            dist, hit = min(((bvh.find_nearest(a.lerp(b, t))[3], a.lerp(b, t)) for t in np.linspace(0, 1, 2001)),
                            key=lambda d: d[0])
            if dist > 0.02:
                raise RuntimeError(f"{wire.name} does not pass the hole {hole} ({dist:.3f} m)")
            name = wire.name
            fixed, moving = split_wire_at(wire, hit)
            # The part that reaches the horn moves: the end nearer the horn of the moving surface is checked later
            # (rig_cables); keep the one whose far end is not at the cut as "moving" = the rear (lower x) part.
            if long_axis_ends(fixed)[0].x < long_axis_ends(moving)[0].x:
                fixed, moving = moving, fixed
            wires.append(moving)
            report[name] = {"cut": r3(hit), "static": fixed.name, "moving": moving.name}
    print(f"cable splits: {report}")
    return wires


def rig_cables(controls, wires):
    """Key every wire whose end sits on a moving part (call after the other controls are keyed, at frame 100):
    a control at one end turns the wire toward the other end and stretches it (local X) to its length."""
    scene = bpy.context.scene
    scene.frame_set(100)
    movers = []   # (control, its argument, world vertices of the meshes it moves, rest matrix)
    for ctl in controls.all_objects:
        action = ctl.animation_data.action if ctl.animation_data else None
        meshes = [c for c in ctl.children if c.type == "MESH" and c.EDMProps.SPECIAL_TYPE == "UNKNOWN_TYPE"]
        if action and meshes:
            movers.append((ctl, int(action.name.split("_")[0]), verts(meshes), ctl.matrix_world.copy()))

    def follower(p):
        best = None
        for ctl, arg, pts, rest in movers:
            d = float(np.min(np.linalg.norm(pts - np.array(p), axis=1)))
            if d < CABLE_ATTACH_M and (best is None or d < best[0]):
                best = (d, ctl, arg, rest)
        return best[1:] if best else None

    pending, report = [], {}
    for wire in wires:
        ends = long_axis_ends(wire)
        tracks, args = [], set()
        for p in ends:
            f = follower(p)
            track = {}
            for v in CABLE_SAMPLES:
                if f is None:
                    track[v] = p.copy()
                else:
                    scene.frame_set(round(100 + 100 * v))   # samples are whole frames (0.25 steps)
                    track[v] = f[0].matrix_world @ f[2].inverted() @ p
            moved = max((track[v] - p).length for v in CABLE_SAMPLES)
            if f is not None and moved > 0.005:
                args.add(f[1])
            tracks.append((track, moved))
        scene.frame_set(100)
        if not args:
            report[wire.name] = "static"
            continue
        if len(args) > 1:
            raise RuntimeError(f"{wire.name}: ends follow different arguments {args}")
        argument = args.pop()
        # Anchor: the end that moves least.
        (ta, _), (tb, _) = sorted(tracks, key=lambda t: t[1])
        d0 = tb[0.0] - ta[0.0]
        length0 = d0.length
        r0 = Vector((1, 0, 0)).rotation_difference(d0)
        ctl = control(controls, wire.name + "_Ctl", ta[0.0])
        ctl.rotation_quaternion = r0
        attach(wire, ctl)
        samples = {}
        for v in CABLE_SAMPLES:
            d = tb[v] - ta[v]
            samples[v] = {"location": ta[v].copy(),
                          "rotation_quaternion": d0.rotation_difference(d) @ r0,
                          "scale": Vector((d.length / length0, 1.0, 1.0))}
        pending.append((ctl, argument, wire.name, samples))
        report[wire.name] = {"arg": argument, "stretch": round(max(s["scale"].x for s in samples.values()) - 1, 4)}
    for item in pending:
        key(*item)
    scene.frame_set(100)
    return report


# ----------------------------------------------------------------------------------------- cockpit
def clone_tree(obj, parent, collection, made):
    """Copy obj and its children into collection; Actions are copied and renamed to the cockpit argument."""
    new = obj.copy()   # shares the mesh data; the two EDMs are exported separately
    new.name = obj.name.replace(PREFIX, PREFIX + "Cockpit_", 1)
    collection.objects.link(new)
    new.parent = parent   # the copied parent inverse stays valid: the parent clone has the same transform
    if obj.animation_data and obj.animation_data.action:
        action = obj.animation_data.action
        argument, description = action.name.split("_", 1)
        copy = action.copy()
        copy.name = f"{COCKPIT_ARGS[int(argument)]}_{description}"
        new.animation_data.action = copy
        if new.animation_data.action_slot is None and len(copy.slots) == 1:
            new.animation_data.action_slot = copy.slots[0]
    made.append(new)
    for child in obj.children:
        clone_tree(child, new, collection, made)
    return new


def split_cockpit(export, controls, cockpit, objs, cockpit_tops):
    """Exterior: the static cockpit parts joined under a control hidden on arg 114 with the cockpit controls.
    Cockpit collection: a copy of the static parts. Returns (hide control, exterior cockpit mesh, cockpit shell);
    call before keying (the hide control is parented in the rest pose)."""
    static = [objs[k] for k in COCKPIT_STATIC]
    copies = []
    for obj in static:
        new = obj.copy()
        new.data = obj.data.copy()
        cockpit.objects.link(new)
        copies.append(new)
    shell = join(copies, PREFIX + "Cockpit_Shell")
    exterior = join(static, PREFIX + "Cockpit_Exterior")
    hide = control(controls, PREFIX + "Cockpit_Hide", Vector())
    attach(exterior, hide)
    for top in cockpit_tops:
        attach(top, hide)
    samples = {-1.0: {"VISIBLE": True}, 0.0: {"VISIBLE": True}, 0.95: {"VISIBLE": False}, 1.0: {"VISIBLE": False}}
    return (hide, ARG_COCKPIT_HIDE, "Cockpit_Hide", samples), shell


def write_gauges_lua(records):
    lines = ["-- Generated by Shapes/Sources/build_curtiss_f.py; do not edit.",
             "-- name: gauge, arg: cockpit argument, kind: needle (rest = modelled pose as a clock angle, deg clockwise",
             "-- from 12 as the pilot sees it; argument 1 = 360 deg clockwise), card (compass, argument 1 = one turn),",
             "-- ball (range = deg of swing at argument 1).",
             "--   dofile(LockOn_Options.script_path .. \"cockpit_gauges.lua\")",
             "cockpit_gauges = {"]
    for r in records:
        extra = "".join(f", {k} = {r[k]:g}" for k in ("rest", "range") if k in r)
        lines.append(f'    {r["name"]} = {{ arg = {r["arg"]}, kind = "{r["kind"]}"{extra} }},')
    lines.append("}")
    GAUGES_LUA.parent.mkdir(parents=True, exist_ok=True)
    GAUGES_LUA.write_text("\n".join(lines) + "\n", encoding="utf-8")


# ----------------------------------------------------------------------------------------- helpers
def line_object(collection, name, points, edges):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(p) for p in points], edges, [])
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.EDMProps.SPECIAL_TYPE = "COLLISION_LINE"
    return obj


def hull_bottom(hull_bvh, x, y):
    """Model z of the hull bottom under (x, y) (a ray up from below hits the bottom first)."""
    hit, *_ = hull_bvh.ray_cast(Vector((x, y, -10.0)), Vector((0, 0, 1)))
    if hit is None:
        raise RuntimeError(f"No hull under ({x:.2f}, {y:.2f})")
    return hit.z


def box_of(points, pad=0.02):
    return Vector(points.min(0)) - Vector((pad,) * 3), Vector(points.max(0)) + Vector((pad,) * 3)


def build_helpers(helpers, objs):
    """Collision helpers in three groups, each on its own off-switch argument (call before parts are joined):
    gear lines (WHEEL_*), body lines (hull box corners and float lines) and shells (one hull box, one wing box)."""
    hull = [objs["fuselage"], objs["quille"]]
    vs, polys = [], []
    for o in hull:
        base = len(vs)
        vs.extend(v.co.copy() for v in o.data.vertices)
        polys.extend([base + i for i in p.vertices] for p in o.data.polygons)
    bvh = BVHTree.FromPolygons(vs, polys)
    hull_pts = verts(hull)
    ground = float(hull_pts[:, 2].min())       # keel at the step
    report = {"ground_z": round(ground, 3)}
    groups = {"gear": [], "body": [], "shells": []}

    # Gear: one contact under the forebody, two behind the centre of mass and spread out, all ending on one level
    # plane CONTACT_DROP below the keel (a beaching cradle). Long lines: the struts have room to compress.
    contact_z = ground - CONTACT_DROP
    contacts = {"WHEEL_F": (GEAR_FRONT_X, 0.0), "WHEEL_L": (GEAR_REAR_X, GEAR_REAR_Y),
                "WHEEL_R": (GEAR_REAR_X, -GEAR_REAR_Y)}
    report["gear"] = {}
    for name, (x, y) in contacts.items():
        edm_snippets.scaffold_collision_line(helpers, name, (x, y, contact_z + WHEEL_LINE_UP), (x, y, contact_z))
        groups["gear"].append(bpy.data.objects[name])
        report["gear"][name] = (r3((x, y, contact_z)), "hull bottom above", round(hull_bottom(bvh, x, 0.0) - contact_z, 3))

    # Body lines: a box around the hull, one damage cell per corner (dcs-suspension "Body contact"): the upright
    # edge plus half of each adjoining bottom and top edge. The bottom corners follow the hull bottom at their x.
    x_front = float(hull_pts[:, 0].max()) - BODY_INSET_X
    x_back = float(hull_pts[:, 0].min()) + BODY_INSET_X
    half_y = float(np.abs(hull_pts[:, 1]).max())
    z_top = float(hull_pts[:, 2].max())
    report["body"] = {}
    for name, xc, sy in (("NOSE_LEFT_SIDE", x_front, 1), ("NOSE_RIGHT_SIDE", x_front, -1),
                         ("TAIL_LEFT_SIDE", x_back, 1), ("TAIL_RIGHT_SIDE", x_back, -1)):
        yc = sy * half_y
        zb = hull_bottom(bvh, xc, 0.0)
        xm = (x_front + x_back) / 2
        pts = [Vector((xc, yc, zb)), Vector((xc, yc, z_top)),
               Vector((xm, yc, zb)), Vector((xc, 0.0, zb)), Vector((xm, yc, z_top)), Vector((xc, 0.0, z_top))]
        groups["body"].append(line_object(helpers, name, pts, [(0, 1), (0, 2), (0, 3), (1, 4), (1, 5)]))
        report["body"][name] = (r3((xc, yc, zb)), r3((xc, yc, z_top)))
    # Wingtip floats: an upright line from each float bottom.
    floats = verts([objs["flotteurs"]])
    for s, cell in ((1, "WING_L_OUT"), (-1, "WING_R_OUT")):
        f = floats[s * floats[:, 1] > 0]
        x, y, z = float(f[:, 0].mean()), float(f[:, 1].mean()), float(f[:, 2].min())
        groups["body"].append(line_object(helpers, cell, [Vector((x, y, z)), Vector((x, y, z + FLOAT_LINE_UP))],
                                          [(0, 1)]))
        report["body"][cell] = (r3((x, y, z)),)

    # Shells: one box around the hull, one around the wings (damage cells for hits).
    lo, hi = box_of(hull_pts, 0.0)
    lo.z = ground + SHELL_CLEARANCE
    edm_snippets.scaffold_collision_box(helpers, "FUSELAGE_BOTTOM", tuple(lo), tuple(hi))
    w_lo, w_hi = box_of(verts([objs["ailesboisH"], objs["ailesboisB"]]))
    edm_snippets.scaffold_collision_box(helpers, "WING_L_IN", tuple(w_lo), tuple(w_hi))
    groups["shells"] += [bpy.data.objects["FUSELAGE_BOTTOM"], bpy.data.objects["WING_L_IN"]]

    # Off switches: each group hangs under a control that raises it COLLISION_OFF_LIFT m (EFM, FM/tuning.lua
    # collision.*): 0 = in place, 1 = out of reach.
    pending = []
    for group, arg in (("gear", ARG_GEAR_OFF), ("body", ARG_BODY_OFF), ("shells", ARG_SHELLS_OFF)):
        ctl = control(helpers, PREFIX + f"Collision_{group.title()}_Off", Vector())
        for obj in groups[group]:
            attach(obj, ctl)
        pending.append((ctl, arg, f"Collision_{group.title()}_Off",
                        {0.0: {"location": Vector()}, 1.0: {"location": Vector((0, 0, COLLISION_OFF_LIFT))}}))
    report["groups"] = {k: sorted(o.name for o in v) for k, v in groups.items()}
    names = {o.name.split(".")[0] for v in groups.values() for o in v}
    return report, sorted(names), pending


def water_mask(export):
    """WATER_MASK plane inside the hull at WATER_MASK_Z, following the hull outline, facing up."""
    left = [(x, WATER_MASK_INSET * w, WATER_MASK_Z) for x, w in WATER_MASK_OUTLINE]
    right = [(x, -WATER_MASK_INSET * w, WATER_MASK_Z) for x, w in reversed(WATER_MASK_OUTLINE)]
    points = right + left          # counter-clockwise seen from above: aft to fore on the right, back on the left
    mesh = bpy.data.meshes.new(PREFIX + "Water_Mask")
    mesh.from_pydata(points, [], [list(range(len(points)))])
    # Any EDM material for the slot (the audits want one); the exporter writes its own for a water mask.
    mesh.materials.append(next(m for m in bpy.data.materials if m.name == PREFIX + "DefaultWhite"))
    obj = bpy.data.objects.new(PREFIX + "Water_Mask", mesh)
    export.objects.link(obj)
    obj.EDMProps.SPECIAL_TYPE = "WATER_MASK"
    return obj


def use_water_mask_material(name):
    """Export WATER_MASK objects with material `name` (the exporter's own function, only the name changed)."""
    import collection_walker
    from mesh_builder import buld_mesh
    from pyedm_platform_selector import pyedm

    def export_water_mask(obj, control_node):
        triangles, nodes = 0, []
        for ms in buld_mesh(obj, None):
            triangles += ms.nTriangles
            base = pyedm.ColorBaseBlock()
            base.setColor(pyedm.PropertyFloat3((0., 1., 0.)))
            base.setPositions(ms.positions)
            base.setNormals(ms.normals)
            node = pyedm.PBRNode(obj.name, name)
            node.setIndices(ms.indices)
            node.addBlock(base)
            node.setControlNode(control_node)
            node.setPurposeWaterMask()
            nodes.append(node)
        return triangles, nodes

    # The addon imports it as io_scene_edm.collection_walker, a separate module object from collection_walker.
    for module in [m for k, m in sys.modules.items() if k.split(".")[-1] == "collection_walker"]:
        module.export_water_mask = export_water_mask


# ----------------------------------------------------------------------------------------- main
def main():
    if not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError("The official ED EDM exporter is not enabled")
    bpy.ops.wm.read_homefile(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    export = bpy.data.collections.new("EXPORT")
    scene.collection.children.link(export)
    helpers = bpy.data.collections.new("HELPERS")
    export.children.link(helpers)
    controls = bpy.data.collections.new("CONTROLS")
    export.children.link(controls)
    cockpit = bpy.data.collections.new("COCKPIT")       # the cockpit EDM; excluded for the exterior export
    scene.collection.children.link(cockpit)

    with tempfile.TemporaryDirectory(prefix="curtiss_src_") as tmp:
        src_dir = extract_source(tmp)
        objs = import_model(src_dir, export)
        used = {s.material.name for o in objs.values() for s in o.material_slots if s.material}
        edm = build_materials(src_dir, used)
    for obj in objs.values():
        for slot in obj.material_slots:
            slot.material = edm[slot.material.name]
        obj.EDMProps.TWO_SIDED = key_name(obj).split(".")[0].startswith(TWO_SIDED)
    for material in [m for m in bpy.data.materials if m.users == 0]:
        bpy.data.materials.remove(material)
    for image in [i for i in bpy.data.images if i.users == 0]:
        bpy.data.images.remove(image)   # the OBJ importer's images (temporary folder)

    scene.frame_set(100)  # argument 0: every part in its OBJ pose
    report = {}
    report["helpers"], expected, helper_controls = build_helpers(helpers, objs)   # reads parts before they are joined
    water_mask(export)
    wires = prepare_cables(objs)
    pending, report["rig"], cockpit_tops, gauge_records = rig(controls, objs)
    pending.extend(helper_controls)
    hide, shell = split_cockpit(export, controls, cockpit, objs, cockpit_tops)
    pending.append(hide)
    moved = {o.name for o in controls.all_objects} | {c.name for o in controls.all_objects for c in o.children}
    moved |= {w.name for w in wires}
    static = [o for o in export.objects if o.type == "MESH" and o.name not in moved
              and o.EDMProps.SPECIAL_TYPE == "UNKNOWN_TYPE"]
    airframe = join(static, PREFIX + "Airframe")
    for obj, argument, description, samples in pending:  # key last: all parenting happened in the rest pose
        key(obj, argument, description, samples)
    scene.frame_set(100)
    report["cables"] = rig_cables(controls, wires)   # follows the keyed parts
    made = []
    for top in cockpit_tops:
        clone_tree(top, None, cockpit, made)
    write_gauges_lua(gauge_records)
    cockpit_meshes = [shell] + [o for o in made if o.type == "MESH"]
    cockpit_plan = edm_snippets.plan_swept_bounds(cockpit_meshes, [0, 50, 100, 150, 200], padding=0.05)
    edm_snippets.scaffold_bounds(cockpit, PREFIX + "Cockpit_Bounds", cockpit_plan)
    report["cockpit"] = {"faces": sum(len(o.data.polygons) for o in cockpit_meshes),
                         "actions": sorted(o.animation_data.action.name for o in made
                                           if o.animation_data and o.animation_data.action)}
    scene.frame_set(100)
    layers = bpy.context.view_layer.layer_collection.children
    layers["COCKPIT"].exclude = True
    for helper in helpers.objects:
        helper.display_type = "WIRE"
    for part, info in report.items():
        for k, v in info.items():
            print(f"{part} {k}: {v}")
    lo, hi = bounds([airframe])
    print(f"airframe: {len(airframe.data.polygons)} faces, bounds {r3(lo)} .. {r3(hi)}")

    render = [o for o in export.all_objects if o.type == "MESH" and o.EDMProps.SPECIAL_TYPE == "UNKNOWN_TYPE"]
    plan = edm_snippets.plan_swept_bounds(render, [0, 25, 50, 75, 100, 125, 150, 175, 200], padding=0.1)
    edm_snippets.scaffold_bounds(export, PREFIX + "Bounds", plan)
    scene.frame_set(100)

    objects = list(export.all_objects)
    audits = {
        "materials": edm_snippets.audit_materials(objects=objects),
        "textures": edm_snippets.audit_textures(edm_only=True),
        "normals": edm_snippets.audit_custom_normals(objects=objects),
        "animation": edm_snippets.audit_animation(),
        "collision": edm_snippets.audit_collision(objects=objects, expected_names=expected),
    }
    failed = False
    for label, audit in audits.items():
        counts = audit.get("counts", {})
        print(f"{label} audit: {counts}")
        for issue in audit.get("issues", []):
            if issue.get("level") in ("error", "warning") or label == "collision":
                print("   ", issue)
        failed |= bool(counts.get("error"))
    if failed:
        raise RuntimeError("EDM audit has errors")

    SHAPES.mkdir(parents=True, exist_ok=True)
    preflight = edm_snippets.preflight_export(str(EDM), overwrite=True)
    if not preflight["ready"]:
        print("Preflight:", preflight)
        raise RuntimeError("EDM export preflight failed")
    before = EDM.stat().st_mtime_ns if EDM.exists() else None
    use_water_mask_material(WATER_MASK_MATERIAL)
    result = bpy.ops.edm.export(filepath=str(EDM), check_existing=False)
    if result != {"FINISHED"} or not EDM.is_file() or EDM.stat().st_mtime_ns == before:
        raise RuntimeError(f"EDM export failed: {result}")
    print(f"Exported {EDM} ({EDM.stat().st_size} bytes)")

    # Cockpit EDM: only the COCKPIT collection visible.
    layers["EXPORT"].exclude = True
    layers["COCKPIT"].exclude = False
    before = COCKPIT_EDM.stat().st_mtime_ns if COCKPIT_EDM.exists() else None
    result = bpy.ops.edm.export(filepath=str(COCKPIT_EDM), check_existing=False)
    if result != {"FINISHED"} or not COCKPIT_EDM.is_file() or COCKPIT_EDM.stat().st_mtime_ns == before:
        raise RuntimeError(f"Cockpit EDM export failed: {result}")
    print(f"Exported {COCKPIT_EDM} ({COCKPIT_EDM.stat().st_size} bytes)")
    layers["EXPORT"].exclude = False
    layers["COCKPIT"].exclude = True
    scene.frame_set(100)
    export_prop_blade(bpy.data.objects[PREFIX + "Propeller_Blades"],
                      bpy.data.objects[PREFIX + "Propeller_Spin"].matrix_world.translation.copy())
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), copy=True)
    print(f"Saved {BLEND}")


if __name__ == "__main__":
    main()
