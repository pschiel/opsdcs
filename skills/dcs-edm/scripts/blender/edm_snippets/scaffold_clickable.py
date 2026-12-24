"""Scaffold an exportable rigid control and an explicitly placed EDM connector."""

from __future__ import annotations

import math
from collections.abc import Mapping, Sequence
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Matrix, Quaternion, Vector  # type: ignore[import-not-found]

from .edm_api import enum_items
from .mutation import run_mutation
from .scaffold_argument import scaffold_argument


def scaffold_clickable(
    mesh: bpy.types.Object,
    collection: bpy.types.Collection,
    control_name: str,
    connector_name: str,
    argument: int,
    description: str,
    property_name: str,
    keyframes: Mapping[float, Any],
    *,
    connector_world: Sequence[float],
    pivot_world: Sequence[float] | None = None,
    connector_rotation: Sequence[float] = (1, 0, 0, 0),
) -> dict:
    """Create a rigid argument control and connector for a caller-defined clickable.

    Coordinates are world-space at the neutral argument value (frame 100).
    The connector is a point, not a clickable volume. Cockpit clickabledata.lua
    must reference the exported connector and argument separately.
    """
    if mesh.type != "MESH" or mesh.name not in collection.all_objects:
        raise ValueError("mesh must be a mesh in the supplied export collection")
    if mesh.parent and (mesh.parent_type != "OBJECT" or mesh.parent.name not in collection.all_objects):
        raise ValueError("mesh parent must be an exported object parent; bone parenting is unsupported")
    if control_name == connector_name or bpy.data.objects.get(connector_name):
        raise ValueError(f"Connector name conflicts with an existing object or control: {connector_name}")
    if 0 not in keyframes:
        raise ValueError("Include an explicit neutral argument key at 0 (frame 100)")
    if not hasattr(mesh, "EDMProps") or "CONNECTOR" not in enum_items(mesh.EDMProps, "SPECIAL_TYPE"):
        raise ValueError("The official EDM exporter CONNECTOR object property is unavailable")
    position = Vector(connector_world)
    if len(position) != 3 or not all(map(math.isfinite, position)):
        raise ValueError("connector_world must contain three finite coordinates")
    rotation_values = tuple(float(value) for value in connector_rotation)
    if len(rotation_values) != 4 or not all(map(math.isfinite, rotation_values)):
        raise ValueError("connector_rotation must contain four finite WXYZ components")
    rotation = Quaternion(rotation_values)
    if sum(value * value for value in rotation_values) == 0:
        raise ValueError("connector_rotation cannot be zero")
    rotation.normalize()

    scene = bpy.context.scene
    original_frame, original_subframe = scene.frame_current, scene.frame_subframe
    pivot = tuple(pivot_world) if pivot_world is not None else tuple(mesh.matrix_world.translation)
    control_result = scaffold_argument(
        collection, control_name, argument, description, property_name, keyframes,
        pivot_world=pivot, parent=mesh.parent, children=(mesh,),
    )

    def make_connector() -> dict:
        scene.frame_set(100)
        control = bpy.data.objects[control_name]
        connector = bpy.data.objects.new(connector_name, None)
        collection.objects.link(connector)
        connector.empty_display_type = "CUBE"
        connector.empty_display_size = 0.12
        connector.EDMProps.SPECIAL_TYPE = "CONNECTOR"
        connector.parent = control
        connector.matrix_world = Matrix.Translation(position) @ rotation.to_matrix().to_4x4()
        return {"connector": connector.name, "control": control.name,
                "action": control_result["action"], "mesh": mesh.name,
                "argument": argument, "control_tracking": control_result["tracking"]}

    try:
        return run_mutation(f"Scaffold EDM clickable {connector_name}", True, make_connector)
    finally:
        scene.frame_set(original_frame, subframe=original_subframe)
