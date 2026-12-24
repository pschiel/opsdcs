"""Plan and apply bone-child-to-rigid-control argument transfers."""

from __future__ import annotations

import math
import re
from collections import defaultdict
from collections.abc import Mapping, Sequence
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Matrix, Quaternion, Vector  # type: ignore[import-not-found]

from .legacy_source import action_curves, axis_rotation, capture_rig_pose, restored_rig, set_frame, set_rig_pose
from .mutation import run_mutation
from .scaffold_argument import _linear_action


def _matrix(value: Matrix) -> tuple[tuple[float, ...], ...]:
    return tuple(tuple(row) for row in value)


def _evaluated_matrix(obj: bpy.types.Object) -> Matrix:
    return obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.copy()


def _neutral_geometry_error(source: bpy.types.Object, target: bpy.types.Object,
                            rotation: Matrix) -> float:
    graph = bpy.context.evaluated_depsgraph_get()
    first = source.evaluated_get(graph)
    second = target.evaluated_get(graph)
    mesh = first.to_mesh()
    baked = second.to_mesh()
    try:
        if not mesh.vertices or len(mesh.vertices) != len(baked.vertices):
            return math.inf
        indices = {round(i * (len(mesh.vertices) - 1) / 15) for i in range(16)}
        geometry_error = max(((rotation @ first.matrix_world @ mesh.vertices[i].co)
                              - (second.matrix_world @ baked.vertices[i].co)).length
                             for i in indices)
        source_center = first.matrix_world @ (sum((v.co for v in mesh.vertices), Vector()) / len(mesh.vertices))
        target_center = second.matrix_world @ (sum((v.co for v in baked.vertices), Vector()) / len(baked.vertices))
        return max(geometry_error, (rotation @ source_center - target_center).length)
    finally:
        first.to_mesh_clear()
        second.to_mesh_clear()


def _action_range(action: bpy.types.Action) -> tuple[float, float]:
    bounds = (action.frame_range if action.get("EDMAutoRange", True) else
              (action.get("EDMStartFrame", 0), action.get("EDMEndFrame", 200)))
    start, end = (float(bounds[0]), float(bounds[1]))
    if not all(map(math.isfinite, (start, end))) or end <= start:
        raise ValueError(f"Invalid legacy Action range: {action.name}")
    return start, end


def _samples(action: bpy.types.Action, start: float, end: float,
              frames: Sequence[float]) -> list[tuple[float, float]]:
    original = {start, end}
    for frame in frames:
        frame = float(frame)
        if not math.isfinite(frame) or not 0 <= frame <= 200:
            raise ValueError("sample_frames must be finite official frames in 0..200")
        original.add(start + (end - start) * frame / 200)
    original.update(float(key.co.x) for curve in action_curves(action)
                    for key in curve.keyframe_points if start <= key.co.x <= end)
    return [(source, 200 * (source - start) / (end - start)) for source in sorted(original)]


def _key_sampled_channels(control: bpy.types.Object, samples: list[dict[str, Any]],
                          action_name: str) -> tuple[str, ...]:
    """Key only changing transforms; keep invariant values on the control itself."""
    decomposed = []
    previous = None
    for sample in samples:
        location, rotation, scale = Matrix(sample["matrix"]).decompose()
        if previous is not None and previous.dot(rotation) < 0:
            rotation.negate()
        decomposed.append((sample["frame"], location, rotation, scale))
        previous = rotation.copy()
    neutral = min(decomposed, key=lambda item: abs(item[0] - 100.0))
    control.location = neutral[1]
    control.rotation_quaternion = neutral[2]
    control.scale = neutral[3]
    channels = []
    if max((location - neutral[1]).length for _, location, _, _ in decomposed) > 1e-5:
        channels.append("location")
    if max((scale - neutral[3]).length for _, _, _, scale in decomposed) > 1e-5:
        channels.append("scale")
    if min(abs(rotation.dot(neutral[2])) for _, _, rotation, _ in decomposed) < 1 - 1e-10:
        channels.append("rotation_quaternion")
    if not channels:
        raise ValueError(f"No animated transform channels remain: {action_name}")
    for frame, location, rotation, scale in decomposed:
        for channel, value in (("location", location), ("rotation_quaternion", rotation),
                               ("scale", scale)):
            if channel in channels:
                setattr(control, channel, value)
                control.keyframe_insert(data_path=channel, frame=frame)
    control.animation_data.action.name = action_name
    _linear_action(control.animation_data.action, "LINEAR")
    return tuple(channels)


