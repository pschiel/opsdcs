"""Read-only bone-local-to-control-local rotation-axis and wheel-face checks."""

from __future__ import annotations

import math
from collections.abc import Mapping, Sequence
from typing import Any

import bpy  # type: ignore[import-not-found]
import numpy as np  # type: ignore[import-not-found]
from mathutils import Matrix, Vector  # type: ignore[import-not-found]

from .legacy_source import axis_rotation, set_frame


def _wheel_plane(mesh_obj: bpy.types.Object, *, max_ratio: float) -> tuple[Vector, Vector, float]:
    evaluated = mesh_obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    try:
        if len(mesh.vertices) < 6:
            raise ValueError("Wheel-face inference needs at least six evaluated vertices")
        points = np.array([tuple(evaluated.matrix_world @ vertex.co) for vertex in mesh.vertices])
        values, vectors = np.linalg.eigh(np.cov(points, rowvar=False))
        ratio = float(values[0] / max(values[1], 1e-12))
        if ratio > max_ratio:
            raise ValueError(f"No unambiguous thin wheel plane (variance ratio {ratio:.3f}); supply face_normal_world")
        return Vector(vectors[:, 0]).normalized(), Vector(points.mean(axis=0)), ratio
    finally:
        evaluated.to_mesh_clear()


def _angle_alignment(a: Vector, b: Vector) -> tuple[float, float]:
    alignment = min(1.0, abs(a.normalized().dot(b.normalized())))
    return alignment, math.degrees(math.acos(alignment))


def audit_rigid_rotation_axis(
    rig: bpy.types.Object, bone_name: str, bone_local_axis: Sequence[float],
    control: bpy.types.Object, mesh: bpy.types.Object, *, axis_matrix: Matrix,
    source_pivot_world: Sequence[float] | None = None,
    face_normal_world: Sequence[float] | None = None,
    frames: Sequence[float] = (100,), isolated: bool = False,
    min_alignment: float = .98, max_center_drift: float = .01,
    max_plane_variance_ratio: float = .75,
) -> dict[str, Any]:
    """Map an evaluated source bone axis/pivot into the neutral control basis.

    When checking multiple roll frames, the caller must freeze gear/steering
    and every other argument; `isolated=True` acknowledges that setup.
    PCA uses the thinnest geometric direction only for disk-like meshes.
    """
    rotation = axis_rotation(axis_matrix)
    if rig.type != "ARMATURE" or bone_name not in rig.pose.bones:
        raise ValueError("Source armature/bone not found")
    if control.type != "EMPTY" or mesh.type != "MESH":
        raise ValueError("Provide a replacement Empty and wheel render mesh")
    axis = Vector(bone_local_axis)
    if len(axis) != 3 or not all(math.isfinite(v) for v in axis) or axis.length < 1e-8:
        raise ValueError("bone_local_axis must contain a nonzero finite 3D vector")
    if (not frames or any(not math.isfinite(float(f)) for f in frames)
            or (len(frames) > 1 and not isolated)):
        raise ValueError("Frames must be finite; multiple frames require isolated=True")
    if (not all(math.isfinite(v) for v in (min_alignment, max_center_drift, max_plane_variance_ratio))
            or not 0 <= min_alignment <= 1 or max_center_drift < 0
            or not 0 <= max_plane_variance_ratio < 1):
        raise ValueError("Invalid axis/plane tolerances")
    scene = bpy.context.scene
    previous = (scene.frame_current, scene.frame_subframe)
    try:
        set_frame(float(frames[0]))
        source_basis = rig.matrix_world @ rig.pose.bones[bone_name].matrix
        source_axis = (source_basis.to_3x3() @ axis).normalized()
        converted_axis = (rotation.to_3x3() @ source_axis).normalized()
        neutral_control = control.matrix_world.copy()
        if abs(neutral_control.determinant()) < 1e-10:
            raise ValueError("Replacement control has a singular neutral transform")
        local_axis = (neutral_control.inverted().to_3x3() @ converted_axis).normalized()
        pivot_source = (Vector(source_pivot_world) if source_pivot_world is not None
                        else rig.matrix_world @ rig.pose.bones[bone_name].head)
        if len(pivot_source) != 3 or not all(math.isfinite(v) for v in pivot_source):
            raise ValueError("source_pivot_world must contain three finite coordinates")
        pivot_world = rotation @ pivot_source
        pivot_local = neutral_control.inverted() @ pivot_world
        if face_normal_world is not None:
            face = Vector(face_normal_world)
            if len(face) != 3 or not all(math.isfinite(v) for v in face) or face.length < 1e-8:
                raise ValueError("face_normal_world must be a nonzero finite 3D vector")
            face.normalize()
            _, center, ratio = _wheel_plane(mesh, max_ratio=1.0)
            face_local = (mesh.matrix_world.inverted().to_3x3() @ face).normalized()
        else:
            face, center, ratio = _wheel_plane(mesh, max_ratio=max_plane_variance_ratio)
            face_local = None
        checks = []
        for frame in frames:
            set_frame(float(frame))
            inferred, position, _ = _wheel_plane(mesh, max_ratio=1.0)
            normal = ((mesh.matrix_world.to_3x3() @ face_local).normalized()
                      if face_local is not None else inferred)
            world_axis = (control.matrix_world.to_3x3() @ local_axis).normalized()
            alignment, degrees = _angle_alignment(world_axis, normal)
            stable, swing = _angle_alignment(face, normal)
            drift = (position - center).length
            checks.append({"frame": float(frame), "axis_world": tuple(world_axis),
                           "face_normal": tuple(normal), "alignment": alignment,
                           "axis_error_degrees": degrees, "normal_swing_degrees": swing,
                           "center_drift": drift,
                           "ok": alignment >= min_alignment and drift <= max_center_drift
                                 and stable >= min_alignment})
        return {"bone": bone_name, "control": control.name, "mesh": mesh.name,
                "source_axis_world": tuple(source_axis),
                "converted_axis_world": tuple(converted_axis),
                "control_axis_local": tuple(local_axis),
                "pivot_world": tuple(pivot_world), "pivot_control_local": tuple(pivot_local),
                "neutral_face_normal": tuple(face), "plane_variance_ratio": ratio,
                "checks": checks, "ok": all(entry["ok"] for entry in checks)}
    finally:
        scene.frame_set(previous[0], subframe=previous[1])


