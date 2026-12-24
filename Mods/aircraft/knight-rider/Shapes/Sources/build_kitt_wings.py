"""Two wings that slide out of the sills like drawers and unfold once. build_kitt.py calls add_wings() after
write_keys(). Arguments ("wings", "wing_bend_L" and "wing_bend_R" in build_kitt_args.py): wings: 0 = closed,
1 = unfolded, both wings. wing_bend_L, wing_bend_R: -1 = bent down, 1 = bent up, only for the open wings.
Cockpit/Scripts/Systems/Wings.lua moves them.

Alone, it only writes the textures of the panels, for example to test a change in write_panel_textures():
    blender -b --python-exit-code 1 --python build_kitt_wings.py

The moving parts and the walls of the openings are only in kitt.edm, which DCS also draws in the cockpit view and in
the mirrors. Both EDMs have the cut sill (Body_Trim).

How it stays invisible when closed:
- The drawer front is cut out of the sill (Body_Trim), without a gap. All parts keep the normals of the original
  surface, so the shading does not change. A thin frame of the sill stays on the car and covers the bottom.
- The rear end of the cut is below the rear corner of the door. The front end is in the middle of the sill, as long
  as the wing is wide. The long sides follow the edges of the sill.
- Stopper: a copy of the upper half of the front, on the inner end of the inner panel. When the drawer is out, it is
  exactly in the place of the original and closes the upper half of the opening. The inner panel fills the lower half.

How it folds flat:
- The front is cut along its middle, at the height of the hinge: the lower half belongs to the inner panel, the
  upper half to the outer panel. So there is no bar at the fold.
- The cut has the same height above and below the hinge at every x, so after half a turn, the outer panel has
  the same thickness as the inner one and meets it exactly at the hinge.
- The outer panel stops DIHEDRAL before it is flat. Its end at the hinge is slanted by this angle, so that there is no
  gap below the hinge. In the closed drawer, this end is hidden inside the cap.
- The sill is curved, but the hinge needs a straight edge. So both panels end at a straight edge behind the front,
  and the curved rest is a thin cap on each panel. While the drawer slides out, the caps are scaled flat.

How it moves:
- The moving parts of each wing are skinned to their own armature, with one NLA strip for each argument. Every bone
  belongs to only one argument, so they can be combined.
- The right wing is built like the left one, from the mirrored sill, and everything is then mirrored back. So its
  drawer is cut out of the real right sill. All functions below work on the left side (+Y).
- Bones: slide - bend bones of the inner panel - fold - bend bones of the outer panel. Between two bend bones, the weights
  change softly, so the panel gets a smooth curve. Near the sill, the fold and the tip, the panels do not bend.
- All bones point along +Y and have no roll, so their axes are the axes of the car.

Shape of the panels:
- Flat panels, each as thick as half of the cut.
- All outer edges are slightly round, like the edges of the car. Only close to the fold and where the panel goes through
  the sill, the long edges are sharp, so that nothing is open there.
- The drawer front, the stopper and the frame always have the body paint of the sill.

Inside the car, nobody sees the panels: there, they go past the middle and through the panels of the other side.

Effects: the wingtip trails start at the connectors FLOW_001 and FLOW_002 at the tips (add_tip_trail), which follow the
wings; the over-wing vapor points of the open wings are in ../kitt_vapor.owv (write_vapor).
Coordinates: metres, +X forward, +Y left, +Z up, source pose.
"""

import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCE.parents[4])))
sys.path[:0] = [str(SOURCE), str(ROOT / "skills/dcs-edm/scripts/blender")]
import build_kitt_animations as animations
import build_kitt_nav_lights as nav_lights
import build_kitt_textures as textures
import edm_snippets as edm

REAR, FRONT = -0.770, 0.080        # ends of the cut; the rear one is below the corner of the door
BOTTOM_REAR, BOTTOM_FRONT = 0.1825, 0.1900  # lower edge of the cut at both ends
HINGE_Y, HINGE_Z = 0.8712, 0.2037  # straight edge of the panels, behind every point of the curved front
OUTER_SPAN = 1.08                  # length of the outer panel
TIP_WIDTH = 0.5                    # width of the tip, as a part of the width at the hinge; both edges are straight
DIHEDRAL = 8.0                     # degrees: the outer panel stops before it is flat, so the tip points up
SLIDE = OUTER_SPAN + 0.09          # the outer panel must be outside the door before it turns
STOPPER = 0.05                     # thickness of the stopper
INNER_SPAN = SLIDE + STOPPER + 0.02
SLIDE_END = 0.55                   # argument value at which the drawer is out and starts to unfold
FLATTEN = 0.10, 0.45               # argument values between which the caps become flat
FLAT = 0.01                        # scale of the flat caps
PARTS = FRAME, LOWER, UPPER, INSIDE = range(4)

# Wingtip trail (FLOW_001, FLOW_002): metres behind the front of the rear edge and inside the tip edge
TIP_TRAIL = 0.05, 0.02
# Over-wing vapor (write_vapor): parts of the chord (from the leading edge) and of the span (from the sill) that get
# vapor; inboard of VAPOR_INBOARD the leading edge starts at power 0; all points are in at power VAPOR_FULL (hard pulls
# stay below about 0.3); weight VAPOR_PEAK at the leading edge inboard; one point every VAPOR_SPACING metres
VAPOR_CHORD, VAPOR_SPAN, VAPOR_INBOARD, VAPOR_FULL = 0.45, 0.92, 0.25, 0.3
VAPOR_PEAK, VAPOR_SPACING = 0.8, 0.05
VAPOR_FILE = SOURCE.parent / "kitt_vapor.owv"

BEND_BONES = 8                     # for each panel
BEND_ANGLE = 15.0                  # degrees at the tip for wing_bend_L = 1, in addition to DIHEDRAL
BEND_TIP = 0.25                    # how strong it bends at the tip, compared with the sill
INNER_BEND = 0.05, SLIDE - 0.06    # the part of the inner panel that bends, as a distance from the sill
OUTER_BEND = 0.06, OUTER_SPAN - 0.05  # the same for the outer panel, as a distance from the hinge
ROW_STEP = 0.03                    # distance of the rows of points that make the bending smooth

