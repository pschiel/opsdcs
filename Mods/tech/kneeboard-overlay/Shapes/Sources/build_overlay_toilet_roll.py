"""Build the toilet-roll overlay (Shapes/Kneeboard_Toilet_Roll.edm) with mfd3 on the original curved and flat paper.

Run with Blender 4.5 and the official EDM exporter:
    blender -b --python Mods/tech/kneeboard-overlay/Shapes/Sources/build_overlay_toilet_roll.py
The GLB stays outside the repository; KNEEBOARD_TOILET_ROLL_GLB overrides its path.
Writes the EDM and the textures only; no .blend is saved.

The roll is 10 cm across; no extra paper geometry is attached.
"""

import math
import os
import struct
import sys
import zlib
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector


SOURCE = Path(__file__).resolve().parent
SHAPES = SOURCE.parent
ROOT = SOURCE.parents[4]
GLB = Path(os.environ.get("KNEEBOARD_TOILET_ROLL_GLB") or
           "D:/Blender/Objects/Toilet Paper Holder/toilet_paper_holder_-_12mb.glb")
EDM = SHAPES / "Kneeboard_Toilet_Roll.edm"
TEXTURES = SHAPES.parent / "Textures"
# The GLB's maps are 2048²; for a 10 cm cockpit prop, 512² looks the same and is 1/10 the size.
TEXTURE_SIZE = 512
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts/blender"))
import edm_snippets


def downscaled(image, normal_map):
    """8-bit RGB rows, top first: each output pixel averages a square block of the source."""
    width, height = image.size
    pixels = np.empty(width * height * 4, np.float32)
    image.pixels.foreach_get(pixels)  # byte images: stored values / 255, bottom row first
    rgb = pixels.reshape(height, width, 4)[::-1, :, :3]
    block = width // TEXTURE_SIZE
    rgb = rgb.reshape(TEXTURE_SIZE, block, TEXTURE_SIZE, block, 3).mean(axis=(1, 3))
    if normal_map:
        # Averaging shortens the normals and flattens the surface: rescale to unit length.
        vectors = rgb * 2 - 1
        vectors /= np.maximum(np.linalg.norm(vectors, axis=-1, keepdims=True), 1e-6)
        rgb = (vectors + 1) / 2
    return np.clip(np.round(rgb * 255), 0, 255).astype(np.uint8)


def write_png(path, rgb):
    """Write an 8-bit RGB PNG (color type 2) from rows ordered top first."""
    height, width, _ = rgb.shape
    raw = b"".join(b"\0" + row.tobytes() for row in rgb)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def material(name, images):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(mat)
    for socket_name, image in images.items():
        texture = mat.node_tree.nodes.new("ShaderNodeTexImage")
        texture.image = image
        mat.node_tree.links.new(texture.outputs["Color"], shader.inputs[socket_name])
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    return mat