def plan_rigid_argument_transfer(
    rig: bpy.types.Object, bindings: Mapping[str, str], actions: Mapping[str, int], *,
    neutral_pose: Mapping[str, Mapping[str, Any]], axis_matrix: Matrix,
    parent_controls: Mapping[str, bpy.types.Object] | None = None,
    pivots_world: Mapping[str, Sequence[float]] | None = None,
    neutral_exceptions: Mapping[str, Mapping[str, float]] | None = None,
    coupled_parent_actions: Mapping[str, str | tuple[str, float]] | None = None,
    sample_frames: Sequence[float] = (),
    neutral_tolerance: float = .01, motion_tolerance: float = .001,
) -> dict[str, Any]:
    """Sample old bone-child Actions without changing the saved scene.

    `bindings` maps every selected source mesh/connector to its already baked
    target object. Bone children share controls. Source Action keys are the
    default transfer frames; `sample_frames` explicitly adds extra frames
    only for an exceptional motion that cannot use those authored keys.
    `pivots_world` places a
    single-Action control at its pivot in the converted world basis, avoiding
    curved translation baked onto a control at the world origin. Transfer
    parent bones first and pass their created control via `parent_controls`.
    The caller chooses source export membership, neutral pose, and Actions.
    The plan is reviewable and never creates objects or Actions.
    """
    rotation = axis_rotation(axis_matrix)
    if rig.type != "ARMATURE" or rig.animation_data is None:
        raise ValueError("Source rig must be an animated armature")
    if rig.name not in bpy.context.scene.objects:
        raise ValueError("Source rig must belong to the active scene")
    if not bindings or not actions:
        raise ValueError("Select source-to-target bindings and legacy Actions explicitly")
    if len(set(bindings.values())) != len(bindings):
        raise ValueError("Each target object must be bound to one source object")
    if any(not math.isfinite(v) or v < 0 for v in (neutral_tolerance, motion_tolerance)):
        raise ValueError("Tolerances must be finite and nonnegative")
    if set(neutral_pose) != set(rig.pose.bones.keys()):
        raise ValueError("Neutral pose does not cover precisely the source bones")
    if any(not isinstance(argument, int) or argument < 0 for argument in actions.values()):
        raise ValueError("Arguments must be nonnegative integers")
    exceptions = {}
    for action_name, objects in (neutral_exceptions or {}).items():
        if action_name not in actions or not isinstance(objects, Mapping):
            raise ValueError("Neutral exceptions must name selected Actions and source objects")
        exceptions[action_name] = {}
        for source_name, maximum in objects.items():
            maximum = float(maximum)
            if source_name not in bindings or not math.isfinite(maximum) or maximum < 0:
                raise ValueError("Neutral exceptions need selected source names and finite maximum distances")
            exceptions[action_name][source_name] = maximum
    coupled = dict(coupled_parent_actions or {})
    for child_action, reference in coupled.items():
        parent_action = reference if isinstance(reference, str) else reference[0]
        if child_action not in actions or parent_action not in actions or child_action == parent_action:
            raise ValueError("Coupled states require selected distinct Actions")
        if not isinstance(reference, str):
            frame = float(reference[1])
            if not math.isfinite(frame) or not 0 <= frame <= 200:
                raise ValueError("Coupled parent frame must be in 0..200")
    assigned = dict(parent_controls or {})
    groups: dict[str, list[tuple[bpy.types.Object, bpy.types.Object]]] = defaultdict(list)
    for source_name, target_name in bindings.items():
        source, target = bpy.data.objects.get(source_name), bpy.data.objects.get(target_name)
        if (source is None or target is None or source == target or source.parent != rig
                or source.parent_type != "BONE" or not source.parent_bone):
            raise ValueError(f"Binding needs an existing source bone child and separate target: {source_name}")
        if source.name not in bpy.context.scene.objects or target.name not in bpy.context.scene.objects:
            raise ValueError(f"Both bound objects must belong to the active scene: {source_name}")
        if source.type != target.type or source.type not in {"MESH", "EMPTY"}:
            raise ValueError(f"Source/target types must match as MESH or EMPTY: {source_name}")
        if target.animation_data and (target.animation_data.action or target.animation_data.nla_tracks):
            raise ValueError(f"Target must not already own an Action or NLA: {target.name}")
        if target.parent:
            raise ValueError(f"Target must be unparented before transfer: {target.name}")
        groups[source.parent_bone].append((source, target))
    if set(assigned) - set(groups):
        raise ValueError("Parent controls specified for unselected bones")
    pivots = {}
    for bone, point in (pivots_world or {}).items():
        if bone not in groups:
            raise ValueError(f"Pivot specified for an unselected bone: {bone}")
        pivot = Vector(point)
        if len(pivot) != 3 or any(not math.isfinite(v) for v in pivot):
            raise ValueError(f"Pivot must be a finite world-space XYZ: {bone}")
        pivots[bone] = tuple(pivot)
    for bone, parent in assigned.items():
        if parent.type != "EMPTY" or parent.name not in bpy.context.scene.objects:
            raise ValueError(f"Parent control must be an Empty in the scene: {bone}")
        if parent.animation_data and (parent.animation_data.action or parent.animation_data.nla_tracks):
            raise ValueError(f"Hold parent control at its neutral pose while sampling: {bone}")
    if any(bpy.data.actions.get(name) is None for name in actions):
        raise ValueError("A selected legacy Action does not exist")
    if any(not any(curve.data_path.startswith('pose.bones["') for curve in action_curves(bpy.data.actions[name]))
           for name in actions):
        raise ValueError("Each selected legacy Action must key pose bones")

    scene = bpy.context.scene
    original_frame = scene.frame_current + scene.frame_subframe
    if abs(original_frame - 100) > 1e-5:
        raise ValueError("Set the selected neutral pose at official frame 100 before planning")
    parent_names = {bone: assigned[bone].name if bone in assigned else None for bone in groups}
    parent_matrices = {bone: _matrix(assigned[bone].matrix_world if bone in assigned else Matrix.Identity(4))
                       for bone in groups}
    if any(abs(Matrix(matrix).determinant()) < 1e-10 for matrix in parent_matrices.values()):
        raise ValueError("A selected parent control has a singular neutral transform")
    target_matrices = {target.name: _matrix(target.matrix_world) for pairs in groups.values()
                       for _, target in pairs}
    issues = []
    acknowledged = []
    plans = {bone: {"bone": bone, "representative": pairs[0][0].name,
                    "bindings": [{"source": src.name, "target": target.name}
                                 for src, target in pairs], "actions": []}
             for bone, pairs in groups.items()}
    with restored_rig(rig):
        for action_name, argument in actions.items():
            action = bpy.data.actions[action_name]
            start, end = _action_range(action)
            rig.animation_data.action = None
            set_rig_pose(rig, neutral_pose)
            set_frame(100)
            rig.animation_data.action = action
            set_frame(start)
            set_frame((start + end) / 2)
            references = {source.name: _evaluated_matrix(source) for pairs in groups.values()
                          for source, _ in pairs}
            for bone, pairs in groups.items():
                for source, target in pairs:
                    if source.type != "MESH":
                        continue
                    # A baked target stores source world coordinates as geometry.
                    # Check vertex correspondence and centroid; a wrong neutral
                    # base offsets every argument even if the Action is valid.
                    mismatch = _neutral_geometry_error(source, target, rotation)
                    if mismatch > neutral_tolerance:
                        finding = {"code": "NEUTRAL_MISMATCH", "bone": bone,
                                   "source": source.name, "target": target.name,
                                   "distance": mismatch, "action": action_name}
                        maximum = exceptions.get(action_name, {}).get(source.name)
                        if maximum is not None and mismatch <= maximum:
                            finding["reviewed_maximum"] = maximum
                            acknowledged.append(finding)
                        else:
                            issues.append(finding)
            samples = _samples(action, start, end, sample_frames)
            positions: dict[str, list[tuple[float, Matrix]]] = defaultdict(list)
            for source_frame, official_frame in samples:
                set_frame(source_frame)
                for bone, pairs in groups.items():
                    representative = pairs[0][0]
                    reference = references[representative.name]
                    if abs(reference.determinant()) < 1e-10:
                        issues.append({"code": "SINGULAR_NEUTRAL", "bone": bone,
                                       "action": action_name})
                        continue
                    delta = rotation @ _evaluated_matrix(representative) @ reference.inverted() @ rotation.inverted()
                    parent = Matrix(parent_matrices[bone])
                    reference = (Matrix.Translation(pivots[bone]) if bone in pivots
                                 else parent)
                    local = parent.inverted() @ delta @ reference
                    if abs(local.determinant()) < 1e-8:
                        issues.append({"code": "SINGULAR_ANIMATED_TRANSFORM", "bone": bone,
                                       "action": action_name, "frame": source_frame})
                        continue
                    location, quaternion, scale = local.decompose()
                    reconstructed = Matrix.LocRotScale(location, quaternion, scale)
                    if max(abs(local[i][j] - reconstructed[i][j])
                           for i in range(4) for j in range(4)) > motion_tolerance:
                        issues.append({"code": "NONRIGID_ANIMATED_TRANSFORM", "bone": bone,
                                       "action": action_name, "frame": source_frame})
                        continue
                    positions[bone].append((official_frame, local))
                    for other, _ in pairs[1:]:
                        base = references[other.name]
                        if abs(base.determinant()) < 1e-10:
                            issues.append({"code": "SINGULAR_NEUTRAL", "bone": bone,
                                           "source": other.name, "action": action_name})
                            continue
                        expected = delta @ (rotation @ base)
                        actual = rotation @ _evaluated_matrix(other)
                        error = max(abs(expected[i][j] - actual[i][j]) for i in range(4) for j in range(4))
                        if error > motion_tolerance:
                            issues.append({"code": "NONRIGID_BINDING", "bone": bone,
                                           "source": other.name, "action": action_name,
                                           "frame": source_frame, "error": error})
            for bone, keys in positions.items():
                if not keys:
                    continue
                neutral = (Matrix(parent_matrices[bone]).inverted()
                           @ Matrix.Translation(pivots[bone]) if bone in pivots
                           else Matrix.Identity(4))
                change = max(abs(matrix[i][j] - neutral[i][j]) for _, matrix in keys
                              for i in range(4) for j in range(4))
                if change <= motion_tolerance:
                    continue
                plans[bone]["actions"].append({"source_action": action_name,
                                               "argument": argument, "range": (start, end),
                                               "samples": [{"frame": frame, "matrix": _matrix(matrix)}
                                                           for frame, matrix in keys]})
    rebased = []
    for child_name, reference in coupled.items():
        parent_name = reference if isinstance(reference, str) else reference[0]
        reference_frame = None if isinstance(reference, str) else float(reference[1])
        if reference_frame is None:
            # The child Action's neutral pose records the parent operating pose.
            # Match evaluated bone matrices, not Action names or argument numbers.
            shared = {bone for bone, group in plans.items()
                      if any(item["source_action"] == child_name for item in group["actions"])
                      and any(item["source_action"] == parent_name for item in group["actions"])}
            if not shared:
                issues.append({"code": "COUPLED_PARENT_MISSING", "action": child_name,
                               "parent_action": parent_name})
                continue
            with restored_rig(rig):
                rig.animation_data.action = None
                set_rig_pose(rig, neutral_pose)
                set_frame(100)
                rig.animation_data.action = bpy.data.actions[child_name]
                start, end = _action_range(bpy.data.actions[child_name])
                set_frame((start + end) / 2)
                child_pose = {bone: rig.pose.bones[bone].matrix.copy() for bone in shared}
                rig.animation_data.action = None
                set_rig_pose(rig, neutral_pose)
                set_frame(100)
                rig.animation_data.action = bpy.data.actions[parent_name]
                parent_action = bpy.data.actions[parent_name]
                start, end = _action_range(parent_action)
                matches = []
                for source_frame, official_frame in _samples(parent_action, start, end, sample_frames):
                    set_frame(source_frame)
                    if all(max(abs(rig.pose.bones[bone].matrix[i][j] - child_pose[bone][i][j])
                               for i in range(4) for j in range(4)) <= motion_tolerance
                           for bone in shared):
                        matches.append(official_frame)
            if not matches:
                issues.append({"code": "COUPLED_PARENT_POSE_NOT_FOUND", "action": child_name,
                               "parent_action": parent_name, "bones": sorted(shared)})
                continue
            # A held pose may match at several frames. Its last sampled frame is
            # the operating state; equivalent matrices produce the same rebase.
            reference_frame = max(matches)
        for bone, group in plans.items():
            child = next((item for item in group["actions"] if item["source_action"] == child_name), None)
            if child is None:
                continue
            parent = next((item for item in group["actions"] if item["source_action"] == parent_name), None)
            if parent is None:
                issues.append({"code": "COUPLED_PARENT_MISSING", "bone": bone,
                               "action": child_name, "parent_action": parent_name})
                continue
            sample = next((item for item in parent["samples"]
                           if abs(item["frame"] - reference_frame) < 1e-5), None)
            if sample is None:
                issues.append({"code": "COUPLED_PARENT_FRAME_MISSING", "bone": bone,
                               "action": child_name, "frame": reference_frame})
                continue
            motion = Matrix(sample["matrix"])
            if abs(motion.determinant()) < 1e-10:
                issues.append({"code": "COUPLED_PARENT_SINGULAR", "bone": bone,
                               "action": child_name, "frame": reference_frame})
                continue
            inverse = motion.inverted()
            for item in child["samples"]:
                item["matrix"] = _matrix(inverse @ Matrix(item["matrix"]) @ motion)
            child["parent_reference"] = {"action": parent_name, "frame": reference_frame}
            rebased.append({"bone": bone, "action": child_name,
                            "parent_action": parent_name, "frame": reference_frame})
    counts = {"bones": len(plans), "controls": sum(len(p["actions"]) for p in plans.values()),
              "issues": len(issues), "acknowledged": len(acknowledged)}
    for bone in pivots:
        if len(plans[bone]["actions"]) > 1:
            issues.append({"code": "PIVOT_REQUIRES_SINGLE_ACTION", "bone": bone,
                           "message": "Transfer the parent Action first and attach the child to its control"})
    counts["issues"] = len(issues)
    return {"operation": "rigid_argument_transfer", "rig": rig.name,
            "scene": scene.name, "filepath": bpy.data.filepath, "frame": original_frame,
            "neutral_pose": dict(neutral_pose), "axis_matrix": _matrix(rotation),
             "parent_names": parent_names, "parent_matrices": parent_matrices,
             "pivots_world": pivots,
            "target_matrices": target_matrices,
            "groups": list(plans.values()), "issues": issues,
            "acknowledged": acknowledged, "coupled_rebased": rebased,
            "counts": counts}


