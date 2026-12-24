"""Convert the downloaded S-64 Skycrane OBJ (FlightGear model by helijah, "Erickson S-64E AirCrane",
from Sketchfab) to the mod's models: the exterior, the cockpit, and the procedural-rotor hub and blade.

Run in a separate Blender process; it replaces the open scene:
    blender -b --python-exit-code 1 --python build_s64.py

Reads   <SKYCRANE_WORK>/source/aircrane.obj and aircrane.mtl (941 objects, one image per material) and
        <SKYCRANE_WORK>/textures/*.png. SKYCRANE_WORK defaults to D:/Blender/Helicopter/Sikorsky S-64 Skycrane.
Writes  the mod's Textures/ (S64_*.png: renamed copies and generated images; the folder is rebuilt) and Shapes/:
          S64_Skycrane.edm          exterior; flat cab panels are textured cards, heavy cab parts low poly
          Cockpit_S64_Skycrane.edm  cockpit: every static face inside the cab (COCKPIT_BOX) and the two
                                    doors (same arguments), origin at the pilot's eye (PILOT_EYE),
                                    glass as Cockpit glass with a flat normal map
          S64_rotor_hub.edm         procedural rotor hub: HUB_SPIN on arg 40 (counter-clockwise), BLADE_1..6
          S64_rotor_blade.fbx       one blade with grip and pitch links along -X from the hub pivot,
                                    material S64_mainrotor (= texture name); plus S64_rotor_blade_bound.fbx,
                                    S64_rotor_hub_lod.fbx, S64_rotor_hub_bound.fbx (hub-local, +Z = mast)
          S64_tail_rotor_blade.fbx  one tail blade along +Z from the tail hub, spinning about +X; material
                                    S64_tailrotor (descriptor tail_rotor, yaw 90 deg turns the axis to the left)
        and <SKYCRANE_WORK>/S64_Skycrane.blend (the built scene, COCKPIT collection excluded) to look at;
        it is overwritten by every build, so keep own work in another file.

Axes: the OBJ nose points to Blender -X after import; the build turns it 180 deg about Z so the nose is
+X (DCS x forward), left +Y, up +Z. Metres. The origin stays where the OBJ has it: on the centre line
above the main gear, 4.0 m above the ground (tyre bottoms at z = -4.0).

Arguments (0 = the OBJ pose everywhere):
   1  nose strut compression    0 = fully extended .. 1 = piston, fork and wheel up NOSE_STROKE
   2  nose wheel steering       -1 = NOSE_STEER_DEG clockwise from above, 1 = counterclockwise (piston, fork,
                                wheel and torque links turn about the strut axis)
   4  right strut compression   0 = fully extended .. 1 = up MAIN_STROKE
   6  left strut compression    as 4
      The torque links (scissors) fold with the struts on the same arguments.
 101/102/103  wheel roll: nose / left / right, 0..1 = one forward turn
  37  rotor phase: 0..1 = one main-rotor turn (counter-clockwise from above), TAIL_TURNS tail-rotor turns
 447  model main rotor and tail-rotor blades hidden from 0.5 (DCS sets 1 while it draws the procedural
      rotor; the tail hub stays and keeps turning on 37)
 114  exterior cab and doors hidden from 0.95 (DCS: 1 in the cockpit view, where the cockpit EDM replaces them)
  38  left cab door    0 = closed, 0.9..1 = open (swings out about a hinge along its slanted front edge)
 600  right cab door   as 38
 1000  anti-rotation frame (cable-guard struts and ring) shown from 0.5; hidden at 0, the default
       (Mission Editor option AntiRotationFrame, set by Cockpit/Scripts/Systems/Mission_Options.lua)
 190/191/192  position lights left red / right green / tail white, 0 off .. 1 on (fake-light sprites)
 200/202  red anti-collision beacons top (tail pylon) / bottom (cab), 83 white strobe (boom top)
 208/209  landing light / searchlight: sprite and Spot lamp, 0 off .. 1 on
 1010  landing light tilt, 1011 searchlight tilt: 0 = rest beam (LAMPS: landing forward, searchlight aft) .. 1 = down
 1012  searchlight turn: -1 = 180 deg right .. 1 = 180 deg left
Helpers:
  WHEEL_F, WHEEL_L, WHEEL_R      COLLISION_LINE, static (fixed gear): tyre bottom up through the axle
  COCKPIT, MAIN, TAIL, GEAR_L, GEAR_R, ROTOR, TAIL_ROTOR     rough COLLISION_SHELL boxes (damage cells)
  NOSE_*/CABIN_*/FUSELAGE_*/TAIL_* body COLLISION_LINEs, one damage cell per corner
  CARGO_HOOK                     CONNECTOR at the hoist outlet under the winch (descriptor helicopter_hook_pos);
                                 the cable runs from there, through the anti-rotation frame's ring when fitted
  S64_Bounds                     BOUNDING_BOX over all animation states
"""
import math
import os
import re
import shutil
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parent
MOD = SOURCE.parents[1]
WORK = Path(os.environ.get("SKYCRANE_WORK", "D:/Blender/Helicopter/Sikorsky S-64 Skycrane"))
OBJ = WORK / "source" / "aircrane.obj"
MTL = WORK / "source" / "aircrane.mtl"
TEXTURE_SOURCE = WORK / "textures"
SHAPES = MOD / "Shapes"
TEXTURES = MOD / "Textures"
EDM = SHAPES / "S64_Skycrane.edm"
BLEND = WORK / "S64_Skycrane.blend"

OPSDCS_ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCE.parents[4])))
sys.path.insert(0, str(OPSDCS_ROOT / "skills/dcs-edm/scripts/blender"))
for _name in [n for n in sys.modules if n.startswith("edm_snippets")]:
    del sys.modules[_name]
import edm_snippets  # noqa: E402
sys.path.insert(0, str(SOURCE))
import s64_cockpit  # noqa: E402

# ----------------------------------------------------------------------------------------- settings
ARG_ROTOR = 37
ARG_ROTOR_HIDE = 447
ARG_HOOK_FRAME = 1000
# Exterior lights at the lenses of the source model: name: (argument 0 off .. 1 on, OBJ part, sprite offset from
# the part centre in Blender axes (m), colour). Flashing (beacons, strobe) is done by whoever writes the argument.
RED, GREEN, WHITE = (1.0, 0.04, 0.02), (0.05, 1.0, 0.2), (1.0, 0.95, 0.85)
LIGHTS = {
    "Nav_Left": (190, "lampeG", (0, 0.05, 0), RED),            # left outrigger
    "Nav_Right": (191, "lampeD", (0, -0.05, 0), GREEN),        # right outrigger
    "Nav_Tail": (192, "lampeW", (-0.05, 0, 0), WHITE),         # tail end
    "Beacon_Top": (200, "BeaconOffA", (0, 0, 0.05), RED),      # top of the tail pylon
    "Beacon_Bottom": (202, "BeaconOffF", (0, 0, -0.05), RED),  # cab underside
    "Strobe": (83, "lampstrobe", (0, 0, 0.05), WHITE),         # top of the boom
}
LIGHT_SIZE = 0.25                     # sprite half-extent, m
LIGHT_LUMINANCE = 1500.0              # bright enough for bloom
LIGHT_MIN_PIXELS = 8.0                # sprite size at a distance, pixels
# Steerable lamps: name: (on argument, lamp parts, Spot energy W, range m, cone deg, soft edge 0..1, rest heading deg
# (0 forward, 180 aft), rest angle below the horizon deg, tilt deg). The tilt argument 0..1 lowers the beam by tilt
# deg (to straight down); the searchlight also turns. A Spot lamp with a narrow cone (16-20 deg) lights nothing in DCS;
# 40-45 deg works.
ARG_LANDING_TILT, ARG_SEARCH_TILT, ARG_SEARCH_TURN = 1010, 1011, 1012   # turn: -1..1 = 180 deg right..left
LAMPS = {
    # nose underside: forward, wide and soft
    "Landing": (208, ("landinglampbase", "lightlanding"), 3000.0, 200.0, 45.0, 0.8, 0.0, 20.0, 70.0),
    # cab underside at the aft pilot's station: aft and down at the load
    "Search": (209, ("spotlampbase", "lightspot"), 2500.0, 200.0, 40.0, 0.8, 180.0, 30.0, 60.0),
}
HOOK_FRAME = ("cableguardtop", "cableguardbottom")   # the belly fittings (cableguardmount) stay
ARG_COCKPIT_HIDE = 114
TAIL_TURNS = 5                       # tail-rotor turns per main-rotor turn (real 850 / 185 RPM = 4.6)
COMPRESS_ARG = {"F": 1, "L": 6, "R": 4}
SPIN_ARG = {"F": 101, "L": 102, "R": 103}
DOOR_ARG = {"L": 38, "R": 600}
NOSE_STROKE = 0.08                   # m; the nose piston shows only ~0.1 m below its cylinder
ARG_NOSE_STEER = 2                   # DCS: nose wheel yaw / wheel_steering_angle_max (skycrane.lua)
NOSE_STEER_DEG = math.degrees(0.45)  # wheel angle at arg +-1 = wheel_steering_angle_max = EFM yaw_limit
MAIN_STROKE = 0.25                   # m; the main pistons show ~0.3 m
DOOR_OPEN_DEG = 75.0                 # wanted opening; reduced if the door would hit the airframe
DOOR_OPEN_ARG = 0.9
DOOR_EDGE_BOTTOM = 0.15             # m; the door panel's bottom tip lies within this of its lowest point
WHEEL_LINE_UP = 0.6                  # wheel lines run from the tyre bottom to this far above the axle
# Cockpit EDM: static faces with their centre in the cab box (front cockpit and the aft-facing crane
# station), plus the two cab doors. Its origin is the pilot's eye (right front seat, estimated).
COCKPIT_BOX = ((6.95, -1.6, -3.17), (10.4, 1.6, -0.35))
PILOT_EYE = Vector((8.62, -0.595, -0.95))
COCKPIT_EDM = SHAPES / "Cockpit_S64_Skycrane.edm"
# Exterior model: each flat switch/breaker panel in the cab (a thin base plate plus the small parts
# with its texture on it) becomes one textured quad (a "panel card"). The card image is a flat-lit
# orthographic render of the plate and its parts, packed into one atlas; the cockpit EDM keeps the
# full geometry. Gauges, yokes, pedals, the quadrant and every other part stay as modelled.
SMALL_PART_DIAG = 0.12               # parts below this bounding-box diagonal (m) can sit on a card
KEEP_SMALL = ("face", "fond", "Face", "cadran")   # gauge dials are never moved onto a card
CARD_BASES = ("base.", "panel", "external")       # plate objects that can become cards
CARD_MAX_THICKNESS = 0.12            # plate thickness / plate size
CARD_PX_PER_M = 400                  # card texels per metre: panels are seen through the windows from outside
CARD_MAX_PX = 1024
# Exterior model: heavy cab parts are decimated (collapse) to about this many faces per object
# (OBJ object-name prefix -> faces). Normals are rebuilt: smooth, sharp above LOWPOLY_SHARP_DEG.
LOWPOLY_TARGET = {
    "fan": 600, "harness": 1500, "seat": 500, "Lpedal": 300, "Rpedal": 300, "manche": 250,
    "Lboot": 60, "Rboot": 60, "portboot": 60, "boot": 300,
}
LOWPOLY_SHARP_DEG = 40.0
# Thin wire tubes (fan grilles) do not survive a collapse; they are un-subdivided instead
# (prefix -> iterations; each iteration quarters a quad grid). Wire = island thinner than WIRE_MAX_M.
LOWPOLY_WIRE_UNSUBDIV = {"fan": 2}
WIRE_MAX_M = 0.006

