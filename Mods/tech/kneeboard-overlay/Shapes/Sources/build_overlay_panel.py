"""Build the clipboard overlay (Shapes/Kneeboard_Clipboard.edm) from the attributed source GLB.

Run with Blender 4.5 and the official EDM exporter:
    blender -b --python Mods/tech/kneeboard-overlay/Shapes/Sources/build_overlay_panel.py
The GLB stays outside the repository; KNEEBOARD_CLIPBOARD_GLB overrides its path.
Writes the EDM and the textures only; no .blend is saved.

The source paper's front polygons receive the mfd3-replaceable material;
the rest of the clipboard retains the imported UV atlas and separate EDM maps.
"""

import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Matrix


SOURCE = Path(__file__).resolve().parent
SHAPES = SOURCE.parent
ROOT = SOURCE.parents[4]
GLB = Path(os.environ.get("KNEEBOARD_CLIPBOARD_GLB") or
           "D:/Blender/Objects/Women in Trades - In The Classroom - Clipboard/source/Clipboard.glb")
EDM = SHAPES / "Kneeboard_Clipboard.edm"
TEXTURES = SHAPES.parent / "Textures"
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts/blender"))
import edm_snippets


def edm_material(name, images):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    material.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(material)
    for socket_name, image in images.items():
        texture = material.node_tree.nodes.new("ShaderNodeTexImage")
        texture.image = image
        material.node_tree.links.new(texture.outputs["Color"], shader.inputs[socket_name])
    output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
    material.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    return material


def build():
    if not GLB.is_file() or not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError(f"{GLB} (or KNEEBOARD_CLIPBOARD_GLB) and the official ED exporter are required")
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(GLB))
    meshes = [obj for obj in bpy.data.objects if obj.type == "MESH"]
    if len(meshes) != 1 or len(meshes[0].data.polygons) != 418:
        raise RuntimeError("Unexpected clipboard GLB geometry")
    obj = meshes[0]
    mesh = obj.data
    original_material = mesh.materials[0]
    source_images = {name: bpy.data.images[name] for name in ("Image_0", "Image_1", "Image_2")}

    # Preserve the original image bytes; Blender's GLB import initially packs
    # them, but EDM references separately mounted resources by filename.
    TEXTURES.mkdir(parents=True, exist_ok=True)
    images = {}
    for source_name, filename, color_space in (
        ("Image_0", "Clipboard_BaseColor.jpg", "sRGB"),
        ("Image_1", "Clipboard_RoughMet.jpg", "Non-Color"),
        ("Image_2", "Clipboard_Normal.jpg", "Non-Color"),
    ):
        path = TEXTURES / filename
        path.write_bytes(source_images[source_name].packed_file.data)
        image = bpy.data.images.load(str(path), check_existing=False)
        image.colorspace_settings.name = color_space
        images[source_name] = image
    blank_path = TEXTURES / "Overlay_Kneeboard_Blank.png"
    blank = bpy.data.images.new("Overlay_Kneeboard_Blank", width=64, height=64, alpha=True)
    blank.pixels[:] = (0.92, 0.94, 0.91, 1.0) * (64 * 64)
    blank.filepath_raw = str(blank_path)
    blank.file_format = "PNG"
    blank.save()
    images["Blank"] = blank

    # Pinned Clipboard.glb: faces 80..109 span the front paper, including its
    # narrow folded edges. The two large central triangles alone leave the
    # source notes visible around the display.
    paper = [mesh.polygons[index] for index in range(80, 110)]
    if not all(polygon.normal.y < -0.85 for polygon in paper):
        raise RuntimeError("The clipboard's front paper faces changed")
    paper_vertices = [mesh.vertices[index].co for polygon in paper for index in polygon.vertices]
    x_min = min(vertex.x for vertex in paper_vertices)
    x_max = max(vertex.x for vertex in paper_vertices)
    z_min_paper = min(vertex.z for vertex in paper_vertices)
    z_max_paper = max(vertex.z for vertex in paper_vertices)

    # Only the paper's front faces use mfd3; its reverse and the metal clip
    # retain the source's textures and geometry.
    material = edm_material("Clipboard_Board", {
        "Base Color": images["Image_0"],
        "RoughMet (Non-Color)": images["Image_1"],
        "Normal (Non-Color)": images["Image_2"],
    })
    page = edm_material("Overlay_Kneeboard_Page", {
        "Base Color": images["Blank"],
    })
    mesh.materials.clear()
    mesh.materials.append(material)
    mesh.materials.append(page)
    uv = mesh.uv_layers.active
    for polygon in paper:
        polygon.material_index = 1
        for loop_index in polygon.loop_indices:
            vertex = mesh.vertices[mesh.loops[loop_index].vertex_index].co
            uv.data[loop_index].uv = ((vertex.x - x_min) / (x_max - x_min),
                                      (vertex.z - z_min_paper) / (z_max_paper - z_min_paper))

    # GLB front is -Y; DCS cockpit front is -X. Scale 37.14 cm to 30 cm.
    z_min = min(v.co.z for v in mesh.vertices)
    z_max = max(v.co.z for v in mesh.vertices)
    scale = 0.30 / (z_max - z_min)
    mesh.transform(Matrix.Rotation(-math.pi / 2, 4, "Z") @ Matrix.Scale(scale, 4))
    mesh.update()
    obj.name = "Kneeboard_Clipboard"
    mesh.name = obj.name
    obj.location = (0, 0, -(z_max + z_min) * scale / 2)

    # Four imported custom normals point slightly against tiny clip facets.
    # Replace only those corner normals with their polygon face normals.
    normals = [corner.vector.copy() for corner in mesh.corner_normals]
    corrected = 0
    for polygon in mesh.polygons:
        for loop_index in polygon.loop_indices:
            if normals[loop_index].dot(polygon.normal) < 0:
                normals[loop_index] = polygon.normal.copy()
                corrected += 1
    mesh.normals_split_custom_set(normals)
    print("Corrected clip normal corners:", corrected)

    # The glTF importer adds empty transform parents; the EDM export contains
    # only the mesh, so keep its evaluated placement when detaching them.
    world = obj.matrix_world.copy()
    obj.parent = None
    obj.matrix_world = world
    for empty in [candidate for candidate in bpy.data.objects if candidate.type == "EMPTY"]:
        bpy.data.objects.remove(empty, do_unlink=True)

    export = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(export)
    for collection in list(obj.users_collection):
        collection.objects.unlink(obj)
    export.objects.link(obj)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.data.materials.remove(original_material)
    for image in source_images.values():
        bpy.data.images.remove(image)

    materials = edm_snippets.audit_materials(objects=list(export.objects))
    textures = edm_snippets.audit_textures(edm_only=True)
    normals_audit = edm_snippets.audit_custom_normals(objects=list(export.objects))
    print("Material audit:", materials)
    print("Texture audit:", textures)
    print("Normals audit:", normals_audit)
    if any(audit["counts"].get("error", 0) or audit["counts"].get("warning", 0)
           for audit in (materials, textures, normals_audit)):
        raise RuntimeError("Overlay EDM audit failed")
    preflight = edm_snippets.preflight_export(str(EDM), overwrite=EDM.exists())
    print("Export preflight:", preflight)
    if not preflight["ready"]:
        raise RuntimeError("Overlay export preflight failed")
    result = bpy.ops.edm.export(filepath=str(EDM), check_existing=False)
    if result != {"FINISHED"} or not EDM.is_file() or not EDM.stat().st_size:
        raise RuntimeError(f"Clipboard EDM export failed: {result}")
    print(f"Exported {EDM} ({EDM.stat().st_size} bytes)")


build()
