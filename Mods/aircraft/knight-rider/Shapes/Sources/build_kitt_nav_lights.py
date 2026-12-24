"""Navigation lights of the wings (build_kitt_wings.py): a flat round lamp on the outer panel's top, red on the left,
green on the right, like a recessed furniture light. Flat, because the top lies on the inner panel when the wing is
folded. Each lamp: the lens disc and an additive glow copy in front of it, on one argument (nav_lights).

Lens: the headlight photo, tinted inside its ring, on a glossy disc; the ring is darkened to fit the wing.
Source: <KITT_WORK>/SPM/Nav Lights/headlight_photo.png. The lens images go to the mod's Textures/.

Alone, it builds a test model: a dark slab of wing paint with the red and green lens, at the origin:
    blender -b --python-exit-code 1 --python build_kitt_nav_lights.py -- <folder>
Writes  <folder>/kitt_nav_lights_test.edm. The lamps are on argument TEST_ARG.
"""

import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCE.parents[4])))
sys.path[:0] = [str(SOURCE), str(ROOT / "skills/dcs-edm/scripts/blender")]
import build_kitt_textures as textures
import edm_snippets as edm

PHOTO = textures.WORK / "SPM" / "Nav Lights" / "headlight_photo.png"
PHOTO_CIRCLE = (212, 205, 196)  # middle x, y and radius of the lamp in the photo, pixels
PHOTO_RING = 0.88               # part of the radius inside the chrome ring: only this part is tinted
# The ring and the edge outside the lens look like the wing: one color, its paint (linear), and its satin roughness.
# Glossy, a dark ring mirrors the dark surroundings and looks black.
RING_PAINT, RING_ROUGHNESS = 0.0144, 0.35  # darker than the wing paint (0.021), so the bezel stands out a little
IMAGE_SIZE = 256

RADIUS = 0.020                  # of the lens disc
LIFT = 0.0003                   # every layer above the one below it
SEGMENTS = 32
COLORS = {"red": (1.0, 0.02, 0.01), "green": (0.02, 1.0, 0.08)}            # glow
TINTS = {"red": (1.0, 0.18, 0.15), "green": (0.18, 1.0, 0.30)}             # photo inside the ring
LENS_SHADE = 0.5  # the unlit lens is dimmer, like the unlit lamps of the wheel pods; the glow lights it
LENS_ROUGHNESS = 0.06
GLOW = 4.0                      # Emissive Value at argument 1: the lens goes nearly white, the bloom keeps the color
TEST_ARG = 635


def image_pixels(path):
    """RGBA 0..1 of an image file, top row first."""
    image = bpy.data.images.load(str(path), check_existing=False)
    image.colorspace_settings.name = "Non-Color"
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(height, width, 4)[::-1].copy()


def resample(pixels, cx, cy, radius, size):
    """A square of size pixels around a circle of the image, between the pixels (bilinear)."""
    grid = (np.arange(size) + 0.5) / size * 2 - 1
    x = np.clip(cx + grid * radius - 0.5, 0, pixels.shape[1] - 1.001)
    y = np.clip(cy + grid * radius - 0.5, 0, pixels.shape[0] - 1.001)
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = (x - x0)[None, :, None], (y - y0)[:, None, None]
    rows = pixels[y0][:, x0] * (1 - fx) + pixels[y0][:, x0 + 1] * fx
    below = pixels[y0 + 1][:, x0] * (1 - fx) + pixels[y0 + 1][:, x0 + 1] * fx
    return rows * (1 - fy) + below * fy


def write_textures():
    """Write the lens images; return their names."""
    names = {}
    photo = resample(image_pixels(PHOTO), *PHOTO_CIRCLE, IMAGE_SIZE)
    grid = (np.arange(IMAGE_SIZE) + 0.5) / IMAGE_SIZE * 2 - 1
    inside = (np.hypot(*np.meshgrid(grid, grid)) < PHOTO_RING)[..., None]
    ring = textures.srgb(RING_PAINT)
    for color, tint in TINTS.items():
        tinted = photo.copy()
        tinted[..., :3] = np.where(inside, photo[..., :3] * np.array(tint) * LENS_SHADE, ring)
        tinted[..., 3] = 1
        names["photo", color] = f"kitt_nav_photo_{color}.png"
        textures.write_pixels(names["photo", color], tinted)
    roughmet = np.empty((IMAGE_SIZE, IMAGE_SIZE, 4), dtype=np.float32)
    roughmet[...] = (1.0, RING_ROUGHNESS, 0.0, 1.0)
    roughmet[inside[..., 0], 1] = LENS_ROUGHNESS
    names["photo_roughmet"] = "kitt_rm_nav_photo.png"
    textures.write_pixels(names["photo_roughmet"], roughmet)
    return names


def image_node(tree, name, colorspace="Non-Color"):
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(str(textures.TEXTURES / name), check_existing=True)
    node.image.colorspace_settings.name = colorspace
    return node


def new_material(name, family="EDM_Default_Material"):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    material.node_tree.nodes.clear()
    shader = edm.create_material_node(material, family)
    output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
    out = shader.outputs.get("BSDF") or shader.outputs.get("Surface") or shader.outputs[0]
    material.node_tree.links.new(out, output.inputs["Surface"])
    return material, shader


