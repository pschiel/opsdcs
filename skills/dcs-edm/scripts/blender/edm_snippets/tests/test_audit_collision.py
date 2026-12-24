"""Run with Blender in background; exercise the collision report on an isolated scene."""

import os
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(os.environ["OPSDCS_ROOT"]) / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.preferences.addon_enable(module="io_scene_edm")

shell_mesh = bpy.data.meshes.new("shell_mesh")
shell_mesh.from_pydata([(0, 0, 0), (2, 0, 0), (2, 1, 0), (0, 1, 0)], [], [(0, 1, 2), (0, 2, 3)])
shell_mesh.polygons[1].material_index = 1
shell = bpy.data.objects.new("BOAT", shell_mesh)
shell.location = (1, 0, 0)
shell.EDMProps.SPECIAL_TYPE = "COLLISION_SHELL"

line_mesh = bpy.data.meshes.new("line_mesh")
line_mesh.from_pydata([(0, 0, 0), (0, 0, -1)], [(0, 1)], [])
line = bpy.data.objects.new("WHEEL_F", line_mesh)
line.EDMProps.SPECIAL_TYPE = "COLLISION_LINE"

render = bpy.data.objects.new("TURRET", bpy.data.meshes.new("render_mesh"))
for obj in (shell, line, render):
    bpy.context.scene.collection.objects.link(obj)
bpy.context.view_layer.update()

before = (len(shell_mesh.polygons), len(line_mesh.edges), shell.EDMProps.SPECIAL_TYPE)
report = edm.audit_collision(expected_names=["BOAT", "TURRET", "MISSING"])
by_name = {entry["object"]: entry for entry in report["objects"]}
assert set(by_name) == {"BOAT", "WHEEL_F"}, report
assert by_name["BOAT"]["bounds_min"] == [1.0, 0.0, 0.0], report
assert by_name["BOAT"]["size"] == [2.0, 1.0, 0.0], report
assert by_name["BOAT"]["material_indices"] == [0, 1], report
assert by_name["WHEEL_F"]["segments"] == [[[0.0, 0.0, 0.0], [0.0, 0.0, -1.0]]], report
codes = {(issue["code"], issue.get("object") or issue.get("name")) for issue in report["issues"]}
assert ("MULTI_MATERIAL_SHELL", "BOAT") in codes, report
assert ("EXPECTED_NAME_NOT_COLLISION", "TURRET") in codes, report
assert ("MISSING_COLLISION_NAME", "MISSING") in codes, report
assert ("UNLISTED_COLLISION_NAME", "WHEEL_F") in codes, report
assert ("MISSING_COLLISION_NAME", "TURRET") not in codes, report
assert (len(shell_mesh.polygons), len(line_mesh.edges), shell.EDMProps.SPECIAL_TYPE) == before

collection = bpy.data.collections.new("EXPORT")
bpy.context.scene.collection.children.link(collection)
box = edm.scaffold_collision_box(collection, "TURRET_BOX", (-1, -2, -3), (1, 2, 3))
line = edm.scaffold_collision_line(collection, "WHEEL_L", (0, 1, 0), (0, 1, -0.5))
assert box["size"] == (2.0, 4.0, 6.0) and line["length"] == 0.5, (box, line)
shell_obj = bpy.data.objects["TURRET_BOX"]
assert shell_obj.EDMProps.SPECIAL_TYPE == "COLLISION_SHELL"
assert bpy.data.objects["WHEEL_L"].EDMProps.SPECIAL_TYPE == "COLLISION_LINE"
for polygon in shell_obj.data.polygons:
    assert polygon.normal.dot(polygon.center) > 0, "box faces must point outward"
for bad in ((collection, "TURRET_BOX", (0, 0, 0), (1, 1, 1)),
            (collection, "FLAT", (0, 0, 0), (1, 1, 0))):
    try:
        edm.scaffold_collision_box(*bad)
    except ValueError:
        pass
    else:
        raise AssertionError(f"accepted {bad[1]}")
bpy.context.view_layer.update()
report = edm.audit_collision(objects=list(collection.objects), expected_names=["TURRET_BOX", "WHEEL_L"])
assert report["counts"] == {"error": 0, "warning": 0, "info": 0}, report
by_name = {entry["object"]: entry for entry in report["objects"]}
assert by_name["TURRET_BOX"]["bounds_min"] == [-1.0, -2.0, -3.0], report
assert by_name["WHEEL_L"]["segments"] == [[[0.0, 1.0, 0.0], [0.0, 1.0, -0.5]]], report

print("COLLISION_AUDIT_OK")