EDGE_RADIUS = 0.003                # of all outer edges
SHARP = 0.006                      # distance from the fold and the sill where the long edges become round
# Distances from an edge, for its rounding, and parts of the width between the two long edges
EDGE_STEPS = [EDGE_RADIUS * (1 - math.cos(math.pi / 2 * step / 6)) for step in range(7)]
WIDTH_STEPS = [step / 8 for step in range(1, 8)]
# Flaps: the rear quarter of each panel between two distances from the hinge, cut out as their own piece and turned on
# their own bone (add_rig): the inner one is the flap, the outer one the aileron. FLAP_COLUMN: the column of the panel
# grid where the cut is (WIDTH_STEPS[5], a quarter of the chord from the rear edge); the texture draws its lines there.
FLAPS = {"inner": (0.16, SLIDE - 0.20), "outer": (0.16, 0.90)}
FLAP_STEP = 5
FLAP_COLUMN = len(EDGE_STEPS) + FLAP_STEP
FLAP_ANGLE = 20.0                  # degrees at argument 1 (trailing edge down) and -1 (up)

PAINT = 0.021                      # base color of the body paint (linear)
SATIN = 0.35                       # roughness
TEXTURE_SIZE = 2048, 1024          # along the span (tip to car), along the chord (rear edge at the bottom)
SEAM, FLAP_GAP, SEAM_DEPTH = 0.0007, 0.0016, 0.0007  # half of the width of panel lines and flap gaps, their depth
PANEL_TEXTURES = {"Base Color": "kitt_wing_diffuse.png", "Normal (Non-Color)": "kitt_wing_normal.png",
                  "RoughMet (Non-Color)": "kitt_wing_roughmet.png"}
RIVET_RADIUS, RIVET_HEIGHT, RIVET_STEP = 0.0026, 0.0006, 0.028
RIVET_GAP, RIVET_TO_SEAM = 0.018, 0.009  # smallest distances between rivets, and from a rivet to a line

# Navigation lights (build_kitt_nav_lights.py): a flat round lamp on the top and on the bottom of each outer panel, red
# on the left wing, green on the right. Lens and glow are skinned like the panel; a Point light above each lamp lights
# the wing around it. Place: metres from the hinge and from the rear edge (tip panel, between flap line and spar).
NAV_PLACE, NAV_CHORD = 0.975, 0.208
NAV_COLORS = {"L": "red", "R": "green"}
NAV_BEAM = 100, 1.5, 0.05           # Point light: watts at argument 1, range in metres, height above the lamp

# Hinge on the fold: a half-round bead on the hinge axis along the fold, the visible half of a hinge barrel. It turns
# half as far as the outer panel (bone Hinge, add_hinge), so it is only ever on the inside of the fold; open, it is a
# bead on top of both panels.
HINGE_RADIUS, HINGE_MARGIN, HINGE_SEGMENTS = 0.008, 0.02, 16  # metres, metres at the ends, steps of the half circle
HINGE_COLOR, HINGE_ROUGHNESS = PAINT, SATIN  # like the wing; it casts no shadow (8 mm: dark bands of shadow acne)


def bottom(x):
    return BOTTOM_REAR + (x - REAR) / (FRONT - REAR) * (BOTTOM_FRONT - BOTTOM_REAR)


def top(x):
    return 2 * HINGE_Z - bottom(x)


class Normals:
    """The corner normals of a mesh, to use them again on a cut copy."""

    def __init__(self, mesh):
        mesh.calc_loop_triangles()
        self.points = [vertex.co.copy() for vertex in mesh.vertices]
        self.triangles = [(tuple(item.vertices), [mesh.corner_normals[loop].vector.copy() for loop in item.loops])
                          for item in mesh.loop_triangles]
        self.tree = BVHTree.FromPolygons(self.points, [item[0] for item in self.triangles])

    def at(self, point, center):
        # A bit inside the face, so that a corner at a hard edge gets the normal of its own face.
        nearest, _, index, _ = self.tree.find_nearest(point.lerp(center, 0.02))
        corners, normals = self.triangles[index]
        return barycentric_transform(nearest, *(self.points[corner] for corner in corners), *normals).normalized()


def mirror(mesh):
    """Mirror a mesh from left to right, with its UVs and its own normals."""
    normals = {(face.index, mesh.loops[loop].vertex_index): mesh.corner_normals[loop].vector.copy()
               for face in mesh.polygons for loop in face.loop_indices}
    for vertex in mesh.vertices:
        vertex.co.y = -vertex.co.y
    mesh.flip_normals()
    result = [None] * len(mesh.loops)
    for face in mesh.polygons:
        for loop in face.loop_indices:
            normal = normals[face.index, mesh.loops[loop].vertex_index]
            result[loop] = Vector((normal.x, -normal.y, normal.z))
    mesh.normals_split_custom_set(result)
    mesh.update()


