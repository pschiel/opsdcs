"""Run with Blender in background; check material conversion, texture reuse, node pruning, box sizes, black materials,
DecalId and Cockpit glass without a normal map.

Success prints MATERIAL_HELPERS_OK.
"""

import importlib
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import edm_snippets as edm

DEFAULT = "EDM_Default_Material"
GLASS = "EDM_Glass_Material"
GLASS_CONTROLS = {"glass_type": "GLASS_INSTRUMENTAL", "glass_transparency": "ALPHA_BLENDING",
                  "glass_shadow_caster": "SHADOW_CASTER_NO"}


def principled(name):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    return material


def issues(spec):
    return edm.plan_edm_material_conversion(spec)["entries"][0]["issues"]


with tempfile.TemporaryDirectory() as folder:
    bpy.ops.wm.read_homefile(use_empty=True)
    path = Path(folder) / "seats.png"
    image = bpy.data.images.new("new", 4, 4)
    image.filepath_raw, image.file_format = str(path), "PNG"
    image.save()
    bpy.data.images.remove(image)

    # FBX imports name images "Diffuse.001": reusing one would export the texture as "Diffuse".
    imported = bpy.data.images.load(str(path))
    imported.name = "Diffuse.001"
    for name in ("Seats", "Roof"):
        principled(name)
    spec = {name: {"family": DEFAULT, "textures": {"Base Color": str(path)},
                   "controls": {"transparency": "Z_TEST"}} for name in ("Seats", "Roof")}
    edm.apply_edm_material_conversion(edm.plan_edm_material_conversion(spec))
    seats, roof = (edm.find_edm_nodes(bpy.data.materials[name])[0] for name in ("Seats", "Roof"))
    used = seats.inputs["Base Color"].links[0].from_node.image
    assert used != imported and used.name == "seats.png", used.name
    assert roof.inputs["Base Color"].links[0].from_node.image == used  # loaded once
    assert seats.transparency == "Z_TEST"
    edm.apply_edm_texture_assignments(edm.plan_edm_texture_assignments("Seats", {"Decal Color": str(path)}))
    assert seats.inputs["Decal Color"].links[0].from_node.image == used
    assert not edm.audit_textures(materials=[bpy.data.materials["Seats"]], edm_only=True)["counts"].get("warning")

    # Invalid choices are reported before anything changes.
    principled("Plain")
    assert issues({"Plain": {"family": DEFAULT, "base_color": (1, 1, 1), "controls": {"transparency": "NO"}}})
    assert issues({"Plain": {"family": DEFAULT, "base_color": (1, 1, 1), "controls": {"glass_type": "X"}}})
    assert issues({"Plain": {"family": DEFAULT, "base_color": (1, 1, 1), "glass_color": (1, 0, 0)}})

    # Glass filter color.
    principled("Pane")
    textures = {"Diffuse Color (Dirt)": str(path), "Diffuse Alpha*": {"path": str(path), "output": "Alpha"}}
    spec = {"Pane": {"family": GLASS, "controls": GLASS_CONTROLS, "textures": textures,
                     "glass_color": (0.5, 0.25, 0.125)}}
    edm.apply_edm_material_conversion(edm.plan_edm_material_conversion(spec))
    pane = edm.find_edm_nodes(bpy.data.materials["Pane"])[0]
    assert tuple(pane.inputs["Glass Color (Color Filter)"].default_value) == (0.5, 0.25, 0.125, 1.0)
    principled("Pane2")
    textures["Glass Color (Color Filter)"] = str(path)
    assert issues({"Pane2": {**spec["Pane"], "textures": textures}})

    # Raindrops need a normal map, but only on Cockpit glass.
    for glass_type, normal, warns in (("GLASS_COCKPIT", None, True), ("GLASS_COCKPIT", str(path), False),
                                      ("GLASS_INSTRUMENTAL", None, False)):
        name = f"Window_{glass_type}_{bool(normal)}"
        material = principled(name)
        window = {"Diffuse Color (Dirt)": str(path), "Diffuse Alpha*": {"path": str(path), "output": "Alpha"}}
        if normal:
            window["Normal/Scratches (Non-Color)"] = normal
        edm.apply_edm_material_conversion(edm.plan_edm_material_conversion(
            {name: {"family": GLASS, "controls": {**GLASS_CONTROLS, "glass_type": glass_type}, "textures": window}}))
        found = {issue["code"] for issue in edm.audit_materials(materials=[material])["issues"]}
        assert ("COCKPIT_GLASS_WITHOUT_NORMAL" in found) == warns, (glass_type, normal, found)

    # One material, a name, or a list of either.
    material = bpy.data.materials["Seats"]
    for selection in ("Seats", material, ["Seats"], [material]):
        entries = edm.plan_prune_inactive_material_nodes(selection)["entries"]
        assert [entry["material"] for entry in entries] == ["Seats"] and entries[0]["status"] == "ready"
    try:
        edm.plan_prune_inactive_material_nodes("Missing")
        raise AssertionError("A missing material was accepted")
    except ValueError:
        pass

    # The exported box has the size of the geometry.
    bpy.ops.mesh.primitive_cube_add(size=2, location=(5, 0, 0))
    plan = edm.plan_swept_bounds([bpy.context.object], [100])
    edm.scaffold_bounds(bpy.context.scene.collection, "Bounds", plan)
    bpy.context.view_layer.update()
    exporter = Path(sys.modules["io_scene_edm"].__file__).parent
    sys.path.insert(0, str(exporter))
    box = importlib.import_module("math_tools").get_aa_bb(bpy.data.objects["Bounds"])
    size = Vector(box[3:]) - Vector(box[:3])
    assert (size - Vector((2, 2, 2))).length < 1e-5, size

    # An exactly black Base Color makes the export fail; almost black works.
    for color, fails in (((0.001,) * 3, False), ((0, 0, 0), True)):
        bpy.ops.wm.read_homefile(use_empty=True)
        collection = bpy.data.collections.new("EXPORT")
        bpy.context.scene.collection.children.link(collection)
        mesh = bpy.data.meshes.new("Mesh")
        mesh.from_pydata([(0, 0, 0), (1, 0, 0), (0, 1, 0)], [], [(0, 1, 2)])
        mesh.uv_layers.new()
        collection.objects.link(bpy.data.objects.new("Mesh", mesh))
        edm.create_constant_material("Dark", color)
        mesh.materials.append(bpy.data.materials["Dark"])
        found = {issue["code"] for issue in edm.audit_materials()["issues"]}
        assert ("BLACK_BASE_COLOR" in found) == fails, found
        output = Path(folder) / f"dark_{fails}.edm"
        try:
            bpy.ops.edm.export(filepath=str(output), check_existing=False)
        except RuntimeError:
            pass
        assert output.is_file() != fails

    # DecalId reaches the EDM only from an Int input.
    for family in (DEFAULT, "EDM_Deck_Material"):
        bpy.ops.wm.read_homefile(use_empty=True)
        node = edm.create_material_node(bpy.data.materials.new("Decal"), family)
        assert node.inputs["DecalId"].bl_idname == "NodeSocketInt", family
    for socket_type, exported in (("NodeSocketInt", True), ("NodeSocketFloat", False)):
        bpy.ops.wm.read_homefile(use_empty=True)
        collection = bpy.data.collections.new("EXPORT")
        bpy.context.scene.collection.children.link(collection)
        mesh = bpy.data.meshes.new("Mesh")
        mesh.from_pydata([(0, 0, 0), (1, 0, 0), (0, 1, 0)], [], [(0, 1, 2)])
        mesh.uv_layers.new()
        collection.objects.link(bpy.data.objects.new("Mesh", mesh))
        edm.create_constant_material("Plain", (0.5, 0.5, 0.5))
        material = bpy.data.materials["Plain"]
        mesh.materials.append(material)
        node = edm.find_edm_nodes(material)[0]
        next(item for item in node.node_tree.interface.items_tree
             if item.item_type == "SOCKET" and item.name == "DecalId").socket_type = socket_type
        node.inputs["DecalId"].default_value = 3
        found = {issue["code"] for issue in edm.audit_materials()["issues"]}
        assert ("DECAL_ID_NOT_EXPORTED" in found) != exported, (socket_type, found)
        output = Path(folder) / f"decal_{exported}.edm"
        bpy.ops.edm.export(filepath=str(output), check_existing=False)
        assert (b"\0DECAL\0" in output.read_bytes()) == exported, socket_type

print("MATERIAL_HELPERS_OK")
