"""Rigid-object EDM argument Actions and optionally parented control empties."""

from __future__ import annotations

import math
import re
from collections.abc import Mapping, Sequence
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Matrix, Quaternion, Vector  # type: ignore[import-not-found]

from .mutation import run_mutation


PROPERTIES = {"location": 3, "rotation_quaternion": 4, "scale": 3, "VISIBLE": 1}


def argument_frame(value: float) -> float:
    """Map EDM argument -1..1 to Blender frame 0..200."""
    value = float(value)
    if not math.isfinite(value) or not -1 <= value <= 1:
        raise ValueError("EDM argument value must be in [-1, 1]")
    return 100.0 + 100.0 * value


def _keys(property_name: str, keyframes: Mapping[float, Any]) -> list[tuple[float, Any]]:
    if property_name not in PROPERTIES:
        raise ValueError(f"Unsupported keyed property: {property_name}")
    if len(keyframes) < 2:
        raise ValueError("At least two argument-value keys are required")
    result = []
    for argument_value, value in keyframes.items():
        frame = argument_frame(argument_value)
        if property_name == "VISIBLE":
            if not isinstance(value, bool):
                raise ValueError("VISIBLE keys must be booleans")
        else:
            components = tuple(float(component) for component in value)
            if len(components) != PROPERTIES[property_name] or not all(map(math.isfinite, components)):
                raise ValueError(f"{property_name} needs {PROPERTIES[property_name]} finite components")
            if property_name == "rotation_quaternion":
                rotation = Quaternion(components)
                if sum(component * component for component in components) == 0:
                    raise ValueError("rotation_quaternion cannot be zero")
                rotation.normalize()
                value = tuple(rotation)
            else:
                value = components
        result.append((frame, value))
    return sorted(result)


def _linear_action(action: bpy.types.Action, interpolation: str) -> None:
    # Blender 4.4+ layered Actions store F-curves in channelbags.
    if action.layers:
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for curve in bag.fcurves:
                        for key in curve.keyframe_points:
                            key.interpolation = interpolation
    else:
        for curve in action.fcurves:
            for key in curve.keyframe_points:
                key.interpolation = interpolation


def _insert_keys(obj: bpy.types.Object, keys: list[tuple[float, Any]],
                 property_name: str, action_name: str) -> dict:
    if obj.animation_data and (obj.animation_data.action or obj.animation_data.nla_tracks):
        raise ValueError(f"Existing animation on {obj.name}; choose an unanimated control")
    if bpy.data.actions.get(action_name):
        raise ValueError(f"Action already exists: {action_name}")
    if property_name == "rotation_quaternion":
        obj.rotation_mode = "QUATERNION"
    for frame, value in keys:
        setattr(obj, property_name, value)
        obj.keyframe_insert(data_path=property_name, frame=frame)
    action = obj.animation_data.action
    action.name = action_name
    _linear_action(action, "CONSTANT" if property_name == "VISIBLE" else "LINEAR")
    return {"object": obj.name, "action": action.name, "property": property_name,
            "frames": [frame for frame, _ in keys]}


def key_argument(obj: bpy.types.Object, argument: int, description: str,
                 property_name: str, keyframes: Mapping[float, Any]) -> dict:
    """Assign a new argument Action to one existing, unanimated object."""
    if not isinstance(argument, int) or argument < 0 or not re.fullmatch(r"[A-Za-z0-9_]+", description):
        raise ValueError("argument must be nonnegative and description must use letters/digits/underscores")
    keys = _keys(property_name, keyframes)
    action_name = f"{argument}_{description}"
    if obj.animation_data and (obj.animation_data.action or obj.animation_data.nla_tracks):
        raise ValueError(f"Existing animation on {obj.name}; choose an unanimated control")
    if bpy.data.actions.get(action_name):
        raise ValueError(f"Action already exists: {action_name}")
    return run_mutation(f"Key EDM argument {argument} on {obj.name}", True,
                        lambda: _insert_keys(obj, keys, property_name, action_name))


