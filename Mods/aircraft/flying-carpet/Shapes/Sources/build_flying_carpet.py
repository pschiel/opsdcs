"""Build Shapes/flying-carpet.edm and Shapes/Cockpit_FlyingCarpet.edm.

Run with Blender 4.5 and the official EDM exporter in background mode:
    blender -b --python Mods/aircraft/flying-carpet/Shapes/Sources/build_flying_carpet.py
Set FLYING_CARPET_EXPORT_OVERWRITE=1 to replace existing EDMs, OPSDCS_ROOT if the script is copied elsewhere,
BLENDER_ORIGINALS to another folder holding the downloads (default below).

Character: TM Phoenix v2 from `Characters/TM Phoenix v2 CSGO Terrorist`: tm_phoenix_v2.fbx posed by the
`character` section of flying_carpet_parts.json (rig transform and bone poses), baked into a mesh whose
export rig has that pose as its rest pose, plus the yaw and salute actions. Textures are the download's
PNGs, reduced by CHARACTER_TEXTURE_DIVISOR.

Gun: Fedorov-Shpagin 1922 from `Weapons/Fedorov-Shpagin Machine Gun Model 1922`: the objects of MachineGun.blend
unchanged under FS1922_AimRoot, plus the POINT_MGUN muzzle connector (`gun` in flying_carpet_parts.json). Its
textures are written from the download's maps at the sizes in GUN_TEXTURES.

TV and Atari 800 XL: from `Devices/Old TV/old_tv.glb` and `Devices/Atari 800 XL/atari_800_xl.glb`. Every mesh is a
set of GLB faces with the GLB's normals, placed by a stored matrix (`devices` in flying_carpet_parts.json); the
cockpit splits the TV controls and every Atari key into their own animated meshes. The exterior copies ride the
carpet wave and hide in the cockpit view (argument 114). The cockpit EDM holds only these two devices and is built
in an empty scene. Textures are the GLBs' images at the widths in DEVICE_TEXTURES; the TV normal map is flipped from
glTF's OpenGL to DirectX.

Carpet: `Aircraft/Flying Carpet/source/carpet-01-original.blend` with its rig and wave, turned to face +X and lifted to
stand on the ground (CARPET_TRANSFORM); the wave is retimed onto argument 500 and the carpet weights are limited to
the exporter's four bones per vertex. Its textures come from the download's `textures/` folder (CARPET_TEXTURES). The six woven bort-number
patches, which ride the carpet rig and shift their digit atlas with arguments 443-445, and the helpers (bounding box,
connectors, gear collision lines) come from the `carpet` section of flying_carpet_parts.json.
"""

import json
import math
import os
import struct
import sys
import zlib
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector

SOURCE = Path(__file__).resolve().parent
REPO = Path(os.environ.get("OPSDCS_ROOT") or SOURCE.parents[4])
ORIGINALS = Path(os.environ.get("BLENDER_ORIGINALS", "D:/Blender"))
CHARACTER = ORIGINALS / "Characters/TM Phoenix v2 CSGO Terrorist"
CARPET = ORIGINALS / "Aircraft/Flying Carpet"
PARTS = json.loads((SOURCE / "flying_carpet_parts.json").read_text(encoding="utf-8"))
TEXTURES = SOURCE.parents[1] / "Textures"
EDM = SOURCE.parent / "flying-carpet.edm"
COCKPIT_EDM = SOURCE.parent / "Cockpit_FlyingCarpet.edm"
OVERWRITE = os.environ.get("FLYING_CARPET_EXPORT_OVERWRITE") == "1"

# Original carpet -> model: -90 degrees about Z (front along +X) and 0.35 m up (the original hangs its centre at Z=0).
CARPET_TRANSFORM = Matrix(((0, 1, 0, 0), (-1, 0, 0, 0), (0, 0, 1, 0.35), (0, 0, 0, 1)))
CARPET_WAVE = ("500_Flying_Carpet_Wave", 1, 90)  # argument 500 = the original Action's frames 1..90 over frames 0..200
# EDM material: (Base Color, Normal, RoughMet) files in Textures/. The carpet's are written by write_carpet_textures();
# the tassels' are copied from the carpet download's textures/ folder.
CARPET_MATERIALS = {
    "Carpet": ("CarpetBorder.jpg", "CarpetBorderNormal.jpg", "CarpetBorder_RoughMet.png"),
    "Tassels": ("Tassels_Tassels_BaseColor.png", "Tassels_Tassels_Normal.png",
                "Tassels_Tassels_Metallic-Tassels_Tassels_Roughness@channels=.png"),
}
# Carpet textures from the download (3229 x 4450): written file: (download file, kind, width in px). The photo
# textures go to JPEG; the download's greyscale roughness becomes RoughMet with full AO (255) and no metal (0).
CARPET_TEXTURES = {
    "CarpetBorder.jpg": ("CarpetBorder.png", "color", 2048),
    "CarpetBorderNormal.jpg": ("CarpetBorderNormal.jpeg", "normal", 2048),
    "CarpetBorder_RoughMet.png": ("CarpetBorder-1@channels=G.png", "roughness", 1024),
}
BORT_ARGUMENTS = (443, 444, 445)  # one digit atlas shift per bort digit; Textures/FlyingCarpet_BortDigits.png