def build():
    if not GLB.is_file() or not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError(f"{GLB} (or KNEEBOARD_TOILET_ROLL_GLB) and the official ED exporter are required")
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(GLB))
    names = ("Sweep__0", "Cylinder__0", "Cylinder_1__0", "Disc__0")
    if not all(bpy.data.objects.get(name) is not None for name in names):
        raise RuntimeError("Unexpected toilet-roll GLB objects")
    meshes = [bpy.data.objects[name] for name in names]
    roll, sheet = bpy.data.objects["Cylinder__0"], bpy.data.objects["Cylinder_1__0"]
    if len(sheet.data.polygons) != 2 or len(sheet.data.vertices) != 4:
        raise RuntimeError("Expected a single flat hanging paper sheet")
    original_material = roll.data.materials[0]
    source_images = {name: bpy.data.images[name] for name in ("Image_0", "Image_1", "Image_2")}

    TEXTURES.mkdir(parents=True, exist_ok=True)
    images = {}
    for source_name, filename, color_space in (
        ("Image_0", "ToiletHolder_BaseColor.png", "sRGB"),
        ("Image_1", "ToiletHolder_RoughMet.png", "Non-Color"),
        ("Image_2", "ToiletHolder_Normal.png", "Non-Color"),
    ):
        path = TEXTURES / filename
        write_png(path, downscaled(source_images[source_name], normal_map=source_name == "Image_2"))
        image = bpy.data.images.load(str(path), check_existing=False)
        image.colorspace_settings.name = color_space
        images[source_name] = image

    blank_path = TEXTURES / "ToiletHolder_Kneeboard_Blank.png"
    blank = bpy.data.images.new("ToiletHolder_Kneeboard_Blank", width=64, height=64, alpha=True)
    blank.pixels[:] = (0.94, 0.94, 0.91, 1.0) * (64 * 64)
    blank.filepath_raw = str(blank_path)
    blank.file_format = "PNG"
    blank.save()
    images["Blank"] = blank

    shell = material("ToiletHolder_Model", {
        "Base Color": images["Image_0"],
        "RoughMet (Non-Color)": images["Image_1"],
        "Normal (Non-Color)": images["Image_2"],
    })
    page_mat = material("ToiletHolder_Kneeboard_Page", {"Base Color": blank})

    # Imported source units are approximately millimetres. Set the measured
    # roll diameter to 10 cm; retain its original hanging paper length.
    roll_world = [roll.matrix_world @ vertex.co for vertex in roll.data.vertices]
    diameter = max(max(v[i] for v in roll_world) - min(v[i] for v in roll_world)
                   for i in (0, 2))
    scale = 0.10 / diameter
    sheet_world = [sheet.matrix_world @ vertex.co for vertex in sheet.data.vertices]
    paper_y_min = min(v.y for v in sheet_world)
    paper_y_max = max(v.y for v in sheet_world)
    paper_bottom = min(v.z for v in sheet_world)

    # The pinned GLB's exterior front/top arc is one strip of 18 triangles.
    # Stop where the roll reaches its front tangent, then map the original
    # flat sheet upward from its bottom to that seam. No geometry is appended.
    roll_cx = (min(v.x for v in roll_world) + max(v.x for v in roll_world)) / 2
    roll_cz = (min(v.z for v in roll_world) + max(v.z for v in roll_world)) / 2
    curved_faces = []
    for polygon in roll.data.polygons:
        centre = roll.matrix_world @ polygon.center
        normal = roll.matrix_world.to_3x3() @ polygon.normal
        radius = math.hypot(centre.x - roll_cx, centre.z - roll_cz)
        if (polygon.area > 1200 and radius > 90 and centre.x >= roll_cx
                and centre.z >= roll_cz and normal.x > 0 and normal.z > 0):
            curved_faces.append(polygon)
    if len(curved_faces) != 18:
        raise RuntimeError(f"Expected 18 source front-roll triangles, found {len(curved_faces)}")
    curved_ids = [polygon.index for polygon in curved_faces]
    curved_verts = [roll.matrix_world @ roll.data.vertices[index].co
                    for polygon in curved_faces for index in polygon.vertices]
    paper_top = min(v.z for v in curved_verts)
    for vertex in sheet.data.vertices:
        if vertex.co.z > -50:
            vertex.co.z = paper_top - sheet.matrix_world.translation.z
    sheet.data.update()

    radius = diameter / 2
    angle_at_seam = math.atan2(paper_top - roll_cz, curved_verts[-1].x - roll_cx)
    angle_at_top = max(math.atan2(v.z - roll_cz, v.x - roll_cx) for v in curved_verts)
    flat_height = paper_top - paper_bottom
    total_height = flat_height + radius * (angle_at_top - angle_at_seam)
    for polygon in curved_faces:
        for loop_index in polygon.loop_indices:
            vertex = roll.matrix_world @ roll.data.vertices[roll.data.loops[loop_index].vertex_index].co
            angle = math.atan2(vertex.z - roll_cz, vertex.x - roll_cx)
            roll.data.uv_layers.active.data[loop_index].uv = (
                (vertex.y - paper_y_min) / (paper_y_max - paper_y_min),
                (flat_height + radius * (angle - angle_at_seam)) / total_height,
            )
    for polygon in sheet.data.polygons:
        for loop_index in polygon.loop_indices:
            vertex = sheet.matrix_world @ sheet.data.vertices[sheet.data.loops[loop_index].vertex_index].co
            sheet.data.uv_layers.active.data[loop_index].uv = (
                (vertex.y - paper_y_min) / (paper_y_max - paper_y_min),
                (vertex.z - paper_bottom) / total_height,
            )

    # The source paper faces +X. Rotate 180 degrees about +Z to face the pilot
    # (-X), and keep the model origin near the exposed paper's centre.
    centre = Vector((sheet_world[0].x, (paper_y_min + paper_y_max) / 2,
                     (paper_bottom + paper_top) / 2))
    world_to_cockpit = (Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(scale, 4)
                        @ Matrix.Translation(-centre))
    for obj in meshes:
        source_matrix = obj.matrix_world.copy()
        obj.data.transform(world_to_cockpit @ source_matrix)
        obj.parent = None
        obj.matrix_world = Matrix.Identity(4)
        obj.data.materials.clear()
        obj.data.materials.append(page_mat if obj == sheet else shell)
        if obj == roll:
            obj.data.materials.append(page_mat)
            for index in curved_ids:
                obj.data.polygons[index].material_index = 1
        obj.name = "ToiletHolder_" + obj.name

    for empty in [obj for obj in bpy.data.objects if obj.type == "EMPTY"]:
        bpy.data.objects.remove(empty, do_unlink=True)
    bpy.data.materials.remove(original_material)
    for image in source_images.values():
        bpy.data.images.remove(image)

    export = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(export)
    for obj in meshes:
        for collection in list(obj.users_collection):
            collection.objects.unlink(obj)
        export.objects.link(obj)
    bpy.context.scene.unit_settings.system = "METRIC"

    materials = edm_snippets.audit_materials(objects=list(export.objects))
    textures = edm_snippets.audit_textures(edm_only=True)
    normals = edm_snippets.audit_custom_normals(objects=list(export.objects))
    print("Material audit:", materials)
    print("Texture audit:", textures)
    print("Normals audit:", normals)
    if any(audit["counts"].get("error", 0) or audit["counts"].get("warning", 0)
           for audit in (materials, textures, normals)):
        raise RuntimeError("Toilet-roll EDM audit failed")
    preflight = edm_snippets.preflight_export(str(EDM), overwrite=EDM.exists())
    print("Export preflight:", preflight)
    if not preflight["ready"]:
        raise RuntimeError("Toilet-roll export preflight failed")
    result = bpy.ops.edm.export(filepath=str(EDM), check_existing=False)
    if result != {"FINISHED"} or not EDM.is_file() or not EDM.stat().st_size:
        raise RuntimeError(f"Toilet-roll EDM export failed: {result}")
    print(f"Exported {EDM} ({EDM.stat().st_size} bytes)")


build()