def apply_rigid_argument_transfer(
    plan: dict[str, Any], collection: bpy.types.Collection, *, name_prefix: str = "CTRL_",
) -> dict[str, Any]:
    """Create reviewed local Actions and reparent target objects, preserving their world pose."""
    if plan.get("operation") != "rigid_argument_transfer" or plan.get("issues"):
        raise ValueError("Rigid transfer plan has unresolved issues")
    if plan["scene"] != bpy.context.scene.name or plan["filepath"] != bpy.data.filepath:
        raise ValueError("Open Blender scene changed after planning")
    if abs(plan["frame"] - bpy.context.scene.frame_current - bpy.context.scene.frame_subframe) > 1e-5:
        raise ValueError("Scene frame changed after planning")
    if not re.fullmatch(r"[A-Za-z0-9_]+", name_prefix):
        raise ValueError("Control name prefix must use letters, numbers, and underscores")
    prepared = []
    reserved = set()
    for group in plan["groups"]:
        bone = group["bone"]
        slug = re.sub(r"[^A-Za-z0-9]+", "_", bone).strip("_")[-36:]
        controls = []
        pending = sorted(group["actions"], key=lambda a: (a["argument"], a["source_action"]))
        ordered = []
        while pending:
            eligible = [item for item in pending
                        if item.get("parent_reference", {}).get("action") is None
                        or any(previous["source_action"] == item["parent_reference"]["action"]
                               for previous in ordered)]
            ready = eligible[0] if eligible else None
            if ready is None:
                raise ValueError(f"Coupled Actions form a cycle or have no parent control: {bone}")
            ordered.append(ready)
            pending.remove(ready)
        for index, item in enumerate(ordered):
            name = f"{name_prefix}{item['argument']}_{slug}_{index}"
            action_name = f"{item['argument']}_{slug}_{index}"
            if name in reserved or bpy.data.objects.get(name) or bpy.data.actions.get(action_name):
                raise ValueError(f"Control/Action name collision: {name}")
            reserved.add(name)
            controls.append((name, action_name, item))
        parent_name = plan["parent_names"][bone]
        parent = bpy.data.objects.get(parent_name) if parent_name else None
        if parent_name and (parent is None or parent.name not in bpy.context.scene.objects):
            raise ValueError(f"Planned parent control disappeared: {parent_name}")
        parent_matrix = Matrix(plan["parent_matrices"][bone])
        current_parent = parent.matrix_world if parent else Matrix.Identity(4)
        if any(abs(parent_matrix[i][j] - current_parent[i][j]) > 1e-5
               for i in range(4) for j in range(4)):
            raise ValueError(f"Planned parent control moved: {bone}")
        bound = []
        for entry in group["bindings"]:
            target = bpy.data.objects.get(entry["target"])
            if target is None or target.parent or (target.animation_data and target.animation_data.action):
                raise ValueError(f"Bound target changed after planning: {entry['target']}")
            planned = Matrix(plan["target_matrices"][target.name])
            if any(abs(planned[i][j] - target.matrix_world[i][j]) > 1e-4
                   for i in range(4) for j in range(4)):
                raise ValueError(f"Target transform changed after planning: {target.name}")
            bound.append(target)
        prepared.append((group, controls, parent, bound))

    def mutate() -> dict[str, Any]:
        created = []
        for group, steps, parent, targets in prepared:
            current = parent
            for name, action_name, item in steps:
                control = bpy.data.objects.new(name, None)
                collection.objects.link(control)
                control.empty_display_size = .12
                control.rotation_mode = "QUATERNION"
                if current:
                    control.parent = current
                    control.matrix_parent_inverse = Matrix.Identity(4)
                    control.matrix_basis = Matrix.Identity(4)
                channels = _key_sampled_channels(control, item["samples"], action_name)
                set_frame(100)
                created.append({"bone": group["bone"], "source_action": item["source_action"],
                                 "argument": item["argument"], "control": name,
                                 "action": action_name, "channels": channels})
                current = control
            if current is not None:
                set_frame(100)
                for target in targets:
                    world = target.matrix_world.copy()
                    target.parent = current
                    target.matrix_world = world
        return {"operation": plan["operation"], "created": created, "count": len(created)}

    return run_mutation("Transfer reviewed rigid EDM arguments", bool(prepared), mutate)
