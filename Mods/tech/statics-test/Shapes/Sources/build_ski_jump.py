"""Build a vehicle-sized ski jump as a static EDM and independent Blender source.

Run in Blender with the official ED exporter enabled:
    import os, runpy
    source = runpy.run_path(os.path.expandvars('$OPSDCS_ROOT/Mods/tech/statics-test/Shapes/Sources/build_ski_jump.py'))
    source['build'](replace_edm=True)  # update the existing mod shape

Metres: +X is the driving direction, +Y left, +Z up. The level staging deck
is 100 m above the origin; the takeoff edge stays 20 m above the origin.
The old 50 m Blender source is retained; the revised source has its own name.
"""

import os
import subprocess
import sys
import tempfile
from pathlib import Path

import bpy


ROOT = Path(os.environ['OPSDCS_ROOT'])
SHAPES = ROOT / 'Mods/tech/statics-test/Shapes'
sys.path.insert(0, str(ROOT / 'skills/dcs-edm/scripts/blender'))
import edm_snippets  # noqa: E402

WIDTH = 20.0
THICKNESS = 0.6
DECK_START = -52.0
RAMP_START = -4.0
LIP_START = 100.0
TAKEOFF = 124.0
DECK_HEIGHT = 100.0
VALLEY_HEIGHT = 16.0
TAKEOFF_HEIGHT = 20.0
RAMP_SEGMENTS = 20
LIP_SEGMENTS = 6


def material(name, color):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    shader = edm_snippets.create_material_node(mat)
    shader.inputs['Base Color'].default_value = color
    output = mat.node_tree.nodes.new('ShaderNodeOutputMaterial')
    mat.node_tree.links.new(shader.outputs['BSDF'], output.inputs['Surface'])
    mat.diffuse_color = color
    return mat


