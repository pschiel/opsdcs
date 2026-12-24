"""Collision shells and lines of kitt.edm. build_kitt.py calls add_collision() after add_animations() and before
write_keys(): the tire shells must be parented while nothing is keyed.

Every name is a damage cell (Damage in KITT.lua). The WHEEL_* names are also the collision_shell_name of the
suspension posts in FM/config.lua. A line and a shell can share a name: the exporter drops the ".001".
None of these objects is visible. Coordinates: metres, +X forward, +Y left, +Z up, source pose (tires on Z = 0).
"""

import math

import build_kitt_animations as animations
import bpy
import edm_snippets as edm
from mathutils import Vector

WHEELS = {"FL": "WHEEL_FL", "FR": "WHEEL_FR", "RL": "WHEEL_L", "RR": "WHEEL_R"}
# Wheel lines: vertical, from the bottom of the fully extended tire up to here. They do not move, because the
# FM strut already models the compression. Line length - tire radius = amortizer_max_length in FM/config.lua.
LINE_TOP = 0.60
TIRE_SIDES = 12

# Low-poly body shell, lofted through cross sections that follow the body without its mirrors. It also fills the
# wheel wells. Its floor stays above the ground when the springs are fully compressed.
# X: four points from the floor to the top as (half width, Z), mirrored to the other side
BODY_SHELL = "FUSELAGE_BOTTOM"
BODY_SECTIONS = {
    -2.49: ((0.70, 0.32), (0.80, 0.45), (0.78, 0.58), (0.70, 0.64)),
    -2.20: ((0.81, 0.20), (0.86, 0.50), (0.83, 0.75), (0.74, 0.93)),
    -1.70: ((0.86, 0.18), (0.92, 0.50), (0.88, 0.76), (0.55, 1.04)),
    -1.20: ((0.88, 0.16), (0.94, 0.50), (0.87, 0.82), (0.62, 1.18)),
    -0.95: ((0.88, 0.15), (0.94, 0.50), (0.86, 0.83), (0.58, 1.24)),
    -0.15: ((0.88, 0.15), (0.93, 0.50), (0.85, 0.83), (0.58, 1.245)),
    0.30: ((0.88, 0.15), (0.93, 0.50), (0.85, 0.83), (0.64, 1.05)),
    0.65: ((0.88, 0.15), (0.92, 0.50), (0.85, 0.80), (0.60, 0.92)),
    1.55: ((0.85, 0.15), (0.89, 0.50), (0.84, 0.66), (0.50, 0.79)),
    2.05: ((0.79, 0.15), (0.83, 0.42), (0.80, 0.53), (0.45, 0.64)),
    2.49: ((0.30, 0.20), (0.36, 0.32), (0.34, 0.42), (0.25, 0.46)),
}

# Body lines: DCS keeps one ground contact per damage cell, so each corner of the car has its own cell. Corners
# of different cells must be more than 1 m apart (also on the roof, where the car can lie upside down).
# Left side, mirrored for the right one
BODY_LINES = {
    "NOSE": {"bottom": (2.05, 0.79, 0.16), "end": (2.49, 0.0, 0.22), "upper": (1.55, 0.84, 0.66),
             "roof": (0.08, 0.56, 1.20)},
    "TAIL": {"bottom": (-2.20, 0.81, 0.20), "end": (-2.49, 0.0, 0.32), "upper": (-2.20, 0.83, 0.75),
             "roof": (-1.05, 0.58, 1.21)},
}
SILL = (0.0, 0.88, 0.15)  # shared by front and rear
ROOF_MIDDLE = (-0.48, 0.58, 1.245)


def helper(export, name, vertices, edges, faces, special):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, edges, faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    export.objects.link(obj)
    obj.EDMProps.SPECIAL_TYPE = special
    bpy.context.view_layer.update()
    return obj


def add_body(export):
    vertices, faces = [], []
    for x, half in sorted(BODY_SECTIONS.items()):
        vertices += [(x, y, z) for y, z in half] + [(x, -y, z) for y, z in reversed(half)]
    size = 2 * len(half)
    for start in range(0, len(vertices) - size, size):
        for i in range(size):
            a, b = start + i, start + (i + 1) % size
            faces.append((a, b, b + size, a + size))
    faces.append(tuple(reversed(range(size))))
    faces.append(tuple(range(len(vertices) - size, len(vertices))))
    shell = helper(export, BODY_SHELL, vertices, [], faces, "COLLISION_SHELL")
    volume = sum(face.center.dot(face.normal) * face.area for face in shell.data.polygons)
    if volume < 0:  # all faces point inwards
        shell.data.flip_normals()

    for end, points in BODY_LINES.items():
        for side, sign in (("LEFT", 1), ("RIGHT", -1)):
            order = ("bottom", "end", "upper", "roof")
            vertices = [(x, sign * y, z) for x, y, z in (*(points[key] for key in order), SILL, ROOF_MIDDLE)]
            vertices.append((points["roof"][0], 0.0, points["roof"][2]))
            edges = [(0, 4), (0, 1), (0, 2), (2, 3), (3, 5), (3, 6)]
            helper(export, f"{end}_{side}_SIDE", vertices, edges, [], "COLLISION_LINE")


def add_wheels(export):
    for wheel, name in WHEELS.items():
        tire = animations.mesh(f"Tire_{wheel}")
        points = [tire.matrix_world @ vertex.co for vertex in tire.data.vertices]
        low, high = (Vector([pick(p[i] for p in points) for i in range(3)]) for pick in (min, max))
        center, radius = (low + high) / 2, (high.z - low.z) / 2
        down, up = animations.SUSPENSION[wheel[0]]

        bottom = low.z - down
        edm.scaffold_collision_line(export, name, (center.x, center.y, bottom), (center.x, center.y, LINE_TOP))
        print(f"{name}: DCS contact ({center.x:.4f}, {bottom:.4f}, {-center.y:.4f}), radius {radius:.4f}, "
              f"amortizer max {LINE_TOP - bottom - radius:.4f}, travel {down + up:.4f}")

        # Tire shell: beside the Spin control, so it follows suspension and steering. A round shell needs no spin.
        # One corner points down, so the shell ends exactly at the tire bottom.
        ring = [(math.sin(2 * math.pi * i / TIRE_SIDES) * radius, -math.cos(2 * math.pi * i / TIRE_SIDES) * radius)
                for i in range(TIRE_SIDES)]
        vertices = [(center.x + x, y, center.z + z) for y in (low.y, high.y) for x, z in ring]
        faces = [(i, i + TIRE_SIDES, (i + 1) % TIRE_SIDES + TIRE_SIDES, (i + 1) % TIRE_SIDES)
                 for i in range(TIRE_SIDES)]
        faces += [tuple(range(TIRE_SIDES)), tuple(reversed(range(TIRE_SIDES, 2 * TIRE_SIDES)))]
        shell = helper(export, f"{name}.001", vertices, [], faces, "COLLISION_SHELL")
        if sum((face.center - center).dot(face.normal) for face in shell.data.polygons) < 0:
            shell.data.flip_normals()
        animations.parent_keep(shell, animations.mesh(f"Spin_{wheel}").parent)


def add_collision(export):
    add_body(export)
    add_wheels(export)
    bpy.context.view_layer.update()
    names = {*WHEELS.values(), BODY_SHELL, *(f"{end}_{side}_SIDE" for end in BODY_LINES for side in ("LEFT", "RIGHT"))}
    # The tire shells still have their Blender suffix here.
    names |= {f"{name}.001" for name in WHEELS.values()}
    audit = edm.audit_collision(expected_names=names)
    print("Collision issues:", audit.get("issues"))
