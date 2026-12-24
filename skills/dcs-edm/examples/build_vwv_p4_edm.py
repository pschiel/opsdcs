"""Rebuild P4 LOD0 from the untouched Tobsen Blender source.

Skill: dcs-edm (references/tobsen-legacy-to-official-edm.md).

Set P4_SOURCE_DIR to the directory containing the untouched p4_dcs.blend and
P4_OUTPUT_DIR to the installed mod's Shapes directory. Loose Blender images
live in Shapes/Sources/Textures/, extracted from the mod's Textures/p4.zip;
the ZIP remains the DCS texture mount. Run in Blender 4.5 with the official
exporter. Set EDM_REBUILD_OVERWRITE=1 to rebuild an existing generated blend.
P4_EDM_OUTPUT optionally redirects the validation EDM away from the active mod.
"""

import math
import os
import sys
import zipfile
from pathlib import Path

import bpy
from mathutils import Matrix

ROOT = Path(os.environ["P4_SOURCE_DIR"])
OUTPUT = Path(os.environ["P4_OUTPUT_DIR"])
SOURCE = ROOT / "p4_dcs.blend"
BLEND = OUTPUT / "Sources/p4_dcs-converted.blend"
EDM = Path(os.environ.get("P4_EDM_OUTPUT", str(OUTPUT / "p4_dcs.edm")))
TEXTURES = BLEND.parent / "Textures"
ARCHIVE = OUTPUT.parent / "Textures/p4.zip"
REBUILD = os.environ.get("EDM_REBUILD_OVERWRITE") == "1"
if (not SOURCE.is_file() or not OUTPUT.is_dir() or not ROOT.is_dir()
        or not ARCHIVE.is_file()
        or ROOT.resolve() == OUTPUT.resolve() or BLEND.exists() and not REBUILD):
    raise FileExistsError("Source/output missing, identical, or generated blend exists without overwrite permission")
TEXTURES.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(ARCHIVE) as archive:
    for name in ("p4.dds", "p4_normal.dds", "p4_RoughMet.dds"):
        target = TEXTURES / name
        contents = archive.read(name)
        if target.exists():
            if target.read_bytes() != contents:
                raise FileExistsError(f"Loose texture differs from mounted ZIP: {target}")
        else:
            with target.open("xb") as output:
                output.write(contents)
