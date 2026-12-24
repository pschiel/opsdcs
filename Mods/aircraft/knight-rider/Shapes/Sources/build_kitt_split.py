"""Cockpit parts of the KITT model, for its two EDMs. build_kitt.py calls mark_cockpit_parts() before it adds the
cockpit details (lights, displays, controls, mirrors), mark_new_parts() after them, hide_cockpit_parts() before it
exports kitt.edm, and keep_cockpit_parts() before it exports Cockpit_KITT.edm. So both EDMs have the complete cockpit
with the same arguments; kitt.edm shows it from outside.

Cockpit: everything inside, and everything around it: the body with the roof and pillars, the complete doors and
hatch, the windshield and the wipers. Not in it: hood, bumpers, wheels, lights, underbody, exhaust.
No mesh is cut. kitt.edm has all parts, argument 114 hides the cockpit parts there. A cockpit part that has its own
Action gets a parent Empty for this key (an object has only one Action). Cockpit_KITT.edm has only the cockpit parts, with its own origin (COCKPIT_ORIGIN), but in DCS at the same place, with the same movement arguments (doors, windows, hatch, wipers).

The keys are on the meshes themselves, so the parents, the collision objects and the Spot lights do not
change. An object has only one Action: a mesh that gets its own animation later needs a parent Empty for it.

Shadows: a one-sided face only stops sunlight that comes from its visible side (tested in ModelViewer). From
outside, the sun shines through the inner walls, because their visible side is the inner one. Modders report
that the exterior does not shade the cockpit (not tested yet). So the body is a cockpit part, and the inner
walls are two-sided objects.
"""

import bpy
import build_kitt_args as registry
import build_kitt_textures as textures
import edm_snippets as edm

# In the cockpit view, DCS draws the exterior with 114 = 1 and for the mirrors with 114 = 0.5; in F2 with 0.
# So the switch is between 0.5 and 1: the mirrors show the whole car. Export always reads 0.
COCKPIT_ARG = registry.DCS["cockpit_view"]
HIDE_FROM = 0.95
COCKPIT_TAG = "kitt_cockpit"  # custom property of the cockpit objects; copies, separated and joined meshes keep it
HIDE_TAG = "kitt_hide"        # objects with only the key of argument 114

# Origin of Cockpit_KITT.edm in kitt.edm: the driver's eyes, in Blender axes. It is CockpitLocalPoint in Views.lua, where
# DCS puts the origin of the cockpit if nothing else is set. ModelViewer's cockpit view starts at the origin.
COCKPIT_ORIGIN = (-0.42, 0.385, 1.0)

TWO_SIDED = ("Int_Roof", "Int_Bottom", "INT_Door_Top", "INT_Door_Bottom")
# Their shared material also belongs to a part of the grille lights, so the cockpit EDM gets its own copy.
# It also gets a flat normal map: the raindrop shader (Bazar/shaders/model/functions/glass.hlsl) needs the tangents
# that come with one. Without it, the drops do not bend the view and are not visible.
WINDOW_NORMAL = "kitt_cockpit_glass_normal.png"
WINDOWS = ("Front_Glass", "Back_Glass", "Door_Glass_FL", "Door_Glass_FR")

# With everything below them. Doors: trim, glass, outer skin and mirrors. Hatch: rear window, borders and spoiler.
COCKPIT_PARENTS = ("Door_FL", "Door_FR", "Hatch", "Wiper_Arm_L", "Wiper_Arm_R")
COCKPIT_PARTS = (
    # Body with the roof and pillars, side trim and vents, hinge and lock parts of the door openings
    "Body", "Body_Trim", "Body_Air", "Door_Body_Sub", "Door_Lock_Metal", "Door_Air_Plastic",
    # Beige walls, floor, headliner, seats, and the trim around the door openings
    "Int_Roof", "Int_Bottom", "INT_Door_Top", "INT_Door_Bottom", "Door_Bottom_Plastic",
    "Front_Seat", "Back_Seat", "Seat_Bottom",
    # Windshield with its black border, and the struts of the hatch (not animated)
    "Front_Glass", "Black_Glass_Front", "TailBoard_Suspension",
    # Dashboard
    "Dashboard", "Dashboard_Grille", "Dash_Air", "Dash_Speaker", "Dash_Panel", "Dash_Panel_Button",
    "Dash_Panel_Lights", "Dash_Power_Light", "INT_Screen",
    "Kitt_Voice", "Kitt_Voice_Button_1", "Kitt_Voice_Button_2", "Kitt_Voice_Glass", "Kitt_Voice_Plastic",
    # Steering wheel, pedals, shifter
    "Steer", "Steer_Bottom", "Steer_Logo", "Steer_Panel_Buttons", "Steer_Panel_Lights", "Gas_Pedal", "Gear",
    # Center and overhead consoles
    "Console_Center", "Console_Center_Buttons", "Console_Center_Buttons_001", "Console_Center_Plastic",
    "Coding_Spacemap", "Console_Roof", "Console_Roof_Buttons", "Console_Roof_Lamps", "Console_Roof_Sub",
)


def visible_meshes(export):
    return [obj for obj in export.objects
            if obj.type == "MESH" and obj.EDMProps.SPECIAL_TYPE == "UNKNOWN_TYPE"]


