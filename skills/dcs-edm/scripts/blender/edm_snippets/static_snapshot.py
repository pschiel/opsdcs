"""Reviewed neutral-pose mesh and connector snapshots for EDM export."""

from __future__ import annotations

import math
from collections.abc import Iterable, Mapping
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Matrix, Vector  # type: ignore[import-not-found]

from .edm_api import enum_items
from .legacy_source import axis_rotation
from .mutation import run_mutation


def _signature(obj: bpy.types.Object, rotation: Matrix) -> dict[str, Any]:
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    matrix = rotation @ evaluated.matrix_world
    result: dict[str, Any] = {"matrix": tuple(tuple(row) for row in evaluated.matrix_world)}
    if obj.type == "MESH":
        mesh = evaluated.to_mesh()
        try:
            if not mesh.vertices or not mesh.polygons:
                raise ValueError(f"Empty evaluated render mesh: {obj.name}")
            low = Vector((math.inf,) * 3)
            high = Vector((-math.inf,) * 3)
            for vertex in mesh.vertices:
                point = matrix @ vertex.co
                for axis in range(3):
                    low[axis] = min(low[axis], point[axis])
                    high[axis] = max(high[axis], point[axis])
            result.update(vertices=len(mesh.vertices), faces=len(mesh.polygons),
                          bounds=(tuple(low), tuple(high)),
                          material_slots=tuple(slot.material.name if slot.material else None
                                               for slot in obj.material_slots),
                          uv_layers=tuple(layer.name for layer in mesh.uv_layers))
        finally:
            evaluated.to_mesh_clear()
    return result


def plan_evaluated_export_snapshot(
    objects: Iterable[bpy.types.Object], *, axis_matrix: Matrix,
    roles: Mapping[str, str] | None = None,
    connector_rotations: Mapping[str, Matrix] | None = None,
    name_prefix: str = "EDM_",
) -> dict[str, Any]:
    """Inventory caller-selected source geometry; never infer export membership.

    `roles` explicitly identifies non-render objects, especially connector
    empties. Save or set the source's chosen neutral pose before planning.
    """
    rotation = axis_rotation(axis_matrix)
    selected = list(objects)
    if not selected or len(set(selected)) != len(selected):
        raise ValueError("Supply distinct source objects")
    if not name_prefix or any(char in name_prefix for char in "\\/:"):
        raise ValueError("Choose a nonempty, filesystem-safe object prefix")
    role_map = dict(roles or {})
    rotations = {name: axis_rotation(Matrix(value).to_4x4())
                 for name, value in (connector_rotations or {}).items()}
    if set(role_map) - {obj.name for obj in selected}:
        raise ValueError("A role was specified for an unselected object")
    if set(rotations) - {obj.name for obj in selected if role_map.get(obj.name) == "CONNECTOR"}:
        raise ValueError("Connector rotation overrides require selected CONNECTOR Empties")
    entries = []
    for obj in selected:
        issues = []
        target = name_prefix + obj.name
        if obj.name not in bpy.context.scene.objects:
            issues.append("Object is outside the active scene")
        if bpy.data.objects.get(target):
            issues.append("Target object name already exists")
        role = role_map.get(obj.name, "UNKNOWN_TYPE" if obj.type == "MESH" else None)
        if obj.type not in {"MESH", "EMPTY"}:
            issues.append("Only render meshes and explicitly typed empties are supported")
        if obj.type == "MESH" and role != "UNKNOWN_TYPE":
            issues.append("Mesh special roles require separate export handling")
        if obj.type == "EMPTY" and role not in {"CONNECTOR", "BOUNDING_BOX", "USER_BOX", "LIGHT_BOX"}:
            issues.append("Specify an explicit supported EDM role for each Empty")
        if obj.type == "EMPTY" and getattr(obj, "EDMProps", None) is None:
            issues.append("Official EDM object properties are unavailable")
        elif role is not None and getattr(obj, "EDMProps", None) is not None:
            if role not in enum_items(obj.EDMProps, "SPECIAL_TYPE"):
                issues.append(f"EDM role unavailable in this exporter: {role}")
        signature = None
        if not issues:
            try:
                signature = _signature(obj, rotation)
            except ValueError as exc:
                issues.append(str(exc))
        entries.append({"source": obj.name, "target": target, "type": obj.type,
                        "role": role, "parent": obj.parent.name if obj.parent else None,
                        "parent_bone": obj.parent_bone if obj.parent_type == "BONE" else None,
                        "status": "invalid" if issues else "ready", "issues": issues,
                        "signature": signature})
    return {"operation": "evaluated_export_snapshot", "scene": bpy.context.scene.name,
            "filepath": bpy.data.filepath,
             "frame": bpy.context.scene.frame_current + bpy.context.scene.frame_subframe,
             "axis_matrix": tuple(tuple(row) for row in rotation),
             "connector_rotations": {name: tuple(tuple(row) for row in matrix)
                                     for name, matrix in rotations.items()},
             "entries": entries,
            "counts": {status: sum(entry["status"] == status for entry in entries)
                       for status in ("ready", "invalid")}}