# EDM material name: (Base Color texture, Normal texture or None). Each texture is written to Textures/<name>.png
# from the download's PNG of the same name, without its alpha (the materials are opaque) and reduced by
# CHARACTER_TEXTURE_DIVISOR; bare_arm_133_opaque comes from bare_arm_133.png.
CHARACTER_MATERIALS = {
    "bare_arm_133": ("bare_arm_133_opaque", "bare_arm_133_normal"),
    "tm_phoenix_v2_legs_variantB": ("tm_phoenix_v2_legs_variantb_color", None),
    "tm_phoenix_v2_body_variantE": ("tm_phoenix_v2_body_variante_color", None),
    "tm_phoenix_v2_balaclava_variantA": ("tm_phoenix_v2_balaclava_varianta_color", "tm_phoenix_v2_balaclava_normal"),
    "t_base_fullfinger_glove": ("t_base_fullfinger_glove_color", "t_base_fullfinger_glove_normal"),
}
CHARACTER_TEXTURE_SOURCES = {"bare_arm_133_opaque": "bare_arm_133"}  # written name: download name
CHARACTER_TEXTURE_DIVISOR = 2  # the download's 1024 px maps at 512 px
CHARACTER_MESHES = {"tm_phoenix": "tm_phoenix_RIGGED_EDM",
                    "tm_phoenix_w_t_base_fullfinger_glove": "tm_phoenix_w_t_base_fullfinger_glove_RIGGED_EDM"}
CHARACTER_COLLECTIONS = ("TM_Phoenix_V2_RIGGED_EDM", "TM_Phoenix_V2_STATIC", "TM_Phoenix_V2_RIG_SOURCE")

GUN = ORIGINALS / "Weapons/Fedorov-Shpagin Machine Gun Model 1922"
# Texture set: (EDM material, output width in px). Each set is written as FS1922_<set>_{BaseColor,Normal,RoughMet}.png
# from the download's textures_<set> maps: Normal flipped from OpenGL to DirectX, RoughMet packed from AO (255 where
# the set has none), Roughness and Metallic.
GUN_TEXTURES = {"gun": ("GunMaterial", 1024), "bipod": ("BipodMaterial", 512), "magazine": ("MagazineMaterial", 512)}

# Texture: (GLB, GLB mesh object, Principled BSDF input its image feeds, width in px). Written to
# Textures/<name>.png at that width; the normal map is flipped to DirectX.
DEVICE_TEXTURES = {
    "OldTV_BaseColor": ("tv", "TV_TV_0", "Base Color", 2048),  # full size: small front lettering, wood grain
    "OldTV_Normal": ("tv", "TV_TV_0", "Normal", 1024),
    "OldTV_RoughMet": ("tv", "TV_TV_0", "Roughness", 1024),  # glTF occlusion/roughness/metallic = DCS RoughMet
    "Atari800XL_Case": ("atari", "Object_3", "Base Color", 2048),
    "Atari800XL_FrontCase": ("atari", "Object_7", "Base Color", 2048),
    "Atari800XL_Keyboard": ("atari", "Object_8", "Base Color", 2048),
    "Atari800XL_Labels": ("atari", "Object_4", "Base Color", 512),
}
# EDM material: (Base Color, Normal, RoughMet) textures. OldTV_LED and OldTV_Screen get extra inputs below.
DEVICE_MATERIALS = {
    "OldTV": ("OldTV_BaseColor", "OldTV_Normal", "OldTV_RoughMet"),
    "OldTV_LED": ("OldTV_BaseColor", "OldTV_Normal", "OldTV_RoughMet"),
    "OldTV_Screen": ("OldTV_Screen_Placeholder", None, None),  # the cockpit TV indicator draws over it
    "Atari800XL_Case": ("Atari800XL_Case", None, None),
    "Atari800XL_CaseBottom": ("Atari800XL_Case", None, None),
    "Atari800XL_FrontCase": ("Atari800XL_FrontCase", None, None),
    "Atari800XL_FunctionKeys": ("Atari800XL_Keyboard", None, None),
    "Atari800XL_Keyboard": ("Atari800XL_Keyboard", None, None),
    "Atari800XL_Labels": ("Atari800XL_Labels", None, None),
}
# GLBs whose meshes keep Blender's own normals (from the face smooth flags) instead of the GLB's: the split
# Atari keys need normals of their own at the cut edges.
DEVICE_OWN_NORMALS = {"atari"}
# Exterior TV controls that exist only as animated cockpit parts: exterior name -> cockpit mesh. The exterior gets
# a static copy under OldTV_Mount where the cockpit shows it at argument 0.
EXTERIOR_TV_CONTROLS = {"OldTV_ChannelHandle": "CPT_OldTV_ChannelHandle",
                        "OldTV_FineTuneHandle": "CPT_OldTV_FineTuneHandle",
                        "OldTV_ContrastKnob": "CPT_OldTV_ContrastKnob"}
LED_EMISSIVE_COLOR = (1.0, 0.03, 0.02, 1.0)  # red; OldTV_LEDAction keys its Emissive Value (argument 301 in the cockpit)

if not bpy.app.background:
    raise RuntimeError("Run this builder in background Blender; it replaces the open scene")
if not (CHARACTER / "source/tm_phoenix_v2").is_dir():
    raise FileNotFoundError(f"TM Phoenix download is missing (BLENDER_ORIGINALS): {CHARACTER}")
for target in (EDM, COCKPIT_EDM):
    if target.exists() and not OVERWRITE:
        raise FileExistsError(f"{target}: set FLYING_CARPET_EXPORT_OVERWRITE=1 to replace it")

snippets = REPO / "skills" / "dcs-edm" / "scripts" / "blender"
if not snippets.is_dir():
    raise FileNotFoundError(f"EDM helpers are missing: {snippets}")
sys.path.insert(0, str(snippets))
import edm_snippets  # noqa: E402