def split(export):
    """Return the cockpit meshes and the exterior meshes."""
    meshes = visible_meshes(export)
    names = {obj.name for obj in meshes}
    cockpit = set(COCKPIT_PARTS)
    for parent in COCKPIT_PARENTS:
        cockpit |= {obj.name for obj in bpy.data.objects[parent].children_recursive} & names
    if not cockpit <= names:
        raise RuntimeError(f"Missing cockpit parts: {sorted(cockpit - names)}")
    return ([obj for obj in meshes if obj.name in cockpit],
            [obj for obj in meshes if obj.name not in cockpit])


def mark_cockpit_parts(export):
    """Tag the cockpit meshes. Return the pointers of all objects, for mark_new_parts()."""
    cockpit, exterior = split(export)
    for name in TWO_SIDED:
        bpy.data.objects[name].EDMProps.TWO_SIDED = True
    for obj in cockpit:
        obj[COCKPIT_TAG] = True
    for name, objects in (("Cockpit", cockpit), ("Exterior only", exterior)):
        print(f"Split: {name} {len(objects)} meshes, {sum(len(obj.data.polygons) for obj in objects)} faces")
    return {obj.as_pointer() for obj in bpy.data.objects}


def mark_new_parts(before):
    """Tag the objects that were added after mark_cockpit_parts()."""
    new = [obj for obj in bpy.data.objects if obj.as_pointer() not in before]
    for obj in new:
        obj[COCKPIT_TAG] = True
    print(f"Cockpit details: {len(new)} new objects")


def ancestors(obj):
    while obj.parent:
        obj = obj.parent
        yield obj


def has_action(obj):
    return bool(obj.animation_data and obj.animation_data.action)


def hide_cockpit_parts(export):
    """Key argument 114 on the tagged meshes, or on an Empty above them if they have their own Action."""
    tagged = [obj for obj in visible_meshes(export) if obj.get(COCKPIT_TAG)]
    targets = set(tagged)
    keys = {-1: True, 0: True, HIDE_FROM: False, 1: False}
    direct = empties = 0
    for obj in tagged:
        if any(parent in targets for parent in ancestors(obj)):
            continue  # hidden with its parent
        if has_action(obj):
            empty = bpy.data.objects.new(f"Hide_{obj.name}", None)
            export.objects.link(empty)
            empty[COCKPIT_TAG] = empty[HIDE_TAG] = True
            empty.parent = obj.parent
            if obj.parent:
                empty.parent_type, empty.parent_bone = obj.parent_type, obj.parent_bone
            empty.matrix_parent_inverse = obj.matrix_parent_inverse.copy()
            obj.parent = empty
            obj.matrix_parent_inverse.identity()  # the Empty has no own transform: obj keeps its place
            edm.key_argument(empty, COCKPIT_ARG, f"Cockpit_{empty.name}", "VISIBLE", keys)
            empties += 1
        else:
            obj[HIDE_TAG] = True
            edm.key_argument(obj, COCKPIT_ARG, f"Cockpit_{obj.name}", "VISIBLE", keys)
            direct += 1
    print(f"Hidden in the cockpit view: {len(tagged)} meshes, {direct} keys, {empties} Empties")
    bpy.context.scene.frame_set(100)


def keep_cockpit_parts(export):
    """Remove the keys of hide_cockpit_parts() and everything that is not tagged. Return the cockpit meshes."""
    cockpit = [obj for obj in bpy.data.objects if obj.get(COCKPIT_TAG)]
    keep = set(cockpit)
    for obj in cockpit:
        if obj.get(HIDE_TAG):
            obj.animation_data_clear()
        obj.VISIBLE = True
        keep.update(ancestors(obj))
    for obj in [obj for obj in bpy.data.objects if obj not in keep]:
        bpy.data.objects.remove(obj)
    cockpit = [obj for obj in visible_meshes(export) if obj.get(COCKPIT_TAG)]

    glass = bpy.data.materials["Glass"].copy()
    glass.name = "Cockpit_Glass"
    shader = edm.find_edm_nodes(glass)[0]
    shader.glass_type = "GLASS_COCKPIT"
    textures.write_color(WINDOW_NORMAL, (128 / 255, 128 / 255, 1.0, 1.0))
    normal = glass.node_tree.nodes.new("ShaderNodeTexImage")
    normal.image = bpy.data.images.load(str(textures.TEXTURES / WINDOW_NORMAL))
    normal.image.colorspace_settings.name = "Non-Color"
    glass.node_tree.links.new(normal.outputs["Color"], shader.inputs["Normal/Scratches (Non-Color)"])
    for name in WINDOWS:
        materials = bpy.data.objects[name].data.materials
        if [material.name for material in materials] != ["Glass"]:
            raise RuntimeError(f"{name} has other materials: {[material.name for material in materials]}")
        materials[0] = glass
    return cockpit


def move_cockpit_origin(export):
    """Move the whole cockpit, so that COCKPIT_ORIGIN is the origin of the EDM."""
    bpy.context.scene.frame_set(100)
    before = {obj: obj.matrix_world.translation.copy() for obj in export.all_objects}
    root = bpy.data.objects.new("Cockpit_Origin", None)
    export.objects.link(root)
    root.location = [-value for value in COCKPIT_ORIGIN]
    for obj in before:
        if obj.parent is None:
            obj.parent = root
            obj.matrix_parent_inverse.identity()  # so that it moves with the Empty
    bpy.context.view_layer.update()
    for obj, position in before.items():
        if (obj.matrix_world.translation - position - root.location).length > 1e-4:
            raise RuntimeError(f"{obj.name} did not move with the cockpit")
    print(f"Cockpit origin: {COCKPIT_ORIGIN}, {len(before)} objects moved")
