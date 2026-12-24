"""Sample evaluated mesh extents and scaffold a covering EDM bounding box."""

from __future__ import annotations

import math
from collections.abc import Iterable, Sequence
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Vector  # type: ignore[import-not-found]

from .mutation import run_mutation


def plan_swept_bounds(objects: Iterable[bpy.types.Object], frames: Sequence[float],
                      *, padding: float = 0.0) -> dict[str, Any]:
    """Include evaluated modifier/deformation geometry at every requested frame.

    Collection helpers and collision meshes should be excluded by the caller.
    The scene's original frame is restored even if evaluation fails.
    """
    selected = list(objects)
    if not selected or any(obj.type != "MESH" for obj in selected):
        raise ValueError("Supply one or more render mesh objects")
    if not frames or any(not math.isfinite(float(frame)) for frame in frames):
        raise ValueError("Supply finite frames to sample")
    if not math.isfinite(padding) or padding < 0:
        raise ValueError("padding must be nonnegative")
    scene = bpy.context.scene
    original = (scene.frame_current, scene.frame_subframe)
    low = Vector((math.inf,) * 3)
    high = Vector((-math.inf,) * 3)
    sampled = 0
    try:
        for frame in frames:
            frame = float(frame)
            whole = math.floor(frame)
            scene.frame_set(whole, subframe=frame - whole)
            depsgraph = bpy.context.evaluated_depsgraph_get()
            for obj in selected:
                evaluated = obj.evaluated_get(depsgraph)
                mesh = evaluated.to_mesh()
                try:
                    for vertex in mesh.vertices:
                        point = evaluated.matrix_world @ vertex.co
                        for axis in range(3):
                            low[axis] = min(low[axis], point[axis])
                            high[axis] = max(high[axis], point[axis])
                        sampled += 1
                finally:
                    evaluated.to_mesh_clear()
    finally:
        scene.frame_set(original[0], subframe=original[1])
    if not sampled:
        raise ValueError("Selected meshes contain no evaluated vertices")
    low -= Vector((padding,) * 3)
    high += Vector((padding,) * 3)
    size = tuple(max(high[i] - low[i], 0.01) for i in range(3))
    return {"objects": [obj.name for obj in selected], "frames": list(frames),
            "min": tuple(low), "max": tuple(high),
            "center": tuple((low + high) * 0.5), "size": size,
            "vertices_sampled": sampled}


def scaffold_bounds(collection: bpy.types.Collection, name: str,
                    plan: dict[str, Any]) -> dict[str, Any]:
    """Create a BOUNDING_BOX Empty. The exporter's box goes from -1 to 1, so its scale is half the size."""
    if bpy.data.objects.get(name):
        raise ValueError(f"Object already exists: {name}")
    center, size = Vector(plan["center"]), Vector(plan["size"])
    if len(center) != 3 or len(size) != 3 or not all(map(math.isfinite, (*center, *size))):
        raise ValueError("Plan needs finite center and size vectors")
    if min(size) <= 0:
        raise ValueError("Bounding-box dimensions must be positive")

    def apply() -> dict:
        obj = bpy.data.objects.new(name, None)
        collection.objects.link(obj)
        obj.empty_display_type = "CUBE"
        obj.location = center
        obj.scale = size / 2
        obj.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"
        return {"object": obj.name, "center": tuple(center), "size": tuple(size)}

    return run_mutation(f"Create EDM bounds {name}", True, apply)
