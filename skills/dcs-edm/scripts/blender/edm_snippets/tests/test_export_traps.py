"""Run with Blender in background; check the audits for silent or failing official-exporter cases.

Compared with real exports to a temporary folder: collection visibility, objects outside EXPORT,
bone children with their own Action, texture names, images behind another node, NLA tracks and
nested armatures. Cases that make the exporter fail are only audited, because a failed export can
affect the next one: Sun lamps, hidden parents and moving meshes below an armature.
"""

import os
import struct
import sys
import tempfile
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(os.environ["OPSDCS_ROOT"]) / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.preferences.addon_enable(module="io_scene_edm")
    export = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(export)
    edm.create_constant_material("Grey", (0.5, 0.5, 0.5))
    return export


def triangle(collection, name, x, parent=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, 0, 0), (x, 1, 0), (x, 0, 1)], [], [(0, 1, 2)])
    mesh.uv_layers.new(name="UVMap")
    mesh.materials.append(bpy.data.materials["Grey"])
    obj = bpy.data.objects.new(name, mesh)
    obj.parent = parent
    collection.objects.link(obj)
    return obj


def empty(collection, name, parent, bone=""):
    obj = bpy.data.objects.new(name, None)
    collection.objects.link(obj)
    obj.parent = parent
    if bone:
        obj.parent_type, obj.parent_bone = "BONE", bone
    return obj


def rig(collection):
    data = bpy.data.armatures.new("Rig")
    obj = bpy.data.objects.new("Rig", data)
    collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    data.edit_bones.new("Bone").tail = (0, 0, 1)
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def move(obj, action="12_Move"):
    obj.animation_data_create().action = bpy.data.actions.new(action)
    for frame, x in ((100, 0), (200, 1)):
        obj.location.x = x
        obj.keyframe_insert("location", frame=frame)


def pose(armature, action):
    armature.animation_data_create().action = bpy.data.actions.new(action)
    for frame, x in ((100, 0), (200, 1)):
        armature.pose.bones["Bone"].location.x = x
        armature.pose.bones["Bone"].keyframe_insert("location", frame=frame)


def texture(folder, file, name, via=None):
    path = str(Path(folder) / file)
    image = bpy.data.images.new("new", 4, 4)
    image.filepath_raw, image.file_format = path, "PNG"
    image.save()
    bpy.data.images.remove(image)
    image = bpy.data.images.load(path)
    image.name = name
    material = bpy.data.materials["Grey"]
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = next(node for node in nodes if node.bl_idname.startswith("Edm"))
    source = nodes.new("ShaderNodeTexImage")
    source.image = image
    output = source.outputs["Color"]
    if via:
        between = nodes.new(via)
        links.new(output, between.inputs["Color"])
        output = between.outputs[0]
    links.new(output, shader.inputs["Normal (Non-Color)"])


def codes(report):
    return {(issue["code"], issue.get("object")) for issue in report["issues"]}


def export(folder, name):
    path = Path(folder) / f"{name}.edm"
    assert bpy.ops.edm.export(filepath=str(path), check_existing=False) == {"FINISHED"}
    return path.read_bytes()


