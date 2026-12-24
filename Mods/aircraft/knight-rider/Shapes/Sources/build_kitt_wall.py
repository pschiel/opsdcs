"""Build the KITT wall: a warehouse wall that KITT drives through; this script is its only source.

Skills: dcs-edm (EDM materials, collision shells), dcs-surface-unit (static objects).

Run from anywhere with Blender 4.5, the ED exporter enabled and DirectXTex texconv (on PATH, or TEXCONV = its path):
    blender -b --python-exit-code 1 --python build_kitt_wall.py

Writes three models and the RoughMet textures; Wall.lua registers the wall (intact, destroyed) and the ramp:
- Shapes/kitt-wall.edm: the intact wall. The breakout zone is a door without collision: KITT drives through it, and
  Scripts/kitt-fx-wall.lua blows the wall up as KITT reaches it.
- Shapes/kitt-wall_destroyed.edm: the same building with the hole; the pieces of the zone lie on the floor of the room.
- Shapes/kitt-wall_ramp.edm: the invisible jump ramp (RAMP), a static of its own in the wall's coordinates.
- Textures/kitt-wall_*_roughmet.dds: BC7 UNORM. DCS applies the gamma of color textures itself: a BC7_UNORM_SRGB texture
  comes out darker. The diffuse textures (kitt-wall_*_diffuse.dds) are kept as they are; the builder only reads them.
  They are converted from free Magnific photos (links in ATTRIBUTION.md), kept in D:/Textures: plaster_source.jpg
  (white stone), outside_source.jpg (the same photo darkened), edge_source.jpg (black stone).

Layout (Blender: X forward = through the wall, Y left = along the wall, Z up; origin on the ground in the middle):
- The front wall goes from WALL_RIGHT to WALL_LEFT, WALL_HEIGHT high and WALL_THICKNESS thick: grey stone outside,
  plaster inside (+X), dark stone on the broken edges around the opening. Behind it, a room: side walls at
  INNER_WALL_Y and at the right end, a roof over everything that overhangs the outside, and brown trim beams under the
  ceiling (add_building).
- At the bottom in the middle, the breakout zone (HOLE) is split into PIECES (columns x rows) with jagged edges. The
  destroyed model lays them on the floor behind the wall (DEBRIS_LANDING).
- Collision shells (both models): the front wall left and right of the zone and the two side walls. None in the zone
  or above it.
"""

import math
import os
import random
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix

SOURCES = Path(__file__).resolve().parent
SHAPES = SOURCES.parent
TEXTURES = SHAPES.parent / "Textures"
ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCES.parents[4])))
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts/blender"))
import edm_snippets  # noqa: E402

EDM = SHAPES / "kitt-wall.edm"
EDM_DESTROYED = SHAPES / "kitt-wall_destroyed.edm"  # Wall.lua: desrt
EDM_RAMP = SHAPES / "kitt-wall_ramp.edm"  # own static: a hit on the wall's shells costs the wall life
WORK = Path(tempfile.mkdtemp(prefix="kitt-wall-"))  # PNGs for Blender; Textures/ gets the DDS

