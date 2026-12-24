"""Scaffold simple EDM collision helpers: box shells and named line segments."""

from __future__ import annotations

import math
from collections.abc import Sequence
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Vector  # type: ignore[import-not-found]

from .mutation import run_mutation


def _vector(value: Sequence[float], label: str) -> Vector:
    vector = Vector(value)
    if len(vector) != 3 or not all(map(math.isfinite, vector)):
        raise ValueError(f"{label} needs three finite coordinates")
    return vector


def _check_name(name: str) -> None:
    if not name or bpy.data.objects.get(name) or bpy.data.meshes.get(name):
        raise ValueError(f"Object or mesh already exists or name is empty: {name!r}")


def _link(collection: bpy.types.Collection, name: str, verts: list, edges: list, faces: list,
          special: str) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, edges, faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.EDMProps.SPECIAL_TYPE = special
    return obj


def scaffold_collision_box(collection: bpy.types.Collection, name: str,
                           minimum: Sequence[float], maximum: Sequence[float]) -> dict[str, Any]:
    """Create a closed, outward-facing COLLISION_SHELL box from world-space extents.

    Vertices carry the world coordinates; the object keeps identity transforms
    and one material index. The name must match the descriptor's expected name.
    """
    _check_name(name)
    low, high = _vector(minimum, "minimum"), _vector(maximum, "maximum")
    if any(high[i] <= low[i] for i in range(3)):
        raise ValueError("maximum must exceed minimum on every axis")

    def apply() -> dict:
        verts = [(x, y, z) for x in (low.x, high.x) for y in (low.y, high.y) for z in (low.z, high.z)]
        faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1),
                 (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        obj = _link(collection, name, verts, [], faces, "COLLISION_SHELL")
        return {"object": obj.name, "minimum": tuple(low), "maximum": tuple(high),
                "size": tuple(high - low)}

    return run_mutation(f"Create collision shell {name}", True, apply)


def scaffold_collision_line(collection: bpy.types.Collection, name: str,
                            start: Sequence[float], end: Sequence[float]) -> dict[str, Any]:
    """Create a one-segment COLLISION_LINE from world-space endpoints.

    The name must match the consumer's expected name, such as an FM
    collision_shell_name or a sling-cargo corner name.
    """
    _check_name(name)
    first, second = _vector(start, "start"), _vector(end, "end")
    if (second - first).length <= 0:
        raise ValueError("Line endpoints must differ")

    def apply() -> dict:
        obj = _link(collection, name, [tuple(first), tuple(second)], [(0, 1)], [], "COLLISION_LINE")
        return {"object": obj.name, "start": tuple(first), "end": tuple(second),
                "length": (second - first).length}

    return run_mutation(f"Create collision line {name}", True, apply)
