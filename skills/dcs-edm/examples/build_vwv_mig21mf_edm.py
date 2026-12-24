"""Build the official MiG-21MF EDM from the untouched Tobsen .blend.

Skill: dcs-edm (references/tobsen-legacy-to-official-edm.md).

Set MIG21MF_SOURCE_DIR to Shapes/Sources and OPSDCS_ROOT to the skill repo.
MIG21MF_OUTPUT_DIR and MIG21MF_EDM_OUTPUT can redirect scratch validation.
EDM_REBUILD_OVERWRITE=1 permits replacing an existing converted source blend.
Unpacked DDS authoring images live in Shapes/Sources/Textures; the mod's
Textures/MiG21MF.zip remains the runtime texture mount.

The main-gear source bake has Damped Track piston/cylinder constraints. Its
pre-bake Actions supply the initial authored key times; the generic bone-tree
converter adds only poses needed to match the source within 0.015 metres.
The zero-scale chute uses its deployed pose (frame 200) as the bind reference
and an explicit 0.001 minimum export scale. Wheel roll uses 90-degree keys.
"""

import math
import os
import re
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector

ROOT = Path(os.environ["MIG21MF_SOURCE_DIR"]).expanduser().resolve()
OUTPUT = Path(os.environ.get("MIG21MF_OUTPUT_DIR", ROOT))
SOURCE = ROOT / "vwv_mig21mf.blend"
BLEND = OUTPUT / "vwv_mig21mf-converted.blend"
EDM = Path(os.environ.get("MIG21MF_EDM_OUTPUT", str(
    OUTPUT / "mig21mf.edm" if OUTPUT != ROOT else ROOT.parent / "mig21mf.edm")))
TEXTURES = ROOT / "Textures"
REBUILD = os.environ.get("EDM_REBUILD_OVERWRITE") == "1"
if (not SOURCE.is_file() or not TEXTURES.is_dir() or not OUTPUT.is_dir() or not EDM.parent.is_dir()
        or BLEND.exists() and not REBUILD):
    raise FileExistsError("Original/output missing or converted blend exists without overwrite permission")