# OBJ object-name prefixes (before the first "_") of the parts that move.
MAIN_ROTOR = ("rotor", "blade1", "blade2", "blade3", "blade4", "bielle1", "bielle2", "attache",
              "attache2", "attache3", "attache4", "assemble", "pistons", "axeV", "plateau")
TAIL_ROTOR = ("blade", "rotortail")
GEAR = {  # side: (wheel, cylinder, piston + fork, upper torque link, lower torque link)
    "F": ("roueA", "axeAH", "axeAB", "articuleAH", "articuleAB"),
    "L": ("roueG", "axeGH", "axeGB", "articuleGH", "articuleGB"),
    "R": ("roueD", "axeDH", "axeDB.001", "articuleDH", "articuleDB"),
}
DOORS = {"L": ("porteG", "intporteG", "vitresporteG", "intvitresporteG"),
         "R": ("porteD", "intporteD", "vitresporteD", "intvitresporteD")}

# Glass materials of the .mtl (no image; d < 1): (dirt RGBA 0..255, filter RGB 0..255).
GLASS = {
    "Transparent": ((150, 155, 160, 18), (232, 236, 242)),   # canopy, instrument glasses
    "orange": ((120, 40, 10, 90), (255, 190, 150)),          # tank-volume glass
    "rougetrans": ((200, 20, 20, 150), (255, 80, 80)),       # red navigation / beacon lenses
    "verttrans": ((20, 190, 70, 150), (90, 255, 140)),       # green navigation lens
}


# ----------------------------------------------------------------------------------------- materials
def read_mtl():
    """newmtl -> {"Kd": rgb, "d": alpha, "map": filename or None}."""
    mats, cur = {}, None
    for line in MTL.read_text(encoding="utf-8", errors="replace").splitlines():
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


def texture_name(filename):
    return "S64_" + re.sub(r"[^A-Za-z0-9]", "_", Path(filename).stem)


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