def audit_rotation_axis_parent_states(
    control: bpy.types.Object, local_axis: Sequence[float], *,
    parent_deltas: Mapping[str, Matrix],
    expected_world_axes: Mapping[str, Sequence[float]], min_alignment: float = .98,
) -> dict[str, Any]:
    """Check a control axis after explicit parent motions without changing Blender.

    Supply world-space parent deltas relative to the neutral control pose,
    and expected world axes measured from the source in those same states.
    This catches correct isolated arguments whose axes fail when combined.
    """
    axis = Vector(local_axis)
    if len(axis) != 3 or not all(map(math.isfinite, axis)) or axis.length < 1e-8:
        raise ValueError("local_axis must contain a nonzero finite 3D vector")
    if (not parent_deltas or set(parent_deltas) != set(expected_world_axes)
            or not math.isfinite(min_alignment) or not 0 <= min_alignment <= 1):
        raise ValueError("Provide matching named parent states and expected axes")
    basis = control.matrix_world.to_3x3()
    if abs(basis.determinant()) < 1e-10:
        raise ValueError("Control neutral transform is singular")
    neutral = (basis @ axis).normalized()
    checks = []
    for name, matrix in parent_deltas.items():
        delta = Matrix(matrix)
        if len(delta) != 4 or len(delta[0]) != 4 or abs(delta.determinant()) < 1e-10:
            raise ValueError(f"Parent state is not an invertible 4x4 matrix: {name}")
        expected = Vector(expected_world_axes[name])
        if len(expected) != 3 or not all(map(math.isfinite, expected)) or expected.length < 1e-8:
            raise ValueError(f"Expected axis must be a finite nonzero vector: {name}")
        actual = (delta.to_3x3() @ neutral).normalized()
        alignment, degrees = _angle_alignment(actual, expected)
        checks.append({"state": name, "axis_world": tuple(actual),
                       "expected_world_axis": tuple(expected.normalized()),
                       "alignment": alignment, "error_degrees": degrees,
                       "ok": alignment >= min_alignment})
    return {"control": control.name, "local_axis": tuple(axis.normalized()),
            "checks": checks, "ok": all(item["ok"] for item in checks)}


def audit_connector_axes(
    connectors: Mapping[str, bpy.types.Object], expected_rotations: Mapping[str, Matrix], *,
    root_rotation: Matrix | None = None, connector_rotation: Matrix | None = None,
    min_alignment: float = .999,
) -> dict[str, Any]:
    """Compare signed exported connector axes with expected orientations."""
    if (not connectors or set(connectors) != set(expected_rotations)
            or not math.isfinite(min_alignment) or not 0 <= min_alignment <= 1):
        raise ValueError("Provide matching connector names and a valid alignment threshold")
    checks = []
    root = Matrix(root_rotation).to_3x3() if root_rotation is not None else Matrix.Identity(3)
    offset = Matrix(connector_rotation).to_3x3() if connector_rotation is not None else Matrix.Identity(3)
    for name, obj in connectors.items():
        if obj.type != "EMPTY":
            raise ValueError(f"Connector must be an Empty: {name}")
        expected = Matrix(expected_rotations[name]).to_3x3()
        actual = root @ obj.matrix_world.to_3x3() @ offset
        dots = {axis: actual.col[index].normalized().dot(expected.col[index].normalized())
                for axis, index in (("forward", 0), ("up", 2))}
        checks.append({"connector": name, "alignment": dots,
                       "ok": all(dot >= min_alignment for dot in dots.values())})
    return {"checks": checks, "ok": all(item["ok"] for item in checks)}