def lens_material(color, names):
    """The visible lens: the tinted photo."""
    material, shader = new_material(f"Nav_Lens_photo_{color}")
    tree = material.node_tree
    tree.links.new(image_node(tree, names["photo_roughmet"]).outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
    tree.links.new(image_node(tree, names["photo", color], "sRGB").outputs["Color"], shader.inputs["Base Color"])
    return material


def glow_material(color, strength=GLOW):
    """Additive: glow = Base Color * Emissive Value * 5, value and color keyed on the argument."""
    material, shader = new_material(f"Nav_Glow_{color}_{strength:g}")
    shader.transparency = "SUM_BLENDING_SI"
    shader.inputs["Emissive"].default_value = (1, 0, 0, 1)  # not visible; black selects another shader
    value, base = shader.inputs["Emissive Value"], shader.inputs["Base Color"]
    for frame, level in ((0, 0.0), (100, 0.0), (200, strength)):
        value.default_value, base.default_value = level, (*COLORS[color], 1)
        value.keyframe_insert("default_value", frame=frame)
        base.keyframe_insert("default_value", frame=frame)
    linear(material.node_tree.animation_data.action)
    return material


def linear(action):
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for key in curve.keyframe_points:
                        key.interpolation = "LINEAR"


def disc(export, name, placement, radius, height, material, uv_scale=1.0):
    """A flat round disc at height above the surface, facing +z of placement; UVs: the image across the disc."""
    data = bmesh.new()
    uv = data.loops.layers.uv.new("UVMap")
    center = data.verts.new((0, 0, height))
    ring = [data.verts.new((radius * math.cos(a), radius * math.sin(a), height))
            for a in (2 * math.pi * i / SEGMENTS for i in range(SEGMENTS))]
    for i in range(SEGMENTS):
        face = data.faces.new((center, ring[i], ring[(i + 1) % SEGMENTS]))
        for loop in face.loops:
            co = loop.vert.co
            loop[uv].uv = (0.5 + uv_scale * co.x / (2 * radius), 0.5 + uv_scale * co.y / (2 * radius))
    data.normal_update()
    data.faces.ensure_lookup_table()
    if data.faces[0].normal.z < 0:
        for face in data.faces:
            face.normal_flip()
    obj = bpy.data.objects.new(name, bpy.data.meshes.new(name))
    data.to_mesh(obj.data)
    data.free()
    obj.data.materials.append(material)
    obj.data.transform(placement)
    export.objects.link(obj)
    return obj


def add_lamp(export, name, placement, color, names, argument, materials, glow_strength=GLOW):
    """One lamp at placement (+z away from the surface): lens and glow. Returns the meshes."""
    if ("lens", color) not in materials:
        materials["lens", color] = lens_material(color, names)
    if ("glow", color, glow_strength) not in materials:
        materials["glow", color, glow_strength] = glow_material(color, glow_strength)
    lens = disc(export, f"{name}_Lens", placement, RADIUS, LIFT, materials["lens", color])
    glow = disc(export, f"{name}_Glow", placement, RADIUS * PHOTO_RING, 2 * LIFT,
                materials["glow", color, glow_strength])
    glow.EDMProps.EMISSIVE_ARG = glow.EDMProps.COLOR_ARG = argument
    return [lens, glow]


def build_test(folder):
    bpy.ops.wm.read_homefile(use_empty=True)
    export = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(export)
    names = write_textures()
    # The slab: wing paint (build_kitt_wings.py: PAINT, SATIN), 0.6 x 0.4 m, its top at z = 0
    paint, shader = new_material("Nav_Test_Paint")
    shader.inputs["Base Color"].default_value = (0.021, 0.021, 0.021, 1)
    textures.write_color("kitt_rm_nav_test_paint.png", (1.0, 0.35, 0.0, 1.0))
    paint.node_tree.links.new(image_node(paint.node_tree, "kitt_rm_nav_test_paint.png").outputs["Color"],
                              shader.inputs["RoughMet (Non-Color)"])
    data = bmesh.new()
    bmesh.ops.create_cube(data, size=1.0)
    bmesh.ops.scale(data, vec=(0.6, 0.4, 0.02), verts=data.verts)
    bmesh.ops.translate(data, vec=(0, 0, -0.01), verts=data.verts)
    uv = data.loops.layers.uv.new("UVMap")
    for face in data.faces:
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co.x, loop.vert.co.y)
    slab = bpy.data.objects.new("Nav_Test_Slab", bpy.data.meshes.new("Nav_Test_Slab"))
    data.to_mesh(slab.data)
    data.free()
    slab.data.materials.append(paint)
    export.objects.link(slab)

    meshes, materials = [slab], {}
    for column, color in enumerate(COLORS):  # red on the left (+y)
        placement = Matrix.Translation((0, 0.08 - 0.16 * column, 0))
        meshes += add_lamp(export, f"Nav_{color}", placement, color, names, TEST_ARG, materials)
    bpy.context.view_layer.update()
    edm.scaffold_bounds(export, "Nav_Test_Bounds", edm.plan_swept_bounds(meshes, [100], padding=0.05))
    folder.mkdir(parents=True, exist_ok=True)
    result = edm.smoke_test_export(str(folder / "kitt_nav_lights_test.edm"), overwrite=True)
    for issue in result["preflight"]["issues"]:
        print("Preflight:", issue["level"], issue["code"], issue["message"])
    if result["result"] != "FINISHED" or not result["modified"]:
        raise RuntimeError(f"Export {result['result']}: {result.get('error', '')}")
    print(f"Exported {result['filepath']} ({result['size']} bytes)")


if __name__ == "__main__":
    build_test(Path(sys.argv[sys.argv.index("--") + 1]).resolve())