WALL_HEIGHT, WALL_THICKNESS = 6.0, 0.5  # metres
# Ends of the front wall (Y, metres): +Y is left seen from the front. It goes on past the inner wall to the left.
WALL_LEFT, WALL_RIGHT = 20.0, -8.0
# Room behind the wall: the inner wall stands across it at INNER_WALL_Y (its middle) and goes ROOM_DEPTH into the
# building; the roof covers the room and the whole front wall, ROOF_OVERHANG over its outside, ROOF_THICKNESS thick.
INNER_WALL_Y, ROOM_DEPTH = 8.0, 10.0
ROOF_OVERHANG, ROOF_THICKNESS = 0.4, 0.25
TRIM_SIZE = 0.15  # beams where the walls meet the ceiling, inside
HOLE = {"width": 4.4, "height": 2.6}  # breakout zone, at the bottom in the middle; KITT is 1.9 m wide, 1.3 m high
PIECES = (3, 2)  # columns, rows
# Jagged edges: corners of the pieces move up to CORNER_JITTER; each edge gets EDGE_POINTS points that move up to
# EDGE_JITTER across it. On the outline of the zone (also its top corners): BOUNDARY_JITTER and BOUNDARY_EDGE_JITTER.
CORNER_JITTER, EDGE_JITTER, EDGE_POINTS = 0.2, 0.12, 3
BOUNDARY_JITTER, BOUNDARY_EDGE_JITTER = 0.5, 0.25
SEED = 7
# Where the pieces lie in the destroyed model: metres behind the wall (+X, KITT's driving direction), how far they
# spread sideways from the piece's place (factor), and how much they tilt (degrees)
DEBRIS_LANDING = {"distance": (2.0, 6.0), "spread": 1.6, "tilt": 8}
SHELL = "WALL"  # name of the collision shells; the exporter drops the suffixes
# DCS raises a destroyed static by 0.10 m (measured: intact wall and ramp on the ground, destroyed wall 0.10 m above);
# the destroyed model is built that much lower
DESTROYED_OFFSET = -0.10
# Invisible jump ramp in front of the opening (outside, -X): one upward collision face, HEIGHT at its high end, which
# is GAP (one KITT length, KITT.lua length) in front of the wall face. Below ground the face goes on DEPTH deeper, so a
# tire meets a slope at the toe, not an edge.
RAMP = {"length": 4.0, "height": 0.5, "width": 3.0, "gap": 4.99, "depth": 0.4}

# Photo textures, kept as DDS in Textures/ (made from photos that are not in the repository): the metres one image
# covers (U, V), for the UVs, and the roughness of their RoughMet
PLASTER_SIZE, PLASTER_ROUGHNESS = (2.0, 1.7), 0.9   # inside: walls and ceiling
EDGE_SIZE, EDGE_ROUGHNESS = (1.5, 1.0), 0.85        # broken edges around the opening and the sides of the pieces
OUTSIDE_SIZE, OUTSIDE_ROUGHNESS = (2.0, 1.7), 0.85  # outside# Plain materials: sRGB 0..1, roughness
ROOF = ((0.16, 0.16, 0.17), 0.7)   # top and edges of the roof
TRIM = ((0.37, 0.22, 0.14), 0.6)   # brown beams


# ---------------------------------------------------------------------------------------------------------------------
# Geometry (pure Python): the outline of the wall and of each piece, as (y, z) points on the face of the wall
# ---------------------------------------------------------------------------------------------------------------------

def plan_pieces():
    """Return the polygon of each piece (counter-clockwise seen from +X) and the outline of the zone."""
    rng = random.Random(SEED)
    columns, rows = PIECES
    half, top = HOLE["width"] / 2, HOLE["height"]

    def jitter(amount):
        return rng.uniform(-amount, amount)

    # Grid points: index i along -Y (seen from the front, left to right), j up
    points = {}
    for i in range(columns + 1):
        for j in range(rows + 1):
            y, z = half - HOLE["width"] * i / columns, top * j / rows
            side, bottom, ceiling = i in (0, columns), j == 0, j == rows
            if side and bottom:
                pass  # bottom corners of the zone stay
            elif bottom:
                y += jitter(CORNER_JITTER)  # stays on the ground
            elif side and ceiling:
                y, z = y + jitter(BOUNDARY_JITTER), z + jitter(BOUNDARY_JITTER)
            elif side:
                y, z = y + jitter(BOUNDARY_JITTER), z + jitter(CORNER_JITTER / 2)
            elif ceiling:
                y, z = y + jitter(CORNER_JITTER / 2), z + jitter(BOUNDARY_JITTER)
            else:
                y, z = y + jitter(CORNER_JITTER), z + jitter(CORNER_JITTER)
            points[i, j] = (y, z)

    def on_boundary(a, b):
        return (a[0] == b[0] and a[0] in (0, columns)) or (a[1] == b[1] == rows)

    # Points along each edge, moved across it (not on the ground), from a to b
    edges = {}

    def edge(a, b):
        key = tuple(sorted((a, b)))
        if key not in edges:
            (y0, z0), (y1, z1) = points[key[0]], points[key[1]]
            length = math.hypot(y1 - y0, z1 - z0)
            amount = BOUNDARY_EDGE_JITTER if on_boundary(a, b) else EDGE_JITTER
            between = []
            for k in range(1, EDGE_POINTS + 1):
                t = k / (EDGE_POINTS + 1)
                shift = 0.0 if a[1] == b[1] == 0 else jitter(amount)
                between.append((y0 + (y1 - y0) * t - shift * (z1 - z0) / length,
                                z0 + (z1 - z0) * t + shift * (y1 - y0) / length))
            edges[key] = between
        return edges[key] if key[0] == a else list(reversed(edges[key]))

    pieces = []
    for j in range(rows):
        for i in range(columns):
            corners = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            polygon = []
            for index, corner in enumerate(corners):
                polygon += [points[corner], *edge(corner, corners[(index + 1) % 4])]
            pieces.append(polygon)

    # Outline of the zone from its bottom left corner (seen from the front) up, across the top and down
    outline = []
    for j in range(rows):
        outline += [points[0, j], *edge((0, j), (0, j + 1))]
    for i in range(columns):
        outline += [points[i, rows], *edge((i, rows), (i + 1, rows))]
    for j in range(rows, 0, -1):
        outline += [points[columns, j], *edge((columns, j), (columns, j - 1))]
    outline.append(points[columns, 0])
    return pieces, outline