def build_materials(used, clean=True):
    """EDM material for every .mtl material in 'used'; returns {mtl name: material}."""
    if clean and TEXTURES.is_dir():
        shutil.rmtree(TEXTURES)  # build output only
    TEXTURES.mkdir(parents=True, exist_ok=True)
    mtl = read_mtl()
    # RoughMet: R = AO 1, G = roughness 0.6 (paint), B = metallic 0, A = cavity 1.
    roughmet = generated_image("S64_RoughMet_Paint", (255, 153, 0, 255), "Non-Color")
    images, result = {}, {}
    for src in sorted(used):
        info = mtl[src]
        if info["map"]:
            tex = texture_name(info["map"])
            if tex not in images:
                source = TEXTURE_SOURCE / info["map"]
                target = TEXTURES / f"{tex}.png"
                shutil.copyfile(source, target)
                image = bpy.data.images.load(str(target), check_existing=False)
                image.name = target.name  # the EDM texture name is the image name minus ".png"
                images[tex] = image
            material, shader = new_edm_material("S64_" + re.sub(r"[^A-Za-z0-9]", "_", src), "EDM_Default_Material")
            links = material.node_tree.links
            base = image_node(material, images[tex], -500, 200)
            links.new(base.outputs["Color"], shader.inputs["Base Color"])
            links.new(image_node(material, roughmet, -500, -150).outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
            material.node_tree.nodes.active = base   # Workbench "Texture" colour (panel-card renders)
        elif src in GLASS:
            dirt_rgba, filt = GLASS[src]
            material, shader = new_edm_material(f"S64_Glass_{src}", "EDM_Glass_Material")
            shader.glass_type = "GLASS_INSTRUMENTAL"   # exterior model; a cockpit EDM would use GLASS_COCKPIT
            shader.glass_transparency = "ALPHA_BLENDING"
            shader.glass_shadow_caster = "SHADOW_CASTER_NO"
            dirt = image_node(material, generated_image(f"S64_Glass_{src}_Dirt", dirt_rgba), -500, 200)
            links = material.node_tree.links
            links.new(dirt.outputs["Color"], shader.inputs["Diffuse Color (Dirt)"])
            links.new(dirt.outputs["Alpha"], shader.inputs["Diffuse Alpha*"])
            flt = image_node(material, generated_image(f"S64_Glass_{src}_Filter", (*filt, 255)), -500, 500)
            links.new(flt.outputs["Color"], shader.inputs["Glass Color (Color Filter)"])
        elif info["d"] >= 1.0:
            rgb = tuple(round(255 * c ** (1 / 2.2)) for c in info["Kd"])  # Kd is linear; the image is sRGB
            material, shader = new_edm_material(f"S64_{src}", "EDM_Default_Material")
            plain = generated_image(f"S64_Plain_{src}", (*rgb, 255))
            links = material.node_tree.links
            links.new(image_node(material, plain, -500, 200).outputs["Color"], shader.inputs["Base Color"])
            links.new(image_node(material, roughmet, -500, -150).outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
        else:
            raise RuntimeError(f"No EDM mapping for material {src}: {info}")
        result[src] = material
    return result


# ----------------------------------------------------------------------------------------- objects
def key_name(obj):
    """OBJ object 'blade1.006_blade1.006.mesh' -> 'blade1.006'."""
    return obj.name.split("_")[0]


def import_model(collection):
    bpy.ops.wm.obj_import(filepath=str(OBJ))
    imported = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    if len(imported) != 941:
        raise RuntimeError(f"Expected 941 OBJ meshes, got {len(imported)}")
    turn = Matrix.Rotation(math.pi, 4, "Z")  # nose -X -> +X, left -Y -> +Y
    by_key = {}
    for obj in imported:
        obj.data.transform(turn @ obj.matrix_world)
        obj.matrix_world = Matrix.Identity(4)
        for c in list(obj.users_collection):
            c.objects.unlink(obj)
        collection.objects.link(obj)
        k = key_name(obj)
        if k in by_key:  # a few instrument parts repeat their first name part (asi.ac_...)
            k = obj.name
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


def world_bvh(objects, extra=Matrix.Identity(4)):
    vs, polys = [], []
    for obj in objects:
        mw = extra @ obj.matrix_world
        base = len(vs)
        vs.extend(mw @ v.co for v in obj.data.vertices)
        polys.extend([base + i for i in p.vertices] for p in obj.data.polygons)
    return BVHTree.FromPolygons(vs, polys)


def plane_normal(points):
    """Unit normal of the best-fit plane through the points."""
    p = np.array([tuple(v) for v in points])
    _, _, vt = np.linalg.svd(p - p.mean(0))
    return Vector(vt[2]).normalized()


def long_axis_ends(obj):
    p = verts([obj])
    c = p.mean(0)
    _, _, vt = np.linalg.svd(p - c)
    t = (p - c) @ vt[0]
    return Vector(c + vt[0] * t.min()), Vector(c + vt[0] * t.max())


# ----------------------------------------------------------------------------------------- controls, keys
def control(collection, name, pivot, parent=None):
    empty = bpy.data.objects.new(name, None)
    collection.objects.link(empty)
    empty.empty_display_type = "ARROWS"
    empty.empty_display_size = 0.3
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


def spin_samples(axis, turns, sign=1.0):
    steps = 4 * turns
    return {i / steps: {"rotation_quaternion": Quaternion(axis, sign * math.radians(90 * i))}
            for i in range(steps + 1)}


def circle_meet(c1, r1, c2, r2, near):
    """Point in the x-z plane (y of near) at distance r1 from c1 and r2 from c2, nearest to 'near'."""
    dx, dz = c2.x - c1.x, c2.z - c1.z
    d = math.hypot(dx, dz)
    if not abs(r1 - r2) <= d <= r1 + r2:
        raise RuntimeError("Torque link cannot reach")
    a = (r1 * r1 - r2 * r2 + d * d) / (2 * d)
    h = math.sqrt(max(r1 * r1 - a * a, 0.0))
    mx, mz = c1.x + a * dx / d, c1.z + a * dz / d
    cands = [Vector((mx + s * h * dz / d, near.y, mz - s * h * dx / d)) for s in (1, -1)]
    return min(cands, key=lambda p: (p - near).length)


def hemisphere(q, ref):
    return q if q.dot(ref) >= 0 else -q


# ----------------------------------------------------------------------------------------- rig
def rotor_keys(which, objs):
    prefixes = MAIN_ROTOR if which == "main" else TAIL_ROTOR
    return {k for k in objs if k.split(".")[0] in prefixes}


def rig_rotors(collection, objs):
    pending = []
    # Measure first: join() deletes the merged objects.
    tips = [bounds([objs[k]]) for k in objs if k.split(".")[0] == "blade4"]
    up = plane_normal([(lo + hi) / 2 for lo, hi in tips])     # the disc is tilted with the mast
    if up.z < 0:
        up = -up
    hub_lo, hub_hi = bounds([objs["rotor"]])
    hub = (hub_lo + hub_hi) / 2
    tail_tips = [bounds([objs[k]]) for k in ("blade", "blade.001", "blade.002", "blade.003")]
    side = plane_normal([(lo + hi) / 2 for lo, hi in tail_tips])
    if side.y < 0:
        side = -side
    t_lo, t_hi = bounds([objs["rotortail"]])
    tail_hub = (t_lo + t_hi) / 2
    main = join([o for k, o in objs.items() if k in rotor_keys("main", objs)], "S64_Main_Rotor")
    tail_hub_obj = objs["rotortail"]
    tail_hub_obj.name = tail_hub_obj.data.name = "S64_Tail_Rotor_Hub"
    tail_blades = join([objs[k] for k in ("blade", "blade.001", "blade.002", "blade.003")], "S64_Tail_Rotor_Blades")
    hidden = {0.0: {"VISIBLE": True}, 0.49: {"VISIBLE": True}, 0.5: {"VISIBLE": False}, 1.0: {"VISIBLE": False}}
    report = {}
    # 447 (DCS draws the procedural rotor): the whole main rotor hides (the hub EDM replaces it); of the
    # tail rotor only the blades hide (the tail_rotor table draws blades only) and the hub keeps turning.
    for name, part, pivot, axis, turns, sign in (
            ("Main_Rotor", main, hub, up, 1, 1.0),         # counter-clockwise from above
            ("Tail_Rotor", tail_hub_obj, tail_hub, side, TAIL_TURNS, -1.0)):  # clockwise from the left, top blade aft
        spin = control(collection, f"S64_{name}_Spin", pivot)
        attach(part, spin)
        pending.append((spin, ARG_ROTOR, name, spin_samples(axis, turns, sign)))
        if name == "Main_Rotor":
            show = control(collection, f"S64_{name}_Show", pivot)
            attach(spin, show)
        else:
            show = control(collection, f"S64_{name}_Blades_Show", pivot, parent=spin)
            attach(tail_blades, show)
        pending.append((show, ARG_ROTOR_HIDE, f"{name}_Show", hidden))
        report[name] = {"hub": tuple(round(c, 3) for c in pivot), "axis": tuple(round(c, 3) for c in axis)}
    return pending, report


def rig_gear(collection, objs, side):
    wheel_k, cyl_k, piston_k, up_k, lo_k = GEAR[side]
    stroke = NOSE_STROKE if side == "F" else MAIN_STROKE
    wheel = objs[wheel_k]
    wheel.name = wheel.data.name = f"S64_Wheel_{side}"
    piston = objs[piston_k]
    piston.name = piston.data.name = f"S64_Gear_{side}_Piston"
    cyl = objs[cyl_k]
    cyl.name = cyl.data.name = f"S64_Gear_{side}_Cylinder"
    links = {"Upper": objs[up_k], "Lower": objs[lo_k]}
    # Strut axis: main axis of the cylinder, pointing up.
    c_pts = verts([cyl])
    _, _, vt = np.linalg.svd(c_pts - c_pts.mean(0))
    axis = Vector(vt[0]).normalized()
    if axis.z < 0:
        axis = -axis
    if side == "F":
        axis = Vector((0, 0, 1))  # the nose cylinder is a short collar; its long axis is sideways
    centre_line = Vector(c_pts.mean(0))
    # Wheel: centre and axle (thinnest direction).
    w_pts = verts([wheel])
    w_centre = Vector(w_pts.mean(0))
    _, vecs = np.linalg.eigh(np.cov((w_pts - w_pts.mean(0)).T))
    axle = Vector(vecs[:, 0])
    if axle.y < 0:
        axle = -axle
    radius = float(np.max(np.linalg.norm((w_pts - w_pts.mean(0)) - np.outer((w_pts - w_pts.mean(0)) @ np.array(axle), axle), axis=1)))

    def radial(p):
        d = p - centre_line
        d -= axis * d.dot(axis)
        return d.length

    ends = {}
    for name, link in links.items():
        link.name = link.data.name = f"S64_Gear_{side}_Link_{name}"
        a, b = long_axis_ends(link)
        ends[name] = (a, b) if radial(a) < radial(b) else (b, a)  # (pin at the strut, knee end)
    upper_pin, lower_pin = ends["Upper"][0], ends["Lower"][0]
    knee = (ends["Upper"][1] + ends["Lower"][1]) / 2

    comp = control(collection, f"S64_Gear_{side}_Compress", w_centre)
    attach(piston, comp)
    spin = control(collection, f"S64_Wheel_{side}_Spin", w_centre, parent=comp)
    attach(wheel, spin)
    up_ctl = control(collection, f"S64_Gear_{side}_Link_Upper_Ctl", upper_pin)
    lo_ctl = control(collection, f"S64_Gear_{side}_Link_Lower_Ctl", lower_pin)
    attach(links["Upper"], up_ctl)
    attach(links["Lower"], lo_ctl)

    pending = [(comp, COMPRESS_ARG[side], f"Gear_{side}_Compress",
                {v: {"location": w_centre + axis * stroke * v} for v in (0.0, 1.0)}),
               (spin, SPIN_ARG[side], f"Wheel_{side}_Spin", spin_samples(axle, 1))]
    # Torque links: lengths in the side (x-z) plane, where circle_meet solves them.
    ra = math.hypot(knee.x - upper_pin.x, knee.z - upper_pin.z)
    rb = math.hypot(knee.x - lower_pin.x, knee.z - lower_pin.z)
    up_s, lo_s = {}, {}
    for v in (0.0, 0.25, 0.5, 0.75, 1.0):
        pin = lower_pin + axis * stroke * v
        new_knee = circle_meet(upper_pin, ra, pin, rb, knee)
        up_s[v] = {"rotation_quaternion": swing(knee - upper_pin, new_knee - upper_pin)}
        lo_s[v] = {"rotation_quaternion": swing(knee - lower_pin, new_knee - pin), "location": pin.copy()}
    pending.append((up_ctl, COMPRESS_ARG[side], f"Gear_{side}_Link_Upper", up_s))
    pending.append((lo_ctl, COMPRESS_ARG[side], f"Gear_{side}_Link_Lower", lo_s))
    if side == "F":
        # Nose wheel steering (arg 2): piston, fork, wheel and torque links turn about the strut axis. The
        # parent inverse keeps the children's world-space location keys valid under the turning parent.
        steer = control(collection, "S64_Gear_F_Steer", centre_line)
        bpy.context.view_layer.update()
        for child in (comp, up_ctl, lo_ctl):
            child.parent = steer
            child.matrix_parent_inverse = steer.matrix_world.inverted()
        turn = math.radians(NOSE_STEER_DEG)
        pending.append((steer, ARG_NOSE_STEER, "Gear_F_Steer",
                        {-1.0: {"rotation_quaternion": Quaternion(axis, -turn)},   # clockwise from above
                         0.0: {"rotation_quaternion": Quaternion()},
                         1.0: {"rotation_quaternion": Quaternion(axis, turn)}}))

    bottom = w_centre - Vector((0, 0, radius))
    line = (bottom + Vector((0, 0, radius + WHEEL_LINE_UP)), bottom)
    report = {"wheel_centre": tuple(round(c, 3) for c in w_centre), "radius": round(radius, 3),
              "strut_axis": tuple(round(c, 3) for c in axis), "stroke": stroke,
              "knee_travel_m": round((circle_meet(upper_pin, ra, lower_pin + axis * stroke, rb, knee) - knee).length, 3)}
    return pending, line, report


def swing(a, b):
    """Rotation in the x-z plane (about Y) taking direction a to direction b."""
    ang = math.atan2(a.z, a.x) - math.atan2(b.z, b.x)
    ang = (ang + math.pi) % (2 * math.pi) - math.pi
    return Quaternion((0, 1, 0), ang)


def rig_hook_frame(collection, objs):
    """Arg 1000: the anti-rotation frame (cable-guard struts and ring) is optional rigging, hidden at 0."""
    frame = join([objs[k] for k in HOOK_FRAME], "S64_Hook_Frame")
    lo, hi = bounds([frame])
    show = control(collection, "S64_Hook_Frame_Show", Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, hi.z)))
    attach(frame, show)
    samples = {0.0: {"VISIBLE": False}, 0.49: {"VISIBLE": False}, 0.5: {"VISIBLE": True}, 1.0: {"VISIBLE": True}}
    return [(show, ARG_HOOK_FRAME, "Hook_Frame_Show", samples)], {"faces": len(frame.data.polygons)}


