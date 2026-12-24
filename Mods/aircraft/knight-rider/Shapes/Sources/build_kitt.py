"""Convert the downloaded Knight Rider FBX to ../kitt.edm (the whole car with animations and collision)
and ../Cockpit_KITT.edm (only the cockpit parts, with their own origin).

Run in a separate Blender process; it replaces the open scene:
    blender -b --python-exit-code 1 --python build_kitt.py

Reads   <KITT_WORK>/Knight_Rider_FBX/ (geometry), <KITT_WORK>/Knight_Rider_Vray/ (images) and
        kitt_vray_materials.json (materials). KITT_WORK defaults to D:/Blender/Vehicles/KITT.
Writes  the mod's Textures/, Shapes/kitt.edm, Shapes/Cockpit_KITT.edm, and <KITT_WORK>/kitt.blend (the whole
        car) to look at.
kitt.blend is overwritten by every build: keep own work in another file.

The model ends up in metres, nose along +X, left side along +Y, tires on Z = 0. The doors stay
parented to the Empties Door_FL and Door_FR; build_kitt_animations.py moves these to the door hinges.

Every part gets the V-Ray material that it has in the V-Ray scene. The FBX combines several of them in
one material, uses the tire bump map as a color and shows a hubcap logo that the V-Ray scene does not use.
build_kitt_textures.py explains how the materials are converted, build_kitt_animations.py lists the arguments,
build_kitt_collision.py has the shells and lines for hits, ground contact and suspension,
build_kitt_split.py the list of the cockpit parts, build_kitt_wipers.py makes the mask for the wipers,
build_kitt_mirrors.py the side mirrors of the cockpit EDM, build_kitt_wings.py the wings in the sills,
build_kitt_roof_lamps.py the lamps of the roof console, build_kitt_roof_panel.py the image of its small panels,
build_kitt_dash_lights.py the lights of the dashboard in the cockpit EDM.
"""

import os
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCE.parents[4])))
sys.path[:0] = [str(SOURCE), str(ROOT / "skills/dcs-edm/scripts/blender")]
import build_kitt_animations as animations
import build_kitt_args as registry
import build_kitt_collision as collision
import build_kitt_controls as controls
import build_kitt_dash_lights as dash_lights
import build_kitt_displays as displays
import build_kitt_mirrors as mirrors
import build_kitt_roof_lamps as roof_lamps
import build_kitt_roof_panel as roof_panel
import build_kitt_split as parts
import build_kitt_textures as textures
import build_kitt_wings as wings
import build_kitt_wipers as wipers
import edm_snippets as edm
from io_scene_fbx import parse_fbx

FBX = textures.WORK / "Knight_Rider_FBX" / "Knight_Rider.FBX"
BLEND = textures.WORK / "kitt.blend"
EDM = SOURCE.parent / "kitt.edm"
COCKPIT_EDM = SOURCE.parent / "Cockpit_KITT.edm"

WHEELBASE = 2.565  # metres (101 in), third-generation Firebird; sets the scale
DOORS = ("Door_FL", "Door_FR")
RENAME = {"Object139": "Door_Sub_FR", "Object140": "Door_Sub_FL"}  # names in the V-Ray scene


# Four parts have no V-Ray material. The left door parts use the material of the right ones. The shifter gets the
# black of the steering wheel instead of its dull metal (V-Ray "Gear", which Seat_Bottom keeps).
REPLACEMENTS = {
    "Gear": ["Dashboard"],
    "Door_Handle_FL": ["Dashboard"],
    "Door_Leather_FL": ["Dashboard"],
    "Headlight_Three_Plastic": ["Plastic"],
    "Plate_Light": ["Plate_Light"],  # a V-Ray light
    "Kitt_Chrome_Sub": ["Kitt_Scanner_Lamp"],  # copy of Kitt_Scanner that stays brighter (see add_scanner)
}
PLATE_LIGHT = (0.58, 0.58, 0.58)
# Button pods beside the steering wheel: the wheel's grips hide them from the driver. Each pod sits at the end of an arm
# of Steer_Bottom; the arm is a straight tube with edge loops every centimetre. Everything beyond a cut between two of
# its loops moves outward (Y), so only the 32 faces of the tube between them get longer; the roundings stay as they are.
# The buttons (Steer_Panel_Buttons) and lamps (Steer_Panel_Lights) move along; the controls, glow and paint follow them.
# side: (cut Y, metres outward). The right pod moves toward the middle of the dashboard (from Y 0.125).
WHEEL_PODS = {"L": (0.555, 0.025), "R": (0.215, 0.025)}  # 0.025: from one button column to the next
WHEEL_POD_PARTS = ("Steer_Bottom", "Steer_Panel_Buttons", "Steer_Panel_Lights")
WHEEL_ARM_EDGES = 32


def child(element, name):
    return next((item for item in element.elems if item and item.id == name), None)


