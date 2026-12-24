"""Pivoted rigid controls from authored keys and validated motion references."""

from __future__ import annotations

from collections.abc import Mapping, Sequence
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Matrix, Vector  # type: ignore[import-not-found]

from .legacy_source import action_curves, restored_rig, set_frame, set_rig_pose
from .mutation import run_mutation


def capture_action_world(
    rig: bpy.types.Object, neutral_pose: Mapping[str, Mapping[str, Any]],
    selections: Mapping[str, Sequence[bpy.types.Object]], axis_matrix: Matrix,
    frames: Sequence[float],
) -> dict[tuple[str, str], dict[float, Matrix]]:
    """Evaluate source geometry for validation; these frames are not output keys."""
    result: dict[tuple[str, str], dict[float, Matrix]] = {}
    with restored_rig(rig):
        for action_name, objects in selections.items():
            rig.animation_data.action = None
            set_rig_pose(rig, neutral_pose)
            set_frame(100)
            rig.animation_data.action = bpy.data.actions[action_name]
            for frame in frames:
                set_frame(frame)
                graph = bpy.context.evaluated_depsgraph_get()
                for obj in objects:
                    result.setdefault((action_name, obj.name), {})[frame] = (
                        axis_matrix @ obj.evaluated_get(graph).matrix_world.copy())
    return result


def _key_transform(control: bpy.types.Object, keys: set[float], matrix_at,
                   action_name: str) -> tuple[str, ...]:
    old = control.animation_data.action if control.animation_data else None
    if old:
        control.animation_data.action = None
        if old.users == 0:
            bpy.data.actions.remove(old)
    loc0, quat0, scale0 = matrix_at(100).decompose()
    samples = [(frame, *matrix_at(frame).decompose()) for frame in sorted(keys)]
    channels = []
    if max((loc - loc0).length for _, loc, _, _ in samples) > 1e-5:
        channels.append("location")
    if min(abs(quat.dot(quat0)) for _, _, quat, _ in samples) < 1 - 1e-10:
        channels.append("rotation_quaternion")
    if max((scale - scale0).length for _, _, _, scale in samples) > 1e-5:
        channels.append("scale")
    control.rotation_mode = "QUATERNION"
    control.location, control.rotation_quaternion, control.scale = loc0, quat0, scale0
    previous = None
    for frame, loc, quat, scale in samples:
        if previous and previous.dot(quat) < 0:
            quat.negate()
        control.location, control.rotation_quaternion, control.scale = loc, quat, scale
        for channel in channels:
            control.keyframe_insert(data_path=channel, frame=frame)
        previous = quat.copy()
    if channels:
        control.animation_data.action.name = action_name
        for curve in action_curves(control.animation_data.action):
            for key in curve.keyframe_points:
                key.interpolation = "LINEAR"
    return tuple(channels)


def _mesh_error(obj: bpy.types.Object, expected: Mapping[float, Matrix], frame: float) -> float:
    set_frame(frame)
    mesh = obj.data
    indices = {round(i * (len(mesh.vertices) - 1) / 15) for i in range(16)}
    return max((obj.matrix_world @ mesh.vertices[i].co -
                expected[frame] @ mesh.vertices[i].co).length for i in indices)


def _fit(control: bpy.types.Object, meshes: Mapping[bpy.types.Object, Mapping[float, Matrix]],
         keys: Sequence[float], matrix_at, action_name: str,
         frames: Sequence[float], tolerance: float, max_extra_keys: int) -> dict[str, Any]:
    chosen = set(keys)
    channels = _key_transform(control, chosen, matrix_at, action_name)
    if not channels:
        worst, frame = max((_mesh_error(obj, reference, f), f)
                           for obj, reference in meshes.items() for f in frames)
        if worst > tolerance:
            raise RuntimeError(f"Unkeyed control moves: {control.name} at {frame}: {worst:g} m")
        set_frame(100)
        return {"object": control.name, "keys": 0, "channels": (), "error_m": worst}
    for _ in range(max_extra_keys + 1):
        worst, frame = max((_mesh_error(obj, reference, f), f)
                           for obj, reference in meshes.items() for f in frames)
        if worst <= tolerance or frame in chosen or len(chosen) >= len(set(keys)) + max_extra_keys:
            break
        chosen.add(frame)
        channels = _key_transform(control, chosen, matrix_at, action_name)
    if worst > tolerance:
        raise RuntimeError(f"Control exceeds {tolerance:g} m: {control.name} at {frame}: {worst:g} m")
    set_frame(100)
    return {"object": control.name, "keys": len(chosen), "channels": channels, "error_m": worst}