def image_pixels(image):
    """8-bit RGBA pixels of a loaded 8-bit image, top row first, exactly as stored."""
    import numpy as np
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    return np.rint(pixels * 255).astype(np.uint8).reshape(height, width, 4)[::-1]


def image_rgba(path):
    """8-bit RGBA pixels of an image file, top row first, exactly as stored."""
    image = bpy.data.images.load(str(path), check_existing=False)
    pixels = image_pixels(image)
    bpy.data.images.remove(image)
    return pixels


def write_png(pixels, target):
    """Write 8-bit RGB pixels (top row first) as a PNG and verify the read-back.

    Blender's own PNG writer applies the scene color transform, so this encodes the PNG directly:
    per row the filter with the smallest absolute sum, then zlib level 9.
    """
    import numpy as np
    rows = pixels[..., :3].reshape(pixels.shape[0], -1).astype(np.int16)
    left = np.zeros_like(rows)
    left[:, 3:] = rows[:, :-3]
    up = np.zeros_like(rows)
    up[1:] = rows[:-1]
    up_left = np.zeros_like(rows)
    up_left[1:, 3:] = rows[:-1, :-3]
    p = left + up - up_left
    pa, pb, pc = np.abs(p - left), np.abs(p - up), np.abs(p - up_left)
    paeth = np.where((pa <= pb) & (pa <= pc), left, np.where(pb <= pc, up, up_left))
    filtered = np.stack([rows, rows - left, rows - up, rows - (left + up) // 2, rows - paeth]).astype(np.uint8)
    best = np.abs(filtered.astype(np.int8).astype(np.int16)).sum(axis=2).argmin(axis=0)
    body = np.empty((rows.shape[0], rows.shape[1] + 1), dtype=np.uint8)
    body[:, 0] = best
    body[:, 1:] = filtered[best, np.arange(rows.shape[0])]

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", pixels.shape[1], pixels.shape[0], 8, 2, 0, 0, 0)
    target.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) +
                       chunk(b"IDAT", zlib.compress(body.tobytes(), 9)) + chunk(b"IEND", b""))
    if not np.array_equal(image_rgba(target)[..., :3], pixels[..., :3]):
        raise RuntimeError(f"{target.name}: written PNG does not read back identically")


def write_jpeg(pixels, target, quality=90):
    """Write 8-bit RGB pixels (top row first) as a JPEG through Blender's own encoder (4:2:0 chroma)."""
    import numpy as np
    height, width = pixels.shape[:2]
    image = bpy.data.images.new(target.stem, width, height, alpha=False)
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[..., :3] = pixels[..., :3] / 255
    image.pixels.foreach_set(rgba[::-1].ravel())
    image.filepath_raw, image.file_format = str(target), "JPEG"
    image.save(quality=quality)
    bpy.data.images.remove(image)


def area_resample(values, n_out, axis):
    """Average `values` along `axis` into n_out cells, each covering n_in / n_out input pixels (partial pixels
    weighted): differences of the running sum at the cell edges, linear in the pixel count."""
    import numpy as np
    values = np.moveaxis(values, axis, 0)
    n_in = values.shape[0]
    total = np.concatenate([np.zeros((1, *values.shape[1:]), np.float64), np.cumsum(values, axis=0, dtype=np.float64)])
    edges = np.arange(n_out + 1) * (n_in / n_out)
    whole = np.minimum(np.floor(edges).astype(int), n_in - 1)
    fraction = (edges - whole)[(...,) + (None,) * (values.ndim - 1)]
    at_edges = total[whole] + fraction * (total[whole + 1] - total[whole])  # running sum at fractional positions
    cells = (at_edges[1:] - at_edges[:-1]) / (n_in / n_out)
    return np.moveaxis(cells.astype(np.float32), 0, axis)


def downscale(pixels, size, kind):
    """Area-resample an 8-bit image to `size` px wide, keeping its aspect. kind: color (sRGB, averaged in linear
    light), data (averaged as stored) or normal (averaged as vectors and renormalized)."""
    import numpy as np
    height = round(pixels.shape[0] * size / pixels.shape[1])
    values = pixels[..., :3].astype(np.float32) / 255
    if kind == "color":
        values = np.where(values <= 0.04045, values / 12.92, ((values + 0.055) / 1.055) ** 2.4)
    elif kind == "normal":
        values = values * 2 - 1
    if (height, size) != pixels.shape[:2]:
        values = area_resample(area_resample(values, height, 0), size, 1)
    if kind == "color":
        values = np.where(values <= 0.0031308, values * 12.92, 1.055 * values ** (1 / 2.4) - 0.055)
    elif kind == "normal":
        values = values / np.maximum(np.linalg.norm(values, axis=2, keepdims=True), 1e-6)
        values = (values + 1) / 2
    return np.clip(np.rint(values * 255), 0, 255).astype(np.uint8)


def edm_image(name, colorspace, extension="png"):
    """Image datablock for Textures/<name>.<extension>; the datablock name sets the EDM texture name."""
    image = bpy.data.images.load(str(TEXTURES / f"{name}.{extension}"), check_existing=False)
    image.name = f"{name}.{extension}"  # Blender cuts names at 63 characters; the exporter drops the extension
    image.colorspace_settings.name = colorspace
    return image


def edm_default_material(material, base_color, normal=None, roughmet=None):
    """Replace a material's nodes with an EDM Default node fed directly by its images."""
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm_snippets.create_material_node(material)
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    for image, socket in ((base_color, "Base Color"), (normal, "Normal (Non-Color)"),
                          (roughmet, "RoughMet (Non-Color)")):
        if image:
            node = tree.nodes.new("ShaderNodeTexImage")
            node.image = image
            tree.links.new(node.outputs["Color"], shader.inputs[socket])