def wall_outline(zone):
    """The wall around the zone: one polygon shaped like an upside-down U."""
    return [(WALL_LEFT, 0.0), *zone, (WALL_RIGHT, 0.0), (WALL_RIGHT, WALL_HEIGHT), (WALL_LEFT, WALL_HEIGHT)]


# ---------------------------------------------------------------------------------------------------------------------
# Textures: PNGs in WORK for Blender, converted to DDS in Textures/ after the export
# ---------------------------------------------------------------------------------------------------------------------

def write_image(name, pixels):
    """Write RGBA float pixels (rows from the bottom) as WORK/<name>.png."""
    height, width, _ = pixels.shape
    image = bpy.data.images.new(name, width, height, alpha=True)
    image.pixels.foreach_set(pixels.astype(np.float32).ravel())
    image.filepath_raw = str(WORK / f"{name}.png")
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def write_textures():
    """The RoughMet maps: AO, roughness, metallic, cavity (4x4, one value). The diffuse photos are DDS in Textures/."""
    for name, roughness in (("plaster", PLASTER_ROUGHNESS), ("edge", EDGE_ROUGHNESS), ("outside", OUTSIDE_ROUGHNESS),
                            ("roof", ROOF[1]), ("trim", TRIM[1])):
        roughmet = np.ones((4, 4, 4))
        roughmet[..., 1], roughmet[..., 2] = roughness, 0.0
        write_image(f"kitt-wall_{name}_roughmet", roughmet)

def texconv():
    path = os.environ.get("TEXCONV") or shutil.which("texconv")
    if not path or not Path(path).is_file():
        raise RuntimeError("texconv not found: put DirectXTex texconv.exe on PATH or set TEXCONV to it")
    return path


def write_dds():
    """WORK/*.png -> Textures/*.dds, BC7_UNORM with all mips (no sRGB format, see the header)."""
    TEXTURES.mkdir(exist_ok=True)
    for png in sorted(WORK.glob("*.png")):
        args = [texconv(), "-nologo", "-y", "-m", "0", "-f", "BC7_UNORM", "-o", str(TEXTURES)]
        subprocess.run(args + [str(png)], check=True, capture_output=True)
        dds = TEXTURES / f"{png.stem}.dds"
        print(f"Texture {dds.name} ({dds.stat().st_size} bytes)")


def srgb_to_linear(color):
    return [value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4 for value in color]


