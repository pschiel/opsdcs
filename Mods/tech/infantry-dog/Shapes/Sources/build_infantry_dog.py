"""Build Shapes/infantry_dog.edm from the downloaded Doberman model and dog_animations.json.

Run with Blender 4.5 and the official EDM exporter:
    blender -b --python Mods/tech/infantry-dog/Shapes/Sources/build_infantry_dog.py
The download (three rigged copies of one dog) stays outside the repository; INFANTRY_DOG_SOURCE
overrides the path of its .blend. The coat texture from the download's textures folder is
written again losslessly as RGB (its alpha is unused), about 1 MiB smaller than the download's RGBA.
Writes the EDM and Textures/dog_coat.png only; no .blend is saved.

dog_animations.json holds the finished animations (9 Actions, one per DCS argument, as muted
NLA strips <arg>_dog_<name>). Argument ranges and gait rules: dcs-surface-unit references/infantry.md.
"""

import json
import os
import struct
import sys
import zlib
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix

SOURCE_DIR = Path(__file__).resolve().parent
MOD = SOURCE_DIR.parents[1]
ROOT = SOURCE_DIR.parents[4]
SOURCE = Path(os.environ.get("INFANTRY_DOG_SOURCE") or
              "D:/Blender/Animals/Doberman Dog/source/доберманblend1.blend")
COAT = SOURCE.parent.parent / "textures" / "пес1.png"
ANIMATIONS = SOURCE_DIR / "dog_animations.json"
EDM = MOD / "Shapes" / "infantry_dog.edm"
TEXTURES = MOD / "Textures"
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts/blender"))
import edm_snippets

# The download's mesh data space (dog "Plane" under "metarig") to the unit: 1 m long, facing +X,
# standing on Z = 0. Applies to the mesh and to the rig's rest pose.
TO_UNIT = Matrix((
    (-0.3457200550345278, 0.000985875797096085, 0.010235120028131501, 0.01043183331859917),
    (-0.001060128418124921, -0.34586231398856776, -0.0024943889762590733, -0.03136263945036859),
    (0.010227695772491541, -0.0025246579056378625, 0.3457124620660923, 0.47561233629584554),
    (0.0, 0.0, 0.0, 1.0),
))
MAX_INFLUENCES = 4  # EDM skinning limit per vertex
# Hit box: a box around the standing dog, turned with its body.
COLLISION_VERTS = [
    (-0.438925176858902, -0.35828709602355957, 0.0), (-0.438925176858902, -0.35828709602355957, 0.9200000166893005),
    (-0.5616508722305298, 0.07465444505214691, 0.0), (-0.5616508722305298, 0.07465444505214691, 0.9200000166893005),
    (0.5616508722305298, -0.07465444505214691, 0.0), (0.5616508722305298, -0.07465444505214691, 0.9200000166893005),
    (0.438925176858902, 0.35828709602355957, 0.0), (0.438925176858902, 0.35828709602355957, 0.9200000166893005),
]
COLLISION_FACES = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
BOUNDS_LOCATION, BOUNDS_SCALE = (0.0, 0.0, 0.53), (1.45, 1.2, 1.2)  # covers all animation states