def build_sparse_hierarchy(specifications: Sequence[Mapping[str, Any]], *,
                           frames: Sequence[float], tolerance: float,
                           max_extra_keys: int = 30) -> list[dict[str, Any]]:
    """Rebase parented rigid controls to pivots and retain only needed poses.

    Each spec has control, mesh, pivot (world XYZ), parent (another selected
    control or None), keys (authored source frames), and action_name. Parents
    must precede children. Source controls retain their Actions until captured.
    """
    if not specifications or 100 not in frames or not 0 < tolerance < 1:
        raise ValueError("Supply controls, a neutral validation frame, and a positive tolerance")
    originals = {}
    meshes = {}
    by_name = {spec["control"].name: spec for spec in specifications}
    seen = set()
    for spec in specifications:
        ctrl, mesh = spec["control"], spec["mesh"]
        if ctrl.type != "EMPTY" or mesh.type != "MESH" or not spec["keys"]:
            raise ValueError("Sparse control requires an Empty, render mesh, and authored keys")
        parent = spec["parent"]
        if parent and parent.name not in seen:
            raise ValueError("Parent control must precede its children")
        if any(frame not in frames for frame in spec["keys"]):
            raise ValueError("Authored keys must be in the validation frame set")
        originals[ctrl.name] = {}
        meshes[ctrl.name] = {}
        seen.add(ctrl.name)
    for frame in frames:
        set_frame(frame)
        for spec in specifications:
            ctrl = spec["control"]
            originals[ctrl.name][frame] = ctrl.matrix_world.copy()
            meshes[ctrl.name][frame] = spec["mesh"].matrix_world.copy()
    set_frame(100)
    for spec in specifications:
        spec["control"].animation_data.action = None
    for spec in specifications:
        ctrl, parent = spec["control"], spec["parent"]
        if parent:
            world = ctrl.matrix_world.copy()
            ctrl.parent = parent
            ctrl.matrix_world = world
    for spec in specifications:
        ctrl = spec["control"]
        children = [(child, child.matrix_world.copy()) for child in ctrl.children]
        ctrl.matrix_world = Matrix.Translation(Vector(spec["pivot"]))
        for child, world in children:
            child.matrix_world = world
    set_frame(100)

    result = []
    for spec in specifications:
        ctrl, mesh, parent = spec["control"], spec["mesh"], spec["parent"]
        pivot = Matrix.Translation(Vector(spec["pivot"]))
        if parent:
            parent_pivot = Matrix.Translation(Vector(by_name[parent.name]["pivot"]))
            def local_at(frame):
                return (originals[parent.name][frame] @ parent_pivot).inverted() @ (
                    originals[ctrl.name][frame] @ pivot)
        else:
            def local_at(frame):
                return originals[ctrl.name][frame] @ pivot
        item = _fit(ctrl, {mesh: meshes[ctrl.name]}, spec["keys"], local_at,
                    spec["action_name"], frames, tolerance, max_extra_keys)
        result.append(item)
    return result


def build_sparse_independent(control: bpy.types.Object, meshes: Sequence[bpy.types.Object],
                             reference: Mapping[float, Matrix], pivot: Vector,
                             authored_keys: Sequence[float], action_name: str, *,
                             frames: Sequence[float], tolerance: float,
                             max_extra_keys: int = 10) -> dict[str, Any]:
    """Transfer one rigid Action from evaluated world motion to a pivoted Empty."""
    if control.parent or not meshes or 100 not in reference:
        raise ValueError("Use an unparented control, mesh users, and a neutral source pose")
    baseline = reference[100].inverted()
    deltas = {f: reference[f] @ baseline for f in frames}
    set_frame(100)
    children = [(obj, obj.matrix_world.copy()) for obj in meshes]
    expected = {obj: {f: deltas[f] @ world for f in frames} for obj, world in children}
    old = control.animation_data.action
    control.animation_data.action = None
    if old.users == 0:
        bpy.data.actions.remove(old)
    pivot_matrix = Matrix.Translation(pivot)
    control.matrix_world = pivot_matrix
    for obj, world in children:
        obj.matrix_world = world
    return _fit(control, expected, authored_keys, lambda f: deltas[f] @ pivot_matrix,
                action_name, frames, tolerance, max_extra_keys)


def create_pivoted_control(collection: bpy.types.Collection, name: str, *,
                           parent: bpy.types.Object | None, pivot_world: Vector,
                           keys: Sequence[float], matrix_at, action_name: str) -> dict[str, Any]:
    """Key a new Empty in its parent's basis at explicitly authored source poses.

    `matrix_at(frame)` supplies the intended local 4x4 transform. A parent's
    independently driven motion is not applied a second time to this Action.
    """
    if (bpy.data.objects.get(name) or bpy.data.actions.get(action_name) or not keys
            or 100 not in keys or any(not 0 <= frame <= 200 for frame in keys)):
        raise ValueError("Use a free control/Action name and authored keys covering frame 100")
    if parent and parent.name not in bpy.context.scene.objects:
        raise ValueError("The parent control must belong to the scene")
    pivot = Vector(pivot_world)
    if len(pivot) != 3:
        raise ValueError("Supply the converted pivot as world-space XYZ")

    def mutate():
        control = bpy.data.objects.new(name, None)
        collection.objects.link(control)
        control.empty_display_size = .1
        control.rotation_mode = "QUATERNION"
        if parent:
            control.parent = parent
        control.matrix_world = Matrix.Translation(pivot)
        channels = _key_transform(control, set(keys), matrix_at, action_name)
        set_frame(100)
        return {"object": control.name, "action": action_name, "channels": channels,
                "frames": sorted(set(keys))}

    return run_mutation(f"Create pivoted control {name}", True, mutate)
