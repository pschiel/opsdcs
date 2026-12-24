"""Read-only audit of imported custom corner normals against face winding."""

from __future__ import annotations

from collections.abc import Iterable
from typing import Any

import bpy  # type: ignore[import-not-found]


def audit_custom_normals(objects: Iterable[bpy.types.Object] | None = None) -> dict[str, Any]:
    """Flag face/corner opposition; inspect winding before changing either normal."""
    selected = list(objects) if objects is not None else list(bpy.context.scene.objects)
    details = []
    issues = []

    for obj in selected:
        if obj.type != "MESH" or not obj.data.has_custom_normals:
            continue
        mesh = obj.data
        opposed = 0
        total = 0
        minimum = 1.0
        for face in mesh.polygons:
            for loop in face.loop_indices:
                dot = face.normal.dot(mesh.corner_normals[loop].vector)
                total += 1
                minimum = min(minimum, dot)
                opposed += dot < 0
        detail = {"object": obj.name, "corners": total, "opposed": opposed,
                  "minimum_dot": minimum}
        details.append(detail)
        if opposed:
            issues.append({"level": "warning", "code": "OPPOSING_CUSTOM_NORMALS", **detail})

    return {"objects_checked": len(selected), "custom_normal_meshes": len(details),
            "counts": {"warning": len(issues)}, "details": details, "issues": issues}