def remove_collection_tree(name):
    collection = bpy.data.collections.get(name)
    if not collection:
        return
    for child in list(collection.children):
        remove_collection_tree(child.name)
    for obj in list(collection.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(collection)


def purge_orphans():
    for _ in range(4):
        bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=False, do_recursive=True)


def build_character(parent):
    """TM Phoenix v2: pose the FBX, bake the posed meshes, and rebuild the rig with that pose as its rest pose."""
    data = PARTS["character"]
    for name in CHARACTER_COLLECTIONS:
        remove_collection_tree(name)
    for name in CHARACTER_MATERIALS:
        if name in bpy.data.materials:
            bpy.data.materials.remove(bpy.data.materials[name])
    for entry in data["actions"]:  # fake users keep the old ones alive and would take their names
        if entry["action"] in bpy.data.actions:
            bpy.data.actions.remove(bpy.data.actions[entry["action"]])
    purge_orphans()

    # Textures: the download's PNGs, reduced, without alpha.
    for base, normal in CHARACTER_MATERIALS.values():
        for name, kind in ((base, "color"), (normal, "normal")):
            if name:
                pixels = image_rgba(CHARACTER / "textures" / f"{CHARACTER_TEXTURE_SOURCES.get(name, name)}.png")
                write_png(downscale(pixels, pixels.shape[1] // CHARACTER_TEXTURE_DIVISOR, kind),
                          TEXTURES / f"{name}.png")

    collection = bpy.data.collections.new("TM_Phoenix_V2_RIGGED_EDM")
    parent.children.link(collection)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(CHARACTER / data["fbx"]))
    imported = {obj.name: obj for obj in bpy.data.objects if obj not in before}
    source_rig = imported["tm_phoenix_qc_skeleton"]
    source_rig.matrix_basis = Matrix(data["rig_matrix"])
    for bone, entry in data["pose"].items():
        pose_bone = source_rig.pose.bones[bone]
        pose_bone.rotation_mode = "QUATERNION"
        pose_bone.matrix_basis = Matrix.LocRotScale(Vector(entry.get("location", (0, 0, 0))),
                                                    Quaternion(entry.get("rotation", (1, 0, 0, 0))),
                                                    Vector(entry.get("scale", (1, 1, 1))))
    bpy.context.view_layer.update()

    # Export rig: same bones, rest pose = the posed source bones in world space.
    armature = bpy.data.armatures.new("TM_Phoenix_V2_ExportBones")
    rig = bpy.data.objects.new("TM_Phoenix_V2_ExportRig", armature)
    collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for bone in source_rig.data.bones:
        pose_bone = source_rig.pose.bones[bone.name]
        world = source_rig.matrix_world @ pose_bone.matrix
        edit = armature.edit_bones.new(bone.name)
        edit.head, edit.tail = (0, 0, 0), (0, 1, 0)
        edit.matrix = Matrix.LocRotScale(world.translation, world.to_quaternion(), None)  # head and roll
        edit.length = ((source_rig.matrix_world @ pose_bone.tail) - world.translation).length
        edit.use_deform, edit.use_connect = bone.use_deform, False
        edit.inherit_scale, edit.use_inherit_rotation = bone.inherit_scale, bone.use_inherit_rotation
    for bone in source_rig.data.bones:
        if bone.parent:
            armature.edit_bones[bone.name].parent = armature.edit_bones[bone.parent.name]
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone in rig.data.bones:  # the rebuilt rest pose must equal the posed source
        posed = source_rig.matrix_world @ source_rig.pose.bones[bone.name].matrix
        rest = rig.matrix_world @ bone.matrix_local
        if ((posed.translation - rest.translation).length > 1e-6 or
                posed.to_quaternion().rotation_difference(rest.to_quaternion()).angle > 1e-3):
            raise RuntimeError(f"Export rig bone {bone.name} does not match the posed source bone")

    # Meshes: the posed FBX meshes baked in world space, skinned to the export rig.
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for source_name, export_name in CHARACTER_MESHES.items():
        source = imported[source_name]
        mesh = bpy.data.meshes.new_from_object(source.evaluated_get(depsgraph), preserve_all_data_layers=True,
                                               depsgraph=depsgraph)
        mesh.transform(source.matrix_world)
        mesh.name = export_name
        obj = bpy.data.objects.new(export_name, mesh)
        collection.objects.link(obj)
        for group in source.vertex_groups:
            if group.name not in obj.vertex_groups:
                obj.vertex_groups.new(name=group.name)
        if [g.name for g in obj.vertex_groups] != [g.name for g in source.vertex_groups]:
            raise RuntimeError(f"{export_name}: vertex groups differ from the FBX")
        modifier = obj.modifiers.new("Armature", "ARMATURE")  # the exporter needs exactly this name
        modifier.object = rig
    for name, (base, normal) in CHARACTER_MATERIALS.items():
        edm_default_material(bpy.data.materials[name], edm_image(base, "sRGB"),
                             normal and edm_image(normal, "Non-Color"))

    # Arguments: one NLA strip per action; the exporter reads the action keys, not the strip timing.
    rig.animation_data_create()
    for entry in data["actions"]:
        action = bpy.data.actions.new(entry["action"])
        action.use_fake_user = entry["fake_user"]
        for curve in entry["curves"]:
            fcurve = action.fcurves.new(f'pose.bones["{curve["bone"]}"].{curve["path"]}', index=curve["index"],
                                        action_group=curve["bone"])
            fcurve.keyframe_points.add(len(curve["keys"]))
            for point, (frame, value, interpolation) in zip(fcurve.keyframe_points, curve["keys"]):
                point.co = frame, value
                point.interpolation = interpolation
            fcurve.update()
        track = rig.animation_data.nla_tracks.new()
        track.name = entry["strip"]
        strip = track.strips.new(entry["strip"], int(action.frame_range[0]), action)
        strip.name = entry["strip"]
    rig.animation_data.use_nla = True

    for obj in imported.values():
        bpy.data.objects.remove(obj, do_unlink=True)
    purge_orphans()
    return collection


