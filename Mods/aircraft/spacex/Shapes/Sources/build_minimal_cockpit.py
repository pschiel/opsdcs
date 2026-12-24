"""Export a tiny cockpit placeholder so DCS can create a ccMainPanel context."""
from pathlib import Path
import os
import sys
import bpy

root = Path(os.environ["OPSDCS_ROOT"])
sys.path.insert(0, str(root / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm

previous = bpy.context.window.scene
previous_layer = bpy.context.window.view_layer
previous_export = bpy.data.collections.get("EXPORT")
if previous_export is not None:
    previous_export.name = "BOOSTER_EXPORT_TEMP"
scene = bpy.data.scenes.new("SuperHeavy_Cockpit_Export")
export = None
try:
    bpy.context.window.scene = scene
    bpy.context.window.view_layer = scene.view_layers[0]
    export = bpy.data.collections.new("EXPORT")
    scene.collection.children.link(export)
    # Nondegenerate bounds, safely below/behind the cockpit camera at 67 m.
    verts = [(x, y, z) for x in (-0.2, 0.2) for y in (-0.2, 0.2)
             for z in (-3.2, -2.8)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1),
             (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    mesh = bpy.data.meshes.new("Cockpit_Placeholder")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    material = bpy.data.materials.get("Cockpit_Placeholder")
    if material is None:
        material = bpy.data.materials[edm.create_constant_material(
            "Cockpit_Placeholder", (0.05, 0.05, 0.05, 1.0))["name"]]
    mesh.materials.append(material)
    obj = bpy.data.objects.new("Cockpit_Placeholder", mesh)
    export.objects.link(obj)
    path = root / "Mods/aircraft/spacex/Shapes/Cockpit_SuperHeavy.edm"
    with bpy.context.temp_override(scene=scene, view_layer=scene.view_layers[0]):
        check = edm.preflight_export(str(path), overwrite=True)
        print("PREFLIGHT", check["ready"], check["issues"])
        if not check["ready"]:
            raise RuntimeError(str(check["issues"]))
        bpy.ops.edm.export(filepath=str(path), check_existing=False)
    print("EXPORTED", path, path.stat().st_size)
finally:
    bpy.context.window.scene = previous
    bpy.context.window.view_layer = previous_layer
    bpy.data.scenes.remove(scene)
    if export is not None:
        bpy.data.collections.remove(export)
    if previous_export is not None:
        previous_export.name = "EXPORT"