def scaffold_argument(collection: bpy.types.Collection, name: str, argument: int,
                       description: str, property_name: str,
                       keyframes: Mapping[float, Any], *,
                       pivot_world: Sequence[float] = (0, 0, 0),
                       parent: bpy.types.Object | None = None,
                       children: Sequence[bpy.types.Object] = (),
                       rotation_space: str = "ABSOLUTE") -> dict:
    """Create a pivot empty, preserve child world transforms, and key its local property.

    Location keys are offsets from the control's pivot; scale and visibility
    keys are absolute. Quaternion keys are absolute unless rotation_space is
    PARENT (an offset in parent axes, before the neutral local rotation) or
    LOCAL (an offset after the neutral local rotation).
    """
    if bpy.data.objects.get(name):
        raise ValueError(f"Object already exists: {name}")
    if not isinstance(argument, int) or argument < 0 or not re.fullmatch(r"[A-Za-z0-9_]+", description):
        raise ValueError("argument must be nonnegative and description must use letters/digits/underscores")
    keys = _keys(property_name, keyframes)
    action_name = f"{argument}_{description}"
    if bpy.data.actions.get(action_name):
        raise ValueError(f"Action already exists: {action_name}")
    position = Vector(pivot_world)
    if len(position) != 3 or not all(map(math.isfinite, position)):
        raise ValueError("pivot_world must contain three finite coordinates")
    if parent is not None and parent in children:
        raise ValueError("A control cannot parent its own parent")
    if len(set(children)) != len(children):
        raise ValueError("Child objects must be distinct")
    if rotation_space not in {"ABSOLUTE", "PARENT", "LOCAL"} or (
            property_name != "rotation_quaternion" and rotation_space != "ABSOLUTE"):
        raise ValueError("rotation_space requires quaternion keys and ABSOLUTE, PARENT, or LOCAL")
    if parent is not None and abs(parent.matrix_world.determinant()) < 1e-10:
        raise ValueError("A parented argument needs an invertible neutral parent")
    if parent is not None and children and property_name == "rotation_quaternion" and rotation_space == "ABSOLUTE":
        neutral_key = next((Quaternion(value) for frame, value in keys if abs(frame - 100) < 1e-5), None)
        if neutral_key is not None:
            required = (parent.matrix_world.inverted() @ Matrix.Translation(position)).to_quaternion().normalized()
            if 1 - abs(neutral_key.dot(required)) > 1e-8:
                raise ValueError("Absolute neutral quaternion rotates the child under its parent; "
                                 "key the parent-relative neutral rotation or set rotation_space='PARENT'")

    def apply() -> dict:
        control = bpy.data.objects.new(name, None)
        collection.objects.link(control)
        control.empty_display_size = 0.15
        if property_name == "rotation_quaternion":
            control.rotation_mode = "QUATERNION"
        control.matrix_world = Matrix.Translation(position)
        if parent is not None:
            control.parent = parent
            control.matrix_world = Matrix.Translation(position)
        neutral_world = control.matrix_world.copy()
        neutral_rotation = control.rotation_quaternion.copy()
        bpy.context.view_layer.update()  # new objects keep an identity matrix_world until updated
        child_worlds = [(child, child.matrix_world.copy()) for child in children]
        for child in children:
            world = child.matrix_world.copy()
            child.parent = control
            child.matrix_world = world
        control_keys = keys
        if property_name == "location":
            rest = control.location.copy()
            control_keys = [(frame, tuple(rest[i] + offset[i] for i in range(3)))
                            for frame, offset in keys]
        elif rotation_space != "ABSOLUTE":
            control_keys = [(frame, tuple(Quaternion(value) @ neutral_rotation
                             if rotation_space == "PARENT" else neutral_rotation @ Quaternion(value)))
                            for frame, value in keys]
        result = _insert_keys(control, control_keys, property_name, action_name)
        if rotation_space != "ABSOLUTE" and any(abs(frame - 100) < 1e-5 for frame, _ in keys):
            scene = bpy.context.scene
            previous = (scene.frame_current, scene.frame_subframe)
            try:
                scene.frame_set(100)
                if (max(abs(control.matrix_world[i][j] - neutral_world[i][j])
                        for i in range(4) for j in range(4)) > 1e-4
                        or any(max(abs(child.matrix_world[i][j] - world[i][j])
                                   for i in range(4) for j in range(4)) > 1e-4
                               for child, world in child_worlds)):
                    raise RuntimeError("A pivoted control changed neutral geometry after keying")
            finally:
                scene.frame_set(previous[0], subframe=previous[1])
        result["children"] = [child.name for child in children]
        result["rotation_space"] = rotation_space
        return result

    return run_mutation(f"Scaffold EDM argument {argument}", True, apply)
