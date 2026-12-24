"""Wireframe of KITT for its TV page (Cockpit/Scripts/Displays/TV/Pages/wireframe.lua): a hand-made low-poly line model like
the rotating wireframe in the series: few long edges per part of the body, detailed wheels. Plain Python:

    python build_kitt_wireframe.py

Writes Cockpit/Scripts/Displays/TV/Wireframe/model.lua: points (metres, +X forward, +Y left, +Z up, tires on Z = 0)
and edges (two point indices and a color, 1 = blue body, 2 = red interior).

The points were read from the parts of kitt.blend (bounds of Front_Glass, Back_Glass, Door_Body_*, Body_Hood, the
bumpers, the tires) and measured on the mesh (see SIDE). SIDE lines are drawn on both sides (Y and -Y), CROSS lines
join a point with its mirror image.
"""

import math
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "Cockpit/Scripts/Displays/TV/Wireframe/model.lua"
BLUE, RED = 1, 2

# Wheel centers (X, Z), |Y| of the tire's outer and inner face, radii
WHEEL_X = (1.175, -1.39)
WHEEL_Z = 0.235
TIRE_OUTER_Y, TIRE_INNER_Y = 0.905, 0.645
TIRE_RADIUS, RIM_RADIUS, HUB_RADIUS = 0.3175, 0.22, 0.07
TIRE_SEGMENTS, RIM_SEGMENTS, HUB_SEGMENTS = 16, 12, 6
TREAD_LINES, SPOKES = 8, 5

# Wheel arches: radius around a point a little above the wheel center, from the front to the rear end of the arch
ARCH_RADIUS, ARCH_Z, ARCH_Y, ARCH_STEPS = 0.42, 0.27, 0.90, 6


def arch(cx):
    """Points of a wheel arch, front to rear (front = +X)."""
    return [(cx + ARCH_RADIUS * math.cos(a), ARCH_Y, ARCH_Z + ARCH_RADIUS * math.sin(a))
            for a in (math.pi * i / ARCH_STEPS for i in range(ARCH_STEPS + 1))]


# Lines on the left side (+Y); each is mirrored to the right side. A line that ends at Y = 0 continues as its mirror
# image: the curves across the car (nose, hood, roof) are drawn from the side to the middle.
# Heights and widths measured on the model (rays down at Y = 0 and Y = 0.7, rays from the side at Z = 0.4 and 0.7):
# the nose is pointed in plan view (half width 0.18 at X 2.40, 0.49 at 2.20, 0.79 at 2.10), the hood rises from
# 0.52 (X 2.30) to 0.89 (cowl, X 0.60) and is lower at its edge, the roof peaks at 1.245 (X -0.4).
SIDE = [
    # Nose in plan view, top and bottom: from the middle to the front corner
    [(2.43, 0.0, 0.47), (2.38, 0.25, 0.50), (2.24, 0.55, 0.52), (2.10, 0.79, 0.52)],
    [(2.36, 0.0, 0.22), (2.30, 0.28, 0.22), (2.15, 0.58, 0.22), (2.02, 0.80, 0.22)],
    # Tip of the nose, top to bottom (in the middle)
    [(2.43, 0.0, 0.47), (2.36, 0.0, 0.22)],
    # Front corner, top to bottom
    [(2.10, 0.79, 0.52), (2.06, 0.80, 0.36), (2.02, 0.80, 0.22)],
    # Hood edge: front corner to the cowl, three segments along the curve
    [(2.10, 0.79, 0.52), (1.80, 0.77, 0.665), (1.30, 0.78, 0.785), (0.62, 0.76, 0.83)],
    # Across the hood (with its crown): at X 1.80, 1.30 and the cowl
    [(1.80, 0.77, 0.665), (1.80, 0.40, 0.69), (1.80, 0.0, 0.70)],
    [(1.30, 0.78, 0.785), (1.30, 0.40, 0.805), (1.30, 0.0, 0.815)],
    [(0.62, 0.76, 0.83), (0.62, 0.40, 0.875), (0.62, 0.0, 0.89)],
    # Across the roof: top of the windshield, rear end of the roof, bottom of the rear glass
    [(-0.25, 0.62, 1.24), (-0.25, 0.0, 1.26)],
    [(-0.95, 0.62, 1.21), (-0.95, 0.0, 1.23)],
    [(-2.03, 0.76, 0.88), (-2.03, 0.0, 0.92)],
    # Spoiler, across
    [(-2.32, 0.78, 0.93), (-2.32, 0.0, 0.93)],

    # Lower outline: front corner, front arch, sill (a quarter of the wheel below its center), rear arch, rear bumper
    # rising towards the tail
    [(2.02, 0.80, 0.22), (1.62, 0.88, 0.25)] + arch(WHEEL_X[0])
    + [(0.72, 0.90, 0.16), (-0.94, 0.90, 0.16)] + arch(WHEEL_X[1]) + [(-2.20, 0.84, 0.29), (-2.44, 0.80, 0.40)],
    # Belt line (bottom of the side windows) from the base of the windshield to the tail
    [(0.55, 0.89, 0.83), (-0.84, 0.90, 0.85), (-1.30, 0.90, 0.88), (-1.80, 0.88, 0.88), (-2.20, 0.83, 0.86),
     (-2.33, 0.79, 0.84)],
    # Waist: the widest line of the body side (Z about 0.6), over the rear fender flare to the tail
    [(2.06, 0.80, 0.42), (1.60, 0.88, 0.55), (0.60, 0.91, 0.60), (-1.10, 0.93, 0.60), (-1.80, 0.895, 0.60),
     (-2.20, 0.85, 0.60), (-2.47, 0.80, 0.60)],
    # Front fender: from the front corner along the side to the door
    [(2.10, 0.79, 0.52), (1.60, 0.86, 0.66), (1.00, 0.89, 0.77), (0.55, 0.89, 0.83)],
    # Rear end: spoiler end, tail lamps, bumper
    [(-2.34, 0.80, 0.93), (-2.36, 0.80, 0.86), (-2.40, 0.80, 0.66), (-2.47, 0.80, 0.60), (-2.47, 0.80, 0.42),
     (-2.44, 0.80, 0.40)],
    # Greenhouse: A-pillar, roof rail (the top of the windshield a little above the rear of the roof), the side of the
    [(0.62, 0.76, 0.83), (-0.25, 0.62, 1.24), (-0.95, 0.62, 1.21), (-2.03, 0.76, 0.88)],
    # Side window: front, top, rear point; the belt line closes it
    [(0.45, 0.84, 0.86), (-0.22, 0.70, 1.18), (-0.92, 0.70, 1.17), (-1.62, 0.84, 0.88)],
    # B-pillar
    [(-0.84, 0.72, 1.175), (-0.84, 0.88, 0.86)],
    # Door: front edge, bottom, rear edge (the belt line is its top)
    [(0.57, 0.90, 0.83), (0.57, 0.91, 0.21), (-0.84, 0.91, 0.21), (-0.84, 0.90, 0.85)],
    # Rear deck and spoiler: from the rear glass back, up to the spoiler and to its end
    [(-2.03, 0.76, 0.88), (-2.12, 0.78, 0.905), (-2.20, 0.78, 0.93), (-2.34, 0.80, 0.93)],
]