bpy.context.preferences.filepaths.save_version = 0
sys.path.insert(0, str(Path(os.environ["OPSDCS_ROOT"]) / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm
from edm_snippets.edm_api import enum_items
from edm_snippets.legacy_source import action_curves, set_frame, set_rig_pose

# Explicit model membership, materials, and argument ownership.
LOOSE_ALTERNATES = {"mig21MF_gear_front_door_right_open", "mig21MF_gear_front_door_left",
                    "mig21MF_gear_main_left_door", "mig21MF_gear_main_right.001"}
CONNECTORS = {"Pylon_1", "Pylon_2", "Pylon_3", "Pylon_4", "Pylon_5", "Cannon_left", "Cannon_right"}
NORMAL_ROUGHMET = {"MiG21MF_Cockpit", "MiG21MF_Hull", "MiG21MF_Hull.001",
                   "MiG21MF_Hull.002", "MiG21MF_Hull.003", "MiG21MF_instruments"}
BORT_MATERIALS = {"Mig21_Bort100", "Mig21_Bort010", "Mig21_Bort001"}
MATERIALS = NORMAL_ROUGHMET | BORT_MATERIALS | {"MiG21MF_Glass", "Mig21_Pilot", "Chute", "Chute.001"}
ACTIONS = {
    "Gear Front": 0, "Gear Front Rotation": 2, "Gear Front Suspension": 1,
    "Gear Front Door Right": 0, "Gear Front Door Left": 0,
    "Gear Main Right_bake": 3, "Gear Main Left_bake": 5,
    "Flap Left": 10, "Flap Right": 9, "Aileron Left": 12, "Aileron Right": 11,
    "Elevator Right": 15, "Elevator Left": 16, "Rudder": 17, "Canopy": 38,
    "Airbrake Aft": 186, "Airbrake Front Left": 184, "Airbrake Front Right": 182,
    "Brake Chute": 35, "Brake Chute Horizontal": 37, "Brake Chute Vertical": 36,
    "Brake Chute Chute": 35,
}
ACTION_ORDER = {
    "MiG-21MF Gear Front": ("Gear Front", "Gear Front Rotation"),
    "MiG-21MF Brake Chute": ("Brake Chute", "Brake Chute Vertical", "Brake Chute Horizontal"),
}
NEUTRAL_CHANNELS = {
    "MiG-21MF Gear Front": {"rotation_quaternion": "Gear Front"},
    "MiG-21MF Brake Chute": {"rotation_quaternion": "Brake Chute Vertical"},
}
REFERENCE_FRAMES = {"Brake Chute Chute": 200}
OPERATING_POSES = {"Gear Front Rotation": ("Gear Front", 200)}
MINIMUM_SCALES = {"Brake Chute Chute": .001}
SEED_ACTIONS = {"Gear Main Right_bake": "Gear Main Right", "Gear Main Left_bake": "Gear Main Left"}
CONSTRAINT_POLICY = {f"MiG-21MF Gear Main {side} {part}": "baked"
                     for side in ("Left", "Right") for part in ("Piston", "Cyl")}
WHEELS = {
    "MiG-21MF Gear Front Wheel": (76, "Gear Front Wheel", "mig21MF_gear_front_wheel"),
    "MiG-21MF Gear Main Left Wheel": (77, "Gear Main Wheels", "mig21MF_gear_main_left_wheel"),
    "MiG-21MF Gear Main Right Wheel": (77, "Gear Main Wheels", "mig21MF_gear_main_right_wheel"),
}

bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
scene = bpy.context.scene
rig = bpy.data.objects["Armature"]
if edm.audit_source_format()["source_format"] != "tobsen":
    raise RuntimeError("Expected an untouched Tobsen source")

# Compose argument-zero channels before evaluating neutral meshes or controls.
rig.animation_data.action = bpy.data.actions["Brake Chute"]
set_frame(0)
set_frame(100)
rig.animation_data.action = bpy.data.actions["Rudder"]
set_frame(0)
set_frame(100)
neutral = edm.compose_action_neutral_pose(
    rig, ACTIONS, base_pose=edm.capture_rig_pose(rig),
    channel_owners=NEUTRAL_CHANNELS, reference_frames=REFERENCE_FRAMES)
rig.animation_data.action = None
set_rig_pose(rig, neutral)
set_frame(100)
rotation = Matrix.Rotation(-math.pi / 2, 4, "Z")
originals = list(scene.objects)
if any(bpy.data.objects[name].parent is not None for name in LOOSE_ALTERNATES):
    raise RuntimeError("An alternate gear-door mesh changed ownership")
selected = [obj for obj in originals if obj.type == "MESH" and obj.name not in LOOSE_ALTERNATES
            or obj.type == "EMPTY" and obj.name in CONNECTORS]
used = {slot.material for obj in selected if obj.type == "MESH"
        for slot in obj.material_slots if slot.material}
if {mat.name for mat in used} != MATERIALS:
    raise RuntimeError("Source material inventory changed")

# Preserve reviewed material slots, animated numbers, and legacy section names.
uv_sources = {}
for mat in used:
    if mat.name in BORT_MATERIALS:
        old = mat.animation_data.action if mat.animation_data else None
        if old is None or not any(f.data_path == "EDMDiffuseShift" for f in action_curves(old)):
            raise RuntimeError(f"Missing reviewed UV shift on {mat.name}")
        old.use_fake_user = True
        uv_sources[mat.name] = (old.name, int(mat["EDMDiffuseShiftArgument"]))
        mat.animation_data.action = None

specifications = {}
for mat in used:
    stem = str(mat.get("EDMDiffuseMapName", ""))
    if not stem:
        raise RuntimeError(f"Material needs a reviewed diffuse stem: {mat.name}")
    if mat.name == "MiG21MF_Glass":
        specifications[mat.name] = {
            "family": "EDM_Glass_Material",
            "controls": {"glass_type": "GLASS_COCKPIT", "glass_transparency": "ALPHA_BLENDING",
                         "glass_shadow_caster": "SHADOW_CASTER_NO"},
            "textures": {"Diffuse Color (Dirt)": stem + ".dds",
                         "Diffuse Alpha*": {"path": stem + ".dds", "output": "Alpha"},
                         "Normal/Scratches (Non-Color)": stem + "_Normal.dds"},
        }
    else:
        textures: dict[str, object] = {"Base Color": stem + ".dds"}
        if mat.name in NORMAL_ROUGHMET:
            textures.update({"Normal (Non-Color)": str(mat["EDMNormalMapName"]) + ".dds",
                             "RoughMet (Non-Color)": stem + "_RoughMet.dds"})
        if mat.name in BORT_MATERIALS:
            textures["Base Alpha*"] = {"path": stem + ".dds", "output": "Alpha"}
        specifications[mat.name] = {"family": "EDM_Default_Material", "textures": textures}
material_plan = edm.plan_edm_material_conversion(specifications, texture_root=str(TEXTURES),
                                                 relative_to_blend=OUTPUT.resolve() == ROOT)
if material_plan["counts"]["invalid"]:
    raise RuntimeError(f"Review material conversion: {material_plan['entries']}")
edm.apply_edm_material_conversion(material_plan)
glass = bpy.data.materials["MiG21MF_Glass"]
shader = next(n for n in glass.node_tree.nodes if n.bl_idname == "EdmGlassShaderNodeType")
shader.inputs["Glass Color (Color Filter)"].default_value = (.5, .5, .5, 1)
shader.inputs["Opacity Value"].default_value = 1.0
for name, (source_action, argument) in uv_sources.items():
    mat = bpy.data.materials[name]
    node = next(n for n in mat.node_tree.nodes if n.bl_idname == "EdmDefaultShaderNodeType")
    if "ALPHA_BLENDING" not in enum_items(node, "transparency"):
        raise RuntimeError("Installed exporter lacks bort transparency")
    node.transparency = "ALPHA_BLENDING"
    edm.apply_legacy_diffuse_shift(edm.plan_legacy_diffuse_shift(
        name, source_action, argument=argument, edm_input="Base Color", uv_layer="Attribute"))

export = bpy.data.collections.new("EXPORT")
scene.collection.children.link(export)
connector_plan = edm.plan_legacy_connector_orientations(
    bpy.data.objects[name] for name in sorted(CONNECTORS))
snapshot = edm.plan_evaluated_export_snapshot(
    selected, axis_matrix=rotation, roles={name: "CONNECTOR" for name in CONNECTORS},
    connector_rotations=connector_plan["rotations"], name_prefix="NEW_")
if snapshot["counts"] != {"ready": 54, "invalid": 0}:
    raise RuntimeError(f"Source geometry selection changed: {snapshot['counts']}")
created = edm.apply_evaluated_export_snapshot(snapshot, export)["created"]
fresh = {item["source"]: bpy.data.objects[item["target"]] for item in created}
connector_audit = edm.audit_connector_axes(
    {name: fresh[name] for name in CONNECTORS}, connector_plan["expected_axes"],
    root_rotation=Matrix.Rotation(-math.pi / 2, 4, "X"),
    connector_rotation=Matrix.Rotation(math.pi / 2, 4, "X"))
if not connector_audit["ok"]:
    raise RuntimeError(f"Connector axes differ: {connector_audit['checks']}")

bindings = {source: obj.name for source, obj in fresh.items()
            if bpy.data.objects[source].parent == rig and bpy.data.objects[source].parent_type == "BONE"}
old_actions = {action.name for action in bpy.data.actions if action.get("exportToEDM")
               and any(f.data_path.startswith('pose.bones["') for f in action_curves(action))}
if old_actions != set(ACTIONS) | {"Gear Front Wheel", "Gear Main Wheels"}:
    raise RuntimeError(f"Legacy Action inventory changed: {sorted(old_actions)}")
tree = edm.plan_bone_hierarchy_transfer(
    rig, bindings, ACTIONS, neutral_pose=neutral, axis_matrix=rotation,
    action_order=ACTION_ORDER, operating_pose=OPERATING_POSES,
    reference_frames=REFERENCE_FRAMES, seed_actions=SEED_ACTIONS,
    minimum_scales=MINIMUM_SCALES,
    constraint_policy=CONSTRAINT_POLICY, neutral_tolerance=.02)
if tree["issues"] or tree["counts"] != {"bindings": 54, "bones": 34, "actions": 35}:
    raise RuntimeError(f"Review source bone hierarchy: {tree['counts']} {tree['issues'][:10]}")
edm.apply_bone_hierarchy_transfer(tree, export)
fit = edm.fit_bone_hierarchy_interpolation(
    tree, neutral, axis_matrix=rotation,
    frames=tuple(float(f) for f in range(201)) + (150.6,), tolerance=.015,
    max_extra_keys={"Brake Chute Chute": 36,
                    "Gear Main Right_bake": 30, "Gear Main Left_bake": 30})
print("BONE_HIERARCHY", tree["counts"], "extra_keys", fit["added"],
      "max_error_m", round(fit["max_error_m"], 5))

# Wheel spin is a full rotation around each wheel's neutral centre. It remains
# separate from the gear/suspension arguments and uses 90-degree waypoints.
def center(obj):
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    try:
        return evaluated.matrix_world @ (sum((v.co for v in mesh.vertices), Vector()) / len(mesh.vertices))
    finally:
        evaluated.to_mesh_clear()

for bone, (argument, action_name, mesh_name) in WHEELS.items():
    action = bpy.data.actions[action_name]
    y_curve = next(f for f in action_curves(action)
                   if f.data_path == f'pose.bones["{bone}"].rotation_quaternion' and f.array_index == 2)
    change = y_curve.evaluate(150) - y_curve.evaluate(100)
    if abs(change) < .01:
        raise RuntimeError(f"Wheel roll direction changed: {bone}")
    source_basis = rotation @ rig.matrix_world @ rig.pose.bones[bone].matrix
    world_axis = (source_basis.to_3x3() @ Vector((0, 1, 0))).normalized()
    target = fresh[mesh_name]
    parent = target.parent
    local_axis = (parent.matrix_world.to_3x3().inverted() @ world_axis).normalized()
    axis = local_axis * (1 if change > 0 else -1)
    pivot = rotation @ center(bpy.data.objects[mesh_name])
    slug = re.sub(r"[^A-Za-z0-9]+", "_", bone).strip("_")[-36:]
    edm.scaffold_argument(
        export, f"CTRL_{argument}_{slug}_Roll", argument, slug + "_Roll", "rotation_quaternion",
        {(frame - 100) / 100: tuple(Quaternion(axis, math.pi * (frame - 100) / 100))
         for frame in (0, 50, 100, 150, 200)},
        pivot_world=pivot, parent=parent, children=(target,), rotation_space="PARENT")

# Audit the assembled render hierarchy after attaching roll controls. Non-tree
# Actions are held at argument zero while source bone Actions are compared.
geometry = edm.audit_bone_hierarchy_motion(
    tree, neutral, axis_matrix=rotation,
    frames=(0, 25, 50, 75, 100, 105, 110, 115, 120, 125, 150, 150.6, 175, 180, 190, 200),
    tolerance=.02)
if not geometry["ready"]:
    raise RuntimeError(f"Bone hierarchy differs from source: {geometry['actions']}")
print("ASSEMBLED_GEOMETRY_MAX_ERROR_M", round(geometry["max_error_m"], 5))

for name, argument, count in (("Hide Bort", 450, 6), ("Hide Cockpit", 114, 9)):
    old_action = bpy.data.actions[name]
    owners = sorted((obj for obj in originals if obj.animation_data
                     and obj.animation_data.action == old_action), key=lambda obj: obj.name)
    if len(owners) != count or any(obj.name not in fresh for obj in owners):
        raise RuntimeError(f"Legacy visibility owners changed: {name}")
    visibility = edm.plan_legacy_visibility_transfer(
        name, {obj.name: fresh[obj.name].name for obj in owners}, argument=argument)
    if len(edm.apply_legacy_visibility_transfer(visibility)["targets"]) != count:
        raise RuntimeError(f"Missing converted visibility targets: {name}")

for obj in originals:
    bpy.data.objects.remove(obj, do_unlink=True)
for old_name, obj in fresh.items():
    obj.name = old_name
scene.frame_set(100)
meshes = [obj for obj in fresh.values() if obj.type == "MESH"]
edm.scaffold_bounds(export, "MiG21MF_Bounds",
                    edm.plan_swept_bounds(meshes, (0, 100, 150, 200), padding=.1))
scene.name = "MiG21MF_EDM_Converted"
check = edm.preflight_export(str(EDM), overwrite=EDM.is_file())
if not check["ready"]:
    raise RuntimeError(f"EDM preflight failed: {check['issues']}")
bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
result = edm.smoke_test_export(str(EDM), overwrite=EDM.is_file())
if result["result"] != "FINISHED" or result["size"] < 10000:
    raise RuntimeError(f"EDM export failed: {result}")
print("CONVERSION_OK", BLEND, EDM, tree["counts"], fit["added"], result["size"])
