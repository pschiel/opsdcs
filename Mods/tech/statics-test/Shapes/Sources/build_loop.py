"""Build a 2 km vertical Hot Wheels-style road loop as an EDM static.

Run from Blender with the official ED exporter enabled:
    import os, runpy
    runpy.run_path(os.path.expandvars('$OPSDCS_ROOT/Mods/tech/statics-test/Shapes/Sources/build_loop.py'), run_name='__main__')

The source blend and EDM are new files; existing outputs are not overwritten.
Coordinates are metres, +X along the approach, +Y left, +Z up.
"""

import math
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

RADIUS = 1000.0                 # 2 km total height
LOOP_SEGMENTS = 512             # angular step 0.703125 degrees; 1.9 cm sagitta
APPROACH_SEGMENTS = 128         # per straight approach
APPROACH_LENGTH = 4000.0        # per side
BOTTOM_SEPARATION = 0.0         # entry and exit are abreast, not staggered
LANE_SHIFT = 124.0              # two 120 m lanes with a 4 m clearance
WIDTH_SEGMENTS = 4              # 120 m wide; 30 m lateral spacing
WIDTH = 120.0
THICKNESS = 0.6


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


def centerline():
    """One unbroken path: separated bottom lanes and an inverted top."""
    samples = []
    for i in range(APPROACH_SEGMENTS):
        x = -BOTTOM_SEPARATION / 2 - APPROACH_LENGTH * (1 - i / APPROACH_SEGMENTS)
        samples.append((x, -LANE_SHIFT / 2, 0.0, 0.0, 1.0, 0.0,
                        0.0, 0.0, 1.0))  # position, lateral vector, surface normal

    for i in range(LOOP_SEGMENTS + 1):
        turn = i / LOOP_SEGMENTS
        theta = -math.pi / 2 + 2 * math.pi * turn
        x = RADIUS * math.cos(theta) + BOTTOM_SEPARATION * (turn - 0.5)
        y = LANE_SHIFT * (3 * turn * turn - 2 * turn * turn * turn - 0.5)
        z = RADIUS * (1 + math.sin(theta))
        dx = -RADIUS * math.sin(theta) + BOTTOM_SEPARATION / (2 * math.pi)
        dy = LANE_SHIFT * 6 * turn * (1 - turn) / (2 * math.pi)
        dz = RADIUS * math.cos(theta)
        planar = math.hypot(dx, dz)
        length = math.sqrt(dx * dx + dy * dy + dz * dz)
        tx, ty, tz = dx / length, dy / length, dz / length
        nx, nz = -dz / planar, dx / planar
        # Lateral is normal cross tangent; width stays perpendicular to travel.
        lx, ly, lz = -nz * ty, nz * tx - nx * tz, nx * ty
        samples.append((x, y, z, lx, ly, lz, nx, 0.0, nz))

    for i in range(1, APPROACH_SEGMENTS + 1):
        x = BOTTOM_SEPARATION / 2 + APPROACH_LENGTH * i / APPROACH_SEGMENTS
        samples.append((x, LANE_SHIFT / 2, 0.0, 0.0, 1.0, 0.0,
                        0.0, 0.0, 1.0))
    return samples