def write_gun_textures(name, width):
    """FS1922_<name>_{BaseColor,Normal,RoughMet}.png at `width` px from the download's textures_<name> maps."""
    import numpy as np
    folder = GUN / "source" / f"textures_{name}"
    base = image_rgba(folder / "BaseColor.png")
    normal = image_rgba(folder / "Normal_OpenGL.png")
    rough = image_rgba(folder / "Roughness.png")[..., 0]
    metal = image_rgba(folder / "Metallic.png")[..., 0]
    ao = image_rgba(folder / "AO.png")[..., 0] if (folder / "AO.png").is_file() else np.full_like(rough, 255)
    normal = downscale(normal, width, "normal")
    normal[..., 1] = 255 - normal[..., 1]  # OpenGL (green up) -> DirectX (green down), which DCS reads
    write_png(downscale(base, width, "color"), TEXTURES / f"FS1922_{name}_BaseColor.png")
    write_png(normal, TEXTURES / f"FS1922_{name}_Normal.png")
    write_png(downscale(np.stack([ao, rough, metal], axis=2), width, "data"), TEXTURES / f"FS1922_{name}_RoughMet.png")


def build_gun(parent):
    """Fedorov-Shpagin 1922 from the download's MachineGun.blend, unchanged, under the aim root with the muzzle."""
    data = PARTS["gun"]
    remove_collection_tree("Fedorov_Shpagin_1922")
    for material, _ in GUN_TEXTURES.values():
        if material in bpy.data.materials:
            bpy.data.materials.remove(bpy.data.materials[material])
    purge_orphans()

    for name, (_, width) in GUN_TEXTURES.items():
        write_gun_textures(name, width)

    collection = bpy.data.collections.new("Fedorov_Shpagin_1922")
    parent.children.link(collection)
    with bpy.data.libraries.load(str(GUN / data["blend"]), link=False) as (source, target):
        target.collections = [data["collection"]]
    parts = list(target.collections[0].objects)
    root = bpy.data.objects.new("FS1922_AimRoot", None)
    root.location = data["root"]
    collection.objects.link(root)
    for obj in parts:
        collection.objects.link(obj)
        if obj.parent is None:
            obj.parent = root  # the download's world transform becomes the local one under the root
    bpy.data.collections.remove(target.collections[0])
    muzzle = bpy.data.objects.new("POINT_MGUN", None)
    muzzle.empty_display_type, muzzle.empty_display_size = "ARROWS", 0.09
    muzzle.location = data["muzzle"]
    muzzle.parent = root
    muzzle.EDMProps.SPECIAL_TYPE = "CONNECTOR"  # flying-carpet.lua: muzzle_pos_connector
    collection.objects.link(muzzle)

    for name, (material, _) in GUN_TEXTURES.items():
        edm_default_material(bpy.data.materials[material], edm_image(f"FS1922_{name}_BaseColor", "sRGB"),
                             edm_image(f"FS1922_{name}_Normal", "Non-Color"),
                             edm_image(f"FS1922_{name}_RoughMet", "Non-Color"))
    purge_orphans()
    return collection


def limit_weights(obj, limit=4):
    """Keep each vertex's `limit` strongest groups, normalized to 1, where it has more (the exporter takes four)."""
    groups = obj.vertex_groups
    for vertex in obj.data.vertices:
        if len(vertex.groups) <= limit:
            continue
        keep = sorted(((g.weight, g.group) for g in vertex.groups), reverse=True)[:limit]
        total = sum(weight for weight, _ in keep)
        for g in [g.group for g in vertex.groups]:
            groups[g].remove([vertex.index])
        for weight, g in keep:
            groups[g].add([vertex.index], weight / total, "REPLACE")


def bort_material(argument):
    """Woven digit patch: the BortDigits atlas through the Bort_Atlas UVs, shifted along U by `argument` (0..1)."""
    material = bpy.data.materials.new(f"FlyingCarpet_Bort_Woven_{argument}")
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm_snippets.create_material_node(material)
    shader.name = "EDM_Default_Material"
    shader.transparency = "ALPHA_BLENDING"  # only the woven digits show; the atlas background is transparent
    shader.shadow_caster = "SHADOW_CASTER_NO"
    shader.inputs["RoughMet (Non-Color)"].default_value = (1.0, 0.9, 0.0, 1.0)
    tree.links.new(shader.outputs["BSDF"], tree.nodes.new("ShaderNodeOutputMaterial").inputs["Surface"])
    uv = tree.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "Bort_Atlas"
    mapping = tree.nodes.new("ShaderNodeMapping")
    mapping.name, mapping.label = "Mapping", f"{argument}_Bort_Atlas_Shift"  # the label carries the argument
    image = tree.nodes.new("ShaderNodeTexImage")
    image.image = (bpy.data.images.get("FlyingCarpet_BortDigits.png")
                   or edm_image("FlyingCarpet_BortDigits", "sRGB"))
    tree.links.new(uv.outputs["UV"], mapping.inputs["Vector"])
    tree.links.new(mapping.outputs["Vector"], image.inputs["Vector"])
    tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])
    tree.links.new(image.outputs["Alpha"], shader.inputs["Base Alpha*"])
    action = bpy.data.actions.new(f"{argument}_Bort_Atlas_Shift")
    fcurve = action.fcurves.new('nodes["Mapping"].inputs[1].default_value', index=0)
    fcurve.keyframe_points.add(2)
    for point, (frame, value) in zip(fcurve.keyframe_points, ((100, 0.0), (200, 1.0))):
        point.co = frame, value
        point.interpolation = "LINEAR"
    tree.animation_data_create().action = action
    return material