def edm_material(name, textures, color=None):
    """EDM Default material: textures = {texture name: EDM input}; color (sRGB) when it has no Base Color image."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm_snippets.create_material_node(material)
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    for texture, socket in textures.items():
        node = tree.nodes.new("ShaderNodeTexImage")
        generated = WORK / f"{texture}.png"  # RoughMet; the diffuse photos are already DDS in Textures/
        node.image = bpy.data.images.load(str(generated if generated.is_file() else TEXTURES / f"{texture}.dds"))
        node.image.name = f"{texture}.dds"  # the EDM stores the name without its extension
        node.image.colorspace_settings.name = "sRGB" if socket == "Base Color" else "Non-Color"
        tree.links.new(node.outputs["Color"], shader.inputs[socket])
    if color:
        shader.inputs["Base Color"].default_value = (*srgb_to_linear(color), 1)
    material.diffuse_color = (*(color or (0.6, 0.6, 0.6)), 1)
    return material


def materials():
    """The materials of the building, with the metres one image covers (U, V) for the UVs."""
    return {
        "plaster": (edm_material("Wall_Plaster", {"kitt-wall_plaster_diffuse": "Base Color",
                                                  "kitt-wall_plaster_roughmet": "RoughMet (Non-Color)"}),
                    PLASTER_SIZE),
        "outside": (edm_material("Wall_Outside", {"kitt-wall_outside_diffuse": "Base Color",
                                                  "kitt-wall_outside_roughmet": "RoughMet (Non-Color)"}),
                    OUTSIDE_SIZE),
        "edge": (edm_material("Wall_Edge", {"kitt-wall_edge_diffuse": "Base Color",
                                            "kitt-wall_edge_roughmet": "RoughMet (Non-Color)"}), EDGE_SIZE),
        "roof": (edm_material("Roof", {"kitt-wall_roof_roughmet": "RoughMet (Non-Color)"}, ROOF[0]), (1, 1)),
        "trim": (edm_material("Trim", {"kitt-wall_trim_roughmet": "RoughMet (Non-Color)"}, TRIM[0]), (1, 1)),
    }


# ---------------------------------------------------------------------------------------------------------------------
# Meshes
# ---------------------------------------------------------------------------------------------------------------------

def finish(collection, name, bm, mats=None, pick=None, special=None):
    """Mesh object from bm. mats: materials(); pick(normal, center) chooses the material of each face. UVs are planar
    along the axis a face faces, in the metres its image covers."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if mats:
        keys = sorted({pick(face.normal, face.center) for face in mesh.polygons})
        for key in keys:
            mesh.materials.append(mats[key][0])
        uv = mesh.uv_layers.new(name="UVMap")
        for face in mesh.polygons:
            n, key = face.normal, pick(face.normal, face.center)
            face.material_index = keys.index(key)
            width, height = mats[key][1]
            for loop_index in face.loop_indices:
                x, y, z = mesh.vertices[mesh.loops[loop_index].vertex_index].co
                if abs(n.x) >= max(abs(n.y), abs(n.z)):
                    u, v = -y, z
                elif abs(n.y) >= abs(n.z):
                    u, v = x, z
                else:
                    u, v = -y, x
                uv.data[loop_index].uv = (u / width, v / height)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if special:
        obj.EDMProps.SPECIAL_TYPE = special
    return obj


def wall_faces(normal, center):
    """Front wall and its pieces: plaster inside (+X), grey stone outside (-X); edges are dark stone around the
    opening (broken), else grey stone (the ends and the top of the wall)."""
    if normal.x > 0.9:
        return "plaster"
    if normal.x < -0.9:
        return "outside"
    margin = BOUNDARY_JITTER + BOUNDARY_EDGE_JITTER
    near = abs(center.y) <= HOLE["width"] / 2 + margin and center.z <= HOLE["height"] + margin
    return "edge" if near else "outside"


