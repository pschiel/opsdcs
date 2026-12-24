"""Side mirrors of the cockpit EDM: real mirror images on the existing glass. build_kitt.py calls add_mirrors().

- Glass: an EDM Mirror material for each side and new UVs, 0..1 across the glass. The image of DCS is not flipped, so
  U is: the driver's left edge has U = 1. Liveries/Cockpit_KITT/default/description.lua puts mirrors0 (left) and
  mirrors1 (right) on these materials. DCS draws the images only in the cockpit: kitt.edm keeps the download's
  material (Mirror_Realistic, a smooth metal), so the glass looks like a mirror from outside. build_kitt.py calls
  use_mirror_images(False) before it exports kitt.edm and use_mirror_images(True) after it.
- Connector: one near the outer edge of each glass, parented to the door. It is the mirror, not a camera: DCS
  reflects the line from the eyes to the connector on its plane, so the image changes with the head position
  (tested). Its -X axis is the normal of the mirror, +Z is up.
  As in a real car, the mirror is adjusted for the driver: the connector is turned so that, from the normal eye
  position, the view goes back, OUTWARD and DOWN. It does not have exactly the angle of the glass.
- Glass: flush_glass() replaces the download's glass block with one flat face that closes the housing opening.
  It does not move: a turned glass opened gaps at the edge of the housing.
- Adjustment: two cockpit arguments per mirror turn only the connector around the middle of the glass,
  -1..1 = -TURN..TURN. The view turns twice as far.
  Up/down: 1 = up. Left/right: 1 = to the driver's right. Systems/Mirrors.lua has the parameters for them.
"""

import math

import bmesh
import bpy
import build_kitt_args as registry
import edm_snippets as edm
from build_kitt_split import COCKPIT_ORIGIN
import numpy as np
from mathutils import Matrix, Quaternion, Vector

# glass, door: material, connector, arguments for up/down and left/right
MIRRORS = {
    ("Door_Mirror_FL", "Door_FL"): ("Kitt_Mirror_Left", "KITT_MIRROR_LEFT", registry.MIRRORS["mirror_left_up_down"],
                                    registry.MIRRORS["mirror_left_left_right"]),
    ("Door_Mirror_FR", "Door_FR"): ("Kitt_Mirror_Right", "KITT_MIRROR_RIGHT", registry.MIRRORS["mirror_right_up_down"],
                                    registry.MIRRORS["mirror_right_left_right"]),
}
TURN = 10  # degrees
RECESS = 0.007  # metres: the flat glass sits this far behind the opening of the housing (flush_glass)
GLASS_MATERIALS = {}  # glass name: (download's material, mirror material), filled by add_mirrors()

CONNECTOR_OUTWARD = 0.073  # metres from the middle of the glass
EYES = Vector(COCKPIT_ORIGIN)  # the driver's eyes
OUTWARD, DOWN = math.radians(10), math.radians(5)  # view from the normal eye position


def mirror_material(name):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    material.node_tree.nodes.clear()
    node = edm.create_material_node(material, "EDM_Mirror_Material")
    output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
    material.node_tree.links.new(node.outputs["Surface"], output.inputs["Surface"])
    return material


