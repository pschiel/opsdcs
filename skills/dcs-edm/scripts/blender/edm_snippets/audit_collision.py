"""Read-only report of EDM collision helpers: shells and named lines."""

from __future__ import annotations

from collections.abc import Iterable
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Vector  # type: ignore[import-not-found]

_TYPES = ("COLLISION_SHELL", "COLLISION_LINE")


def _round(vector: Iterable[float]) -> list[float]:
    return [round(value, 4) for value in vector]


def audit_collision(
    objects: Iterable[bpy.types.Object] | None = None,
    *,
    expected_names: Iterable[str] | None = None,
    max_segments: int = 16,
) -> dict[str, Any]:
    """Report collision shells and lines with world placement; never edits the scene.

    expected_names is an explicit list from the unit descriptor, such as ship
    GT.DM area names, FM collision_shell_name values, or sling-cargo corner
    names. Coordinates are Blender world space from the evaluated mesh.
    """
    selected = list(objects) if objects is not None else list(bpy.context.scene.objects)
    expected = set(expected_names) if expected_names is not None else None
    depsgraph = bpy.context.evaluated_depsgraph_get()
    issues: list[dict[str, Any]] = []
    reports: list[dict[str, Any]] = []

    def issue(level: str, code: str, **context: Any) -> None:
        issues.append({"level": level, "code": code, **context})

    found: set[str] = set()
    for obj in selected:
        props = getattr(obj, "EDMProps", None)
        special = props.SPECIAL_TYPE if props is not None else None
        if special not in _TYPES:
            if expected is not None and obj.name in expected:
                issue("error", "EXPECTED_NAME_NOT_COLLISION", object=obj.name, special_type=special)
            continue
        found.add(obj.name)
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        try:
            world = obj.matrix_world
            points = [world @ vertex.co for vertex in mesh.vertices]
            report: dict[str, Any] = {
                "object": obj.name, "type": special, "data_type": obj.type,
                "parent": obj.parent.name if obj.parent else None,
                "parent_bone": obj.parent_bone or None,
                "collections": [collection.name for collection in obj.users_collection],
                "location": _round(world.translation),
                "rotation_euler": _round(obj.rotation_euler) if obj.rotation_mode != "QUATERNION"
                else None, "scale": _round(obj.scale),
                "vertices": len(mesh.vertices), "edges": len(mesh.edges), "faces": len(mesh.polygons),
            }
            if points:
                low = Vector(tuple(min(point[i] for point in points) for i in range(3)))
                high = Vector(tuple(max(point[i] for point in points) for i in range(3)))
                report.update({"bounds_min": _round(low), "bounds_max": _round(high),
                               "size": _round(high - low)})
            else:
                issue("error", "EMPTY_COLLISION_GEOMETRY", object=obj.name)

            if any(abs(value) > 1e-6 for value in obj.rotation_euler) or \
                    any(abs(value - 1.0) > 1e-6 for value in obj.scale):
                issue("info", "TRANSFORM_NOT_APPLIED", object=obj.name)
            if obj.animation_data and obj.animation_data.action:
                issue("info", "ANIMATED_COLLISION_HELPER", object=obj.name,
                      action=obj.animation_data.action.name)
            if any(modifier.type == "ARMATURE" for modifier in obj.modifiers):
                issue("warning", "SKINNED_COLLISION_HELPER", object=obj.name)

            if special == "COLLISION_SHELL":
                material_indices = sorted({poly.material_index for poly in mesh.polygons})
                report["material_indices"] = material_indices
                if len(material_indices) > 1:
                    # The installed exporter keeps only the final material subset of a shell.
                    issue("warning", "MULTI_MATERIAL_SHELL", object=obj.name, indices=material_indices)
                if not mesh.polygons:
                    issue("warning", "SHELL_WITHOUT_FACES", object=obj.name)
            else:
                segments = [[_round(points[edge.vertices[0]]), _round(points[edge.vertices[1]])]
                            for edge in mesh.edges]
                report["segments"] = segments[:max_segments]
                report["segments_truncated"] = len(segments) > max_segments
                if not segments:
                    issue("error", "LINE_WITHOUT_EDGES", object=obj.name)
        finally:
            evaluated.to_mesh_clear()
        reports.append(report)

    if expected is not None:
        for name in sorted(expected - found):
            if not any(entry["code"] == "EXPECTED_NAME_NOT_COLLISION" and entry["object"] == name
                       for entry in issues):
                issue("warning", "MISSING_COLLISION_NAME", name=name)
        for name in sorted(found - expected):
            issue("info", "UNLISTED_COLLISION_NAME", object=name)

    counts = {level: sum(entry["level"] == level for entry in issues)
              for level in ("error", "warning", "info")}
    return {"objects": reports, "expected_names": sorted(expected) if expected is not None else None,
            "counts": counts, "issues": issues}