def light_material(rgb):
    """Fake Omni material with a round glow image (RGB fading to black), written to Textures/ as S64_light_<rgb>."""
    name = "S64_light_" + "".join(f"{round(c * 255):02x}" for c in rgb)
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    image = bpy.data.images.new(name, width=64, height=64, alpha=True)
    pixels = []
    for row in range(64):
        for col in range(64):
            r2 = ((col + .5) / 32 - 1) ** 2 + ((row + .5) / 32 - 1) ** 2
            glow = math.exp(-r2 / .12) * max(0.0, 1.0 - r2) ** 2
            pixels.extend((rgb[0] * glow, rgb[1] * glow, rgb[2] * glow, 1.0))
    image.pixels[:] = pixels
    image.filepath_raw = str(TEXTURES / f"{name}.png")
    image.file_format = "PNG"
    image.save()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(mat, "EDM_Fake_Omni_Material")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    mat.node_tree.links.new(tex.outputs["Color"], shader.inputs["Emissive"])
    shader.inputs["Luminance"].default_value = LIGHT_LUMINANCE
    shader.inputs["MinSizePixels"].default_value = LIGHT_MIN_PIXELS
    shader.inputs["MaxDistance"].default_value = 3000.0
    shader.inputs["ShiftToCamera"].default_value = -0.05
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(shader.outputs["Surface"], output.inputs["Surface"])
    return mat


def linear_action(action):
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for kp in curve.keyframe_points:
                        kp.interpolation = "LINEAR"