# Points joined with their mirror image by a straight line
CROSS = [
    (-2.34, 0.80, 0.93),                       # end of the spoiler
    (-2.36, 0.80, 0.86),                       # top of the tail lamps
    (-2.47, 0.80, 0.60), (-2.47, 0.80, 0.42),  # bumper bulge
    (-2.44, 0.80, 0.40),                       # bottom of the bumper
]


def main():
    points, edges, index = [], [], {}

    def point(p):
        key = tuple(round(c, 4) for c in p)
        if key not in index:
            points.append(key)
            index[key] = len(points)  # 1-based for Lua
        return index[key]

    def line(a, b, color=BLUE):
        pa, pb = point(a), point(b)
        if pa != pb and (pa, pb, color) not in edges and (pb, pa, color) not in edges:  # once, also in the middle
            edges.append((pa, pb, color))

    def mirror(p):
        return (p[0], -p[1], p[2])

    for path in SIDE:
        for side in (lambda p: p, mirror):
            for a, b in zip(path, path[1:]):
                line(side(a), side(b))
    for p in CROSS:
        line(p, mirror(p))

    def ring(x, y, z, radius, segments, start=0.0):
        return [(x + radius * math.cos(start + 2 * math.pi * i / segments), y,
                 z + radius * math.sin(start + 2 * math.pi * i / segments)) for i in range(segments)]

    def loop(ring_points):
        for a, b in zip(ring_points, ring_points[1:] + ring_points[:1]):
            line(a, b)

    for x in WHEEL_X:
        for side in (1, -1):
            outer = ring(x, side * TIRE_OUTER_Y, WHEEL_Z, TIRE_RADIUS, TIRE_SEGMENTS)
            inner = ring(x, side * TIRE_INNER_Y, WHEEL_Z, TIRE_RADIUS, TIRE_SEGMENTS)
            rim = ring(x, side * TIRE_OUTER_Y, WHEEL_Z, RIM_RADIUS, RIM_SEGMENTS)
            hub = ring(x, side * (TIRE_OUTER_Y + 0.02), WHEEL_Z, HUB_RADIUS, HUB_SEGMENTS)
            for r in (outer, inner, rim, hub):
                loop(r)
            step = TIRE_SEGMENTS // TREAD_LINES
            for i in range(0, TIRE_SEGMENTS, step):
                line(outer[i], inner[i])
            spoke_hub = ring(x, side * (TIRE_OUTER_Y + 0.02), WHEEL_Z, HUB_RADIUS, SPOKES, math.pi / 2)
            spoke_rim = ring(x, side * TIRE_OUTER_Y, WHEEL_Z, RIM_RADIUS, SPOKES, math.pi / 2)
            for a, b in zip(spoke_hub, spoke_rim):
                line(a, b)

    lines = ["-- Written by Shapes/Sources/build_kitt_wireframe.py: KITT's wireframe for its TV page (Pages/wireframe.lua).",
             "-- points: metres, +X forward, +Y left, +Z up (tires on Z = 0); edges: two point indices and a color",
             "-- (1 = blue body, 2 = red interior).",
             "return {", "    points = {"]
    lines += ["        { %.3f, %.3f, %.3f }," % p for p in points]
    lines += ["    },", "    edges = {"]
    lines += ["        { %d, %d, %d }," % e for e in edges]
    lines += ["    },", "}", ""]
    OUT.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"Wireframe: {len(points)} points, {len(edges)} edges, {OUT.name}")


main()
