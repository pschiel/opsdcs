"""Run with Blender in background; exercise damage audits on an isolated scene."""

import os
import sys
import tempfile
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(os.environ["OPSDCS_ROOT"]) / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.preferences.addon_enable(module="io_scene_edm")
mesh = bpy.data.meshes.new("damage_audit_mesh")
mesh.from_pydata([(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)],
                 [], [(0, 1, 2), (0, 2, 3)])
mesh.update()
obj = bpy.data.objects.new("Hull", mesh)
bpy.context.scene.collection.objects.link(obj)
edm.create_constant_material("HullMaterial", (0.5, 0.5, 0.5))
mat = bpy.data.materials["HullMaterial"]
mesh.materials.append(mat)
shader = next(node for node in mat.node_tree.nodes if node.bl_idname == "EdmDefaultShaderNodeType")

with tempfile.TemporaryDirectory() as temporary:
    source = bpy.data.images.new("source", width=4, height=4)
    source.filepath_raw = str(Path(temporary) / "damage.png")
    source.file_format = "PNG"
    source.save()
    for name, colorspace in (("Damage Base", "sRGB"), ("Damage Map (Non-Color)", "Non-Color")):
        image = bpy.data.images.load(source.filepath_raw, check_existing=False)
        image.colorspace_settings.name = colorspace
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        mat.node_tree.links.new(node.outputs["Color"], shader.inputs[name])

    group = obj.vertex_groups.new(name="DMG_70")
    group.add([0, 1, 2], 1.0, "REPLACE")
    before = (len(mesh.vertices), len(mesh.polygons), len(obj.vertex_groups))
    report = edm.audit_damage_setup(objects=[obj], expected_arguments=[70])
    assert report["counts"] == {"error": 0, "warning": 1, "info": 0}, report
    assert report["objects"][0]["triangles"] == {"total": 2, "assigned": 1, "unassigned": 0,
                                                     "mixed": 1, "overlapping": 0}, report
    assert report["issues"][0]["code"] == "MIXED_DAMAGE_TRIANGLES"
    assert report["objects"][0]["group_triangle_coverage"] == {70: 1}
    assert (len(mesh.vertices), len(mesh.polygons), len(obj.vertex_groups)) == before

    obj.EDMProps.DAMAGE_ARG = 71
    report = edm.audit_damage_setup(objects=[obj], expected_arguments=[70])
    codes = {issue["code"] for issue in report["issues"]}
    assert {"CONFLICTING_DAMAGE_ASSIGNMENT", "UNEXPECTED_DAMAGE_ARGUMENT"} <= codes, report
    obj.EDMProps.DAMAGE_ARG = -1
    group.add([3], 1.0, "REPLACE")
    report = edm.audit_damage_setup(objects=[obj], expected_arguments=[70])
    assert report["counts"] == {"error": 0, "warning": 0, "info": 0}, report
    assert report["objects"][0]["triangles"]["assigned"] == 2
    assert report["objects"][0]["group_triangle_coverage"] == {70: 2}

print("DAMAGE_SETUP_AUDIT_OK")