def fake_light(collection, name, argument, position, rgb):
    """One FAKE_LIGHT sprite whose brightness follows the argument (0 off .. 1 on)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(position)], [], [])
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    obj.EDMProps.SPECIAL_TYPE = "FAKE_LIGHT"
    obj.data.materials.append(light_material(rgb))
    obj.EDMProps.SIZE = LIGHT_SIZE
    for frame, value in ((0, 0.0), (100, 0.0), (200, 1.0)):
        obj.EDMProps.ANIMATED_BRIGHTNESS = value
        obj.keyframe_insert(data_path="EDMProps.ANIMATED_BRIGHTNESS", frame=frame)
    obj.animation_data.action.name = f"{argument}_{name}"
    linear_action(obj.animation_data.action)
    return obj


def spot_lamp(collection, name, argument, position, direction, energy, distance, angle, blend):
    """Spot lamp at position along direction (world); its power follows the argument (0 off .. 1 energy)."""
    data = bpy.data.lights.new(name, "SPOT")
    data.color = WHITE
    data.use_custom_distance, data.cutoff_distance = True, distance
    data.spot_size, data.spot_blend = math.radians(angle), blend
    obj = bpy.data.objects.new(name, data)
    collection.objects.link(obj)
    obj.matrix_world = Matrix.Translation(position) @ direction.to_track_quat("-Z", "Y").to_matrix().to_4x4()
    obj.EDMProps.LIGHT_POWER_ARG = argument
    for frame, value in ((0, 0.0), (100, 0.0), (200, energy)):
        data.energy = value
        data.keyframe_insert("energy", frame=frame)
    linear_action(data.animation_data.action)
    return obj


def rig_lights(collection, objs):
    """Exterior lights (LIGHTS): fake-light sprites at the lenses. Steerable lamps (LAMPS): the lamp parts, a
    sprite and a Spot lamp under controls that tilt them down (landing light, searchlight) and turn them
    (searchlight)."""
    pending, report = [], {}
    for name, (argument, part, offset, rgb) in LIGHTS.items():
        lo, hi = bounds([objs[part]])
        pos = (lo + hi) / 2 + Vector(offset)
        fake_light(collection, f"S64_Light_{name}", argument, pos, rgb)
        report[name] = (argument, tuple(round(c, 2) for c in pos))
    for name, (argument, parts, energy, distance, angle, blend, heading, below, tilt_deg) in LAMPS.items():
        # The Spot lamp and sprite are built pointing forward and `below` deg down; a fixed mount control turns
        # them to the rest heading, and tilting turns about the mount's +Y, which lowers the beam.
        lo, hi = bounds([objs[k] for k in parts])
        pivot = (lo + hi) / 2
        forward = Vector((math.cos(math.radians(below)), 0, -math.sin(math.radians(below))))
        lens = pivot + forward * 0.08
        if name == "Search":
            lens.z = lo.z - 0.03   # below the hanging housing
            turn = control(collection, f"S64_Lamp_{name}_Turn", pivot)
            pending.append((turn, ARG_SEARCH_TURN, f"Lamp_{name}_Turn",
                            {v: {"rotation_quaternion": Quaternion((0, 0, 1), math.pi * v)}
                             for v in (-1.0, -0.5, 0.0, 0.5, 1.0)}))      # +: to the left (counterclockwise)
            mount = control(collection, f"S64_Lamp_{name}_Mount", pivot, parent=turn)
            tilt_arg = ARG_SEARCH_TILT
        else:
            mount = control(collection, f"S64_Lamp_{name}_Mount", pivot)
            tilt_arg = ARG_LANDING_TILT
        pitch = control(collection, f"S64_Lamp_{name}_Tilt", pivot, parent=mount)
        pending.append((pitch, tilt_arg, f"Lamp_{name}_Tilt",
                        {0.0: {"rotation_quaternion": Quaternion()},
                         1.0: {"rotation_quaternion": Quaternion((0, 1, 0), math.radians(tilt_deg))}}))
        attach(fake_light(collection, f"S64_Light_{name}", argument, lens, WHITE), pitch)
        attach(spot_lamp(collection, f"S64_Spot_{name}", argument, lens, forward, energy, distance, angle, blend), pitch)
        mount.rotation_quaternion = Quaternion((0, 0, 1), math.radians(heading))
        bpy.context.view_layer.update()
        for k in parts:   # the housing keeps its place; it turns and tilts with the lamp
            attach(objs[k], pitch)
        report[name] = (argument, tuple(round(c, 2) for c in pivot))
    return pending, report


def rig_cockpit_hide(collection, cab, door_controls):
    """Arg 114 (DCS: 1 in the cockpit view, 0.5 in the cockpit mirrors, 0 outside): hide the exterior cab
    and doors, which the cockpit EDM replaces, only in the cockpit view (switch above 0.5, below 1)."""
    hide = control(collection, "S64_Cockpit_Hide", Vector())
    attach(cab, hide)
    for ctl in door_controls:
        attach(ctl, hide)
    samples = {-1.0: {"VISIBLE": True}, 0.0: {"VISIBLE": True}, 0.95: {"VISIBLE": False}, 1.0: {"VISIBLE": False}}
    return [(hide, ARG_COCKPIT_HIDE, "Cockpit_Hide", samples)], {"cab_faces": len(cab.data.polygons)}


def rig_doors(collection, objs, solids):
    """solids: the static meshes the doors must clear (airframe and exterior cab)."""
    pending, report, made = [], {}, []
    air = world_bvh(solids)
    centres = [o.matrix_world @ p.center for o in solids for p in o.data.polygons]  # world_bvh face order
    for side, s in (("L", 1.0), ("R", -1.0)):
        panel = verts([objs[DOORS[side][0]]])   # the door panel alone: the window bubble bulges further out
        door = join([objs[k] for k in DOORS[side]], f"S64_Door_{side}")
        pts = verts([door])
        # Hinge along the front edge of the door panel, a straight line from its bottom tip (the foremost panel
        # point in the lowest DOOR_EDGE_BOTTOM) to its top front corner (the foremost in the top 0.1 m). The edge
        # leans aft and, with the cab's tumblehome, inward; the line follows it in x and y, so the open door's
        # edge stays against the pillar, parallel to it.
        z_lo, z_hi = float(panel[:, 2].min()), float(panel[:, 2].max())
        ends = [Vector(band[np.argmax(band[:, 0])])
                for band in (panel[panel[:, 2] < z_lo + DOOR_EDGE_BOTTOM], panel[panel[:, 2] > z_hi - 0.1])]
        pivot = ends[0]
        axis = (ends[1] - ends[0]).normalized()
        rear = Vector(pts[np.argmin(pts[:, 0])])
        sign = 1.0 if s * (Quaternion(axis, 0.3) @ (rear - pivot)).y > s * (rear - pivot).y else -1.0
        # Largest opening (5 deg steps) at which the door cuts no airframe face more than 0.15 m from the
        # hinge axis (at the hinge the door edge touches its frame in every pose).
        # Faces at and above the door's top edge (the gutter lip, from 5 cm below it) are left out: with the inward-leaning hinge the
        # door's rear rises a little while it opens and would graze the lip only in the first degrees.
        far = {i for i, c in enumerate(centres)
               if ((c - pivot) - axis * (c - pivot).dot(axis)).length > 0.15 and c.z < z_hi - 0.05}
        angle, hits = 0, []
        for deg in range(5, int(DOOR_OPEN_DEG) + 1, 5):
            m = Matrix.Translation(pivot) @ Quaternion(axis, sign * math.radians(deg)).to_matrix().to_4x4() \
                @ Matrix.Translation(-pivot)
            hits = [b for _, b in world_bvh([door], m).overlap(air) if b in far]
            if hits and deg >= 15:  # below that the slanted lower edge only slides along its seam
                break
            angle = deg
        ctl = control(collection, f"S64_Door_{side}_Ctl", pivot)
        attach(door, ctl)
        made.append((door, ctl))
        opened = sign * math.radians(angle)
        samples = {}
        for i in range(4):
            samples[DOOR_OPEN_ARG * i / 3] = {"rotation_quaternion": Quaternion(axis, opened * i / 3)}
        samples[1.0] = {"rotation_quaternion": Quaternion(axis, opened)}
        pending.append((ctl, DOOR_ARG[side], f"Door_{side}", samples))
        report[side] = {"hinge": tuple(round(c, 3) for c in pivot), "axis": tuple(round(c, 3) for c in axis),
                        "open_deg": angle,
                        "first_hits": [tuple(round(c, 2) for c in centres[b]) for b in sorted(set(hits))[:4]],
                        "stopped_by_faces": len(hits)}
    return pending, report, made


# ----------------------------------------------------------------------------------------- helpers
def line_object(collection, name, points, edges):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(p) for p in points], edges, [])
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.EDMProps.SPECIAL_TYPE = "COLLISION_LINE"
    return obj


def slab(points, x0, x1, ymax=math.inf):
    p = points[(points[:, 0] >= x0) & (points[:, 0] <= x1) & (np.abs(points[:, 1]) <= ymax)]
    return Vector((x0, p[:, 1].min(), p[:, 2].min())), Vector((x1, p[:, 1].max(), p[:, 2].max()))


def build_helpers(helpers, objs, lines):
    for name, (top, bottom) in lines.items():
        edm_snippets.scaffold_collision_line(helpers, name, tuple(top), tuple(bottom))

    fus = verts([objs["fuselage"]])
    cab_lo, cab_hi = bounds([objs["tour"], objs["vitres"]])
    boom_x = -6.0                                 # TAIL aft of this, MAIN forward of it up to the cab
    main_lo, main_hi = slab(fus, boom_x, cab_lo.x, ymax=1.2)
    main_hi.z = max(main_hi.z, bounds([objs["rebords"]])[1].z)
    tail_lo, tail_hi = slab(np.concatenate([fus, verts([objs["aileron"], objs["supportaileron"]])]),
                            fus[:, 0].min(), boom_x)
    beam = fus[np.abs(fus[:, 1]) > 1.2]           # main-gear support beams
    shells = {"COCKPIT": (cab_lo, cab_hi), "MAIN": (main_lo, main_hi), "TAIL": (tail_lo, tail_hi)}
    for name, s in (("GEAR_L", 1), ("GEAR_R", -1)):
        b = beam[s * beam[:, 1] > 0]
        lo, hi = Vector(b.min(0)), Vector(b.max(0))
        lo.z -= 0.05
        if s > 0:
            lo.y = 1.2
        else:
            hi.y = -1.2
        shells[name] = (lo, hi)
    rotor = bpy.data.objects["S64_Main_Rotor"]
    rot_lo, rot_hi = bounds([rotor])
    hub = bpy.data.objects["S64_Main_Rotor_Spin"].matrix_world.translation
    r = max(math.hypot(p[0] - hub.x, p[1] - hub.y) for p in verts([rotor]))  # the whole disc
    shells["ROTOR"] = (Vector((hub.x - r, hub.y - r, rot_lo.z)), Vector((hub.x + r, hub.y + r, rot_hi.z)))
    tr_lo, tr_hi = bounds([bpy.data.objects["S64_Tail_Rotor_Hub"], bpy.data.objects["S64_Tail_Rotor_Blades"]])
    shells["TAIL_ROTOR"] = (tr_lo - Vector((0.05, 0.1, 0.05)), tr_hi + Vector((0.05, 0.1, 0.05)))
    for name, (lo, hi) in shells.items():
        edm_snippets.scaffold_collision_box(helpers, name, tuple(lo), tuple(hi))

    # Body contact lines, one damage cell per corner (cells more than 1 m apart; dcs-suspension).
    zb, zt = cab_lo.z + 0.03, cab_hi.z
    xf, xr, xm = cab_hi.x - 0.35, cab_lo.x + 0.1, (cab_lo.x + cab_hi.x) / 2
    yc = cab_hi.y - 0.05
    body = {}
    for s, tag in ((1, "LEFT"), (-1, "RIGHT")):
        for name, x in ((f"NOSE_{tag}_SIDE", xf), (f"CABIN_{tag}_SIDE", xr)):
            c = Vector((x, s * yc, zb))
            body[name] = ([c, Vector((xm, s * yc, zb)), Vector((x, 0, zb)), Vector((x, s * yc, zt))],
                          [(0, 1), (0, 2), (0, 3)])
        lo, hi = shells[f"GEAR_{'L' if s > 0 else 'R'}"]
        tip_y = hi.y if s > 0 else lo.y
        xc = (lo.x + hi.x) / 2
        body[f"FUSELAGE_{tag}_SIDE"] = ([Vector((xc, tip_y, lo.z)), Vector((xc, s * 1.2, lo.z))], [(0, 1)])
    tail_end = fus[fus[:, 0] < fus[:, 0].min() + 1.0]
    tz = float(tail_end[:, 2].min())
    tx = float(fus[:, 0].min()) + 0.3
    fwd = fus[(fus[:, 0] > tx + 2.5) & (fus[:, 0] < tx + 3.5)]
    body["TAIL_BOTTOM"] = ([Vector((tx, 0, tz)), Vector((tx + 3.0, 0, float(fwd[:, 2].min())))], [(0, 1)])
    body["TAIL_TOP"] = ([Vector((tail_lo.x + 0.2, 0, tail_hi.z)), Vector((tail_lo.x + 1.2, 0, tail_hi.z))], [(0, 1)])
    hub_top = rot_hi.z
    hx, hy = (rot_lo.x + rot_hi.x) / 2, (rot_lo.y + rot_hi.y) / 2
    body["FUSELAGE_TOP"] = ([Vector((hx, hy + 0.7, hub_top)), Vector((hx, hy - 0.7, hub_top))], [(0, 1)])
    for name, (pts, edges) in body.items():
        line_object(helpers, name, pts, edges)

    # Hook point: the hoist outlet, the centre of the winch head's lowest 2 cm. The cable hangs from there,
    # through the ring of the anti-rotation frame when that is fitted (Erickson's rig hangs the same way).
    head = [v.co for v in objs["winchhead"].data.vertices]
    bottom = min(c.z for c in head)
    low = [c for c in head if c.z < bottom + 0.02]
    hook = bpy.data.objects.new("CARGO_HOOK", None)
    helpers.objects.link(hook)
    hook.empty_display_type = "ARROWS"
    hook.empty_display_size = 0.3
    hook.location = ((min(c.x for c in low) + max(c.x for c in low)) / 2,
                     (min(c.y for c in low) + max(c.y for c in low)) / 2, bottom)
    hook.EDMProps.SPECIAL_TYPE = "CONNECTOR"
    return {"shells": {k: (tuple(round(c, 2) for c in v[0]), tuple(round(c, 2) for c in v[1])) for k, v in shells.items()},
            "body_lines": sorted(body), "cargo_hook": tuple(round(c, 3) for c in hook.location)}


# ----------------------------------------------------------------------------------------- panel cards
def plan_panel_cards(objs, static_keys):
    """Flat cab panels: [(base key, [small part keys], centre, right, up, normal, width, height, front)]."""
    box_lo, box_hi = (Vector(c) for c in COCKPIT_BOX)

    def first_material(o):
        return o.material_slots[0].material if o.material_slots else None

    cab = {}
    for k in static_keys:
        lo, hi = bounds([objs[k]])
        if all(box_lo[i] <= lo[i] and hi[i] <= box_hi[i] for i in range(3)):
            cab[k] = (lo, hi)
    small = [k for k, (lo, hi) in cab.items()
             if (hi - lo).length < SMALL_PART_DIAG and not k.startswith(KEEP_SMALL)]
    plans, taken = [], set()
    for k, (lo, hi) in cab.items():
        if not k.startswith(CARD_BASES) or (hi - lo).length < SMALL_PART_DIAG:
            continue
        p = verts([objs[k]])
        c = p.mean(0)
        _, _, vt = np.linalg.svd(p - c, full_matrices=False)
        t = (p - c) @ vt.T
        ext = t.max(0) - t.min(0)
        if ext[2] / ext[0] > CARD_MAX_THICKNESS:
            continue
        n = Vector(vt[2]).normalized()
        mat = first_material(objs[k])
        members = []
        for s in small:
            if s in taken or first_material(objs[s]) != mat:
                continue
            s_lo, s_hi = bounds([objs[s]])
            if all(lo[i] - 0.03 <= s_lo[i] and s_hi[i] <= hi[i] + 0.03 for i in range(3)):
                members.append(s)
        if not members:
            continue
        # Front: the side the parts stand out on.
        sp = verts([objs[s] for s in members]).mean(0)
        if Vector(sp - c).dot(n) < 0:
            n = -n
        # Card axes: "up" = world up (or forward for flat-lying panels) projected into the plane.
        ref = Vector((0, 0, 1)) if abs(n.z) < 0.8 else Vector((1, 0, 0))
        up = (ref - n * ref.dot(n)).normalized()
        right = up.cross(n)
        q = p - c
        u, v, w = q @ np.array(right), q @ np.array(up), q @ np.array(n)
        centre = Vector(c) + right * float((u.max() + u.min()) / 2) + up * float((v.max() + v.min()) / 2)
        plans.append((k, members, centre, right, up, n, float(u.max() - u.min()), float(v.max() - v.min()),
                      float(w.max())))
        taken.update(members)
    return plans


def build_panel_cards(collection, objs, plans):
    """Render every planned panel (plate + its small parts) straight on, flat-lit, pack the renders
    into S64_Panel_Cards.png and return one quad per panel on the plate's front face."""
    scene = bpy.context.scene
    saved = {o.name: o.hide_render for o in scene.objects}
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light = "FLAT"
    shading.color_type = "TEXTURE"
    shading.show_shadows = shading.show_cavity = shading.show_object_outline = False
    shading.show_specular_highlight = False
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("S64_Card_World")
    world.color = (0.02, 0.02, 0.02)
    scene.world = world
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.resolution_percentage = 100
    cam = bpy.data.objects.new("S64_Card_Camera", bpy.data.cameras.new("S64_Card_Camera"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    tmp = WORK / "panel_cards"  # renders; removed after packing
    tmp.mkdir(parents=True, exist_ok=True)

    def sizes(ppm):
        out = []
        for k, members, centre, right, up, n, w, h, front in plans:
            rx = max(8, min(CARD_MAX_PX, round(w * ppm)))
            ry = max(8, min(CARD_MAX_PX, round(h * ppm)))
            scale = max(w / rx, h / ry)           # metres per pixel, same both ways
            out.append((max(8, round(w / scale)), max(8, round(h / scale)), scale))
        return out

    def pack(dims, width):
        """Shelf packing, tallest first; returns positions in plan order and the used height."""
        order = sorted(range(len(dims)), key=lambda i: -dims[i][1])
        pos, x, y, shelf = [None] * len(dims), 1, 1, 0
        for i in order:
            rx, ry = dims[i][:2]
            if x + rx + 1 > width:
                x, y, shelf = 1, y + shelf + 2, 0
            pos[i] = (x, y)
            x += rx + 2
            shelf = max(shelf, ry)
        return pos, y + shelf + 1

    # Fixed density; the atlas is the smallest power-of-two size (by area, then squarer) that holds it.
    ppm = CARD_PX_PER_M
    dims = sizes(ppm)
    best = None
    for width in (128, 256, 512, 1024, 2048):
        pos, used = pack(dims, width)
        height = 1 << max(7, math.ceil(math.log2(used)))
        if height > 2048 or any(d[0] + 2 > width for d in dims):
            continue
        rank = (width * height, abs(width - height))
        if best is None or rank < best[0]:
            best = (rank, width, height, pos)
    if best is None:
        raise RuntimeError("Panel cards do not fit a 2048 x 2048 atlas; lower CARD_PX_PER_M")
    _, atlas_w, height, placed = best
    renders = []
    for i, ((k, members, centre, right, up, n, w, h, front), (rx, ry, scale)) in enumerate(zip(plans, dims)):
        show = {objs[k].name} | {objs[s].name for s in members}
        for o in scene.objects:
            o.hide_render = o.name not in show
        scene.render.resolution_x, scene.render.resolution_y = rx, ry
        cam.data.ortho_scale = max(rx, ry) * scale
        cam.data.clip_start, cam.data.clip_end = 0.01, 2.0
        rot = Matrix((right, up, n)).transposed().to_4x4()   # camera X = right, Y = up, looks along -n
        cam.matrix_world = Matrix.Translation(centre + n * 1.0) @ rot
        path = tmp / f"card_{i:02d}.png"
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        renders.append((path, rx, ry, rx * scale, ry * scale))
    bpy.data.objects.remove(cam)
    for name, hidden in saved.items():
        scene.objects[name].hide_render = hidden

    # Atlas (Blender pixel rows run bottom-up, as UVs do).
    atlas = np.zeros((height, atlas_w, 4), dtype=np.float32)
    atlas[..., 3] = 1.0
    for (path, rx, ry, w, h), (x0, y0) in zip(renders, placed):
        img = bpy.data.images.load(str(path))
        px = np.empty(rx * ry * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        atlas[y0:y0 + ry, x0:x0 + rx] = px.reshape(ry, rx, 4)
        bpy.data.images.remove(img)
    target = TEXTURES / "S64_Panel_Cards.png"
    image = bpy.data.images.new(target.name, atlas_w, height, alpha=False)
    image.pixels.foreach_set(atlas.ravel())
    image.filepath_raw = str(target)
    image.file_format = "PNG"
    image.save()
    shutil.rmtree(tmp)

    material, shader = new_edm_material("S64_Panel_Cards", "EDM_Default_Material")
    links = material.node_tree.links
    links.new(image_node(material, image, -500, 200).outputs["Color"], shader.inputs["Base Color"])
    rm = bpy.data.images.get("S64_RoughMet_Paint.png")
    links.new(image_node(material, rm, -500, -150).outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
    vs, faces, uvs = [], [], []
    for (k, members, centre, right, up, n, w0, h0, front), (path, rx, ry, w, h), (x0, y0) in zip(plans, renders, placed):
        base = centre + n * (front + 0.001)
        corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        i0 = len(vs)
        for su, sv in corners:
            vs.append(base + right * (su * w / 2) + up * (sv * h / 2))
            uvs.append(((x0 + (su + 1) / 2 * rx) / atlas_w, (y0 + (sv + 1) / 2 * ry) / height))
        faces.append((i0, i0 + 1, i0 + 2, i0 + 3))
    mesh = bpy.data.meshes.new("S64_Panel_Cards")
    mesh.from_pydata([tuple(v) for v in vs], [], faces)
    uv = mesh.uv_layers.new(name="UVMap").data
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            uv[li].uv = uvs[mesh.loops[li].vertex_index]
    mesh.materials.append(material)
    cards = bpy.data.objects.new("S64_Panel_Cards", mesh)
    collection.objects.link(cards)
    return cards, {"panels": len(plans), "atlas": f"{atlas_w}x{height}", "px_per_m": round(ppm),
                   "faces_replaced": sum(len(objs[k].data.polygons) + sum(len(objs[s].data.polygons) for s in m)
                                         for k, m, *_ in plans)}


# ----------------------------------------------------------------------------------------- low poly
def lowpoly_target(key):
    base = key.split(".")[0]
    for prefix in sorted(LOWPOLY_TARGET, key=len, reverse=True):   # "Lpedal" before "Lpedal"Rod etc.
        if base.startswith(prefix) and not base.startswith(("LpedalRod", "RpedalRod")):
            return LOWPOLY_TARGET[prefix]
    return None


def apply_decimate(obj, **settings):
    """Apply one Decimate modifier to obj's mesh."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    mod = obj.modifiers.new("Decimate", "DECIMATE")
    for name, value in settings.items():
        setattr(mod, name, value)
    depsgraph.update()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
    obj.modifiers.clear()
    old = obj.data
    obj.data = mesh
    bpy.data.meshes.remove(old)


def wire_faces(obj):
    """Faces of the islands thinner than WIRE_MAX_M (wire tubes)."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.faces.ensure_lookup_table()
    seen, wires = set(), []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, faces = [f], []
        seen.add(f.index)
        while stack:
            g = stack.pop()
            faces.append(g.index)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        co = np.array([tuple(v.co) for i in faces for v in bm.faces[i].verts])
        ext = np.sort(co.max(0) - co.min(0))
        # Grille rings and spokes are thin, wide bands of many faces (the hub cap is thin but small).
        if ext[0] < WIRE_MAX_M and ext[2] > 0.05 and len(faces) >= 200:
            wires.extend(faces)
    bm.free()
    return wires


def decimate_parts(objs, keys):
    """Low-poly versions of the heavy cab parts, in place (exterior only); returns faces before/after."""
    before = after = 0
    for k in keys:
        target = lowpoly_target(k)
        obj = objs[k]
        faces = len(obj.data.polygons)
        if target is None or faces <= target * 1.5:
            continue
        with bpy.context.temp_override(object=obj, active_object=obj, selected_objects=[obj],
                                       selected_editable_objects=[obj]):
            if obj.data.has_custom_normals:
                bpy.ops.mesh.customdata_custom_splitnormals_clear()
        iterations = LOWPOLY_WIRE_UNSUBDIV.get(k.split(".")[0])
        wires = wire_faces(obj) if iterations else []
        if wires:
            # Wires: un-subdivide; the rest: collapse to what is left of the target.
            parts = split_faces(obj, wires)
            apply_decimate(parts, decimate_type="UNSUBDIV", iterations=iterations)
            rest = len(obj.data.polygons)
            if rest > target:
                apply_decimate(obj, decimate_type="COLLAPSE", ratio=max(0.2, target / rest))
            join([obj, parts], obj.name)
        else:
            apply_decimate(obj, decimate_type="COLLAPSE", ratio=target / faces)
        mesh = obj.data
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(LOWPOLY_SHARP_DEG))
        before += faces
        after += len(mesh.polygons)
    return {"faces_before": before, "faces_after": after}


def split_faces(obj, faces):
    """Move the given faces of obj into a new object (same materials and collections)."""
    import bmesh
    keep = set(faces)
    meshes = []
    for take in (True, False):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.index in keep) != take], context="FACES")
        me = bpy.data.meshes.new(obj.name + ("_wires" if take else ""))
        bm.to_mesh(me)
        bm.free()
        for m in obj.data.materials:
            me.materials.append(m)
        meshes.append(me)
    old = obj.data
    obj.data = meshes[1]
    bpy.data.meshes.remove(old)
    new = bpy.data.objects.new(obj.name + "_wires", meshes[0])
    for c in obj.users_collection:
        c.objects.link(new)
    return new