def fbx_pivots(names):
    """Read the pivots of top-level FBX nodes (Y up, cm) in the imported scene's axes and units."""
    root, _ = parse_fbx.parse(str(FBX))
    pivots = {}
    for model in child(root, b"Objects").elems:
        if model.id != b"Model":
            continue
        name = model.props[1].split(b"\x00")[0].decode()
        if name in names:
            x, y, z = next(prop.props[4:7] for prop in child(model, b"Properties70").elems
                           if prop.props[0] == b"Lcl Translation")
            pivots[name] = Vector((x, -z, y)) / 100
    if set(pivots) != set(names):
        raise RuntimeError(f"Missing FBX nodes: {set(names) - set(pivots)}")
    return pivots


def center(obj):
    points = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
    return Vector([(min(p[i] for p in points) + max(p[i] for p in points)) / 2 for i in range(3)])


def import_model():
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(FBX))

    # Both door nodes have a 3ds Max GeometricTranslation. It must not move their children, but
    # Blender's importer adds it to the Empty, which moves all door parts about 0.4 units.
    for name, pivot in fbx_pivots(DOORS).items():
        bpy.data.objects[name].location = pivot
    bpy.context.view_layer.update()


def place_model(export):
    """Scale, turn and flatten the model. Only the door parts keep a parent."""
    objects = bpy.data.objects
    wheelbase = (center(objects["Tire_FL"]) - center(objects["Tire_RL"])).length
    scale = WHEELBASE / wheelbase
    # The FBX nose points along -Y.
    transform = Matrix.Rotation(1.5707963267948966, 4, "Z") @ Matrix.Scale(scale, 4)
    meshes = [obj for obj in objects if obj.type == "MESH"]
    world = {obj: transform @ obj.matrix_world for obj in meshes}
    hinges = {name: transform @ objects[name].matrix_world.translation for name in DOORS}

    for name, hinge in hinges.items():
        objects[name].matrix_world = Matrix.Translation(hinge)
        objects[name].empty_display_size = 0.2
    for obj in meshes:
        door = obj.parent if obj.parent and obj.parent.name in DOORS else None
        offset = Matrix.Translation(-hinges[door.name]) if door else Matrix.Identity(4)
        obj.data.transform(offset @ world[obj])
        obj.parent = door
        obj.matrix_parent_inverse = Matrix.Identity(4)
        obj.matrix_basis = Matrix.Identity(4)
        obj.name = RENAME.get(obj.name, obj.name.replace(".", "_"))
        obj.data.name = obj.name

    for obj in list(objects):
        for collection in list(obj.users_collection):
            collection.objects.unlink(obj)
        export.objects.link(obj)
    bpy.context.view_layer.update()
    print(f"Scale {scale:.4f} from wheelbase {wheelbase:.4f}; hinges {hinges}")
    return meshes


def part_materials(obj):
    name = obj.name.removesuffix("_001")  # the V-Ray scene has two objects called Console_Center_Buttons
    return REPLACEMENTS.get(name) or textures.VRAY["objects"][name]


def assign_materials(meshes):
    """Replace the FBX materials with empty materials that have the V-Ray names."""
    old = list(bpy.data.materials)
    for material in old:
        material.name = "FBX_" + material.name
    new = {}
    for obj in meshes:
        names = part_materials(obj)
        mesh = obj.data
        if obj.name.startswith("Tire_"):
            # V-Ray blends sidewall and tread with a gradient; here the tread is what faces away from the axle.
            indices = [int(abs(face.normal.y) < 0.6) for face in mesh.polygons]
        elif len(names) != len(mesh.materials):
            raise RuntimeError(f"{obj.name}: {len(mesh.materials)} FBX materials, V-Ray has {names}")
        else:
            indices = [face.material_index for face in mesh.polygons]
        mesh.materials.clear()
        for name in names:
            if name not in new:
                new[name] = bpy.data.materials.new(name)
                new[name].use_nodes = True
            mesh.materials.append(new[name])
        mesh.polygons.foreach_set("material_index", indices)
        mesh.update()
    for material in old:
        bpy.data.materials.remove(material)
    for image in list(bpy.data.images):
        bpy.data.images.remove(image)
    return set(new)


def move_wheel_pods():
    """Move the button pods outward along their arms (WHEEL_PODS)."""
    for side, (cut, shift) in WHEEL_PODS.items():
        sign = 1 if side == "L" else -1
        for name in WHEEL_POD_PARTS:
            obj = bpy.data.objects[name]
            world = obj.matrix_world
            points = [world @ vertex.co for vertex in obj.data.vertices]
            if name == "Steer_Bottom":
                crossing = sum((points[a].y - cut) * (points[b].y - cut) < 0 for a, b in
                               (edge.vertices for edge in obj.data.edges))
                if crossing != WHEEL_ARM_EDGES:
                    raise RuntimeError(f"Wheel pod {side}: {crossing} edges cross Y {cut}, not the arm's {WHEEL_ARM_EDGES}")
            offset = world.inverted().to_3x3() @ Vector((0, sign * shift, 0))
            for vertex, point in zip(obj.data.vertices, points):
                if sign * (point.y - cut) > 0:
                    vertex.co += offset
            obj.data.update()
    print("Wheel pods moved outward:", {side: shift for side, (_, shift) in WHEEL_PODS.items()})