def build_helpers(entries, collections):
    """Bounding box, connectors and collision lines from the parts data."""
    for entry in entries:
        mesh = None
        if entry["type"] == "MESH":
            mesh = bpy.data.meshes.new(entry["name"])
            mesh.from_pydata(entry["vertices"], entry["edges"], [])
        obj = bpy.data.objects.new(entry["name"], mesh)
        if entry["type"] == "EMPTY":
            obj.empty_display_type, obj.empty_display_size = entry["empty"]
        obj.matrix_basis = Matrix(entry["basis"])
        for key, value in entry["edm"].items():
            setattr(obj.EDMProps, key, value)
        collections[entry["collection"]].objects.link(obj)


def build_carpet(export):
    """The carpet download with its rig and wave, the bort patches and the helpers."""
    data = PARTS["carpet"]
    for name in CARPET_MATERIALS["Tassels"]:
        (TEXTURES / name).write_bytes((CARPET / "textures" / name).read_bytes())
    for name, (source, kind, width) in CARPET_TEXTURES.items():
        pixels = image_rgba(CARPET / "textures" / source)
        if kind == "roughness":  # greyscale roughness -> RoughMet: AO 255, roughness in G, metallic 0
            pixels = pixels.copy()
            pixels[..., 0], pixels[..., 2] = 255, 0
            pixels = downscale(pixels, width, "data")
        else:
            pixels = downscale(pixels, width, kind)
        (write_jpeg if name.endswith(".jpg") else write_png)(pixels, TEXTURES / name)
    with bpy.data.libraries.load(str(CARPET / data["blend"]), link=False) as (source, target):
        target.objects = ["Armature", "Carpet", "Sphere.001"]
    rig, carpet, tassels = target.objects
    tassels.name = "Tassels"
    for obj in (rig, carpet, tassels):
        export.objects.link(obj)
    bpy.context.view_layer.update()
    offset = Matrix.Translation(data["offset"])  # rig, carpet and tassels each sit this far forward
    for obj in (carpet, tassels):
        obj.data.transform(CARPET_TRANSFORM @ obj.matrix_world)
        obj.parent = rig
        obj.matrix_parent_inverse = Matrix.Identity(4)
        obj.matrix_basis = offset
    rig.data.transform(CARPET_TRANSFORM)
    rig.matrix_basis = offset
    # Armature.transform() changes the bones without tagging the evaluated copy: its pose (and the exporter) would
    # keep the untransformed rest pose and turn the carpet back. A pass through Edit Mode rebuilds it.
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()
    root = rig.pose.bones[0]
    if (rig.data.bones[0].head_local - root.head).length > 1e-6 and root.matrix_basis == Matrix.Identity(4):
        raise RuntimeError("The carpet rig still poses from its untransformed rest pose")
    limit_weights(carpet)
    if [m.name for m in carpet.modifiers] != ["Solidify", "Armature"] or tassels.modifiers[0].name != "Armature":
        raise RuntimeError("The carpet download's modifiers changed; the exporter needs an 'Armature' modifier")

    name, first, last = CARPET_WAVE
    wave = rig.animation_data.action
    wave.name = name
    for fcurve in wave.fcurves:
        for point in fcurve.keyframe_points:
            point.co.x = (point.co.x - first) * 200 / (last - first)
            point.interpolation = "LINEAR"
        fcurve.update()

    for material, (base, normal, roughmet) in CARPET_MATERIALS.items():
        images = [edm_image(Path(f).stem, colorspace, Path(f).suffix[1:])
                  for f, colorspace in ((base, "sRGB"), (normal, "Non-Color"), (roughmet, "Non-Color"))]
        edm_default_material(bpy.data.materials[material], *images)

    collections = {"EXPORT": export}
    for name in ("CONNECTORS", "COLLISION", "BORT_NUMBERS"):
        collections[name] = bpy.data.collections.new(name)
        export.children.link(collections[name])
    materials = {f"FlyingCarpet_Bort_Woven_{a}": bort_material(a) for a in BORT_ARGUMENTS}
    for entry in data["bort"]:
        mesh = bpy.data.meshes.new(entry["name"])
        mesh.from_pydata(entry["vertices"], [], entry["faces"])
        for layer, uvs in entry["uv"].items():
            mesh.uv_layers.new(name=layer).data.foreach_set("uv", [c for uv in uvs for c in uv])
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        mesh.materials.append(materials[entry["material"]])
        obj = bpy.data.objects.new(entry["name"], mesh)
        collections["BORT_NUMBERS"].objects.link(obj)
        for group in carpet.vertex_groups:  # same bones, same order as the carpet
            obj.vertex_groups.new(name=group.name)
        for index, weights in enumerate(entry["weights"]):
            for group, weight in weights:
                obj.vertex_groups[group].add([index], weight, "REPLACE")
        obj.parent = rig
        obj.matrix_basis = Matrix(entry["basis"])
        obj.modifiers.new("Armature", "ARMATURE").object = rig
    build_helpers(data["helpers"], collections)
    return rig