# ----------------------------------------------------------------------------------------- cockpit
def copy_faces_inside(objects, lo, hi, collection):
    """Copies of the faces whose centre lies inside the box [lo, hi] (world = mesh coordinates)."""
    import bmesh
    copies = []
    for obj in objects:
        keep = {p.index for p in obj.data.polygons if all(lo[k] <= p.center[k] <= hi[k] for k in range(3))}
        if not keep:
            continue
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
        mesh = bpy.data.meshes.new(obj.name + "_cockpit")
        bm.to_mesh(mesh)
        bm.free()
        for m in obj.data.materials:
            mesh.materials.append(m)
        copy = bpy.data.objects.new(mesh.name, mesh)
        collection.objects.link(copy)
        copies.append(copy)
    return copies


def cockpit_glass(material, cache, flat_normal):
    """Cockpit-model variant of a glass material: type Cockpit with a (flat) normal map, which DCS needs
    to draw rain on the windows (dcs-edm: Cockpit model, windows)."""
    if material is None or not material.name.startswith("S64_Glass_"):
        return material
    if material.name not in cache:
        new = material.copy()
        new.name = material.name.replace("S64_Glass_", "S64_Cockpit_Glass_")
        node = next(n for n in new.node_tree.nodes if n.bl_idname == "EdmGlassShaderNodeType")
        node.glass_type = "GLASS_COCKPIT"
        nrm = image_node(new, flat_normal, -500, -150)
        new.node_tree.links.new(nrm.outputs["Color"], node.inputs["Normal/Scratches (Non-Color)"])
        cache[material.name] = new
    return cache[material.name]