def apply_evaluated_export_snapshot(plan: dict[str, Any], collection: bpy.types.Collection) -> dict[str, Any]:
    """Create reviewed identity meshes and typed empties; preserve originals."""
    if plan.get("operation") != "evaluated_export_snapshot" or plan.get("counts", {}).get("invalid"):
        raise ValueError("Snapshot plan has unresolved source objects")
    if plan.get("scene") != bpy.context.scene.name or plan.get("filepath") != bpy.data.filepath:
        raise ValueError("Open Blender scene changed after planning")
    if abs(plan["frame"] - bpy.context.scene.frame_current - bpy.context.scene.frame_subframe) > 1e-5:
        raise ValueError("Neutral frame changed after planning")
    rotation = axis_rotation(Matrix(plan["axis_matrix"]))
    prepared = []
    for entry in plan["entries"]:
        src = bpy.data.objects.get(entry["source"])
        if src is None or src.type != entry["type"] or bpy.data.objects.get(entry["target"]):
            raise ValueError(f"Source or target changed after planning: {entry['source']}")
        current = _signature(src, rotation)
        if src.type == "MESH" and current["vertices"] != entry["signature"]["vertices"]:
            raise ValueError(f"Evaluated mesh changed: {src.name}")
        if src.type == "MESH" and any(
                current[key] != entry["signature"][key]
                for key in ("faces", "uv_layers", "material_slots")):
            raise ValueError(f"Evaluated mesh/material assignments changed: {src.name}")
        if any(abs(a - b) > 1e-4 for x, y in zip(current["matrix"], entry["signature"]["matrix"])
               for a, b in zip(x, y)):
            raise ValueError(f"Source transform changed: {src.name}")
        if src.type == "MESH" and any(abs(a - b) > 1e-4
                                      for x, y in zip(current["bounds"], entry["signature"]["bounds"])
                                      for a, b in zip(x, y)):
            raise ValueError(f"Evaluated source geometry changed: {src.name}")
        prepared.append((src, entry))

    def mutate() -> dict[str, Any]:
        created = []
        for src, entry in prepared:
            evaluated = src.evaluated_get(bpy.context.evaluated_depsgraph_get())
            if src.type == "MESH":
                mesh = bpy.data.meshes.new_from_object(evaluated, preserve_all_data_layers=True,
                                                       depsgraph=bpy.context.evaluated_depsgraph_get())
                matrix = rotation @ evaluated.matrix_world
                mesh.transform(matrix)
                if matrix.determinant() < 0:
                    mesh.flip_normals()
                mesh.update()
                target = bpy.data.objects.new(entry["target"], mesh)
                collection.objects.link(target)
                for index, slot in enumerate(src.material_slots):
                    if index < len(target.material_slots):
                        target.material_slots[index].material = slot.material
            else:
                target = bpy.data.objects.new(entry["target"], None)
                collection.objects.link(target)
                world = rotation @ evaluated.matrix_world
                override = plan.get("connector_rotations", {}).get(src.name)
                if override is not None:
                    world = Matrix.Translation(world.translation) @ Matrix(override)
                target.matrix_world = world
                target.EDMProps.SPECIAL_TYPE = entry["role"]
            created.append({"source": src.name, "target": target.name, "role": entry["role"]})
        return {"operation": plan["operation"], "created": created, "count": len(created)}

    return run_mutation("Bake evaluated EDM source snapshot", bool(prepared), mutate)