def import_glbs():
    """Import both device GLBs; returns {glb: {mesh object name: object}} and all imported objects."""
    data = PARTS["devices"]["glb"]
    meshes, imported = {}, []
    for key, relative in data.items():
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(ORIGINALS / relative))
        new = [obj for obj in bpy.data.objects if obj not in before]
        imported += new
        meshes[key] = {obj.name: obj for obj in new if obj.type == "MESH"}
    bpy.context.view_layer.update()
    return meshes, imported


def upstream_image(socket):
    """The image texture that feeds `socket`, through any converter nodes (glTF import graphs)."""
    for link in socket.links:
        node = link.from_node
        if node.type == "TEX_IMAGE":
            return node.image
        for upstream in node.inputs:
            image = upstream_image(upstream)
            if image:
                return image
    return None


def write_device_textures(glb):
    for name, (key, mesh, socket, width) in DEVICE_TEXTURES.items():
        material = glb[key][mesh].material_slots[0].material
        shader = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        kind = {"Base Color": "color", "Normal": "normal"}.get(socket, "data")
        pixels = downscale(image_pixels(upstream_image(shader.inputs[socket])), width, kind)
        if socket == "Normal":
            pixels[..., 1] = 255 - pixels[..., 1]  # glTF normal maps are OpenGL (green up); DCS reads DirectX
        write_png(pixels, TEXTURES / f"{name}.png")


def build_device_materials():
    for name, (base, normal, roughmet) in DEVICE_MATERIALS.items():
        if name in bpy.data.materials:
            bpy.data.materials.remove(bpy.data.materials[name])
        material = bpy.data.materials.new(name)
        images = {}
        for texture, colorspace in ((base, "sRGB"), (normal, "Non-Color"), (roughmet, "Non-Color")):
            if texture:
                images[texture] = (bpy.data.images.get(f"{texture}.png") if f"{texture}.png" in bpy.data.images
                                   else edm_image(texture, colorspace))
        edm_default_material(material, images[base], normal and images[normal], roughmet and images[roughmet])
        shader = next(n for n in material.node_tree.nodes if n.bl_idname.startswith("Edm"))
        shader.name = "EDM_Default_Material"  # OldTV_LEDAction keys nodes["EDM_Default_Material"]
        if name == "OldTV_LED":
            shader.inputs["Emissive"].default_value = LED_EMISSIVE_COLOR
            shader.inputs["Emissive Value"].default_value = 0.0
        if name == "OldTV_Screen":
            tree = material.node_tree
            uv = tree.nodes.new("ShaderNodeUVMap")
            uv.uv_map = "ScreenUV"
            texture = next(n for n in tree.nodes if n.type == "TEX_IMAGE")
            tree.links.new(uv.outputs["UV"], texture.inputs["Vector"])
            tree.links.new(texture.outputs["Color"], shader.inputs["Emissive"])


def build_actions(entries):
    for entry in entries:
        if entry["name"] in bpy.data.actions:
            bpy.data.actions.remove(bpy.data.actions[entry["name"]])
        action = bpy.data.actions.new(entry["name"])
        action.use_fake_user = entry["fake_user"]
        for curve in entry["curves"]:
            fcurve = action.fcurves.new(curve["path"], index=curve["index"], action_group=curve["group"] or "")
            fcurve.keyframe_points.add(len(curve["keys"]))
            for point, (frame, value, interpolation) in zip(fcurve.keyframe_points, curve["keys"]):
                point.co = frame, value
                point.interpolation = interpolation
            fcurve.update()


def device_mesh(entry, glb):
    """A mesh of the listed GLB faces in the object's own space, with the GLB's corner normals."""
    import bmesh
    import numpy as np
    data = entry["mesh"]
    source = glb[data["glb"]][data["object"]]
    keep = {index for first, last in data["faces"] for index in range(first, last + 1)}
    mesh = source.data.copy()
    mesh.name = entry["name"]
    source_normals = np.array([c.vector for c in source.data.corner_normals])
    corner = mesh.attributes.new("source_corner", "INT", "CORNER")
    corner.data.foreach_set("value", np.arange(len(mesh.loops), dtype=np.int32))
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(mesh)
    bm.free()
    if len(mesh.polygons) != len(keep):
        raise RuntimeError(f"{entry['name']}: expected {len(keep)} GLB faces, got {len(mesh.polygons)}")
    matrix = Matrix(data["matrix"]) @ source.matrix_world
    mesh.transform(matrix)
    order = np.empty(len(mesh.loops), dtype=np.int32)
    mesh.attributes["source_corner"].data.foreach_get("value", order)
    mesh.attributes.remove(mesh.attributes["source_corner"])
    if data["glb"] in DEVICE_OWN_NORMALS:
        mesh.normals_split_custom_set([(0, 0, 0)] * len(mesh.loops))
    else:
        normals = source_normals[order] @ np.array(matrix.to_3x3().inverted().transposed()).T
        normals /= np.linalg.norm(normals, axis=1, keepdims=True)
        mesh.normals_split_custom_set(normals.tolist())
    for layer, name in zip(list(mesh.uv_layers), data["uv"]):
        layer.name = name
    while len(mesh.uv_layers) > len(data["uv"]):
        mesh.uv_layers.remove(mesh.uv_layers[-1])
    if "ScreenUV" in mesh.uv_layers:  # planar over the screen: u right to left along -X, v bottom to top along Z
        co = np.array([v.co for v in mesh.vertices])
        low, high = co.min(axis=0), co.max(axis=0)
        uv = [((high[0] - co[loop.vertex_index][0]) / (high[0] - low[0]),
               (co[loop.vertex_index][2] - low[2]) / (high[2] - low[2])) for loop in mesh.loops]
        mesh.uv_layers["ScreenUV"].data.foreach_set("uv", [c for pair in uv for c in pair])
    mesh.materials.clear()
    for name in data["materials"]:
        mesh.materials.append(bpy.data.materials[name])
    mesh.polygons.foreach_set("material_index", [0] * len(mesh.polygons))
    return mesh