def cockpit_shell(cockpit, static_objects):
    """Every static face inside the cab, as one object (call before the static parts are joined)."""
    lo, hi = (Vector(c) for c in COCKPIT_BOX)
    return join(copy_faces_inside(static_objects, lo, hi, cockpit), "S64_Cockpit")


def build_cockpit(cockpit, shell, doors, anim_tops):
    """Cockpit EDM content: the cab shell plus copies of the animated cab doors, moved so the model
    origin is the pilot's eye (ModelViewer's cockpit view starts at the origin). anim_tops: the top controls of
    the animated cockpit parts (s64_cockpit.py), in world coordinates like the shell."""
    flat = generated_image("S64_Normal_Flat", (128, 128, 255, 255), "Non-Color")
    cache = {}
    root = bpy.data.objects.new("S64_Cockpit_Origin", None)   # shifts everything by -PILOT_EYE
    cockpit.objects.link(root)
    root.location = -PILOT_EYE
    tops = [shell] + list(anim_tops)
    for door, ctl in doors:
        ctl2 = ctl.copy()               # shares the door Action (same argument in the cockpit EDM)
        ctl2.name = ctl.name.replace("S64_", "S64_Cockpit_")
        door2 = door.copy()
        door2.data = door.data.copy()
        door2.name = door2.data.name = door.name.replace("S64_", "S64_Cockpit_")
        cockpit.objects.link(ctl2)
        cockpit.objects.link(door2)
        door2.parent = ctl2             # keeps the copied parent inverse
        tops.append(ctl2)
    for obj in tops:
        obj.parent = root
        obj.matrix_parent_inverse = Matrix.Identity(4)
    for obj in cockpit.objects:
        if obj.type == "MESH":
            for slot in obj.material_slots:
                slot.material = cockpit_glass(slot.material, cache, flat)
    bpy.context.view_layer.update()
    meshes = [o for o in cockpit.objects if o.type == "MESH"]
    plan = edm_snippets.plan_swept_bounds(meshes, [0, 50, 100, 150, 190, 200], padding=0.05)
    edm_snippets.scaffold_bounds(cockpit, "S64_Cockpit_Bounds", plan)
    return {"faces": sum(len(o.data.polygons) for o in meshes), "pilot_eye": tuple(PILOT_EYE),
            "glass": sorted(cache)}