def flush_glass(glass, housing):
    """Replace the glass with one flat face that closes the housing opening like the bottom of a cup. The download's
    glass is a 6.6 mm block with a rounded edge that sits loose in the housing. Plane: fitted through the housing
    vertices next to the glass outline. Outline: the housing cut with that plane, moved in 0.5 mm steps from 5 mm in
    front of it to 25 mm behind it, until a closed cut loop encloses the glass: the opening. The glass is the cut RECESS
    deeper, the smallest loop there that encloses the glass: the inner wall. Returns the depth behind the plane in
    metres."""
    gw, hw = glass.matrix_world, housing.matrix_world
    points = [gw @ vertex.co for vertex in glass.data.vertices]
    center = sum(points, Vector()) / len(points)
    old_normal = sum(((gw.to_3x3() @ face.normal) * face.area for face in glass.data.polygons), Vector()).normalized()
    housing_points = np.array([hw @ vertex.co for vertex in housing.data.vertices])
    rim = np.unique(np.round([housing_points[np.argmin(np.linalg.norm(housing_points - np.array(p), axis=1))]
                              for p in points if abs((p - center).dot(old_normal)) < 0.01], 5), axis=0)
    rim_center = Vector(rim.mean(axis=0))
    normal = Vector(np.linalg.svd(rim - rim.mean(axis=0))[2][2]).normalized()
    if normal.dot(old_normal) < 0:
        normal = -normal
    right = (-normal).cross(Vector((0, 0, 1))).normalized()
    up = right.cross(-normal)

    def flat(p):
        q = Vector(p) - rim_center
        return q.dot(right), q.dot(up)

    def encloses(loop, point):
        polygon, (x, y), hit = [flat(p) for p in loop], flat(point), False
        for (x1, y1), (x2, y2) in zip(polygon, polygon[1:] + polygon[:1]):
            if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
                hit = not hit
        return hit

    def area(loop):
        polygon = [flat(p) for p in loop]
        return abs(sum(x1 * y2 - x2 * y1 for (x1, y1), (x2, y2) in zip(polygon, polygon[1:] + polygon[:1]))) / 2

    def cut_loops(depth):
        mesh = bmesh.new()
        mesh.from_mesh(housing.data)
        mesh.transform(hw)
        cut = bmesh.ops.bisect_plane(mesh, geom=mesh.verts[:] + mesh.edges[:] + mesh.faces[:],
                                     plane_co=rim_center - normal * depth, plane_no=normal)["geom_cut"]
        neighbours = {}
        for edge in (item for item in cut if isinstance(item, bmesh.types.BMEdge)):
            for a, b in (edge.verts, reversed(edge.verts)):
                neighbours.setdefault(a, []).append(b)
        loops, seen = [], set()
        for start in neighbours:
            if start in seen or len(neighbours[start]) != 2:
                continue
            loop, previous, current = [start], None, start
            seen.add(start)
            while loop:
                following = [v for v in neighbours[current] if v is not previous]
                if len(neighbours[current]) != 2 or not following:
                    loop = None
                    break
                previous, current = current, following[0]
                if current is start:
                    break
                if current in seen:
                    loop = None
                    break
                seen.add(current)
                loop.append(current)
            if loop and len(loop) > 8:
                loops.append([vertex.co.copy() for vertex in loop])
        mesh.free()
        return loops

    for step in range(61):
        depth = step * 0.0005 - 0.005
        if any(encloses(loop, center) for loop in cut_loops(depth)):
            break
    else:
        raise RuntimeError(f"{housing.name}: no closed opening around {glass.name}")
    # Recessed: the cut RECESS deeper meets the inner wall again all around, so the glass stays flush with it
    depth += RECESS
    loops = [loop for loop in cut_loops(depth) if encloses(loop, center)]
    if not loops:
        raise RuntimeError(f"{housing.name}: no closed inner wall {RECESS * 1000:.0f} mm behind the opening")
    loop = min(loops, key=area)
    mesh = bpy.data.meshes.new(glass.data.name)
    mesh.from_pydata([tuple(gw.inverted() @ p) for p in loop], [], [list(range(len(loop)))])
    if (gw.to_3x3() @ mesh.polygons[0].normal).dot(normal) < 0:
        mesh.flip_normals()
    mesh.uv_layers.new()
    for material in glass.data.materials:
        mesh.materials.append(material)
    old = glass.data
    glass.data = mesh
    bpy.data.meshes.remove(old)
    return depth


def set_uvs(glass):
    """Project the glass along its mean normal and return its center, width, height and its right side."""
    mesh = glass.data
    rotation = glass.matrix_world.to_3x3()
    normal = sum(((rotation @ face.normal) * face.area for face in mesh.polygons), Vector()).normalized()
    right = (-normal).cross(Vector((0, 0, 1))).normalized()  # as the driver sees it
    up = right.cross(-normal)
    points = np.array([glass.matrix_world @ vertex.co for vertex in mesh.vertices])
    across, height = points @ np.array(right), points @ np.array(up)
    size = np.ptp(across), np.ptp(height)
    u, v = 1 - (across - across.min()) / size[0], (height - height.min()) / size[1]
    for loop in mesh.loops:
        mesh.uv_layers[0].data[loop.index].uv = u[loop.vertex_index], v[loop.vertex_index]
    return Vector((points.min(axis=0) + points.max(axis=0)) / 2), *size, right