def glass_surfaces(meshes):
    """2 for closed panes, 1 for single sheets: the face directions of a closed pane cancel out."""
    sums = {}
    for obj in meshes:
        for name in part_materials(obj):
            if name in textures.GLASS:
                direction, area = sums.setdefault(name, [0.0, 0.0])
                total = sum((face.normal * face.area for face in obj.data.polygons), Vector())
                sums[name] = [direction + total.length, area + sum(face.area for face in obj.data.polygons)]
    ratios = {name: direction / area for name, (direction, area) in sums.items()}
    print("Glass openness (0 = closed pane, 1 = single sheet):", {k: round(v, 2) for k, v in ratios.items()})
    return {name: 1 if ratio > 0.5 else 2 for name, ratio in ratios.items()}


def convert_materials(meshes):
    used = assign_materials(meshes)
    specs = textures.build(glass_surfaces(meshes))
    specs["Plate_Light"] = {"family": "EDM_Default_Material", "base_color": PLATE_LIGHT}
    specs["Kitt_Scanner_Lamp"] = dict(specs["Kitt_Scanner"])
    specs["Plate"]["controls"] = {"transparency": "Z_TEST"}  # rounded corners
    specs["Plate"]["textures"]["Base Alpha*"] = {"path": specs["Plate"]["textures"]["Base Color"], "output": "Alpha"}
    if used != set(specs):
        raise RuntimeError(f"Materials differ from the V-Ray scene: {used ^ set(specs)}")
    plan = edm.plan_edm_material_conversion(specs, texture_root=str(textures.TEXTURES))
    problems = {entry["material"]: entry["issues"] for entry in plan["entries"] if entry["issues"]}
    if problems:
        raise RuntimeError(f"Material conversion: {problems}")
    edm.apply_edm_material_conversion(plan)
    edm.apply_prune_inactive_material_nodes(edm.plan_prune_inactive_material_nodes(specs))


def add_bounds(export, meshes, name, padding=0.05):
    bounds = edm.plan_swept_bounds(meshes, range(0, 201, 25), padding=padding)
    edm.scaffold_bounds(export, name, bounds)
    print(name, "min", [round(v, 3) for v in bounds["min"]], "max", [round(v, 3) for v in bounds["max"]])


def export_edm(path):
    result = edm.smoke_test_export(str(path), overwrite=True)
    for issue in result["preflight"]["issues"]:
        print("Preflight:", issue["level"], issue["code"], issue["message"])
    if result["result"] != "FINISHED" or not result["modified"]:
        raise RuntimeError(f"Export {result['result']}: {result.get('error', '')}")
    print(f"Exported {path} ({result['size']} bytes)")


def build():
    if not FBX.is_file() or not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError(f"{FBX} and the official ED exporter are required")
    registry.check()
    import_model()
    bpy.context.scene.unit_settings.system = "METRIC"
    export = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(export)
    meshes = place_model(export)
    move_wheel_pods()
    convert_materials(meshes)
    roof_lamps.add_roof_lamps(export)
    roof_panel.add_roof_panel()
    dash_lights.fix_cruise_buttons()
    dash_lights.fix_startup_lights()
    dash_lights.raise_keys()
    animations.add_animations(export)
    meshes = [obj for obj in export.objects if obj.type == "MESH"]
    collision.add_collision(export)
    animations.write_keys()  # nothing can be parented to a keyed control after this
    wings.add_wings(export)
    meshes = parts.visible_meshes(export)
    # The cockpit details are in both EDMs, with the same arguments: kitt.edm shows the cockpit from outside.
    before = parts.mark_cockpit_parts(export)
    mirrors.add_mirrors(export)
    dash_arguments = dash_lights.add_dash_lights(export)
    displays.add_lcds(export)
    displays.add_tv_screens(export)
    button_arguments = controls.add_controls(export)
    registry.write_lua(dash_arguments, button_arguments)
    parts.mark_new_parts(before)
    parts.hide_cockpit_parts(export)
    # The wings are a few centimetres wider when they do not bend, and the checked frames only have the bent open wings.
    add_bounds(export, meshes, "KITT_Bounds", padding=0.15)

    normals = edm.audit_custom_normals(objects=meshes)
    print("Opposing normals:", [(item["object"], item["opposed"], item["corners"]) for item in normals["issues"]])
    mirrors.use_mirror_images(False)  # kitt.edm: the mirror images exist only in the cockpit
    export_edm(EDM)
    mirrors.use_mirror_images(True)
    bpy.context.preferences.filepaths.save_version = 0
    # Textures on another drive have no relative path.
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), relative_remap=False)
    print(f"Saved {BLEND}")
    wipers.write_mask()

    add_bounds(export, parts.keep_cockpit_parts(export), "KITT_Cockpit_Bounds")  # the saved .blend keeps all parts
    parts.move_cockpit_origin(export)
    export_edm(COCKPIT_EDM)


build()