# ----------------------------------------------------------------------------------------- rotor blur assets
def build_rotor_assets():
    """Procedural rotor (descriptor rotor_animation; dcs-aircraft references/helicopter.md):
    one blade FBX along -X from the hub pivot, blade/hub bound and hub LOD FBX, and a hub EDM with
    BLADE_1..6 connectors under a node spinning on arg 40. Coordinates: hub-local, +Z = rotor axis."""
    import bmesh
    bpy.ops.wm.read_homefile(use_empty=True)
    exp = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(exp)
    objs = import_model(exp)
    tips = [bounds([objs[k]]) for k in objs if k.split(".")[0] == "blade4"]
    up = plane_normal([(lo + hi) / 2 for lo, hi in tips])
    if up.z < 0:
        up = -up
    hub_lo, hub_hi = bounds([objs["rotor"]])
    hub = (hub_lo + hub_hi) / 2
    to_hub = up.rotation_difference(Vector((0, 0, 1))).to_matrix().to_4x4() @ Matrix.Translation(-hub)
    blade_keys = ["blade1", "blade2", "blade3", "blade4", "attache", "attache2", "attache3", "attache4",
                  "bielle1", "bielle2"]          # blade 1 with its grip and pitch links: it lies on -X
    hub_keys = ["rotor", "assemble", "pistons", "axeV", "plateau"]
    # Tail rotor (descriptor tail_rotor): blades only, spinning about local +X like a propeller, blade
    # along +Z; DCS turns them sideways with the location's yaw (90 deg: axis to the left, as the hub).
    t_lo, t_hi = bounds([objs["rotortail"]])
    tail_hub = (t_lo + t_hi) / 2
    to_tail = Matrix.Rotation(-math.pi / 2, 4, "Z") @ Matrix.Translation(-tail_hub)
    tail_key = "blade.001"                       # the tail blade pointing up
    for k, o in list(objs.items()):
        if k in blade_keys or k in hub_keys:
            o.data.transform(to_hub)
        elif k == tail_key:
            o.data.transform(to_tail)
        else:
            bpy.data.objects.remove(o)
    tail_blade = objs[tail_key]
    tail_blade.name = tail_blade.data.name = "S64_tail_rotor_blade"
    tb_lo, tb_hi = bounds([tail_blade])
    if tb_lo.z < -0.1 or tb_hi.z < 1.5:
        raise RuntimeError(f"Tail blade is not along +Z: {tb_lo} {tb_hi}")
    blade = join([objs[k] for k in blade_keys], "S64_rotor_blade")
    b_lo, b_hi = bounds([blade])
    tip = Vector(((b_lo.x + b_hi.x) / 2, (b_lo.y + b_hi.y) / 2, 0))
    if b_lo.x > -5 or b_hi.x > 1.0:
        raise RuntimeError(f"Blade 1 is not along -X: {b_lo} {b_hi}")

    def blade_material(texture):
        """FBX material named after the texture; DCS also loads <texture>_flir for the thermal view
        (written here as a greyscale copy)."""
        image = bpy.data.images.load(str(TEXTURES / f"{texture}.png"), check_existing=True)
        w, h = image.size
        px = np.empty(w * h * 4, dtype=np.float32)
        image.pixels.foreach_get(px)
        px = px.reshape(-1, 4)
        px[:, :3] = (px[:, :3] @ np.array([0.299, 0.587, 0.114], dtype=np.float32))[:, None]
        flir = bpy.data.images.new(f"{texture}_flir.png", w, h, alpha=True)
        flir.pixels.foreach_set(px.ravel())
        flir.filepath_raw = str(TEXTURES / f"{texture}_flir.png")
        flir.file_format = "PNG"
        flir.save()
        mat = bpy.data.materials.new(texture)
        mat.use_nodes = True
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        return mat

    fbx_mat = blade_material("S64_mainrotor")
    tail_mat = blade_material("S64_tailrotor")

    def single_material(obj, mat=None):
        mat = mat or fbx_mat
        obj.data.materials.clear()
        obj.data.materials.append(mat)
        for p in obj.data.polygons:
            p.material_index = 0

    def triangulate(obj):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.to_mesh(obj.data)
        bm.free()

    def helper(name, lo, hi, disk=False):
        me = bpy.data.meshes.new(name)
        bm = bmesh.new()
        if disk:
            bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=hi.x, radius2=hi.x, depth=hi.z - lo.z)
            bmesh.ops.translate(bm, vec=(0, 0, (lo.z + hi.z) / 2), verts=bm.verts)
        else:
            bmesh.ops.create_cube(bm, size=1.0)
            for v in bm.verts:
                v.co = Vector([lo[i] + (v.co[i] + 0.5) * (hi[i] - lo[i]) for i in range(3)])
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.to_mesh(me)
        bm.free()
        uv = me.uv_layers.new(name="UVMap").data
        for loop in uv:          # one texel; a helper without material crashes HelicopterRotor::renderFar
            loop.uv = (0.5, 0.5)
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        single_material(obj)
        return obj

    def export_fbx(obj):
        for o in bpy.context.view_layer.objects:
            o.select_set(False)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        # FBX_SCALE_UNITS: UnitScaleFactor 100, object scale 1 (FBX_SCALE_NONE draws 100x too large).
        bpy.ops.export_scene.fbx(filepath=str(SHAPES / f"{obj.name}.fbx"), use_selection=True,
                                 object_types={"MESH"}, apply_scale_options="FBX_SCALE_UNITS",
                                 apply_unit_scale=True, bake_space_transform=False, use_mesh_modifiers=True,
                                 path_mode="STRIP", embed_textures=False)

    single_material(blade)
    triangulate(blade)
    export_fbx(blade)
    single_material(tail_blade, tail_mat)
    triangulate(tail_blade)
    export_fbx(tail_blade)
    pad = Vector((0.05, 0.05, 0.05))
    hub_parts = [objs[k] for k in hub_keys]
    h_lo, h_hi = bounds(hub_parts)
    r_hub = max(max(abs(h_lo.x), abs(h_hi.x)), max(abs(h_lo.y), abs(h_hi.y)))
    made = [helper("S64_rotor_blade_bound", b_lo - pad, b_hi + pad),
            helper("S64_rotor_hub_lod", Vector((0, 0, h_lo.z)), Vector((r_hub * 0.7, 0, h_hi.z)), disk=True),
            helper("S64_rotor_hub_bound", Vector((0, 0, h_lo.z - 0.05)), Vector((r_hub + 0.1, 0, h_hi.z + 0.05)),
                   disk=True)]
    for obj in made:
        export_fbx(obj)
    for obj in [blade, tail_blade] + made:
        bpy.data.objects.remove(obj)

    # Hub EDM.
    used = {s.material.name for o in hub_parts for s in o.material_slots if s.material}
    edm = build_materials(used, clean=False)
    for o in hub_parts:
        for slot in o.material_slots:
            slot.material = edm[slot.material.name]
    spin = bpy.data.objects.new("HUB_SPIN", None)
    spin.rotation_mode = "QUATERNION"
    exp.objects.link(spin)
    for o in hub_parts:
        o.parent = spin
    for i in range(6):
        c = bpy.data.objects.new(f"BLADE_{i + 1}", None)
        c.empty_display_type = "ARROWS"
        c.empty_display_size = 0.5
        c.rotation_euler = (0.0, 0.0, 2.0 * math.pi * i / 6)
        c.EDMProps.SPECIAL_TYPE = "CONNECTOR"
        exp.objects.link(c)
        c.parent = spin
    samples = {-1.0: {"rotation_quaternion": Quaternion()}}
    samples.update(spin_samples(Vector((0, 0, 1)), 1, 1.0))    # counter-clockwise from above
    key(spin, 40, "Hub_Spin", samples)
    hub_edm = SHAPES / "S64_rotor_hub.edm"
    result = bpy.ops.edm.export(filepath=str(hub_edm), check_existing=False)
    if result != {"FINISHED"} or not hub_edm.is_file():
        raise RuntimeError(f"Hub EDM export failed: {result}")
    pitch = math.atan2(up.x, up.z)
    print(f"rotor assets: hub {tuple(round(c, 3) for c in hub)}, mast tilt {math.degrees(pitch):.2f} deg forward, "
          f"blade x {b_lo.x:.2f}..{b_hi.x:.2f} (tip y {tip.y:.2f}), hub radius {r_hub:.2f}")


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

    objs = import_model(export)
    used = {s.material.name for o in objs.values() for s in o.material_slots if s.material}
    edm = build_materials(used)
    for obj in objs.values():
        for slot in obj.material_slots:
            slot.material = edm[slot.material.name]
    for material in [m for m in bpy.data.materials if m.users == 0]:
        bpy.data.materials.remove(material)

    scene.frame_set(100)  # argument 0: every part in its OBJ pose
    # Everything that moves stays separate; the rest (cylinders included) becomes one S64_Airframe.
    moving = rotor_keys("main", objs) | rotor_keys("tail", objs)
    moving |= {k for parts in GEAR.values() for k in (parts[0], parts[2], parts[3], parts[4])}
    moving |= {k for keys in DOORS.values() for k in keys}
    moving |= set(HOOK_FRAME)
    moving |= {k for _, parts, *_ in LAMPS.values() for k in parts}
    static_keys = [k for k in objs if k not in moving]
    pending, report = [], {}
    lines = {}
    for side in ("F", "L", "R"):
        p, lines[f"WHEEL_{side}"], report[f"gear_{side}"] = rig_gear(controls, objs, side)
        pending += p
    p, report["rotors"] = rig_rotors(controls, objs)
    pending += p
    report["helpers"] = build_helpers(helpers, objs, lines)   # reads static parts before the join
    p, report["hook_frame"] = rig_hook_frame(controls, objs)
    pending += p
    p, report["lights"] = rig_lights(controls, objs)
    pending += p
    cylinders = {parts[1] for parts in GEAR.values()}
    # Animated cockpit parts (s64_cockpit.py): copies in the cockpit, left out of the merged cab shell.
    p, cockpit_tops, cockpit_used, report["cockpit_anim"], records = s64_cockpit.rig_cockpit(cockpit, objs, control, attach)
    s64_cockpit.write_controls_lua(MOD / "Cockpit" / "Scripts" / "cockpit_controls.lua", records[0])
    s64_cockpit.write_gauges_lua(MOD / "Cockpit" / "Scripts" / "cockpit_gauges.lua", records[1])
    pending += p
    shell = cockpit_shell(cockpit, [objs[k] for k in static_keys if k not in cylinders and k not in cockpit_used])
    # Exterior: flat switch panels become textured cards (the cockpit EDM keeps the geometry).
    plans = plan_panel_cards(objs, static_keys)
    cards, report["panel_cards"] = build_panel_cards(export, objs, plans)
    replaced = {k for k, members, *_ in plans} | {s for _, members, *_ in plans for s in members}
    for k in replaced:
        bpy.data.objects.remove(objs[k])
    static_keys = [k for k in static_keys if k not in replaced]
    report["lowpoly"] = decimate_parts(objs, static_keys)
    # Exterior cab: the faces the cockpit EDM replaces (same box, same objects), hidden in the cockpit view.
    box_lo, box_hi = (Vector(c) for c in COCKPIT_BOX)
    cab_parts, airframe_parts = [], [objs[k] for k in static_keys if k in cylinders]
    for obj in [objs[k] for k in static_keys if k not in cylinders] + [cards]:
        inside = [p.index for p in obj.data.polygons if all(box_lo[i] <= p.center[i] <= box_hi[i] for i in range(3))]
        if len(inside) == len(obj.data.polygons):
            cab_parts.append(obj)
        else:
            if inside:
                cab_parts.append(split_faces(obj, inside))
            airframe_parts.append(obj)
    cab = join(cab_parts, "S64_Cab")
    airframe = join(airframe_parts, "S64_Airframe")
    p, report["doors"], doors = rig_doors(controls, objs, [airframe, cab])
    pending += p
    p, report["cockpit_hide"] = rig_cockpit_hide(controls, cab, [ctl for _, ctl in doors])
    pending += p
    for obj, argument, description, samples in pending:  # key last: all parenting happened in the rest pose
        key(obj, argument, description, samples)
    scene.frame_set(100)
    report["cockpit"] = build_cockpit(cockpit, shell, doors, cockpit_tops)
    scene.frame_set(100)
    layers = bpy.context.view_layer.layer_collection.children
    layers["COCKPIT"].exclude = True
    for helper in helpers.objects:
        helper.display_type = "WIRE"
    for part, info in report.items():
        print(f"rig {part}: {info}")

    render = [o for o in export.all_objects if o.type == "MESH" and o.EDMProps.SPECIAL_TYPE == "UNKNOWN_TYPE"]
    frames = [100 + 100 * i / 28 for i in range(29)]  # rotor positions; doors and struts at 190/200
    plan = edm_snippets.plan_swept_bounds(render, frames, padding=0.1)
    edm_snippets.scaffold_bounds(export, "S64_Bounds", plan)
    scene.frame_set(100)

    objects = list(export.all_objects)
    audits = {
        "materials": edm_snippets.audit_materials(objects=objects),
        "textures": edm_snippets.audit_textures(edm_only=True),
        "normals": edm_snippets.audit_custom_normals(objects=objects),
        "animation": edm_snippets.audit_animation(),
        "collision": edm_snippets.audit_collision(objects=objects, expected_names=[
            "COCKPIT", "MAIN", "TAIL", "GEAR_L", "GEAR_R", "ROTOR", "TAIL_ROTOR", "WHEEL_F", "WHEEL_L", "WHEEL_R",
            "NOSE_LEFT_SIDE", "NOSE_RIGHT_SIDE", "CABIN_LEFT_SIDE", "CABIN_RIGHT_SIDE", "FUSELAGE_LEFT_SIDE",
            "FUSELAGE_RIGHT_SIDE", "TAIL_BOTTOM", "TAIL_TOP", "FUSELAGE_TOP"]),
    }
    failed = False
    for label, audit in audits.items():
        counts = audit.get("counts", {})
        print(f"{label} audit: {counts}")
        for issue in audit.get("issues", []):
            if issue.get("level") in ("error", "warning"):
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

    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), copy=True)
    print(f"Saved {BLEND}")
    build_rotor_assets()   # replaces the scene; the .blend above keeps the aircraft


if __name__ == "__main__":
    main()