def adjusted(position):
    """Rotation of a mirror at this position that shows the wanted view from EYES."""
    side = 1 if position.y > 0 else -1
    view = Vector((-math.cos(OUTWARD) * math.cos(DOWN), side * math.sin(OUTWARD) * math.cos(DOWN), -math.sin(DOWN)))
    normal = (view - (position - EYES).normalized()).normalized()
    x = -normal
    y = Vector((0, 0, 1)).cross(x).normalized()
    return Matrix((x, y, x.cross(y))).transposed().to_4x4()


def attach(obj, parent, world):
    obj.parent = parent
    obj.matrix_parent_inverse = parent.matrix_world.inverted()
    obj.matrix_basis = world
    bpy.context.view_layer.update()


def control(export, name, parent, pivot, argument, axis, degrees):
    """Empty at the pivot that turns around the axis: argument 1 = degrees."""
    empty = bpy.data.objects.new(name, None)
    export.objects.link(empty)
    empty.empty_display_size = 0.02
    empty.rotation_mode = "QUATERNION"
    attach(empty, parent, Matrix.Translation(pivot))
    edm.key_argument(empty, argument, name, "rotation_quaternion",
                     {value: tuple(Quaternion(axis, math.radians(value * degrees))) for value in (-1, 0, 1)})
    bpy.context.scene.frame_set(100)
    return empty


def use_mirror_images(on):
    """True: the glass gets the mirror material (Cockpit_KITT.edm). False: the download's metal (kitt.edm)."""
    for glass_name, (metal, mirror) in GLASS_MATERIALS.items():
        bpy.data.objects[glass_name].data.materials[0] = mirror if on else metal


def add_mirrors(export):
    bpy.context.scene.frame_set(100)  # doors closed
    for (glass_name, door_name), (material, connector_name, up_down, left_right) in MIRRORS.items():
        glass, door = bpy.data.objects[glass_name], bpy.data.objects[door_name]
        if [slot.name for slot in glass.data.materials] != ["Mirror_Realistic"] or glass.data.users != 1:
            raise RuntimeError(f"{glass_name} has other materials or a shared mesh")
        glass.data.materials[0].use_fake_user = True  # kept while the mirror material is on the glass
        GLASS_MATERIALS[glass_name] = (glass.data.materials[0], mirror_material(material))
        glass.data.materials[0] = GLASS_MATERIALS[glass_name][1]
        housing = bpy.data.objects[glass_name.replace("Door_Mirror", "Mirror_Body")]
        print(f"Mirror {glass_name}: flat glass {flush_glass(glass, housing) * 1000:.1f} mm behind the rim plane")
        center, width, height, right = set_uvs(glass)
        attach(glass, door, glass.matrix_world.copy())  # moves with the door, not with the adjustment
        yaw = control(export, f"{connector_name}_Left_Right", door, center, left_right, Vector((0, 0, 1)), TURN)
        tilt = control(export, f"{connector_name}_Up_Down", yaw, center, up_down, right, -TURN)

        connector = bpy.data.objects.new(connector_name, None)
        export.objects.link(connector)
        connector.empty_display_size = 0.03
        connector.EDMProps.SPECIAL_TYPE = "CONNECTOR"
        center.y += CONNECTOR_OUTWARD if center.y > 0 else -CONNECTOR_OUTWARD
        attach(connector, tilt, Matrix.Translation(center) @ adjusted(center))
        if (connector.matrix_world.translation - center).length > 1e-4:
            raise RuntimeError(f"{connector_name} is not at its place")
        print(f"Mirror {connector_name}: {[round(x, 3) for x in center]}, glass {width:.3f} x {height:.3f} m, "
              f"aspect {width / height:.2f}, normal {[round(-x, 3) for x in connector.matrix_world.col[0][:3]]}")
        bpy.context.scene.frame_set(200)  # doors open
        moved = (connector.matrix_world.translation - center).length
        bpy.context.scene.frame_set(100)
        if moved < 0.1:
            raise RuntimeError(f"{connector_name} does not move with its door")