def create_mesh(collection, name, verts, faces, mats=(), special=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    if mats:
        mesh.uv_layers.new(name='UVMap')
        for mat in mats:
            mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if special:
        obj.EDMProps.SPECIAL_TYPE = special
    return obj


def make_track(collection):
    samples = centerline()
    lateral = WIDTH_SEGMENTS + 1
    def idx(i, j):
        return i * lateral + j

    top = [(x + lx * WIDTH * (j / WIDTH_SEGMENTS - 0.5),
            y + ly * WIDTH * (j / WIDTH_SEGMENTS - 0.5),
            z + lz * WIDTH * (j / WIDTH_SEGMENTS - 0.5))
           for x, y, z, lx, ly, lz, nx, ny, nz in samples for j in range(lateral)]
    below = [(x + lx * WIDTH * (j / WIDTH_SEGMENTS - 0.5) - nx * THICKNESS,
              y + ly * WIDTH * (j / WIDTH_SEGMENTS - 0.5) - ny * THICKNESS,
              z + lz * WIDTH * (j / WIDTH_SEGMENTS - 0.5) - nz * THICKNESS)
             for x, y, z, lx, ly, lz, nx, ny, nz in samples for j in range(lateral)]
    top_faces = [(idx(i, j), idx(i + 1, j), idx(i + 1, j + 1), idx(i, j + 1))
                 for i in range(len(samples) - 1) for j in range(WIDTH_SEGMENTS)]

    asphalt = material('st_loop_asphalt', (0.14, 0.18, 0.22, 1))
    road = create_mesh(collection, 'Loop_road', top, top_faces, (asphalt,))
    road.EDMProps.TWO_SIDED = True
    for poly in road.data.polygons:
        poly.use_smooth = True

    offset = len(top)
    underside = [tuple(offset + n for n in reversed(face)) for face in top_faces]
    sides = []
    for i in range(len(samples) - 1):
        for j in (0, WIDTH_SEGMENTS):
            a, b = idx(i, j), idx(i + 1, j)
            face = (a, a + offset, b + offset, b)
            sides.append(face if j == 0 else tuple(reversed(face)))
    caps = []
    for i in (0, len(samples) - 1):
        for j in range(WIDTH_SEGMENTS):
            a, b = idx(i, j), idx(i, j + 1)
            face = (a, b, b + offset, a + offset)
            caps.append(face if i == 0 else tuple(reversed(face)))
    collision = create_mesh(collection, 'Loop_collision', top + below,
                            top_faces + underside + sides + caps,
                            special='COLLISION_SHELL')
    return road, collision


def build():
    edm = SHAPES / 'st_road_loop.edm'
    blend = SHAPES / 'Sources/st_road_loop_light.blend'
    if edm.exists() or blend.exists():
        raise FileExistsError('Road loop output exists; move it aside before rebuilding')
    if not hasattr(bpy.ops.edm, 'export'):
        raise RuntimeError('Official ED EDM exporter is not enabled')

    scene = bpy.data.scenes.new('PT_Road_Tight_Loop_Light')
    bpy.context.window.scene = scene
    scene.unit_settings.system = 'METRIC'
    collection = bpy.data.collections.new('EXPORT_LOOP')
    scene.collection.children.link(collection)
    road, collision = make_track(collection)

    bounds = bpy.data.objects.new('Loop_bounds', None)
    collection.objects.link(bounds)
    bounds.empty_display_type = 'CUBE'
    bounds.location = (0, 0, 1000)
    bounds.scale = (9000, 400, 2300)
    bounds.EDMProps.SPECIAL_TYPE = 'BOUNDING_BOX'

    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            space = area.spaces.active
            space.clip_start = 1
            space.clip_end = 50_000
            from mathutils import Euler
            space.region_3d.view_rotation = Euler((math.radians(76), 0, 0), 'XYZ').to_quaternion()
            space.region_3d.view_location = (0, 0, 1050)
            space.region_3d.view_distance = 6400
            break

    result = bpy.ops.edm.export(filepath=str(edm), check_existing=True)
    if 'FINISHED' not in result or not edm.exists() or edm.stat().st_size == 0:
        raise RuntimeError(f'EDM export failed: {result}')
    print('EDM', edm, edm.stat().st_size, 'bytes; road vertices', len(road.data.vertices),
          'surface quads', len(road.data.polygons),
          'collision vertices', len(collision.data.vertices))
    collision.hide_set(True)  # viewport: coincident shell must not z-fight the road
    bounds.hide_set(True)
    # Saving the live Blender session includes every other open test scene.
    # Transfer only this scene into an isolated Blender process and save there.
    scratch_root = Path(os.environ['TEMP']) / 'opencode'
    with tempfile.TemporaryDirectory(dir=str(scratch_root)) as scratch:
        library = Path(scratch) / 'loop_scene.blend'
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
