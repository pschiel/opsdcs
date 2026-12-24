"""Run with Blender in background; check the read-only custom-normal audit."""

import os
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(os.environ["OPSDCS_ROOT"]) / "skills/dcs-edm/scripts/blender"))
import edm_snippets

bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("audit_test")
mesh.from_pydata([(0, 0, 0), (1, 0, 0), (0, 1, 0)], [], [(0, 1, 2)])
mesh.update()
obj = bpy.data.objects.new("AuditTest", mesh)
bpy.context.scene.collection.objects.link(obj)
mesh.normals_split_custom_set([(0, 0, -1)] * len(mesh.loops))

result = edm_snippets.audit_custom_normals(objects=[obj])
assert result["custom_normal_meshes"] == 1
assert result["issues"][0]["code"] == "OPPOSING_CUSTOM_NORMALS"
assert result["issues"][0]["opposed"] == 3
assert mesh.has_custom_normals  # audit must leave the source intact

mesh.attributes.remove(mesh.attributes["custom_normal"])
mesh.update()
result = edm_snippets.audit_custom_normals(objects=[obj])
assert result["custom_normal_meshes"] == 0 and not result["issues"]
print("CUSTOM_NORMAL_AUDIT_OK")
