"""Sample upward-facing model surfaces and write an over-wing vapor .owv file.

The .owv is the `SpawnLocationsFile` of an `overwingVapor` preset (aircraft
`effects_presets` entry `{effect = "OVERWING_VAPOR", file = ...}`). DCS resolves
it by file name through the model VFS paths (e.g. the mod's `Shapes`) and draws
one slice of spawn points, chosen by the vapor power it computes from the
flight state.

Layout (little endian):
    char[4] "owv\\0"
    float[6] point bounds in DCS model axes: min x, min y, max z, max x, max y, min z
    float[3] unknown, written as 0
    uint32 1
    uint32 N slice count (stock files: 10)
    N x {uint32 point count, float power threshold (i / (N - 1)) ** 1.5}
    points: float[7] x, y, z, nx, ny, nz, weight; slice after slice
DCS model axes: x forward, y up, z right (Blender X, Z, -Y). Each slice holds
every point of the previous slice; weights rise with the slice. The stored
normal is the inverted outward surface normal (top surfaces store ny = -1).
"""

from __future__ import annotations

import math
import struct
from collections.abc import Callable, Iterable
from pathlib import Path
from typing import Any

import bpy  # type: ignore[import-not-found]

SLICE_COUNT = 10
_PREFIX = struct.Struct("<4s9fII")
_ENTRY = struct.Struct("<If")
_POINT = struct.Struct("<7f")

Point = tuple[float, float, float, float, float, float]
Field = Callable[[float, float, float], float]


def slice_thresholds(count: int = SLICE_COUNT) -> list[float]:
    """Vapor power at which each slice applies, as in the stock files."""
    return [(i / (count - 1)) ** 1.5 for i in range(count)]


def _to_dcs(x: float, y: float, z: float) -> tuple[float, float, float]:
    return x, z, -y


def _sample_surface(objects: Iterable[bpy.types.Object], spacing: float,
                    min_up: float) -> list[Point]:
    points: list[Point] = []
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in objects:
        if obj.type != "MESH":
            raise ValueError(f"{obj.name} is not a mesh")
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        try:
            mesh.calc_loop_triangles()
            matrix = evaluated.matrix_world
            normal_matrix = matrix.to_3x3().inverted_safe().transposed()
            for tri in mesh.loop_triangles:
                a, b, c = (matrix @ mesh.vertices[i].co for i in tri.vertices)
                normal = (normal_matrix @ tri.normal).normalized()
                if normal.z < min_up:
                    continue
                area = (b - a).cross(c - a).length / 2
                count = max(1, round(area / (spacing * spacing)))
                for k in range(count):
                    # R2 low-discrepancy sequence folded into the triangle.
                    u = (0.5 + k * 0.7548776662466927) % 1.0
                    v = (0.5 + k * 0.5698402909980532) % 1.0
                    if u + v > 1.0:
                        u, v = 1.0 - u, 1.0 - v
                    p = a + (b - a) * u + (c - a) * v
                    n = _to_dcs(-normal.x, -normal.y, -normal.z)
                    points.append((*_to_dcs(p.x, p.y, p.z), *n))
        finally:
            evaluated.to_mesh_clear()
    return points


def plan_overwing_vapor(objects: Iterable[bpy.types.Object], *, spacing: float = 0.1,
                        min_up: float = 0.5, onset: Callable[[float, float, float], float | None] | None = None,
                        peak: Field | None = None, max_points: int = 2500,
                        slice_count: int = SLICE_COUNT) -> dict[str, Any]:
    """Sample evaluated surfaces facing up (world normal z >= `min_up`) every
    `spacing` metres and build vapor slices.

    `onset(x, y, z)` is the vapor power 0..1 at which a point first appears, or
    None to leave the point out (e.g. behind the suction area of the wing), and
    `peak(x, y, z)` its weight at full power, both in DCS model axes (x forward,
    y up, z right, metres). Defaults: onset 0.05, peak 0.8. A point enters the
    first slice whose threshold reaches its onset; its weight rises with the
    square root of (power - onset) / (1 - onset), from 5 % of peak.
    """
    if not math.isfinite(spacing) or spacing <= 0:
        raise ValueError("spacing must be positive")
    if slice_count < 2:
        raise ValueError("slice_count must be at least 2")
    onset = onset or (lambda x, y, z: 0.05)
    peak = peak or (lambda x, y, z: 0.8)
    sampled_points = _sample_surface(list(objects), spacing, min_up)
    if not sampled_points:
        raise ValueError("No upward-facing surface found")
    sampled = len(sampled_points)
    points, starts = [], []
    for point in sampled_points:
        start = onset(*point[:3])
        if start is not None:
            points.append(point)
            starts.append(min(1.0, max(0.0, start)))
    if not points:
        raise ValueError("onset left out every point")
    if len(points) > max_points:
        step = len(points) / max_points
        keep = [int(i * step) for i in range(max_points)]
        points, starts = [points[i] for i in keep], [starts[i] for i in keep]
    fields = [(start, max(0.0, peak(*p[:3]))) for p, start in zip(points, starts)]
    thresholds = slice_thresholds(slice_count)
    slices: list[list[tuple[float, ...]]] = []
    for power in thresholds:
        part = []
        for point, (start, top) in zip(points, fields):
            if start > power:
                continue
            rise = 1.0 if start >= 1.0 else (power - start) / (1.0 - start)
            part.append((*point, top * max(0.05, math.sqrt(max(0.0, rise)))))
        slices.append(part)
    return {"points_sampled": sampled, "points": len(points), "thresholds": thresholds,
            "counts": [len(part) for part in slices], "slices": slices}


def write_overwing_vapor(plan: dict[str, Any], path: str | Path) -> Path:
    """Write a plan from `plan_overwing_vapor` as an .owv file."""
    slices = plan["slices"]
    every = [p for part in slices for p in part]
    if not every:
        raise ValueError("All slices are empty")
    xs, ys, zs = ([p[i] for p in every] for i in range(3))
    path = Path(path)
    with path.open("wb") as out:
        out.write(_PREFIX.pack(b"owv\0", min(xs), min(ys), max(zs), max(xs), max(ys), min(zs),
                               0.0, 0.0, 0.0, 1, len(slices)))
        for part, threshold in zip(slices, plan["thresholds"]):
            out.write(_ENTRY.pack(len(part), threshold))
        for p in every:
            out.write(_POINT.pack(*p))
    return path


def read_overwing_vapor(path: str | Path) -> dict[str, Any]:
    """Read an .owv: header values, per-slice counts and thresholds, point bounds."""
    data = Path(path).read_bytes()
    magic, *header, flag, count = _PREFIX.unpack_from(data, 0)
    if magic != b"owv\0":
        raise ValueError("not an .owv file")
    entries = [_ENTRY.unpack_from(data, _PREFIX.size + i * _ENTRY.size) for i in range(count)]
    start = _PREFIX.size + count * _ENTRY.size
    total = (len(data) - start) // _POINT.size
    if sum(n for n, _ in entries) != total or (len(data) - start) % _POINT.size:
        raise ValueError("slice counts do not match the point data")
    points = [_POINT.unpack_from(data, start + i * _POINT.size) for i in range(total)]
    return {"bounds": header[:6], "unknown": header[6:], "flag": flag,
            "counts": [n for n, _ in entries], "thresholds": [t for _, t in entries],
            "points": points}
