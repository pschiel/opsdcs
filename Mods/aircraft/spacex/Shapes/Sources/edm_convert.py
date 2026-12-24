"""Shared Principled -> EDM conversion helpers for the B9/S25 build scripts.

The EDM Default material reads roughness/metallic only from a RoughMet
texture (R=AO, G=roughness, B=metallic); it has no numeric inputs. Every
source material drives Roughness and Metallic from one of: a constant,
roughness1.png directly, or roughness1.png through a 2-stop linear ColorRamp.
rmo_path() reproduces exactly that per material:
- both constant  -> 4x4 constant PNG, shared by value
- any texture    -> SIZE x SIZE map baked from roughness1.png, shared by recipe
roughness1.png is tagged sRGB in the source, so Blender's shader sees its
linearized value; the bake linearizes it the same way before the ramp.
"""
import os
import struct
import zlib
from pathlib import Path

import bpy
import numpy as np

SIZE = 1024
_gray = None
DEFAULT_SOURCE = Path("D:/Blender/Aircraft/SpaceX Starship Ship S25 & Booster 9/source/Starship S25 B9 V4.blend")


def source_blend():
    """The downloaded "Starship S25 B9 V4.blend" (booster and ship, 36 meshes), from SUPERHEAVY_SOURCE. Never saved."""
    path = os.environ.get("SUPERHEAVY_SOURCE") or str(DEFAULT_SOURCE)
    if not path or not Path(path).is_file():
        raise SystemExit("Set SUPERHEAVY_SOURCE to the downloaded 'Starship S25 B9 V4.blend' (see README.md)")
    return Path(path)


def _trace(sock):
    if not sock.links:
        return ("const", round(float(sock.default_value), 3))
    node = sock.links[0].from_node
    if node.type == "TEX_IMAGE" and node.image and node.image.name.startswith("roughness1"):
        return ("tex", None)
    if node.type == "VALTORGB":
        ramp = node.color_ramp
        if ramp.interpolation == "LINEAR" and len(ramp.elements) == 2 \
                and _trace(node.inputs["Fac"])[0] == "tex":
            a, b = ramp.elements
            return ("tex", (round(a.position, 3), round(a.color[0], 3),
                            round(b.position, 3), round(b.color[0], 3)))
    raise ValueError(f"Unsupported {sock.name} source {node.type} in {sock.node.id_data.name}")


def _gray_linear(textures):
    global _gray
    if _gray is None:
        image = bpy.data.images.load(str(textures / "roughness1.png"), check_existing=False)
        if tuple(image.size) != (SIZE, SIZE):
            image.scale(SIZE, SIZE)
        pixels = np.empty(SIZE * SIZE * 4, np.float32)
        image.pixels.foreach_get(pixels)
        bpy.data.images.remove(image)
        c = pixels.reshape(-1, 4)[:, 0]
        _gray = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return _gray


def _channel(spec, textures):
    kind, p = spec
    if kind == "const":
        return np.float32(p)
    v = _gray_linear(textures)
    if p:
        p0, c0, p1, c1 = p
        t = np.clip((v - p0) / max(p1 - p0, 1e-6), 0.0, 1.0)
        v = c0 + (c1 - c0) * t
    return v


def _tag(spec):
    kind, p = spec
    if kind == "const":
        return f"{round(p * 255):03d}"
    if not p:
        return "tex"
    return "tex" + "-".join(f"{round(x * 1000):03d}" for x in p)


def _write_constant(path, rough, metal):
    pixel = bytes((255, round(rough * 255), round(metal * 255), 255))
    raw = b"".join(b"\0" + pixel * 4 for _ in range(4))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", struct.pack(">IIBBBBB", 4, 4, 8, 6, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def _write_baked(path, rough, metal):
    n = SIZE * SIZE
    rgba = np.ones((n, 4), np.float32)
    rgba[:, 1] = np.broadcast_to(rough, (n,))
    rgba[:, 2] = np.broadcast_to(metal, (n,))
    image = bpy.data.images.new(path.stem, SIZE, SIZE, alpha=True)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def rmo_path(bsdf, textures, min_metal=0.0):
    """Return the RoughMet PNG reproducing this Principled BSDF's roughness/metallic."""
    rough = _trace(bsdf.inputs["Roughness"])
    metal = _trace(bsdf.inputs["Metallic"])
    if metal[0] == "const" and metal[1] < min_metal:
        metal = ("const", round(min_metal, 3))
    path = textures / f"RM_r{_tag(rough)}_m{_tag(metal)}.png"
    if not path.exists():
        r, m = _channel(rough, textures), _channel(metal, textures)
        if rough[0] == metal[0] == "const":
            _write_constant(path, float(r), float(m))
        else:
            _write_baked(path, r, m)
    return path


def load_image(path, colorspace="sRGB"):
    """Image whose datablock name equals the file name.

    The exporter names texture resources after the datablock (stem of
    image.name), not the file: a reused source image such as
    "sn24logov2.png.001" pointing at sn25logov2.png would export as the
    missing resource "sn24logov2".
    """
    image = bpy.data.images.get(path.name)
    if image is None or bpy.path.abspath(image.filepath).lower() != str(path).lower():
        if image is not None:
            image.name = path.name + ".src"
        image = bpy.data.images.load(str(path), check_existing=False)
        image.name = path.name
    image.colorspace_settings.name = colorspace
    return image


def check_resources(materials, textures):
    """Fail when an EDM material references a texture with no file in textures/."""
    from pathlib import Path
    files = {p.stem.lower() for p in textures.iterdir() if p.is_file()}
    missing = set()
    for material in materials:
        for node in material.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image and node.outputs[0].links:
                resource = Path(Path(node.image.name).stem).stem
                if resource.lower() not in files:
                    missing.add((material.name, resource))
    if missing:
        raise RuntimeError(f"Texture resources without a file: {sorted(missing)}")
    print("RESOURCES_OK")


def world_mesh(source):
    """Evaluated mesh (keeps Auto Smooth sharp edges) in world space.

    Mirrored objects (negative scale) need their winding reversed after the
    transform, otherwise they export inside-out.
    """
    depsgraph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(source.evaluated_get(depsgraph))
    mesh.transform(source.matrix_world)
    if source.matrix_world.determinant() < 0:
        mesh.flip_normals()
    return mesh


def move_origin(collection, height):
    """Put the EDM origin `height` m up the vehicle axis (DCS centres the external camera on it).

    The models are built with Z=0 at the vehicle base. Each top-level object of the export collection
    moves by -height in plain coordinates, without a new parent: meshes with an identity transform get
    their vertices moved, other objects (argument and pivot Empties, connectors) their location, which
    carries their children and keeps the rotation keys valid. A parent Empty instead becomes an EDM
    transform node that DCS does not apply to ground contact (FM posts grip metres too low).
    Call after everything is built, before export.
    """
    roots = [obj for obj in collection.objects if obj.parent is None]
    baked = moved = 0
    for obj in roots:
        if obj.type == "MESH" and obj.matrix_world.is_identity:
            for vertex in obj.data.vertices:
                vertex.co.z -= height
            obj.data.update()
            baked += 1
        else:
            action = obj.animation_data and obj.animation_data.action
            assert not (action and any(c.data_path == "location" for c in action.fcurves)), obj.name
            obj.location.z -= height
            moved += 1
    bpy.context.view_layer.update()
    print("ORIGIN_MOVED", height, "meshes baked", baked, "objects moved", moved)
