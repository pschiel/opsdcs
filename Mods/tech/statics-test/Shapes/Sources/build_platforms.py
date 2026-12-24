"""Generate two independent EDMs and a Blender source for platform placement tests.

Run in Blender with the official ED exporter enabled:
    import os, runpy
    runpy.run_path(os.path.expandvars('$OPSDCS_ROOT/Mods/tech/statics-test/Shapes/Sources/build_platforms.py'), run_name='__main__')

Model coordinates are metres: +X forward, +Y left, +Z up. Outputs must not
already exist; remove or rename previous generated files before rebuilding.
"""

from pathlib import Path
import os
import sys

import bpy


ROOT = Path(os.environ['OPSDCS_ROOT'])
SHAPES = ROOT / 'Mods/tech/statics-test/Shapes'
sys.path.insert(0, str(ROOT / 'skills/dcs-edm/scripts/blender'))
import edm_snippets  # noqa: E402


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


def box(collection, name, size, center, mat=None, special=None):
    sx, sy, sz = (n / 2 for n in size)
    cx, cy, cz = center
    verts = [(cx + x * sx, cy + y * sy, cz + z * sz)
             for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1),
             (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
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


def add_collection(scene, name):
    collection = bpy.data.collections.new(name)
    scene.collection.children.link(collection)
    return collection


def road(scene):
    c = add_collection(scene, 'EXPORT_ROAD')
    asphalt = material('st_road_dark', (0.10, 0.13, 0.17, 1))
    white = material('st_road_white', (0.87, 0.86, 0.75, 1))
    yellow = material('st_road_yellow', (0.96, 0.56, 0.04, 1))
    box(c, 'Road_deck', (120, 24, 0.30), (0, 0, 0.15), asphalt)
    # Stand clear of the top surface to avoid coplanar z-fighting.
    for y in (-10.9, 10.9):
        box(c, 'Road_edge', (116, 0.18, 0.02), (0, y, 0.32), white)
    for x in range(-50, 51, 20):
        box(c, 'Road_dash', (9, 0.25, 0.02), (x, 0, 0.32), yellow)
    box(c, 'Road_contact', (120, 24, 0.30), (0, 0, 0.15), special='COLLISION_SHELL')


def offshore(scene):
    c = add_collection(scene, 'EXPORT_OFFSHORE')
    deck = material('st_offshore_deck', (0.12, 0.28, 0.32, 1))
    leg = material('st_offshore_support', (0.20, 0.23, 0.23, 1))
    marking = material('st_offshore_mark', (0.93, 0.59, 0.06, 1))
    # Deck top at 8 m above water; the support extends 12 m below sea level.
    box(c, 'Offshore_deck', (48, 48, 0.6), (0, 0, 7.7), deck)
    box(c, 'Offshore_support', (5, 5, 19.4), (0, 0, -2.0), leg)
    for x in (-19, 19):
        for y in (-19, 19):
            box(c, 'Deck_corner_mark', (4, 0.4, 0.03), (x, y, 8.035), marking)
    box(c, 'Offshore_contact', (48, 48, 0.6), (0, 0, 7.7), special='COLLISION_SHELL')


def build():
    paths = (SHAPES / 'st_road.edm', SHAPES / 'st_offshore.edm',
             SHAPES / 'st_offshore_heliport.edm',
             SHAPES / 'Sources/statics-test.blend')
    if any(p.exists() for p in paths):
        raise FileExistsError('Generated output exists; move it aside before rebuilding')
    if not hasattr(bpy.ops.edm, 'export'):
        raise RuntimeError('Official ED Blender EDM exporter is not enabled')

    # Work in a new scene: leave the user's previously open scene untouched.
    scene = bpy.data.scenes.new('Platform_Test')
    bpy.context.window.scene = scene
    scene.unit_settings.system = 'METRIC'
    road(scene)
    offshore(scene)

    layers = bpy.context.view_layer.layer_collection.children
    for path, active in zip(paths[:3],
                            ('EXPORT_ROAD', 'EXPORT_OFFSHORE', 'EXPORT_OFFSHORE')):
        for layer in layers:
            layer.exclude = layer.name != active
        result = bpy.ops.edm.export(filepath=str(path), check_existing=True)
        if 'FINISHED' not in result or not path.exists() or path.stat().st_size == 0:
            raise RuntimeError(f'EDM export failed for {path}: {result}')
        print('Exported', path, path.stat().st_size)
    for layer in layers:
        layer.exclude = layer.name != 'EXPORT_ROAD'
    bpy.ops.wm.save_as_mainfile(filepath=str(paths[3]), check_existing=True)
    print('Saved', paths[3])


if __name__ == '__main__':
    build()