sys.path.insert(0, str(Path(os.environ["OPSDCS_ROOT"]) / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm
from edm_snippets.legacy_source import set_frame, set_rig_pose

BLEND.parent.mkdir(exist_ok=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
scene = bpy.context.scene
rig = bpy.data.objects["Armature"]
if edm.audit_source_format()["source_format"] != "tobsen":
    raise RuntimeError("Expected untouched Tobsen source")
for track in list(rig.animation_data.nla_tracks):
    for strip in track.strips:
        strip.action.use_fake_user = True
    rig.animation_data.nla_tracks.remove(track)

actions = {"Rear MG Turn": 0, "Rear Turret Ele": 1, "Propeller": 2}
rig.animation_data.action = bpy.data.actions["Propeller"]
set_frame(0)
set_frame(100)
neutral = edm.compose_action_neutral_pose(rig, actions, base_pose=edm.capture_rig_pose(rig))
rig.animation_data.action = None
set_rig_pose(rig, neutral)
set_frame(100)
axis = Matrix.Rotation(-math.pi / 2, 4, "Z")

selected = [obj for obj in rig.children
            if obj.type == "MESH" and obj.get("EDMRenderType") is not None
            or obj.type == "EMPTY" and obj.get("EDMEmptyType") is not None]
if len(selected) != 10:
    raise RuntimeError("Source membership changed; review export selection")
connectors = [obj for obj in selected if obj.type == "EMPTY"]
connector_plan = edm.plan_legacy_connector_orientations(connectors)
export = bpy.data.collections.new("EXPORT")
scene.collection.children.link(export)
snapshot = edm.plan_evaluated_export_snapshot(
    selected, axis_matrix=axis, roles={obj.name: "CONNECTOR" for obj in connectors},
    connector_rotations=connector_plan["rotations"], name_prefix="NEW_")
if snapshot["counts"]["invalid"]:
    raise RuntimeError(f"Snapshot failed: {snapshot['entries']}")
edm.apply_evaluated_export_snapshot(snapshot, export)
fresh = {obj.name: bpy.data.objects["NEW_" + obj.name] for obj in selected}
connector_audit = edm.audit_connector_axes(
    {obj.name: fresh[obj.name] for obj in connectors}, connector_plan["expected_axes"],
    root_rotation=Matrix.Rotation(-math.pi / 2, 4, "X"),
    connector_rotation=Matrix.Rotation(math.pi / 2, 4, "X"))
if not connector_audit["ok"]:
    raise RuntimeError(f"Connector axes differ: {connector_audit['checks']}")

bindings = {obj.name: fresh[obj.name].name for obj in selected if obj.parent_type == "BONE"}
tree = edm.plan_bone_hierarchy_transfer(
    rig, bindings, actions, neutral_pose=neutral, axis_matrix=axis)
if tree["issues"] or tree["counts"] != {"bindings": 10, "bones": 6, "actions": 4}:
    raise RuntimeError(f"Review P4 bone hierarchy: {tree['counts']} {tree['issues']}")
edm.apply_bone_hierarchy_transfer(tree, export)
fit = edm.fit_bone_hierarchy_interpolation(
    tree, neutral, axis_matrix=axis, frames=tuple(i / 2 for i in range(401)), tolerance=.01)
if fit["added"]:
    raise RuntimeError(f"P4 Actions gained unexpected keys: {fit['controls']}")
geometry = edm.audit_bone_hierarchy_motion(
    tree, neutral, axis_matrix=axis, frames=(0, 25, 50, 75, 100, 125, 150, 175, 200),
    tolerance=.01)
if not geometry["ready"]:
    raise RuntimeError(f"P4 bone hierarchy differs from source: {geometry['actions']}")

texture_plan = edm.plan_edm_material_conversion(
    {"p4": {"family": "EDM_Default_Material", "textures": {
        "Base Color": "p4.dds", "Normal (Non-Color)": "p4_normal.dds",
        "RoughMet (Non-Color)": "p4_RoughMet.dds"}}},
    texture_root=str(TEXTURES), relative_to_blend=False)
if texture_plan["counts"]["invalid"]:
    raise RuntimeError(f"Material mapping needs review: {texture_plan['entries']}")
for entry in texture_plan["entries"]:
    for assignment in entry["assignments"]:
        assignment["new_path"] = "//Textures/" + Path(assignment["new_absolute_path"]).name
edm.apply_edm_material_conversion(texture_plan)
render = [obj for obj in export.objects if obj.type == "MESH"]
edm.scaffold_bounds(export, "P4_Bounds", edm.plan_swept_bounds(render, range(0, 201, 10), padding=.15))
scene.frame_set(100)
source_collection = bpy.data.collections["Collection"]
expected_source = {obj.name for obj in selected} | {"Armature", "CENTER_TOWER"}
if {obj.name for obj in source_collection.objects} != expected_source:
    raise RuntimeError("Legacy source collection changed; review cleanup selection")
source_data = [obj.data for obj in source_collection.objects if obj.type in {"MESH", "ARMATURE"}]
for obj in list(source_collection.objects):
    if any(collection != source_collection for collection in obj.users_collection):
        raise RuntimeError(f"Legacy source object belongs to another collection: {obj.name}")
    bpy.data.objects.remove(obj, do_unlink=True)
bpy.data.collections.remove(source_collection)
for data in source_data:
    if data.users == 0:
        if isinstance(data, bpy.types.Mesh):
            bpy.data.meshes.remove(data)
        else:
            bpy.data.armatures.remove(data)
for name in ("Propeller", "Rear MG Turn", "Rear Turret Ele"):
    action = bpy.data.actions.get(name)
    if action:
        if any(obj.animation_data and obj.animation_data.action == action for obj in export.objects):
            raise RuntimeError(f"Legacy Action is still assigned to export geometry: {name}")
        bpy.data.actions.remove(action)
bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
for image in bpy.data.images:
    if image.source == "FILE" and image.filepath:
        target = TEXTURES / Path(bpy.path.abspath(image.filepath)).name
        if target.is_file():
            image.filepath = "//Textures/" + target.name
check = edm.preflight_export(str(EDM), overwrite=True)
if not check["ready"]:
    raise RuntimeError(f"EDM preflight failed: {check['issues']}")
bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
result = edm.smoke_test_export(str(EDM), overwrite=True)
if result["result"] != "FINISHED" or result["size"] < 10000:
    raise RuntimeError(f"EDM export failed: {result}")
print("P4_CONVERSION_OK", BLEND, EDM, tree["counts"], fit["added"])
