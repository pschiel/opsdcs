"""Action and pose sampling for discontinued Tobsen Blender exporter sources."""

from __future__ import annotations

import math
from contextlib import contextmanager
from collections.abc import Mapping
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Matrix  # type: ignore[import-not-found]


def action_curves(action: bpy.types.Action) -> list[bpy.types.FCurve]:
    if action.layers:
        return [curve for layer in action.layers for strip in layer.strips
                for bag in strip.channelbags for curve in bag.fcurves]
    return list(action.fcurves)


def legacy_action_range(action: bpy.types.Action) -> tuple[float, float]:
    """Read the Tobsen Action's actual keyed range or explicit EDM override."""
    bounds = (action.frame_range if action.get("EDMAutoRange", True) else
              (action.get("EDMStartFrame", 0), action.get("EDMEndFrame", 200)))
    start, end = float(bounds[0]), float(bounds[1])
    if not all(map(math.isfinite, (start, end))) or end <= start:
        raise ValueError(f"Invalid legacy Action range: {action.name}")
    return start, end


def capture_rig_pose(rig: bpy.types.Object) -> dict[str, dict[str, Any]]:
    """Record local pose channels; caller chooses the intended neutral state first."""
    if rig.type != "ARMATURE":
        raise ValueError("Expected an armature object")
    return {bone.name: {
        "location": tuple(bone.location), "rotation_mode": bone.rotation_mode,
        "rotation_quaternion": tuple(bone.rotation_quaternion),
        "rotation_euler": tuple(bone.rotation_euler),
        "rotation_axis_angle": tuple(bone.rotation_axis_angle),
        "scale": tuple(bone.scale),
    } for bone in rig.pose.bones}


def set_rig_pose(rig: bpy.types.Object, pose: Mapping[str, Mapping[str, Any]]) -> None:
    if set(pose) != set(rig.pose.bones.keys()):
        raise ValueError("Pose does not cover precisely the source rig's bones")
    for bone in rig.pose.bones:
        state = pose[bone.name]
        bone.rotation_mode = state["rotation_mode"]
        bone.location = state["location"]
        bone.rotation_quaternion = state["rotation_quaternion"]
        bone.rotation_euler = state["rotation_euler"]
        bone.rotation_axis_angle = state["rotation_axis_angle"]
        bone.scale = state["scale"]


def set_frame(frame: float) -> None:
    frame = float(frame)
    if not math.isfinite(frame):
        raise ValueError("Frame must be finite")
    whole = math.floor(frame)
    bpy.context.scene.frame_set(whole, subframe=frame - whole)
    bpy.context.view_layer.update()


def axis_rotation(value: Matrix) -> Matrix:
    """Require a proper rigid basis change, not a scale or mirror."""
    matrix = Matrix(value)
    if len(matrix) != 4 or len(matrix[0]) != 4:
        raise ValueError("axis_matrix must be 4x4")
    basis = matrix.to_3x3()
    if (any(not math.isfinite(x) for row in matrix for x in row)
            or (matrix.translation.length > 1e-6)
            or abs(basis.determinant() - 1.0) > 1e-4
            or any((basis.col[i].length - 1.0) ** 2 > 1e-8 for i in range(3))
            or any(abs(basis.col[i].dot(basis.col[j])) > 1e-4
                   for i in range(3) for j in range(i + 1, 3))):
        raise ValueError("axis_matrix must be a finite, unscaled, proper rotation")
    return matrix


@contextmanager
def restored_rig(rig: bpy.types.Object):
    """Restore Action, NLA settings, pose channels, and scene frame on exit."""
    if rig.type != "ARMATURE":
        raise ValueError("Expected an armature object")
    data = rig.animation_data
    if data is None:
        raise ValueError("Source armature has no animation_data")
    if any(track.strips for track in data.nla_tracks):
        raise ValueError("Source armature has NLA strips; select an isolated Action source")
    pose = capture_rig_pose(rig)
    action = data.action
    slot = data.action_slot if hasattr(data, "action_slot") else None
    scene = bpy.context.scene
    frame = (scene.frame_current, scene.frame_subframe)
    try:
        yield
    finally:
        data.action = None
        set_rig_pose(rig, pose)
        data.action = action
        if slot is not None and action is not None:
            data.action_slot = slot
        set_frame(frame[0] + frame[1])
        # Reapplying channels after frame evaluation restores unkeyed values too.
        set_rig_pose(rig, pose)
        bpy.context.view_layer.update()