def cut_sill(mesh):
    """Return a bmesh of Body_Trim with the cuts on the left side, and its face layer with the PARTS."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    layer = bm.faces.layers.int.new("wing_part")

    def cut(faces, point, normal):
        faces = list(faces)
        geometry = faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=geometry, dist=1e-6, plane_co=point, plane_no=normal)

    def in_length():
        return [f for f in bm.faces if f.calc_center_median().y > 0 and REAR < f.calc_center_median().x < FRONT]

    for x in (REAR, FRONT):
        cut([f for f in bm.faces if f.calc_center_median().y > 0], (x, 0, 0), (1, 0, 0))
    for height in (bottom, top):
        slope = (height(FRONT) - height(REAR)) / (FRONT - REAR)
        cut(in_length(), (REAR, 0, height(REAR)), Vector((-slope, 0, 1)).normalized())

    def window():
        return [f for f in in_length() if bottom(f.calc_center_median().x) < f.calc_center_median().z
                < top(f.calc_center_median().x)]

    cut([f for f in window() if f.calc_center_median().y > 0.84], (0, 0, HINGE_Z), (0, 0, 1))
    for face in window():
        center = face.calc_center_median()
        face[layer] = INSIDE if center.y < 0.84 else LOWER if center.z < HINGE_Z else UPPER
    return bm, layer


def keep(source, layer_name, parts):
    bm = source.copy()
    layer = bm.faces.layers.int[layer_name]
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] not in parts], context="FACES")
    return bm, bm.faces.layers.int[layer_name]


def extrude(bm, layer, end, width=1.0, close=True):
    """Extrude the open border to Y = end, make it width times as wide there (the rear edge stays), and close it.
    Return the new faces; they get part FRAME."""
    old = set(bm.faces)
    border = [edge for edge in bm.edges if len(edge.link_faces) == 1]
    new = bmesh.ops.extrude_edge_only(bm, edges=border)["geom"]
    for vertex in (item for item in new if isinstance(item, bmesh.types.BMVert)):
        x = REAR + (vertex.co.x - REAR) * width
        height = (vertex.co.z - HINGE_Z) / (top(vertex.co.x) - HINGE_Z)
        vertex.co = Vector((x, end, HINGE_Z + height * (top(x) - HINGE_Z)))
    if close:
        close_border(bm)
    walls = [face for face in bm.faces if face not in old]
    for face in walls:
        face[layer] = FRAME
        face.material_index = 0
    return walls


def close_border(bm):
    bmesh.ops.holes_fill(bm, edges=[edge for edge in bm.edges if len(edge.link_faces) == 1])


def outward(bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.normal_update()


def finish(export, name, bm, normals, material, flat=()):
    """Make an object. Faces in flat get their own normal, all others the normals of the original sill."""
    bm.faces.index_update()
    flat = {face.index for face in flat}
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_normals(mesh, normals, flat)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    export.objects.link(obj)
    return obj


def set_normals(mesh, normals, flat=()):
    attribute = mesh.attributes.get("wing_part")
    if attribute:
        mesh.attributes.remove(attribute)
    result = [None] * len(mesh.loops)
    for face in mesh.polygons:
        face.use_smooth = True
        for loop in face.loop_indices:
            point = mesh.vertices[mesh.loops[loop].vertex_index].co
            result[loop] = face.normal.copy() if face.index in flat else normals.at(point, face.center)
    mesh.normals_split_custom_set(result)
    mesh.update()


def smooth(value):
    value = min(max(value, 0.0), 1.0)
    return value * value * (3 - 2 * value)


def rows(start, end):
    """Places between start and end, without both, about ROW_STEP apart."""
    count = math.ceil((end - start) / ROW_STEP)
    return [start + (end - start) * step / count for step in range(1, count)]


def inner_sections():
    """(distance from the hinge, width, radius of the long edges, distance from the tip), from the hinge to the end."""
    sill = SLIDE - 0.014  # everything from here on is inside the sill when the drawer is out
    places = [*(SHARP * step / 4 for step in range(5)), *rows(SHARP, sill - SHARP),
              *(sill - SHARP * step / 4 for step in range(4, -1, -1)), INNER_SPAN]
    places = sorted({*places, *FLAPS["inner"]})  # rows at the ends of the flap
    return [(place, 1.0, EDGE_RADIUS * smooth(place / SHARP) * smooth((sill - place) / SHARP), math.inf)
            for place in places]


def outer_sections():
    places = [*(SHARP * step / 4 for step in range(5)), *rows(SHARP, OUTER_SPAN - EDGE_RADIUS),
              *(OUTER_SPAN - step for step in reversed(EDGE_STEPS))]
    places = sorted({*places, *FLAPS["outer"]})  # rows at the ends of the aileron
    return [(place, 1 - (1 - TIP_WIDTH) * place / OUTER_SPAN, EDGE_RADIUS * smooth(place / SHARP), OUTER_SPAN - place)
            for place in places]


def add_panel(export, name, sections, inward, material):
    """Build a panel as it is when the wing is flat. inward: 1 = from the hinge to the car, -1 = away from it.
    The outer panel (-1) is then turned by 180 degrees around the hinge, to its place in the closed drawer."""
    chord = FRONT - REAR
    count = 2 * len(EDGE_STEPS) + len(WIDTH_STEPS)
    points, shading, index = [], [], {}
    for i, (distance, width, radius, tip) in enumerate(sections):
        front, first, last_x = REAR + chord * width, EDGE_STEPS[-1], REAR + EDGE_STEPS[-1]
        row = [front - step for step in EDGE_STEPS]
        row += [front - first + (last_x - front + first) * step for step in WIDTH_STEPS]
        row += [REAR + step for step in reversed(EDGE_STEPS)]
        for j, x in enumerate(row):
            # Position on the quarter circles of the long edge and the tip: 0 = flat part, 1 = outer edge
            along_x = (1 if j < count / 2 else -1) * (max(0.0, 1 - min(front - x, x - REAR) / radius) if radius else 0.0)
            along_y = max(0.0, 1 - tip / EDGE_RADIUS)
            size = math.hypot(along_x, along_y)
            if size > 1:
                along_x, along_y, size = along_x / size, along_y / size, 1.0
            up = math.sqrt(1 - size * size)
            cut = (EDGE_RADIUS if along_y else radius) * (1 - up)
            for side, block, sign in (("top", HINGE_Z, 1), ("bottom", bottom(x), -1)):
                z = block - sign * cut
                slant = (HINGE_Z - z) * math.tan(math.radians(DIHEDRAL)) if inward < 0 and distance == 0 else 0
                index[side, i, j] = len(points)
                points.append(Vector((x, HINGE_Y - inward * distance - slant, z)))
                shading.append(Vector((along_x, -inward * along_y, sign * up)))

    last, rear = len(sections) - 1, count - 1
    faces = []  # (corners as keys of index, group, direction of the outside)
    for i in range(last):
        for j in range(rear):
            for side, direction in (("top", (0, 0, 1)), ("bottom", (0, 0, -1))):
                faces.append(([(side, i, j), (side, i, j + 1), (side, i + 1, j + 1), (side, i + 1, j)], side, direction))
        for j, direction in ((0, (1, 0, 0)), (rear, (-1, 0, 0))):
            faces.append(([("top", i, j), ("top", i + 1, j), ("bottom", i + 1, j), ("bottom", i, j)], "edge", direction))
    for i, direction in ((0, (0, inward, 0)), (last, (0, -inward, 0))):
        faces.append(([("top", i, j) for j in range(count)] + [("bottom", i, j) for j in range(rear, -1, -1)],
                      "edge", direction))

    # The flap: the faces behind column FLAP_COLUMN between its two sections, and walls on both sides of each cut
    start, end = FLAPS["inner" if inward > 0 else "outer"]
    places = [distance for distance, _, _, _ in sections]
    first, final = places.index(start), places.index(end)

    def in_flap(corners):
        return all(first <= i <= final for _, i, _ in corners) and all(j >= FLAP_COLUMN for _, _, j in corners) and \
            not all(i == corners[0][1] for _, i, _ in corners)

    panel = [face for face in faces if not in_flap(face[0])]
    flap = [face for face in faces if in_flap(face[0])]
    span = (0, -inward, 0)  # toward larger distances from the hinge
    for i in range(first, final):  # along the hinge line of the flap
        corners = [("top", i, FLAP_COLUMN), ("top", i + 1, FLAP_COLUMN), ("bottom", i + 1, FLAP_COLUMN),
                   ("bottom", i, FLAP_COLUMN)]
        panel.append((corners, "edge", (-1, 0, 0)))
        flap.append((corners, "edge", (1, 0, 0)))
    for i, outside in ((first, 1), (final, -1)):  # at its two ends
        corners = [("top", i, j) for j in range(FLAP_COLUMN, count)] + \
                  [("bottom", i, j) for j in range(rear, FLAP_COLUMN - 1, -1)]
        panel.append((corners, "edge", tuple(outside * value for value in span)))
        flap.append((corners, "edge", tuple(-outside * value for value in span)))

    def closed(vector, offset=0.0):
        """Turn a vector of the outer panel to the closed drawer. Use offset 1 for points and 0 for directions."""
        return vector if inward > 0 else Vector(
            (vector.x, 2 * offset * HINGE_Y - vector.y, 2 * offset * HINGE_Z - vector.z))

    def make(object_name, face_list):
        polygons = []
        for corners, _, direction in face_list:
            corner_points = [points[index[corner]] for corner in corners]
            normal = sum(((a - corner_points[0]).cross(b - corner_points[0])
                          for a, b in zip(corner_points[1:], corner_points[2:])), Vector())
            polygons.append(corners if normal.dot(Vector(direction)) > 0 else corners[::-1])
        used = sorted({index[corner] for corners in polygons for corner in corners})
        remap = {old: new for new, old in enumerate(used)}
        mesh = bpy.data.meshes.new(object_name)
        mesh.from_pydata([closed(points[old], 1.0) for old in used], [],
                         [[remap[index[corner]] for corner in corners] for corners in polygons])
        mesh.materials.append(material)
        uv = mesh.uv_layers.new(name="UVMap")
        result = []
        for face, corners, (_, group, direction) in zip(mesh.polygons, polygons, face_list):
            face.use_smooth = True
            for loop, corner in zip(face.loop_indices, corners):
                point = points[index[corner]]
                along = (point.y - (HINGE_Y - INNER_SPAN)) / (INNER_SPAN + OUTER_SPAN)
                u, v = 1 - along, (point.x - REAR) / chord  # not mirrored on the top, mirrored on the bottom
                if group == "edge":
                    # The edge faces go on into the texture. With the same UVs as the round edges beside them, the
                    # corners would be merged, and their tangents (for the normal map) mixed: bumps can turn into dents.
                    depth = HINGE_Z - point.z + 0.001
                    u += (abs(direction[1])) * depth / (INNER_SPAN + OUTER_SPAN)
                    v -= direction[0] * depth / chord
                uv.data[loop].uv = (u, v)
                result.append(face.normal.copy() if group == "edge" else closed(shading[index[corner]]))
        mesh.normals_split_custom_set(result)
        mesh.update()
        obj = bpy.data.objects.new(object_name, mesh)
        export.objects.link(obj)
        return obj

    # The flap's hinge: the line of FLAP_COLUMN, halfway between top and bottom, in the closed drawer
    ends = [closed((points[index["top", i, FLAP_COLUMN]] + points[index["bottom", i, FLAP_COLUMN]]) / 2, 1.0)
            for i in (first, final)]
    return make(name, panel), make(f"{name}_Flap", flap), ends

def bend_angles():
    """Angles in degrees of the bend bones, from the sill to the tip, and their distances from the sill or the hinge."""
    joints = []
    for (start, end), offset in ((INNER_BEND, 0.0), (OUTER_BEND, SLIDE)):
        step = (end - start) / BEND_BONES
        joints += [(start + (index + 0.5) * step, offset, step) for index in range(BEND_BONES)]
    strength = [(1 - (1 - BEND_TIP) * (place + offset) / (SLIDE + OUTER_SPAN)) * step for place, offset, step in joints]
    return [BEND_ANGLE * value / sum(strength) for value in strength], [place for place, _, _ in joints]


def along(chain, limits, distance):
    """Weights {bone: weight} of a point at distance along a panel: between two neighbouring bones of chain."""
    start, end = limits
    position = min(max((distance - start) / (end - start) * BEND_BONES, 0.0), BEND_BONES)
    index = min(int(position), BEND_BONES - 1)
    weight = smooth(position - index)  # an even change would give a small kink at every bone
    return {chain[index]: 1 - weight, chain[index + 1]: weight}


def outer_chain():
    return ["Fold", *(f"Bend_Outer_{index + 1}" for index in range(BEND_BONES))]


def add_rig(export, side, sign, inner, outer, inner_cap, outer_cap, stopper, flaps):
    """sign: 1 = left, -1 = right. All places and turns are mirrored with it. flaps: from add_wing, mirrored."""
    middle = (REAR + FRONT) / 2
    angles, places = bend_angles()
    inner_bones = [f"Bend_Inner_{index + 1}" for index in range(BEND_BONES)]
    outer_bones = [f"Bend_Outer_{index + 1}" for index in range(BEND_BONES)]
    bones = {"Slide": (HINGE_Y, None)}  # name: (Y of the pivot in the closed drawer, parent)
    for index, name in enumerate(inner_bones):
        bones[name] = HINGE_Y - SLIDE + places[index], inner_bones[index - 1] if index else "Slide"
    bones["Fold"] = HINGE_Y, inner_bones[-1]
    bones["Hinge"] = HINGE_Y, inner_bones[-1]  # the hinge bead (add_hinge): turns half as far as Fold
    for index, name in enumerate(outer_bones):
        bones[name] = HINGE_Y - places[BEND_BONES + index], outer_bones[index - 1] if index else "Fold"
    bones["Flatten_Inner"], bones["Flatten_Outer"] = (HINGE_Y, inner_bones[-1]), (HINGE_Y, "Fold")
    # Flaps: a bone in the middle of the hinge line, on the panel's bend bone that carries the middle of the flap
    flap_bones = {}  # kind: (head, parent)
    for kind, (_, ends, panel) in flaps.items():
        middle_distance = sum(FLAPS[panel]) / 2
        weights = (along(["Slide", *inner_bones], INNER_BEND, SLIDE - middle_distance) if panel == "inner"
                   else along(outer_chain(), OUTER_BEND, middle_distance))
        flap_bones[kind] = (ends[0] + ends[1]) / 2, max(weights, key=weights.get)

    rig = bpy.data.objects.new(f"Wing_Rig_{side}", bpy.data.armatures.new(f"Wing_Rig_{side}"))
    export.objects.link(rig)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (y, parent) in bones.items():
        bone = rig.data.edit_bones.new(name)
        bone.head, bone.tail, bone.roll = (middle, sign * y, HINGE_Z), (middle, sign * y + 0.03, HINGE_Z), 0.0
        if parent:
            bone.parent = rig.data.edit_bones[parent]
            bone.use_connect = False
    for name, (head, parent) in flap_bones.items():
        bone = rig.data.edit_bones.new(name)
        bone.head, bone.tail, bone.roll = head, head + Vector((0, 0.03, 0)), 0.0
        bone.parent, bone.use_connect = rig.data.edit_bones[parent], False
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone in rig.data.bones:
        if any(abs(bone.matrix_local[i][j] - (i == j)) > 1e-5 for i in range(3) for j in range(3)):
            raise RuntimeError(f"{bone.name} does not have the axes of the car")

    def skin(obj, weights):
        """weights(point) returns {bone name: weight}"""
        groups = {}
        for vertex in obj.data.vertices:
            for name, weight in weights(vertex.co).items():
                if weight > 0.001:
                    groups.setdefault(name, obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name))
                    groups[name].add([vertex.index], weight, "REPLACE")
        obj.parent = rig
        modifier = obj.modifiers.new("Armature", "ARMATURE")  # the exporter needs this name
        modifier.object = rig

    skin(inner, lambda p: along(["Slide", *inner_bones], INNER_BEND, sign * p.y - (HINGE_Y - SLIDE)))
    skin(outer, lambda p: along(["Fold", *outer_bones], OUTER_BEND, HINGE_Y - sign * p.y))
    skin(stopper, lambda p: {"Slide": 1.0})
    skin(inner_cap, lambda p: {"Flatten_Inner": 1.0})
    skin(outer_cap, lambda p: {"Flatten_Outer": 1.0})
    for kind, (flap, _, _) in flaps.items():
        skin(flap, lambda p, bone=kind: {bone: 1.0})

    fold_steps = 6
    fold = {0.0: 0.0, SLIDE_END: 0.0}
    fold.update({SLIDE_END + (1 - SLIDE_END) * step / fold_steps: (DIHEDRAL - 180) * step / fold_steps
                 for step in range(1, fold_steps + 1)})
    flat = {0.0: (1, 1, 1), FLATTEN[0]: (1, 1, 1), FLATTEN[1]: (1, FLAT, 1), 1.0: (1, FLAT, 1)}

    def turn(values):
        return {value: Quaternion((1, 0, 0), math.radians(sign * angle)) for value, angle in values.items()}

    open_keys = [("Slide", "location", {0.0: (0, 0, 0), SLIDE_END: (0, sign * SLIDE, 0), 1.0: (0, sign * SLIDE, 0)}),
                 ("Fold", "rotation_quaternion", turn(fold)),
                 ("Hinge", "rotation_quaternion", turn({value: angle / 2 for value, angle in fold.items()})),
                 ("Flatten_Inner", "scale", flat), ("Flatten_Outer", "scale", flat)]
    bend_keys = [(name, "rotation_quaternion", turn({-1.0: -angle, 0.0: 0.0, 1.0: angle}))
                 for name, angle in zip(inner_bones + outer_bones, angles)]
    # Flaps: around their hinge line, argument 1 = trailing edge down by FLAP_ANGLE when the wing is open. Down of the
    # open wing in the closed drawer: -z on the inner panel, +z on the outer one (turned over).
    flap_actions = []
    for kind, (_, ends, panel) in flaps.items():
        axis = (ends[1] - ends[0]).normalized()
        down = Vector((0, 0, -1 if panel == "inner" else 1))
        turn_sign = 1 if axis.cross(Vector((-1, 0, 0))).dot(down) > 0 else -1  # the rear edge goes down
        keys = {value: Quaternion(axis, math.radians(turn_sign * FLAP_ANGLE * value)) for value in (-1.0, 0.0, 1.0)}
        argument = animations.ARGS[f"{kind.lower()}_{side}"]
        flap_actions.append((argument, f"Wing_{kind}_{side}", [(kind, "rotation_quaternion", keys)]))

    data = rig.animation_data_create()
    actions = []
    for argument, name, keys in ((animations.ARGS["wings"], f"Wing_Open_{side}", open_keys),
                                 (animations.ARGS[f"wing_bend_{side}"], f"Wing_Bend_{side}", bend_keys),
                                 *flap_actions):
        action = bpy.data.actions.new(f"{argument}_{name}")
        action.use_fake_user = True
        data.action = action
        for bone, prop, values in keys:
            pose = rig.pose.bones[bone]
            pose.rotation_mode = "QUATERNION"
            rest = getattr(pose, prop).copy()
            for value, key in {-1.0: values[min(values)], **values}.items():  # both strips cover frames 0 to 200
                setattr(pose, prop, key)
                pose.keyframe_insert(prop, frame=100 * (value + 1))
            setattr(pose, prop, rest)
        animations.make_linear(action)
        actions.append((action, data.action_slot))
        data.action = None
    for action, slot in actions:
        track = data.nla_tracks.new()
        track.name = action.name
        strip = track.strips.new(action.name, 0, action)
        strip.name = action.name  # the exporter reads the argument from here
        strip.action_slot = slot
        if (strip.frame_start, strip.frame_end) != (0, 200):
            raise RuntimeError(f"Strip {strip.name} covers frames {strip.frame_start} to {strip.frame_end}")
    data.use_nla = True
    print(f"Wing {side} bend angles:", " ".join(f"{value:.2f}" for value in angles))
    return rig


def new_material(name, color, roughness=None, images=None):
    """Default EDM material with one base color and roughness, or with images: {input: file name}."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    shader.inputs["Base Color"].default_value = (color, color, color, 1)
    if images is None:
        file = f"kitt_rm_{name.lower()}.png"
        textures.write_color(file, (1.0, roughness, 0.0, 1.0))
        images = {"RoughMet (Non-Color)": file}
    for socket, file in images.items():
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(textures.TEXTURES / file))
        if socket != "Base Color":
            node.image.colorspace_settings.name = "Non-Color"
        tree.links.new(node.outputs["Color"], shader.inputs[socket])
    return material