def write_png_rgb(path, rgb):
    """Lossless 8-bit RGB PNG from rows ordered top first. Each row gets the PNG filter
    (None/Sub/Up/Average/Paeth) with the smallest absolute sum, as image libraries do."""
    height, width, _ = rgb.shape
    x = rgb.reshape(height, width * 3).astype(np.int16)
    up = np.vstack([np.zeros((1, width * 3), np.int16), x[:-1]])
    left = np.hstack([np.zeros((height, 3), np.int16), x[:, :-3]])
    up_left = np.hstack([np.zeros((height, 3), np.int16), up[:, :-3]])
    p = left + up - up_left
    pa, pb, pc = np.abs(p - left), np.abs(p - up), np.abs(p - up_left)
    paeth = np.where((pa <= pb) & (pa <= pc), left, np.where(pb <= pc, up, up_left))
    filtered = [((x - predictor) % 256).astype(np.uint8)
                for predictor in (0, left, up, (left + up) // 2, paeth)]
    cost = np.stack([np.abs(f.astype(np.int8).astype(np.int16)).sum(axis=1) for f in filtered])
    best = cost.argmin(axis=0)
    rows = np.stack(filtered)[best, np.arange(height)]
    raw = np.hstack([best.astype(np.uint8)[:, None], rows]).tobytes()

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def write_coat(path):
    """The download's coat texture without its constant alpha channel."""
    source = bpy.data.images.load(str(COAT), check_existing=False)
    width, height = source.size
    pixels = np.empty(width * height * 4, np.float32)
    source.pixels.foreach_get(pixels)  # byte image: stored values / 255, bottom row first
    bpy.data.images.remove(source)
    rgba = np.round(pixels.reshape(height, width, 4)[::-1] * 255).astype(np.uint8)
    if not (rgba[..., 3] == 255).all():
        raise RuntimeError("The coat texture's alpha is no longer constant: keep it as RGBA")
    write_png_rgb(path, rgba[..., :3])


def edm_material(name, base_color=None, image=None):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    material.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(material)
    if base_color:
        shader.inputs["Base Color"].default_value = base_color
    if image:
        texture = material.node_tree.nodes.new("ShaderNodeTexImage")
        texture.image = image
        material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
    material.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    return material


def limit_influences(mesh_obj):
    """Keep each vertex's strongest bones and renormalize their weights to 1."""
    groups = mesh_obj.vertex_groups
    for vertex in mesh_obj.data.vertices:
        ranked = sorted(((g.weight, g.group) for g in vertex.groups if g.weight > 0), reverse=True)
        kept = ranked[:MAX_INFLUENCES]
        for weight, index in ranked[MAX_INFLUENCES:]:
            groups[index].remove([vertex.index])
        total = sum(weight for weight, _ in kept)
        for weight, index in kept:
            groups[index].add([vertex.index], weight / total, "REPLACE")


def add_animations(rig):
    data = json.loads(ANIMATIONS.read_text(encoding="utf-8"))
    actions = {}
    for saved in data["actions"]:
        action = bpy.data.actions.new(saved["name"])
        action.use_fake_user = saved["fake_user"]
        for curve in saved["fcurves"]:
            fcurve = action.fcurves.new(curve["path"], index=curve["index"], action_group=curve["group"] or "")
            fcurve.keyframe_points.add(len(curve["keys"]))
            fcurve.keyframe_points.foreach_set("co", [x for key in curve["keys"] for x in key])
            for key in fcurve.keyframe_points:
                key.interpolation = "LINEAR"
            fcurve.update()
        actions[action.name] = action
    animation = rig.animation_data_create()
    for saved in data["tracks"]:  # bottom to top
        track = animation.nla_tracks.new()
        track.name = saved["name"]
        for strip_data in saved["strips"]:
            strip = track.strips.new(strip_data["name"], int(strip_data["frame_start"]), actions[strip_data["action"]])
            strip.blend_type = strip_data["blend_type"]
            strip.extrapolation = strip_data["extrapolation"]
            strip.influence = strip_data["influence"]
        track.mute = saved["mute"]
    animation.action = actions[data["active_action"]]


def build():
    if not SOURCE.is_file() or not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError(f"{SOURCE} (or INFANTRY_DOG_SOURCE) and the official ED exporter are required")
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
    body, rig = bpy.data.objects["Plane"], bpy.data.objects["metarig"]
    if len(body.data.vertices) != 2040 or len(rig.data.bones) != 31:
        raise RuntimeError("The download changed: re-inventory before building")
    for obj in [o for o in bpy.data.objects if o not in (body, rig)]:
        bpy.data.objects.remove(obj, do_unlink=True)

    # Unit space: both objects at the origin, the transform applied to mesh and rest pose.
    rig.matrix_world = Matrix.Identity(4)
    body.matrix_parent_inverse = Matrix.Identity(4)
    body.matrix_basis = Matrix.Identity(4)
    body.data.transform(TO_UNIT)
    rig.data.transform(TO_UNIT)
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
        bone.matrix_basis = Matrix.Identity(4)
    body.name, body.data.name = "Dog_Body", "Dog_Mesh"
    rig.name, rig.data.name = "Dog_Rig", "Dog_Skeleton"
    limit_influences(body)

    TEXTURES.mkdir(parents=True, exist_ok=True)
    coat_path = TEXTURES / "dog_coat.png"
    write_coat(coat_path)
    coat = bpy.data.images.load(str(coat_path), check_existing=False)
    coat.name = "dog_coat.png"
    coat.colorspace_settings.name = "sRGB"
    body.data.materials.clear()
    body.data.materials.append(edm_material("Dog_Coat", image=coat))

    shell_mesh = bpy.data.meshes.new("Dog_Collision_Shell")
    shell_mesh.from_pydata(COLLISION_VERTS, [], COLLISION_FACES)
    shell_mesh.materials.append(edm_material("Dog_Collision", base_color=(0.4, 0.2, 0.15, 1.0)))
    shell = bpy.data.objects.new("Dog_Collision_Shell", shell_mesh)
    shell.EDMProps.SPECIAL_TYPE = "COLLISION_SHELL"
    bounds = bpy.data.objects.new("Dog_Bounding_Box", None)
    bounds.empty_display_type = "CUBE"
    bounds.location, bounds.scale = BOUNDS_LOCATION, BOUNDS_SCALE
    bounds.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"

    export = bpy.data.collections.new("EXPORT")
    scene = bpy.context.scene
    scene.collection.children.link(export)
    for obj in (body, rig, shell, bounds):
        for collection in list(obj.users_collection):
            collection.objects.unlink(obj)
        export.objects.link(obj)
    for collection in [c for c in bpy.data.collections if c != export]:
        bpy.data.collections.remove(collection)

    add_animations(rig)
    scene.frame_start, scene.frame_end = 100, 200
    scene.frame_set(100)  # argument 0

    objects = list(export.objects)
    for audit in (edm_snippets.audit_materials(objects=objects), edm_snippets.audit_textures(edm_only=True),
                  edm_snippets.audit_animation(objects=objects)):
        print("Audit:", audit["counts"])
        if audit["counts"].get("error", 0):
            raise RuntimeError(f"Dog EDM audit failed: {audit}")
    preflight = edm_snippets.preflight_export(str(EDM), overwrite=EDM.exists())
    print("Export preflight:", preflight["ready"], preflight["issues"])
    if not preflight["ready"]:
        raise RuntimeError("Dog export preflight failed")
    result = bpy.ops.edm.export(filepath=str(EDM), check_existing=False)
    if result != {"FINISHED"} or not EDM.is_file() or not EDM.stat().st_size:
        raise RuntimeError(f"Dog EDM export failed: {result}")
    print(f"Exported {EDM} ({EDM.stat().st_size} bytes)")


build()