with tempfile.TemporaryDirectory() as folder:
    # Collection icons decide what is exported, not object hiding or the name EXPORT.
    collection = scene()
    triangle(collection, "Inside", 101).hide_set(True)
    other = bpy.data.collections.new("Reference")
    bpy.context.scene.collection.children.link(other)
    triangle(other, "Outside", 102)
    eye = bpy.data.collections.new("EyeOff")
    collection.children.link(eye)
    triangle(eye, "Hidden", 103)
    bpy.context.view_layer.layer_collection.children["EXPORT"].children["EyeOff"].hide_viewport = True
    messages = {(i["code"], i["message"].rsplit(": ", 1)[-1])
                for i in edm.preflight_export(str(Path(folder) / "new.edm"))["issues"]}
    assert ("EXPORTED_OUTSIDE_EXPORT", "Outside") in messages, messages
    assert ("EXPORT_CHILD_EXCLUDED", "EyeOff") in messages, messages
    assert ("EXPORTED_OUTSIDE_EXPORT", "Hidden") not in messages, messages
    data = export(folder, "visibility")
    assert [struct.pack("<f", x) in data for x in (101, 102, 103)] == [True, True, False]

    # A Sun or Area lamp in any visible collection makes the exporter fail.
    lamp = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    other.objects.link(lamp)
    report = edm.preflight_export(str(Path(folder) / "new.edm"))
    assert not report["ready"]
    assert ("UNSUPPORTED_LAMP", "Sun") in {(i["code"], i["message"].rsplit(": ", 1)[-1])
                                           for i in report["issues"]}, report["issues"]

    # The Action of a direct bone child is lost; an Empty in between keeps it.
    collection = scene()
    armature = rig(collection)
    control = empty(collection, "Direct", armature, "Bone")
    triangle(collection, "DirectMesh", 1, control)
    move(control)
    assert ("BONE_CHILD_ACTION_LOST", "Direct") in codes(edm.audit_animation())
    assert b"al_Direct" not in export(folder, "direct")

    collection = scene()
    armature = rig(collection)
    control = empty(collection, "Control", empty(collection, "Static", armature, "Bone"))
    triangle(collection, "ControlMesh", 1, control)
    move(control)
    assert not any(code in ("BONE_CHILD_ACTION_LOST", "MESH_UNDER_ARMATURE_ACTION")
                   for code, _ in codes(edm.audit_animation()))
    assert b"al_Control" in export(folder, "static")

    # A moving mesh anywhere below an armature is reported (the exporter raises a TypeError).
    collection = scene()
    armature = rig(collection)
    mesh = triangle(collection, "Moving", 1, empty(collection, "Static", armature, "Bone"))
    move(mesh, "12 Move part")  # the exporter accepts any leading number
    found = codes(edm.audit_animation())
    assert ("MESH_UNDER_ARMATURE_ACTION", "Moving") in found, found
    assert ("ACTION_ARGUMENT_MISSING", "Moving") not in found, found

    # A visible object with a hidden parent makes the exporter fail.
    collection = scene()
    hidden = bpy.data.collections.new("Hidden")
    collection.children.link(hidden)
    triangle(collection, "Child", 1, triangle(hidden, "Parent", 2))
    bpy.context.view_layer.layer_collection.children["EXPORT"].children["Hidden"].exclude = True
    report = edm.preflight_export(str(Path(folder) / "new.edm"))
    assert "PARENT_NOT_EXPORTED" in {i["code"] for i in report["issues"]}, report["issues"]

    # Bone keys of an armature parented to another armature's bone are exported.
    collection = scene()
    outer = rig(collection)
    inner = rig(collection)
    inner.name = "Inner"
    inner.parent, inner.parent_type, inner.parent_bone = outer, "BONE", "Bone"
    pose(inner, "14_Pose")
    triangle(collection, "InnerMesh", 1, empty(collection, "InnerStatic", inner, "Bone"))
    assert not any(code == "BONE_CHILD_ACTION_LOST" for code, _ in codes(edm.audit_animation()))
    assert b"al_Inner : Bone" in export(folder, "nested")

    # Any NLA track, also an empty one, replaces the active Action's movement.
    collection = scene()
    armature = rig(collection)
    triangle(collection, "Mesh", 1, empty(collection, "Static", armature, "Bone"))
    pose(armature, "14_Pose")
    assert b"al_Rig : Bone" in export(folder, "action")
    armature.animation_data.nla_tracks.new()
    assert ("ARMATURE_ACTION_IGNORED", "Rig") in codes(edm.audit_animation())
    assert b"al_Rig : Bone" not in export(folder, "empty_track")

    # The EDM texture name comes from the image name, without its last two suffixes.
    for file, name, resource, mismatch in (("plainaa.png", "plainaa.png", b"plainaa", False),
                                           ("filebb.png", "renamedbb", b"renamedbb", True),
                                           ("dotscc.v2.png", "dotscc.v2.png", b"dotscc", True)):
        triangle(scene(), "Mesh", 1)
        texture(folder, file, name)
        report = edm.audit_textures(edm_only=True)
        assert report["images"][0]["resource_name"].encode() == resource, report
        assert ("RESOURCE_NAME_MISMATCH" in {i["code"] for i in report["issues"]}) == mismatch, report
        data = export(folder, "texture")
        assert resource in data and b"dotscc.v2" not in data and b"filebb" not in data

    # An image behind another node is not exported.
    triangle(scene(), "Mesh", 1)
    texture(folder, "behind.png", "behind.png", "ShaderNodeNormalMap")
    report = edm.audit_materials()
    assert "INDIRECT_IMAGE_LINK" in {i["code"] for i in report["issues"]}, report["issues"]
    assert b"behind" not in export(folder, "indirect")

print("EXPORT_TRAPS_OK")