def build_devices(part, collections):
    """The TV and Atari objects of `part` (exterior or cockpit); `collections` maps saved collection names."""
    data = PARTS["devices"]
    glb, imported = import_glbs()
    if part == "exterior":
        write_device_textures(glb)
    build_device_materials()
    build_actions(data["actions"])
    led = bpy.data.materials["OldTV_LED"].node_tree
    led.animation_data_create().action = bpy.data.actions["OldTV_LEDAction"]
    if led.nodes["EDM_Default_Material"].inputs[12].name != "Emissive Value":
        raise RuntimeError("OldTV_LEDAction keys inputs[12], which is no longer Emissive Value")
    objects = {}
    for entry in data[part]:
        obj = bpy.data.objects.new(entry["name"], device_mesh(entry, glb) if entry["type"] == "MESH" else None)
        if entry["type"] == "EMPTY":
            obj.empty_display_type, obj.empty_display_size = entry["empty"]
        collections[entry["collection"]].objects.link(obj)
        if entry["parent"]:
            obj.parent = objects[entry["parent"]]
            if "parent_inverse" in entry:
                obj.matrix_parent_inverse = Matrix(entry["parent_inverse"])
        obj.rotation_mode = entry.get("rotation_mode", "XYZ")
        obj.matrix_basis = Matrix(entry["basis"])
        for key, value in entry.get("edm", {}).items():
            setattr(obj.EDMProps, key, value)
        if "action" in entry:
            obj.animation_data_create().action = bpy.data.actions[entry["action"]]
        objects[entry["name"]] = obj
    if part == "exterior":
        cockpit = {entry["name"]: entry for entry in data["cockpit"]}
        for name, source in EXTERIOR_TV_CONTROLS.items():
            entry, local = cockpit[source], Matrix.Identity(4)
            node = entry
            while node["name"] != "CPT_OldTV_Mount":  # the cockpit pose at argument 0, relative to the TV mount
                local = Matrix(node.get("parent_inverse", Matrix.Identity(4))) @ Matrix(node["basis"]) @ local
                node = cockpit[node["parent"]]
            obj = bpy.data.objects.new(name, device_mesh({**entry, "name": name}, glb))
            collections["OLD_TV"].objects.link(obj)
            obj.parent = objects["OldTV_Mount"]
            obj.matrix_basis = local
            objects[name] = obj
    for obj in imported:
        bpy.data.objects.remove(obj, do_unlink=True)
    purge_orphans()
    return objects


def export_edm(path, materials):
    """Audit the EXPORT collection's materials and textures, then export it alone."""
    collection = bpy.data.collections["EXPORT"]
    layers = list(bpy.context.view_layer.layer_collection.children)
    states = {layer.name: layer.exclude for layer in layers}
    try:
        for layer in layers:
            layer.exclude = layer.name != "EXPORT"
        material_audit = edm_snippets.audit_materials(objects=collection.all_objects)
        texture_audit = edm_snippets.audit_textures(materials=[bpy.data.materials[m] for m in materials], edm_only=True)
        if material_audit["counts"]["error"] or texture_audit["counts"]["error"]:
            raise RuntimeError(f"EDM source audit failed: {material_audit['issues']}, {texture_audit['issues']}")
        result = edm_snippets.smoke_test_export(str(path), overwrite=OVERWRITE)
        if result["result"] != "FINISHED" or result["preflight"]["counts"]["error"]:
            raise RuntimeError(f"{path.name} export failed: {result.get('error', result)}")
        print("PREFLIGHT", path.name, result["preflight"]["counts"],
              [issue["message"] for issue in result["preflight"]["issues"] if issue["level"] != "info"])
    finally:
        for layer in layers:
            layer.exclude = states[layer.name]
    print(f"EDM: {path} ({path.stat().st_size} bytes)")


def empty_scene():
    """A new empty scene with an EXPORT collection, frames 0..200 (argument -1..1)."""
    bpy.ops.wm.read_homefile(use_empty=True)
    collection = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(collection)
    bpy.context.scene.frame_start, bpy.context.scene.frame_end = 0, 200
    return collection


# Exterior: carpet, character, gun, TV and Atari.
export = empty_scene()
build_carpet(export)
build_character(export)
build_gun(export)
device_collections = {name: bpy.data.collections.new(name) for name in ("OLD_TV", "ATARI_800XL")}
for collection in device_collections.values():
    export.children.link(collection)
build_devices("exterior", device_collections)
bpy.context.scene.frame_set(100)
export_edm(EDM, (*CARPET_MATERIALS, *(f"FlyingCarpet_Bort_Woven_{a}" for a in BORT_ARGUMENTS), *CHARACTER_MATERIALS,
                 *(m for m, _ in GUN_TEXTURES.values()), *DEVICE_MATERIALS))

# Cockpit: only the TV and Atari.
cockpit = empty_scene()
build_devices("cockpit", {"CPT_EXPORT": cockpit})
bpy.context.scene.frame_set(100)
export_edm(COCKPIT_EDM, DEVICE_MATERIALS)