def box(collection, name, low, high, mats=None, pick=None, special=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for vertex in bm.verts:
        vertex.co = [lo + (hi - lo) * (c + 0.5) for c, lo, hi in zip(vertex.co, low, high)]
    return finish(collection, name, bm, mats, pick, special)


def prism(collection, name, polygon, mats=None, special=None):
    """Mesh object: the polygon on both faces of the wall, joined by side faces."""
    bm = bmesh.new()
    half = WALL_THICKNESS / 2
    front = [bm.verts.new((half, y, z)) for y, z in polygon]
    back = [bm.verts.new((-half, y, z)) for y, z in polygon]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    count = len(polygon)
    for index in range(count):
        following = (index + 1) % count
        bm.faces.new((front[following], front[index], back[index], back[following]))
    # Normals first: without them, triangulation projects the concave wall outline wrongly and fills part of the
    # opening
    bm.normal_update()
    bmesh.ops.triangulate(bm, faces=[face for face in bm.faces if len(face.verts) > 4])
    return finish(collection, name, bm, mats, wall_faces, special)


def add_building(collection, mats):
    """Side walls of the room, roof and trim beams. The room is closed on both sides (INNER_WALL_Y and the right end
    of the front wall), so no sun comes in from the side."""
    half = WALL_THICKNESS / 2
    back = half + ROOM_DEPTH
    for index, (y, inward) in enumerate(((INNER_WALL_Y, -1), (WALL_RIGHT + half, 1))):
        side = ((half, y - half, 0), (back, y + half, WALL_HEIGHT))
        box(collection, f"Side_Wall_{index}", *side, mats, lambda n, c: "plaster")
        box(collection, f"{SHELL}.{index + 3:03d}", *side, special="COLLISION_SHELL")
        face = y + inward * half  # the side wall's face inside the room
        box(collection, f"Trim_Side_{index}", (half, min(face, face + inward * TRIM_SIZE), WALL_HEIGHT - TRIM_SIZE),
            (back, max(face, face + inward * TRIM_SIZE), WALL_HEIGHT), mats, lambda n, c: "trim")
    # Roof: plaster underneath (the ceiling), dark on top and at the edges
    box(collection, "Roof", (-half - ROOF_OVERHANG, WALL_RIGHT - ROOF_OVERHANG, WALL_HEIGHT),
        (back + ROOF_OVERHANG, WALL_LEFT + ROOF_OVERHANG, WALL_HEIGHT + ROOF_THICKNESS), mats,
        lambda n, c: "plaster" if n.z < -0.9 else "roof")
    box(collection, "Trim_Front", (half, WALL_RIGHT + WALL_THICKNESS, WALL_HEIGHT - TRIM_SIZE),
        (half + TRIM_SIZE, INNER_WALL_Y - half, WALL_HEIGHT), mats, lambda n, c: "trim")
    # Front wall left and right of the zone (its jagged edge stays outside the shells)
    side_end = HOLE["width"] / 2 + BOUNDARY_JITTER + BOUNDARY_EDGE_JITTER
    for suffix, polygon in (("", [(WALL_LEFT, 0), (side_end, 0), (side_end, WALL_HEIGHT), (WALL_LEFT, WALL_HEIGHT)]),
                            (".001", [(-side_end, 0), (WALL_RIGHT, 0), (WALL_RIGHT, WALL_HEIGHT),
                                      (-side_end, WALL_HEIGHT)])):
        prism(collection, SHELL + suffix, polygon, special="COLLISION_SHELL")


def add_ramp(collection):
    """The jump ramp (RAMP): one quad, its normal up, from below ground at the toe to HEIGHT at the high end."""
    high_x = -WALL_THICKNESS / 2 - RAMP["gap"]
    slope = RAMP["height"] / RAMP["length"]
    toe_x = high_x - RAMP["length"] - RAMP["depth"] / slope
    half = RAMP["width"] / 2
    vertices = [(toe_x, -half, -RAMP["depth"]), (toe_x, half, -RAMP["depth"]),
                (high_x, half, RAMP["height"]), (high_x, -half, RAMP["height"])]
    mesh = bpy.data.meshes.new("RAMP")
    mesh.from_pydata(vertices, [], [(0, 3, 2, 1)])  # counter-clockwise seen from above: normal up
    mesh.update()
    assert mesh.polygons[0].normal.z > 0
    ramp = bpy.data.objects.new("RAMP", mesh)
    collection.objects.link(ramp)
    ramp.EDMProps.SPECIAL_TYPE = "COLLISION_SHELL"


def bounds(collection, name, low, high):
    empty = bpy.data.objects.new(name, None)
    collection.objects.link(empty)
    empty.empty_display_type = "CUBE"
    empty.location = [(a + b) / 2 for a, b in zip(low, high)]
    empty.scale = [(b - a) / 2 for a, b in zip(low, high)]
    empty.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"


def new_scene():
    bpy.ops.wm.read_homefile(use_empty=True)
    collection = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(collection)
    return collection


def export(path):
    result = bpy.ops.edm.export(filepath=str(path), check_existing=False)
    if result != {"FINISHED"} or not path.is_file() or not path.stat().st_size:
        raise RuntimeError(f"Export failed: {path}")
    print(f"Exported {path} ({path.stat().st_size} bytes)")


def building(pieces, zone, destroyed):
    """One model: the building, and the pieces in the zone (intact) or on the floor of the room (destroyed)."""
    collection = new_scene()
    mats = materials()
    prism(collection, "Wall", wall_outline(zone), mats)
    add_building(collection, mats)
    rng = random.Random(SEED)
    for index, polygon in enumerate(pieces):
        piece = prism(collection, f"Piece_{index:02d}", polygon, mats)
        if destroyed:
            piece.data.transform(landing(polygon, rng))
            # Lowest point on the floor: a tilted piece would reach below the ground
            lowest = min(vertex.co.z for vertex in piece.data.vertices)
            piece.data.transform(Matrix.Translation((0, 0, -lowest)))
            print(f"Piece_{index:02d} lifted {-lowest:.3f} m")
    edge = WALL_THICKNESS / 2 + ROOF_OVERHANG + 0.2
    # Bottom at 0: DCS puts the bottom of the destroyed model's box on the ground (-0.1 lifted it by 0.1 m)
    bounds(collection, "Wall_Bounds", (-edge, WALL_RIGHT - edge, 0.0),
           (ROOM_DEPTH + edge, WALL_LEFT + edge, WALL_HEIGHT + ROOF_THICKNESS + 0.2))
    if destroyed:
        for obj in collection.objects:
            if obj.type == "MESH":
                obj.data.transform(Matrix.Translation((0, 0, DESTROYED_OFFSET)))
            else:
                obj.location.z += DESTROYED_OFFSET
    names = edm_snippets.audit_collision(expected_names=[SHELL])
    print("Collision audit:", names.get("counts"), names.get("issues"))
    export(EDM_DESTROYED if destroyed else EDM)


def landing(polygon, rng):
    """Matrix that lays a piece flat on the floor behind the wall (+X), turned and spread out (DEBRIS_LANDING)."""
    from mathutils import Matrix
    y = sum(p[0] for p in polygon) / len(polygon)
    z = sum(p[1] for p in polygon) / len(polygon)
    distance, spread, tilt = DEBRIS_LANDING["distance"], DEBRIS_LANDING["spread"], DEBRIS_LANDING["tilt"]
    target = (rng.uniform(*distance), y * spread + rng.uniform(-0.5, 0.5), WALL_THICKNESS / 2)
    return (Matrix.Translation(target) @ Matrix.Rotation(rng.uniform(-math.pi, math.pi), 4, "Z")
            @ Matrix.Rotation(math.radians(rng.uniform(-tilt, tilt)), 4, "X")
            @ Matrix.Rotation(math.radians(90 if rng.random() < 0.5 else -90), 4, "Y")
            @ Matrix.Translation((0, -y, -z)))


def build():
    pieces, zone = plan_pieces()
    new_scene()
    write_textures()
    building(pieces, zone, destroyed=False)
    building(pieces, zone, destroyed=True)
    ramp = new_scene()
    add_ramp(ramp)
    toe = WALL_THICKNESS / 2 + RAMP["gap"] + RAMP["length"] + RAMP["depth"] * RAMP["length"] / RAMP["height"]
    high = WALL_THICKNESS / 2 + RAMP["gap"]
    bounds(ramp, "Ramp_Bounds", (-toe - 0.1, -RAMP["width"] / 2 - 0.1, -RAMP["depth"] - 0.1),
           (-high + 0.1, RAMP["width"] / 2 + 0.1, RAMP["height"] + 0.1))
    export(EDM_RAMP)
    write_dds()
    shutil.rmtree(WORK, ignore_errors=True)


if __name__ == "__main__":
    build()
