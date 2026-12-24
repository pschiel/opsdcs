"""Lamps of the roof console: scaled copies of a dashboard lamp (Dash_Panel_Lights). build_kitt.py calls
add_roof_lamps() after the materials are ready.

In the download, these lamps are only painted, about 10 pixels wide. build_kitt_textures.py makes the painted ones black
(PAINTED_LAMPS), and the copies are exactly in their places, with the same size. They have the material and the UVs of
the dashboard lamps, so they also have the same unlit color.
"""

import bpy
import build_kitt_textures as textures
from mathutils import Matrix, Vector

NAME = "Console_Roof_Lamps"
IMAGE_SIZE = 2048
# How deep the bottom of the dashboard lamps is below the panel (median), as a part of their radius
SINK = 0.28 / 1.92


def dashboard_lamp():
    """Return the faces of one yellow dashboard lamp as lists of (position, normal, UV), with the middle of its
    bottom at the origin, +Z up and a radius of 1."""
    obj = bpy.data.objects["Dash_Panel_Lights"]
    mesh, uvs = obj.data, obj.data.uv_layers.active.data
    turn = obj.matrix_world.to_3x3()
    vertices = {0}  # one lamp: everything that is connected to the first vertex
    grown = True
    while grown:
        size = len(vertices)
        for edge in mesh.edges:
            if vertices & set(edge.vertices):
                vertices.update(edge.vertices)
        grown = len(vertices) > size
    faces = [face for face in mesh.polygons if face.vertices[0] in vertices]
    if (len(faces), len(vertices)) != (30, 31):
        raise RuntimeError(f"Unexpected dashboard lamp: {len(faces)} faces, {len(vertices)} vertices")
    up = sum((turn @ face.normal * face.area for face in faces), Vector()).normalized()
    points = [obj.matrix_world @ mesh.vertices[index].co for index in vertices]
    middle = sum(points, Vector()) / len(points)
    middle += up * min((point - middle).dot(up) for point in points)
    radius = max((point - middle - up * (point - middle).dot(up)).length for point in points)
    straight = up.rotation_difference(Vector((0, 0, 1))).to_matrix()
    return [[(straight @ (obj.matrix_world @ mesh.vertices[mesh.loops[loop].vertex_index].co - middle) / radius,
              straight @ (turn @ mesh.corner_normals[loop].vector).normalized(), uvs[loop].uv.copy())
             for loop in face.loop_indices] for face in faces]


def find(obj, x, y):
    """Return the position, the normal and the metres per pixel where obj shows a pixel of its image."""
    mesh, uvs = obj.data, obj.data.uv_layers.active.data
    mesh.calc_loop_triangles()
    for triangle in mesh.loop_triangles:
        a, b, c = (Vector((uvs[i].uv.x * IMAGE_SIZE, (1 - uvs[i].uv.y) * IMAGE_SIZE)) for i in triangle.loops)
        ab, ac, ap = b - a, c - a, Vector((x, y)) - a
        size = ab.cross(ac)
        if abs(size) < 1e-9:
            continue
        s, t = ap.cross(ac) / size, ab.cross(ap) / size
        if min(s, t, 1 - s - t) < -1e-6:
            continue
        p, q, r = (obj.matrix_world @ mesh.vertices[i].co for i in triangle.vertices)
        scale = ((q - p).cross(r - p).length / abs(size)) ** 0.5
        return p + (q - p) * s + (r - p) * t, (obj.matrix_world.to_3x3() @ triangle.normal).normalized(), scale
    raise RuntimeError(f"{obj.name} does not show the pixel {x}, {y}")


def add_roof_lamps(export):
    lamp = dashboard_lamp()
    points, faces, normals, uvs = [], [], [], []
    for panel, left, top, right, bottom in textures.PAINTED_LAMPS:
        obj = bpy.data.objects[panel]
        position, up, scale = find(obj, (left + right) / 2, (top + bottom) / 2)
        radius = scale * (right - left + bottom - top) / 4
        turn = Vector((0, 0, 1)).rotation_difference(up).to_matrix()
        place = Matrix.Translation(position - up * SINK * radius) @ (turn * radius).to_4x4()
        known = {}  # shared corners, so that every lamp stays one piece
        for face in lamp:
            corners = []
            for point, normal, uv in face:
                key = tuple(round(value, 4) for value in point)
                if key not in known:
                    known[key] = len(points)
                    points.append(place @ point)
                corners.append(known[key])
                normals.append(turn @ normal)
                uvs.append(uv)
            faces.append(corners)
        print(f"Roof lamp on {panel}: radius {radius * 1000:.2f} mm, at {[round(value, 4) for value in position]}")

    mesh = bpy.data.meshes.new(NAME)
    mesh.from_pydata(points, [], faces)
    layer = mesh.uv_layers.new(name="UVChannel_1")
    for item, uv in zip(layer.data, uvs):
        item.uv = uv
    mesh.materials.append(bpy.data.materials["Dash_Panel"])
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.normals_split_custom_set(normals)
    mesh.update()
    export.objects.link(bpy.data.objects.new(NAME, mesh))
    bpy.context.view_layer.update()