def mesh_object(collection, name, verts, faces, mat=None, special=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    if mat is not None:
        mesh.uv_layers.new(name='UVMap')
        mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if special:
        obj.EDMProps.SPECIAL_TYPE = special
    return obj


def box(collection, name, size, center, mat):
    sx, sy, sz = (n / 2 for n in size)
    cx, cy, cz = center
    verts = [(cx + x * sx, cy + y * sy, cz + z * sz)
             for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1),
             (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return mesh_object(collection, name, verts, faces, mat)


def height(x):
    if x <= RAMP_START:
        return DECK_HEIGHT
    if x <= LIP_START:
        t = (x - RAMP_START) / (LIP_START - RAMP_START)
        return DECK_HEIGHT + (VALLEY_HEIGHT - DECK_HEIGHT) * t * t * (3 - 2 * t)
    t = (x - LIP_START) / (TAKEOFF - LIP_START)
    return VALLEY_HEIGHT + (TAKEOFF_HEIGHT - VALLEY_HEIGHT) * t * t


def deck_geometry():
    # Just 27 longitudinal segments versus the loop's 768. Both joints have
    # zero slope, while the open takeoff edge rises at a 1:3 gradient.
    xs = [DECK_START, RAMP_START]
    xs.extend(RAMP_START + (LIP_START - RAMP_START) * i / RAMP_SEGMENTS
              for i in range(1, RAMP_SEGMENTS + 1))
    xs.extend(LIP_START + (TAKEOFF - LIP_START) * i / LIP_SEGMENTS
              for i in range(1, LIP_SEGMENTS + 1))
    top = [(x, y, height(x)) for x in xs for y in (-WIDTH / 2, WIDTH / 2)]
    bottom = [(x, y, z - THICKNESS) for x, y, z in top]
    offset = len(top)
    upper = [(2*i, 2*i+2, 2*i+3, 2*i+1) for i in range(len(xs)-1)]
    lower = [tuple(v + offset for v in reversed(face)) for face in upper]
    sides = []
    for i in range(len(xs)-1):
        for j in (0, 1):
            a, b = 2*i+j, 2*(i+1)+j
            side = (a, a+offset, b+offset, b)
            sides.append(side if j == 0 else tuple(reversed(side)))
    start = (0, 1, 1+offset, offset)
    end = (len(top)-2, len(top)-2+offset, len(top)-1+offset, len(top)-1)
    return top + bottom, upper + lower + sides + [start, end]


def build(replace_edm=False):
    edm = SHAPES / 'st_ski_jump.edm'
    blend = SHAPES / 'Sources/st_ski_jump_100m.blend'
    if blend.exists() or (edm.exists() and not replace_edm):
        raise FileExistsError('Ski jump output exists; move it aside or explicitly replace the EDM')
    if not hasattr(bpy.ops.edm, 'export'):
        raise RuntimeError('Official ED EDM exporter is not enabled')

    scene = bpy.data.scenes.new('PT_Ski_Jump_100m')
    bpy.context.window.scene = scene
    scene.unit_settings.system = 'METRIC'
    collection = bpy.data.collections.new('EXPORT_SKI_JUMP')
    scene.collection.children.link(collection)

    asphalt = material('st_jump_asphalt', (0.13, 0.17, 0.20, 1))
    steel = material('st_jump_support', (0.28, 0.32, 0.35, 1))
    white = material('st_jump_white', (0.88, 0.85, 0.72, 1))
    orange = material('st_jump_takeoff', (0.96, 0.39, 0.04, 1))
    verts, faces = deck_geometry()
    mesh_object(collection, 'Jump_deck', verts, faces, asphalt)
    collision = mesh_object(collection, 'Jump_collision', verts, faces,
                            special='COLLISION_SHELL')

    # The underside is open to view; freestanding legs make the staging
    # platform and descending ramp read as a supported structure.
    for x in (-45.0, -12.0, 50.0, 96.0):
        z = height(x) - THICKNESS
        for y in (-8.0, 8.0):
            box(collection, 'Jump_pillar', (0.9, 0.9, z), (x, y, z / 2), steel)

    for x in (-48.0, -8.0):
        box(collection, 'Staging_mark', (0.35, WIDTH - 1.2, 0.025),
            (x, 0, DECK_HEIGHT + 0.018), white)
    box(collection, 'Takeoff_mark', (0.35, WIDTH - 1.2, 0.025),
        (TAKEOFF - 0.35, 0, height(TAKEOFF - 0.35) + 0.018), orange)

    bounds = bpy.data.objects.new('Jump_bounds', None)
    collection.objects.link(bounds)
    bounds.empty_display_type = 'CUBE'
    bounds.location = (36, 0, 50)
    bounds.scale = (190, 26, 104)
    bounds.EDMProps.SPECIAL_TYPE = 'BOUNDING_BOX'

    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            space = area.spaces.active
            space.clip_end = 1000
            space.region_3d.view_location = (36, 0, 50)
            space.region_3d.view_distance = 240
            break

    result = bpy.ops.edm.export(filepath=str(edm), check_existing=True)
    if 'FINISHED' not in result or not edm.exists() or edm.stat().st_size == 0:
        raise RuntimeError(f'Ski jump EDM export failed: {result}')
    print('EDM', edm, edm.stat().st_size, 'bytes; deck faces', len(faces))
    collision.hide_set(True)  # Only hide after exporting the coincident shell.
    bounds.hide_set(True)

    # Save only the new scene, leaving the user's open Blender project intact.
    scratch_root = Path(os.environ['TEMP']) / 'opencode'
    with tempfile.TemporaryDirectory(dir=str(scratch_root)) as scratch:
        library = Path(scratch) / 'jump_scene.blend'
        bpy.data.libraries.write(str(library), {scene}, fake_user=True)
        code = 'import bpy; bpy.ops.wm.save_as_mainfile(filepath=' + repr(str(blend)) + ')'
        process = subprocess.run([bpy.app.binary_path, '-b', str(library),
                                  '--python-expr', code],
                                 capture_output=True, text=True, timeout=120)
        if process.returncode or not blend.exists() or blend.stat().st_size == 0:
            raise RuntimeError(f'Isolated blend save failed: {process.stderr[-2000:]}')
    print('BLEND', blend)


if __name__ == '__main__':
    build()
