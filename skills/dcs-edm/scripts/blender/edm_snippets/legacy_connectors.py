"""Connector orientation from the discontinued Tobsen Blender exporter."""

from __future__ import annotations

import math
from collections.abc import Iterable
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Matrix  # type: ignore[import-not-found]

from .legacy_source import axis_rotation


def plan_legacy_connector_orientations(connectors: Iterable[bpy.types.Object]) -> dict[str, Any]:
    """Map old exported connector axes to official-exporter Blender axes.

    The old exporter uses a root Rz(-90) @ Ry(-90) and postmultiplies
    connector rotation by its inverse, without rotating its translation.
    The official exporter uses a root Rx(-90) and a connector Rx(+90).
    Solve root @ converted @ connector_offset = old_exported_orientation.
    """
    old_root = Matrix.Rotation(-math.pi / 2, 4, "Z") @ Matrix.Rotation(-math.pi / 2, 4, "Y")
    official_root = Matrix.Rotation(-math.pi / 2, 4, "X")
    official_offset = Matrix.Rotation(math.pi / 2, 4, "X")
    rotations = {}
    expected_axes = {}
    for obj in connectors:
        if obj.type != "EMPTY" or obj.name not in bpy.context.scene.objects:
            raise ValueError("Select source connector Empties from the active scene")
        if obj.name in rotations:
            raise ValueError(f"Duplicate connector: {obj.name}")
        source = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.to_3x3()
        axes = [source.col[i].length for i in range(3)]
        if (min(axes) <= 0 or max(axes) - min(axes) > 1e-4 * max(axes)
                or source.determinant() <= 0):
            raise ValueError(f"Connector rotation needs positive uniform scale: {obj.name}")
        source = source * (1.0 / axes[0])
        if abs(source.determinant() - 1.0) > 1e-4 or any(
                abs(source.col[i].dot(source.col[j])) > 1e-4
                for i in range(3) for j in range(i + 1, 3)):
            raise ValueError(f"Connector rotation must be orthogonal and right-handed: {obj.name}")
        expected = old_root.to_3x3() @ source @ old_root.inverted().to_3x3()
        converted = (official_root.inverted().to_3x3() @ expected
                     @ official_offset.inverted().to_3x3())
        axis_rotation(converted.to_4x4())
        rotations[obj.name] = tuple(tuple(row) for row in converted)
        expected_axes[obj.name] = tuple(tuple(row) for row in expected)
    if not rotations:
        raise ValueError("Select at least one connector")
    return {"rotations": rotations, "expected_axes": expected_axes}