def write_panel_textures():
    """Textures of the panels, for the whole wing. s and c: metres from the inner end and from the rear edge.

    - Height in metres (panel lines and rivets) gives the normal map.
    - The surface is clean: every panel has its own even roughness, and only the lines and rivets have some dirt. Random
      noise (grain, dither) makes PNG files many times larger, and only wide, soft color changes need dither.
    - Everything is calculated with twice the resolution and then averaged, for smooth lines.
    """
    width, height = (2 * size for size in TEXTURE_SIZE)
    span, chord = INNER_SPAN + OUTER_SPAN, FRONT - REAR
    step_s, step_c = span / width, chord / height
    along = span - (np.arange(width, dtype=np.float32) + 0.5) * step_s
    across = chord - (np.arange(height, dtype=np.float32) + 0.5) * step_c
    s, c = np.meshgrid(along, across)
    hinge = INNER_SPAN
    root = hinge - SLIDE  # the sill, when the drawer is out
    front = chord * np.where(s < hinge, 1.0, 1 - (1 - TIP_WIDTH) * (s - hinge) / OUTER_SPAN)  # the front edge
    # The flap line where the model is cut (FLAP_COLUMN in add_panel): this far from the rear edge
    step, edge = WIDTH_STEPS[FLAP_STEP], EDGE_STEPS[-1]
    flap_line, spar = (1 - step) * front - edge + 2 * edge * step, 0.72 * front
    ribs = [root + 0.32, root + 0.64, root + 0.96, hinge + 0.22, hinge + 0.50, hinge + 0.78]
    flaps = [(hinge - FLAPS["inner"][1], hinge - FLAPS["inner"][0]),
             (hinge + FLAPS["outer"][0], hinge + FLAPS["outer"][1])]
    flap = np.zeros(s.shape, dtype=bool)
    for start, end in flaps:
        flap |= (s > start) & (s < end)

    far = np.full(s.shape, 1.0, dtype=np.float32)
    seams, rivets = far.copy(), far.copy()  # distance from the edge of the nearest line, and from the nearest rivet

    def line(distance, half, where=True):
        np.minimum(seams, np.where(where, np.abs(distance) - half, 1.0), out=seams)

    for rib in ribs:
        line(s - rib, SEAM, c > flap_line)
    line(c - spar, SEAM)
    line(c - flap_line, FLAP_GAP, flap)
    for edge in (place for pair in flaps for place in pair):
        line(s - edge, FLAP_GAP, c < flap_line + FLAP_GAP)

    def front_at(place):
        return chord if place < hinge else chord * (1 - (1 - TIP_WIDTH) * (place - hinge) / OUTER_SPAN)

    def steps(start, end):
        count = max(1, round((end - start) / RIVET_STEP))
        return [start + (end - start) * index / count for index in range(count + 1)]

    wanted = []  # rivets along the span first: where rows cross, the others leave a gap
    for part, offset in ((0.72, -0.012), (0.72, 0.012), (0.24, 0.015)):
        for start, end in ((0.02, hinge - 0.016), (hinge + 0.016, span - 0.015)):
            wanted += [(place, part * front_at(place) + offset) for place in steps(start, end)]
    for rib, side, first in [(rib, side, 0.24) for rib in ribs for side in (-0.012, 0.012)] + [
            (hinge, side, 0.0) for side in (-0.016, 0.016)]:
        place = rib + side
        wanted += [(place, height_) for height_ in steps(first * front_at(place) + 0.015, front_at(place) - 0.02)]

    placed, reach = [], 0.02
    for place, up in wanted:
        column, row = int((span - place) / step_s), int((chord - up) / step_c)
        if not (0 <= column < width and 0 <= row < height) or seams[row, column] < RIVET_TO_SEAM:
            continue
        if any(math.hypot(place - a, up - b) < RIVET_GAP for a, b in placed):
            continue
        placed.append((place, up))
        area = (slice(max(0, row - int(reach / step_c)), row + int(reach / step_c)),
                slice(max(0, column - int(reach / step_s)), column + int(reach / step_s)))
        rivets[area] = np.minimum(rivets[area], np.hypot(s[area] - place, c[area] - up))
    print(f"Wing texture: {len(placed)} rivets")

    generator = np.random.default_rng(1982)

    # Every panel is a little different.
    column = np.searchsorted(np.array(sorted([*ribs, hinge])), s)
    number = np.where(flap & (c < flap_line), 40 + (s > hinge), 2 * column + (c > spar))
    panel_tone = generator.uniform(-1, 1, 64).astype(np.float32)[number]

    def rise(value):
        value = np.clip(value, 0, 1)
        return value * value * (3 - 2 * value)

    groove = 1 - rise(seams / 0.0009)
    dome = np.clip(1 - (rivets / RIVET_RADIUS) ** 2, 0, 1)
    relief = RIVET_HEIGHT * dome - SEAM_DEPTH * groove
    slope_c, slope_s = np.gradient(relief, step_c, step_s)  # along the rows (down) and the columns (right)
    normal = np.stack([-slope_s, -slope_c, np.ones_like(relief)], axis=-1)  # DirectX: green is down
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)

    rim = np.exp(-(np.maximum(rivets - RIVET_RADIUS, 0) / 0.0012)) * (dome <= 0)
    dirt = np.maximum(np.exp(-np.maximum(seams, 0) / 0.005), 0.7 * np.exp(-np.maximum(rivets - RIVET_RADIUS, 0) / 0.003))
    dirt *= 0.6

    def half(channel):
        return channel.reshape(height // 2, 2, width // 2, 2).mean(axis=(1, 3))

    def pixels(*channels):
        result = np.empty((height // 2, width // 2, 4), dtype=np.uint8)
        for index, channel in enumerate(channels):
            result[..., index] = np.clip(np.round(channel * 255), 0, 255)
        return result

    normal = np.stack([half(normal[..., axis]) for axis in range(3)], axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    base = half(textures.srgb(PAINT) * (1 + 0.02 * panel_tone - 0.10 * dirt - 0.45 * groove - 0.15 * rim))
    roughness = half(SATIN + 0.035 * panel_tone + 0.12 * dirt + 0.25 * groove - 0.05 * dome)
    textures.write_png("kitt_wing_diffuse.png", pixels(base, base, base, 1.0))
    textures.write_png("kitt_wing_normal.png", pixels(*(normal[..., axis] / 2 + 0.5 for axis in range(3)), 1.0))
    textures.write_png("kitt_wing_roughmet.png", pixels(half(1 - 0.6 * groove - 0.35 * rim), roughness, 0.0,
                                                        half(1 - 0.8 * groove - 0.35 * rim)))


def add_wing(export, side, sill, normals, panel_material, opening_material):
    """Cut the drawer out of the left side of the sill and return the parts of the wing:
    inner and outer panel, their caps, the stopper, and the walls of the opening."""
    material = sill.data.materials[0]
    source, layer = cut_sill(sill.data)
    count = {part: sum(face[layer] == part for face in source.faces) for part in PARTS}
    if not all(count.values()):
        raise RuntimeError(f"The sill was not cut as expected: {count}")

    front = [vertex.co.y for face in source.faces if face[layer] in (LOWER, UPPER) for vertex in face.verts]
    slant = (top(REAR) - HINGE_Z) * math.tan(math.radians(DIHEDRAL))
    if min(front) < HINGE_Y + slant + 0.0002:
        raise RuntimeError(f"The front starts at Y {min(front):.4f}, before the end of the outer panel")

    def front_piece(name, part, end):
        """A closed piece with the original front. Its back is at Y = end."""
        bm, part_layer = keep(source, "wing_part", {part})
        walls = extrude(bm, part_layer, end)
        outward(bm)
        return finish(export, name, bm, normals, material, walls)

    chord = FRONT - REAR
    inner, inner_flap, inner_hinge = add_panel(export, f"Wing_Inner_{side}", inner_sections(), 1, panel_material)
    outer, outer_flap, outer_hinge = add_panel(export, f"Wing_Outer_{side}", outer_sections(), -1, panel_material)
    inner_flap.name = inner_flap.data.name = f"Wing_Flap_{side}"
    outer_flap.name = outer_flap.data.name = f"Wing_Aileron_{side}"
    inner_cap = front_piece(f"Wing_Inner_Cap_{side}", LOWER, HINGE_Y)
    outer_cap = front_piece(f"Wing_Outer_Cap_{side}", UPPER, HINGE_Y)
    stopper = front_piece(f"Wing_Stopper_{side}", UPPER, HINGE_Y - STOPPER)
    stopper.data.transform(Matrix.Translation((0, -SLIDE, 0)))

    # The walls of the opening, seen from inside the opening.
    bm, part_layer = keep(source, "wing_part", {LOWER, UPPER})
    fronts = bm.faces[:]
    extrude(bm, part_layer, HINGE_Y - INNER_SPAN - 0.01)
    bmesh.ops.delete(bm, geom=fronts, context="FACES")
    bm.normal_update()
    middle = Vector(((REAR + FRONT) / 2, 0, HINGE_Z))
    for face in bm.faces:
        center = face.calc_center_median()
        if face.normal.dot(Vector((middle.x, HINGE_Y, middle.z)) - center) < 0:
            face.normal_flip()
    bm.normal_update()
    opening = finish(export, f"Wing_Opening_{side}", bm, normals, opening_material, bm.faces[:])

    bm, _ = keep(source, "wing_part", {FRAME})
    bm.to_mesh(sill.data)
    bm.free()
    source.free()
    set_normals(sill.data, normals)

    print(f"Wing {side}: {chord:.3f} m wide, tip {chord * TIP_WIDTH:.3f} m, {SLIDE + OUTER_SPAN:.3f} m out of the sill, "
          f"caps {1000 * (min(front) - HINGE_Y):.1f} to {1000 * (max(front) - HINGE_Y):.1f} mm, "
          f"panels {1000 * (top(FRONT) - HINGE_Z):.1f} mm (front) to {1000 * (top(REAR) - HINGE_Z):.1f} mm (rear), "
          f"faces {count}")
    # Flaps: (object, the two ends of its hinge line in the closed drawer, panel) by kind
    flaps = {"Flap": (inner_flap, inner_hinge, "inner"), "Aileron": (outer_flap, outer_hinge, "outer")}
    return inner, outer, inner_cap, outer_cap, stopper, opening, flaps


def add_nav_lights(export, side, sign, rig, names, materials):
    """The two lamps of one outer panel, in the closed drawer (the panel is turned 180 degrees around the hinge there):
    lens and glow skinned like the panel, a Point light on an Empty on the nearest bone."""
    color = NAV_COLORS[side]
    x, y = REAR + NAV_CHORD, sign * (HINGE_Y - NAV_PLACE)
    flip = Matrix.Rotation(math.pi, 4, "X")
    # The top faces down in the closed drawer, the bottom up
    lamps = {"Top": Matrix.Translation((x, y, HINGE_Z)) @ flip,
             "Bottom": Matrix.Translation((x, y, 2 * HINGE_Z - bottom(x)))}
    if ("lens", color) not in materials:
        materials["lens", color] = nav_lights.lens_material(color, names)
        materials["glow", color] = nav_lights.glow_material(color)
    weights = along(outer_chain(), OUTER_BEND, NAV_PLACE)
    bone = max(weights, key=weights.get)
    for surface, placement in lamps.items():
        name = f"Nav_Light_{side}_{surface}"
        lens = nav_lights.disc(export, f"{name}_Lens", placement, nav_lights.RADIUS, nav_lights.LIFT,
                               materials["lens", color])
        glow = nav_lights.disc(export, f"{name}_Glow", placement, nav_lights.RADIUS * nav_lights.PHOTO_RING,
                               2 * nav_lights.LIFT, materials["glow", color])
        glow.EDMProps.EMISSIVE_ARG = glow.EDMProps.COLOR_ARG = animations.ARGS["nav_lights"]
        for obj in (lens, glow):
            for bone_name, weight in weights.items():
                group = obj.vertex_groups.new(name=bone_name)
                group.add(range(len(obj.data.vertices)), weight, "REPLACE")
            obj.parent = rig
            obj.modifiers.new("Armature", "ARMATURE").object = rig  # the exporter needs this name

        power, distance, height = NAV_BEAM
        holder = bpy.data.objects.new(f"{name}_Holder", None)  # an Empty between the bone and the animated light
        export.objects.link(holder)
        holder.parent, holder.parent_type, holder.parent_bone = rig, "BONE", bone
        bpy.context.view_layer.update()
        holder.matrix_world = placement @ Matrix.Translation((0, 0, height))
        data = bpy.data.lights.new(f"{name}_Beam", "POINT")
        data.color = nav_lights.COLORS[color]
        data.use_custom_distance, data.cutoff_distance = True, distance
        for frame, value in ((0, 0.0), (100, 0.0), (200, power)):
            data.energy = value
            data.keyframe_insert("energy", frame=frame)
        animations.make_linear(data.animation_data.action)
        light = bpy.data.objects.new(f"{name}_Beam", data)
        light.EDMProps.LIGHT_POWER_ARG = animations.ARGS["nav_beams"]
        export.objects.link(light)
        light.parent = holder
        light.matrix_parent_inverse = Matrix.Identity(4)
        light.matrix_basis = Matrix.Identity(4)
    print(f"Nav lights {side}: {color}, on bone {bone} ({weights[bone]:.2f})")


def add_hinge(export, side, sign, rig, material):
    """The hinge bead of one wing: a half circle on the hinge axis, skinned to the Hinge bone, which turns half as far
    as the outer panel, so the bead always points into the middle of the inside corner. In the closed drawer (the
    inner panel lies toward the middle of the car from the axis, the outer panel folded on top of it) it points toward
    the middle of the car: its upper half inside the outer panel, its lower half inside the inner one. Open, it has
    turned by about 90 degrees and lies on top of both panels."""
    start, end = REAR + HINGE_MARGIN, FRONT - HINGE_MARGIN
    profile = [(sign * HINGE_Y, HINGE_Z)]  # the axis, then the half circle from below to above
    for step in range(HINGE_SEGMENTS + 1):
        angle = math.pi * step / HINGE_SEGMENTS - math.pi / 2
        profile.append((sign * (HINGE_Y - HINGE_RADIUS * math.cos(angle)), HINGE_Z + HINGE_RADIUS * math.sin(angle)))
    data = bmesh.new()
    rings = [[data.verts.new((x, y, z)) for y, z in profile] for x in (start, end)]
    count = len(profile)
    for i in range(count):
        j = (i + 1) % count
        face = data.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
        face.smooth = 0 < i < count - 1  # the round part; the flat side stays sharp
    data.faces.new(rings[0])
    data.faces.new(rings[1][::-1])
    # Faces out of the bead: away from its middle
    middle = Vector(((start + end) / 2, sign * (HINGE_Y - HINGE_RADIUS / 3), HINGE_Z))
    data.normal_update()
    for face in data.faces:
        if face.normal.dot(face.calc_center_median() - middle) < 0:
            face.normal_flip()
    uv = data.loops.layers.uv.new("UVMap")
    for face in data.faces:
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co.x, loop.vert.co.z)
    name = f"Wing_Hinge_{side}"
    obj = bpy.data.objects.new(name, bpy.data.meshes.new(name))
    data.to_mesh(obj.data)
    data.free()
    obj.data.materials.append(material)
    export.objects.link(obj)
    obj.vertex_groups.new(name="Hinge").add(range(len(obj.data.vertices)), 1.0, "REPLACE")
    obj.parent = rig
    obj.modifiers.new("Armature", "ARMATURE").object = rig  # the exporter needs this name


def add_tip_trail(export, side, sign, rig):
    """Connector FLOW_001 (left) or FLOW_002 (right): DCS starts the wingtip trail there. At the rear corner of the tip,
    on the top of the outer panel (TIP_TRAIL), on an Empty on the tip's bend bone, so it follows the unfolding and the
    bending. Placed in the rest pose (closed drawer: the outer panel lies folded, its top down, toward the middle of
    the car from the hinge)."""
    inset, edge = TIP_TRAIL
    weights = along(outer_chain(), OUTER_BEND, OUTER_SPAN - edge)
    bone = max(weights, key=weights.get)
    holder = bpy.data.objects.new(f"Tip_Trail_{side}_Holder", None)  # an Empty between the bone and the connector
    export.objects.link(holder)
    holder.parent, holder.parent_type, holder.parent_bone = rig, "BONE", bone
    bpy.context.view_layer.update()
    holder.matrix_world = Matrix.Translation((REAR + inset, sign * (HINGE_Y - OUTER_SPAN + edge), HINGE_Z))
    connector = bpy.data.objects.new("FLOW_001" if sign > 0 else "FLOW_002", None)
    connector.EDMProps.SPECIAL_TYPE = "CONNECTOR"
    export.objects.link(connector)
    connector.parent = holder
    connector.matrix_parent_inverse = Matrix.Identity(4)
    connector.matrix_basis = Matrix.Identity(4)


def write_vapor(path):
    """Over-wing vapor points (.owv, effects_presets OVERWING_VAPOR in KITT.lua) on the open, unbent wings: only on the
    main panels (no flaps, ailerons or caps), from the leading edge to VAPOR_CHORD of the chord, out to VAPOR_SPAN of
    the span. The vapor starts behind the leading edge near the car and grows backwards and outwards with the vapor
    power, full at VAPOR_FULL; it is densest at the leading edge, thinner toward the tip."""
    strips = [strip for rig in (bpy.data.objects["Wing_Rig_L"], bpy.data.objects["Wing_Rig_R"])
              for track in rig.animation_data.nla_tracks for strip in track.strips]
    muted = {strip: strip.mute for strip in strips}
    for strip in strips:  # only the opening: no bending, flaps or ailerons
        strip.mute = not strip.name.startswith(f"{animations.ARGS['wings']}_")
    bpy.context.scene.frame_set(200)
    root, tip = HINGE_Y, HINGE_Y + SLIDE + OUTER_SPAN * math.cos(math.radians(DIHEDRAL))
    chord = FRONT - REAR

    def place(x, y, z):  # DCS axes: z right; chord part c (0 = leading edge) and span part s (0 = sill)
        s = min(max((abs(z) - root) / (tip - root), 0.0), 1.0)
        fold = (HINGE_Y + SLIDE - root) / (tip - root)
        front = FRONT if s <= fold else FRONT - (1 - TIP_WIDTH) * chord * (s - fold) / (1 - fold)
        return (front - x) / (front - REAR), s

    def onset(x, y, z):
        c, s = place(x, y, z)
        if c > VAPOR_CHORD or s > VAPOR_SPAN:
            return None
        return VAPOR_FULL * max(c / VAPOR_CHORD, (s - VAPOR_INBOARD) / (VAPOR_SPAN - VAPOR_INBOARD), 0.0)

    def peak(x, y, z):
        c, s = place(x, y, z)
        return VAPOR_PEAK * (1 - 0.5 * c / VAPOR_CHORD) * (1 - 0.5 * max(0.0, s - 0.5) / (VAPOR_SPAN - 0.5))

    panels = [bpy.data.objects[f"Wing_{part}_{side}"] for part in ("Inner", "Outer") for side in ("L", "R")]
    plan = edm.plan_overwing_vapor(panels, spacing=VAPOR_SPACING, onset=onset, peak=peak)
    edm.write_overwing_vapor(plan, path)
    for strip, mute in muted.items():
        strip.mute = mute
    bpy.context.scene.frame_set(100)
    print(f"Vapor: {plan['points']} of {plan['points_sampled']} points, slices {plan['counts']}, {Path(path).name}")


def add_wings(export):
    sill = animations.mesh("Body_Trim")
    write_panel_textures()
    panel_material = new_material("Wing_Panels", PAINT, images=PANEL_TEXTURES)
    opening_material = new_material("Wing_Opening", 0.004, 0.9)
    original = sill.data.copy()
    nav_names, nav_materials = nav_lights.write_textures(), {}
    hinge_material = new_material("Wing_Hinge", HINGE_COLOR, HINGE_ROUGHNESS)
    edm.find_edm_nodes(hinge_material)[0].shadow_caster = "SHADOW_CASTER_NO"
    for side, sign in (("L", 1), ("R", -1)):
        if sign < 0:
            mirror(original)
            mirror(sill.data)
        *parts, flaps = add_wing(export, side, sill, Normals(original), panel_material, opening_material)
        if sign < 0:
            for mesh in [sill.data, *(part.data for part in parts), *(flap.data for flap, _, _ in flaps.values())]:
                mirror(mesh)
            flaps = {kind: (flap, [Vector((p.x, -p.y, p.z)) for p in ends], panel)
                     for kind, (flap, ends, panel) in flaps.items()}
        rig = add_rig(export, side, sign, *parts[:-1], flaps)
        bpy.context.scene.frame_set(100)  # the rest pose: the closed drawer
        add_nav_lights(export, side, sign, rig, nav_names, nav_materials)
        add_hinge(export, side, sign, rig, hinge_material)
        add_tip_trail(export, side, sign, rig)
    bpy.data.meshes.remove(original)
    bpy.context.scene.frame_start, bpy.context.scene.frame_end = 0, 200
    write_vapor(VAPOR_FILE)
    bpy.context.scene.frame_set(100)


if __name__ == "__main__":
    write_panel_textures()
