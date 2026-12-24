"""Source bone tree to pivoted, parented EDM Empty controls.

Motion is taken from each bone relative to its parent, not from world-space
motion of every attached mesh. Source evaluation is limited to authored keys.
"""

from __future__ import annotations

import math
import re
from collections import defaultdict
from collections.abc import Mapping
from typing import Any

import bpy  # type: ignore[import-not-found]
from mathutils import Matrix, Vector  # type: ignore[import-not-found]

from .legacy_source import (action_curves, axis_rotation, capture_rig_pose, legacy_action_range,
                            restored_rig, set_frame, set_rig_pose)
from .mutation import run_mutation
from .scaffold_argument import _linear_action


_BONE_CHANNEL = re.compile(r'^pose\.bones\["([^"\]]+)"\]\.(location|rotation_quaternion|rotation_euler|scale)$')


def _key_control_matrices(control: bpy.types.Object, samples: list[dict[str, Any]],
                          action_name: str) -> tuple[str, ...]:
    """Key changing local channels only, preserving quaternion continuity."""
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
    if max((loc - neutral[1]).length for _, loc, _, _ in decomposed) > 1e-5:
        channels.append("location")
    if max((scale - neutral[3]).length for _, _, _, scale in decomposed) > 1e-5:
        channels.append("scale")
    if min(abs(quat.dot(neutral[2])) for _, _, quat, _ in decomposed) < 1 - 1e-10:
        channels.append("rotation_quaternion")
    if not channels:
        raise ValueError(f"No animated transform channels remain: {action_name}")
    for frame, location, rotation, scale in decomposed:
        for name, value in (("location", location), ("rotation_quaternion", rotation),
                            ("scale", scale)):
            if name in channels:
                setattr(control, name, value)
                control.keyframe_insert(data_path=name, frame=frame)
    control.animation_data.action.name = action_name
    _linear_action(control.animation_data.action, "LINEAR")
    return tuple(channels)


def _moving_bone_channels(action: bpy.types.Action, tolerance: float = 1e-6):
    """Ignore constraint-bake curves that key a bone to one constant value."""
    groups = defaultdict(list)
    unsupported = []
    for curve in action_curves(action):
        if not curve.data_path.startswith('pose.bones['):
            continue
        match = _BONE_CHANNEL.fullmatch(curve.data_path)
        if match is None:
            unsupported.append(curve.data_path)
        else:
            groups[(match.group(1), match.group(2))].append(curve)
    active = {}
    for key, curves in groups.items():
        frames = sorted({float(point.co.x) for curve in curves for point in curve.keyframe_points})
        frames += [(left + right) / 2 for left, right in zip(frames, frames[1:])]
        if not frames:
            continue
        initial = [curve.evaluate(frames[0]) for curve in curves]
        if any(abs(curve.evaluate(frame) - initial[i]) > tolerance
               for frame in frames[1:] for i, curve in enumerate(curves)):
            active[key] = curves
    return active, sorted(set(unsupported))


def _matrix(value: Matrix) -> tuple[tuple[float, ...], ...]:
    return tuple(tuple(row) for row in value)


def _maximum_difference(a: Matrix, b: Matrix) -> float:
    return max(abs(a[i][j] - b[i][j]) for i in range(4) for j in range(4))


def _minimum_invertible_scale(matrix: Matrix, floor: float | None) -> Matrix:
    if floor is None:
        return matrix
    location, rotation, scale = matrix.decompose()
    adjusted = Vector((value if abs(value) >= floor else math.copysign(floor, value)
                       for value in scale))
    return Matrix.LocRotScale(location, rotation, adjusted)


def _slug(name: str) -> str:
    value = re.sub(r"[^A-Za-z0-9]+", "_", name).strip("_")[-42:]
    if not value:
        raise ValueError(f"Bone needs a Latin identifier: {name}")
    return value


def _source_world(rig: bpy.types.Object, bone: bpy.types.PoseBone, rotation: Matrix) -> Matrix:
    return rotation @ rig.matrix_world @ bone.matrix


def _neutral_error(source: bpy.types.Object, target: bpy.types.Object, rotation: Matrix) -> float:
    if source.type != "MESH":
        return (rotation @ source.matrix_world.translation - target.matrix_world.translation).length
    graph = bpy.context.evaluated_depsgraph_get()
    evaluated = source.evaluated_get(graph)
    mesh = evaluated.to_mesh()
    try:
        if len(mesh.vertices) != len(target.data.vertices):
            return math.inf
        indices = {round(i * (len(mesh.vertices) - 1) / 15) for i in range(16)}
        old_world = rotation @ evaluated.matrix_world
        return max((old_world @ mesh.vertices[i].co -
                    target.matrix_world @ target.data.vertices[i].co).length for i in indices)
    finally:
        evaluated.to_mesh_clear()


def compose_action_neutral_pose(
    rig: bpy.types.Object, actions: Mapping[str, int], *,
    base_pose: Mapping[str, Mapping[str, Any]] | None = None,
    channel_owners: Mapping[str, Mapping[str, str]] | None = None,
    reference_frames: Mapping[str, float] | None = None,
) -> dict[str, dict[str, Any]]:
    """Choose argument-zero local channels from the owning source Actions.

    Multiple Actions writing the same bone channel require an explicit owner.
    A singular Action reference can instead use a reviewed invertible frame.
    The source rig and its stored pose are restored after evaluation.
    """
    if rig.type != "ARMATURE" or rig.animation_data is None:
        raise ValueError("Select an animated source armature")
    base = dict(base_pose or capture_rig_pose(rig))
    if set(base) != set(rig.pose.bones.keys()):
        raise ValueError("The base pose must cover every bone")
    preferences = dict(channel_owners or {})
    references = dict(reference_frames or {})
    writers: dict[tuple[str, str], set[str]] = defaultdict(set)
    for name in actions:
        action = bpy.data.actions.get(name)
        if action is None:
            raise ValueError(f"Missing source Action: {name}")
        active, unsupported = _moving_bone_channels(action)
        if unsupported or any(bone not in base for bone, _ in active):
            raise ValueError(f"Unsupported source Action channel: {name}: {unsupported}")
        for key in active:
            writers[key].add(name)
    chosen = {}
    for (bone_name, channel), names in writers.items():
        name = preferences.get(bone_name, {}).get(channel)
        if name is None:
            if len(names) != 1:
                raise ValueError(f"Choose a neutral owner for {bone_name}.{channel}: {sorted(names)}")
            name = next(iter(names))
        if name not in names:
            raise ValueError(f"Neutral owner does not write {bone_name}.{channel}: {name}")
        chosen[(bone_name, channel)] = name
    if any((bone, channel) not in writers for bone, choices in preferences.items()
           for channel in choices):
        raise ValueError("A chosen neutral channel is not keyed by a selected Action")

    pose = {bone: dict(state) for bone, state in base.items()}
    with restored_rig(rig):
        for name in actions:
            owned = [(bone, channel) for (bone, channel), owner in chosen.items() if owner == name]
            if not owned:
                continue
            action = bpy.data.actions[name]
            start, end = legacy_action_range(action)
            frame = float(references.get(name, (start + end) / 2))
            if not start <= frame <= end:
                raise ValueError(f"Neutral reference outside Action range: {name}")
            rig.animation_data.action = None
            set_rig_pose(rig, base)
            set_frame(100)
            rig.animation_data.action = action
            set_frame(start)
            set_frame(frame)
            for bone_name, channel in owned:
                bone = rig.pose.bones[bone_name]
                pose[bone_name][channel] = tuple(getattr(bone, channel))
                if channel.startswith("rotation_"):
                    pose[bone_name]["rotation_mode"] = bone.rotation_mode
    return pose


def plan_bone_hierarchy_transfer(
    rig: bpy.types.Object, bindings: Mapping[str, str], actions: Mapping[str, int], *,
    neutral_pose: Mapping[str, Mapping[str, Any]], axis_matrix: Matrix,
    action_order: Mapping[str, tuple[str, ...]] | None = None,
    operating_pose: Mapping[str | tuple[str, str], tuple[str, float]] | None = None,
    reference_frames: Mapping[str, float] | None = None,
    seed_actions: Mapping[str, str] | None = None,
    minimum_scales: Mapping[str | tuple[str, str], float] | None = None,
    constraint_policy: Mapping[str, str] | None = None,
    neutral_tolerance: float = .01, motion_tolerance: float = .001,
) -> dict[str, Any]:
    """Plan a hierarchy using only the source bones' own Action keys.

    Action ordering on a shared bone and non-neutral Action reference poses
    must be explicit. Constraints and singular reference poses are rejected
    unless the caller supplies a reviewed exception.
    """
    rotation = axis_rotation(axis_matrix)
    if rig.type != "ARMATURE" or rig.animation_data is None or not bindings or not actions:
        raise ValueError("Select an animated rig, source-to-target bindings, and Actions")
    if set(neutral_pose) != set(rig.pose.bones.keys()):
        raise ValueError("The chosen neutral pose must cover every source bone")
    if len(set(bindings.values())) != len(bindings):
        raise ValueError("Each source object needs its own snapshot")
    if abs(bpy.context.scene.frame_current - 100) > 1e-5:
        raise ValueError("Choose and evaluate the neutral pose at frame 100")
    ordered = dict(action_order or {})
    operating = dict(operating_pose or {})
    references = dict(reference_frames or {})
    seeds = dict(seed_actions or {})
    floors = dict(minimum_scales or {})
    constraints = dict(constraint_policy or {})
    if (any((key[1] if isinstance(key, tuple) else key) not in actions for key in operating)
            or set(references) - set(actions) or set(seeds) - set(actions)):
        raise ValueError("Operating poses, reference frames, and seeds must name selected Actions")
    if any((key[1] if isinstance(key, tuple) else key) not in actions
           or not math.isfinite(value) or not 0 < value <= .01 for key, value in floors.items()):
        raise ValueError("Scale floors require selected Actions and a positive value at most 0.01")

    selected: dict[str, tuple[bpy.types.Object, bpy.types.Object]] = {}
    needed = set()
    issues = []
    for source_name, target_name in bindings.items():
        source, target = bpy.data.objects.get(source_name), bpy.data.objects.get(target_name)
        if (source is None or target is None or source.parent != rig or source.parent_type != "BONE"
                or source.type != target.type or source.type not in {"MESH", "EMPTY"} or target.parent):
            issues.append({"code": "INVALID_BINDING", "source": source_name, "target": target_name})
            continue
        selected[source_name] = (source, target)
        bone = rig.data.bones.get(source.parent_bone)
        while bone:
            needed.add(bone.name)
            bone = bone.parent
    if not needed:
        issues.append({"code": "NO_EXPORTED_BONES"})
    for name in constraints:
        if name not in needed or constraints[name] != "baked":
            issues.append({"code": "INVALID_CONSTRAINT_POLICY", "bone": name})

    owners: dict[str, list[str]] = defaultdict(list)
    keys: dict[tuple[str, str], set[float]] = defaultdict(set)
    for name, argument in actions.items():
        action = bpy.data.actions.get(name)
        if action is None or not isinstance(argument, int) or argument < 0:
            issues.append({"code": "INVALID_ACTION", "action": name})
            continue
        active, unsupported = _moving_bone_channels(action)
        issues.extend({"code": "UNSUPPORTED_BONE_CHANNEL", "action": name, "path": path}
                      for path in unsupported)
        for (bone_name, channel), curves in active.items():
            if bone_name not in rig.pose.bones:
                issues.append({"code": "MISSING_SOURCE_BONE", "action": name, "bone": bone_name})
            elif bone_name in needed:
                keys[(name, bone_name)].update(key.co.x for curve in curves
                                               for key in curve.keyframe_points)
                if name not in owners[bone_name]:
                    owners[bone_name].append(name)
        if not any(action_name == name for action_name, _ in keys):
            issues.append({"code": "ACTION_HAS_NO_SELECTED_BONE", "action": name})
    for bone_name, names in owners.items():
        if len(names) > 1:
            if set(ordered.get(bone_name, ())) != set(names) or len(ordered[bone_name]) != len(names):
                issues.append({"code": "ACTION_ORDER_REQUIRED", "bone": bone_name, "actions": names})
            else:
                owners[bone_name] = list(ordered[bone_name])
    for target_action, seed_name in seeds.items():
        seed = bpy.data.actions.get(seed_name)
        if seed is None:
            issues.append({"code": "MISSING_SEED_ACTION", "action": target_action, "seed": seed_name})
            continue
        channels, unsupported = _moving_bone_channels(seed)
        if unsupported:
            issues.append({"code": "UNSUPPORTED_SEED_CHANNEL", "seed": seed_name,
                           "paths": unsupported})
            continue
        start, end = legacy_action_range(seed)
        target_start, target_end = legacy_action_range(bpy.data.actions[target_action])
        shared = {float(key.co.x) for curves in channels.values()
                  for curve in curves for key in curve.keyframe_points}
        if not shared:
            issues.append({"code": "EMPTY_SEED_ACTION", "seed": seed_name})
            continue
        for bone_name in needed:
            if (target_action, bone_name) not in keys:
                continue
            authored = {float(key.co.x) for (bone, _), curves in channels.items()
                        if bone == bone_name for curve in curves for key in curve.keyframe_points}
            authored = authored or shared
            authored |= {start, end}
            keys[(target_action, bone_name)] = {
                target_start + (target_end - target_start) * (frame - start) / (end - start)
                for frame in authored}
    for bone_name in needed:
        if rig.pose.bones[bone_name].constraints and bone_name not in constraints:
            issues.append({"code": "UNREVIEWED_BONE_CONSTRAINT", "bone": bone_name})

    if issues:
        return {"operation": "bone_hierarchy_transfer", "issues": issues,
                "counts": {"bindings": len(selected), "bones": len(needed), "actions": 0}}

    scene = bpy.context.scene
    with restored_rig(rig):
        rig.animation_data.action = None
        set_rig_pose(rig, neutral_pose)
        set_frame(100)
        neutral_world = {name: _source_world(rig, rig.pose.bones[name], rotation)
                         for name in needed}
        neutral_local = {}
        for name in needed:
            parent = rig.data.bones[name].parent
            neutral_local[name] = ((neutral_world[parent.name].inverted() @ neutral_world[name])
                                   if parent else neutral_world[name])
        for old, target in selected.values():
            distance = _neutral_error(old, target, rotation)
            if distance > neutral_tolerance:
                issues.append({"code": "NEUTRAL_GEOMETRY_MISMATCH", "source": old.name,
                               "target": target.name, "distance": distance})

        sampled: dict[tuple[str, str], dict[float, Matrix]] = {}
        for action_name in actions:
            affected = [name for name in needed if (action_name, name) in keys]
            action = bpy.data.actions[action_name]
            start, end = legacy_action_range(action)
            ref = float(references.get(action_name, (start + end) / 2))
            if not start <= ref <= end:
                issues.append({"code": "REFERENCE_OUT_OF_RANGE", "action": action_name})
                continue
            frames = {frame for name in affected for frame in keys[(action_name, name)]}
            frames.add(ref)
            rig.animation_data.action = None
            set_rig_pose(rig, neutral_pose)
            set_frame(100)
            rig.animation_data.action = action
            set_frame(start)
            for frame in sorted(frames):
                set_frame(frame)
                world = {name: _source_world(rig, rig.pose.bones[name], rotation)
                         for name in affected}
                for name in affected:
                    parent = rig.data.bones[name].parent
                    parent_world = (_source_world(rig, rig.pose.bones[parent.name], rotation)
                                    if parent else Matrix.Identity(4))
                    sampled.setdefault((action_name, name), {})[frame] = parent_world.inverted() @ world[name]

        controls = {}
        for bone_name, names in owners.items():
            previous_actions = []
            for index, action_name in enumerate(names):
                action = bpy.data.actions[action_name]
                start, end = legacy_action_range(action)
                ref_frame = float(references.get(action_name, (start + end) / 2))
                values = sampled[(action_name, bone_name)]
                reference_local = values[ref_frame]
                initial = neutral_local[bone_name]
                op = operating.get((bone_name, action_name), operating.get(action_name))
                if op:
                    parent_action, parent_frame = op
                    if parent_action not in previous_actions:
                        issues.append({"code": "OPERATING_ACTION_NOT_PARENT", "action": action_name,
                                       "bone": bone_name})
                        continue
                    parent_action_data = bpy.data.actions[parent_action]
                    parent_start, parent_end = legacy_action_range(parent_action_data)
                    source_frame = parent_start + (parent_end - parent_start) * parent_frame / 200
                    parent_value = sampled[(parent_action, bone_name)].get(source_frame)
                    if parent_value is None:
                        issues.append({"code": "OPERATING_FRAME_NOT_KEYED", "action": action_name})
                        continue
                    initial = parent_value
                if _maximum_difference(reference_local, initial) > motion_tolerance:
                    issues.append({"code": "UNMATCHED_ACTION_REFERENCE", "action": action_name,
                                   "bone": bone_name,
                                   "distance": _maximum_difference(reference_local, initial)})
                    continue
                samples = []
                floor = floors.get((bone_name, action_name), floors.get(action_name))
                for frame in sorted(keys[(action_name, bone_name)]):
                    official = 200 * (frame - start) / (end - start)
                    local = _minimum_invertible_scale(reference_local.inverted() @ values[frame], floor)
                    if not all(math.isfinite(v) for row in local for v in row):
                        issues.append({"code": "NONFINITE_ACTION_MATRIX", "action": action_name,
                                       "bone": bone_name, "frame": frame})
                        continue
                    samples.append({"frame": official, "matrix": _matrix(local)})
                controls[(bone_name, action_name)] = {"action": action_name,
                                                      "argument": actions[action_name],
                                                      "reference_frame": ref_frame,
                                                      "operating": op,
                                                      "reference_local": _matrix(reference_local),
                                                      "source_range": (start, end),
                                                      "minimum_scale": floor,
                                                      "samples": samples,
                                                      "index": index}
                previous_actions.append(action_name)

    bone_order = []
    def add_ancestors(name):
        if name in bone_order:
            return
        parent = rig.data.bones[name].parent
        if parent and parent.name in needed:
            add_ancestors(parent.name)
        bone_order.append(name)
    for bone_name in sorted(needed):
        add_ancestors(bone_name)
    bone_plans = []
    for bone_name in bone_order:
        slug = _slug(bone_name)
        parent = rig.data.bones[bone_name].parent
        names = owners.get(bone_name, [])
        base = f"BONE_{slug}"
        action_plans = []
        if bpy.data.objects.get(base):
            issues.append({"code": "BASE_NAME_COLLISION", "name": base})
        for item in (controls.get((bone_name, action)) for action in names):
            if item is None:
                continue
            name = f"CTRL_{item['argument']}_{slug}_{item['index']}"
            action_name = f"{item['argument']}_{slug}_{item['index']}"
            if bpy.data.objects.get(name) or bpy.data.actions.get(action_name):
                issues.append({"code": "CONTROL_NAME_COLLISION", "name": name})
            action_plans.append({**item, "object": name, "new_action": action_name})
        bone_plans.append({"bone": bone_name, "base": base,
                           "parent": parent.name if parent and parent.name in needed else None,
                           "neutral_world": _matrix(neutral_world[bone_name]),
                           "neutral_local": _matrix(neutral_local[bone_name]),
                           "actions": action_plans,
                           "targets": [target.name for source, target in selected.values()
                                       if source.parent_bone == bone_name]})
    return {"operation": "bone_hierarchy_transfer", "scene": scene.name,
            "filepath": bpy.data.filepath, "frame": scene.frame_current + scene.frame_subframe,
            "rig": rig.name, "issues": issues, "bones": bone_plans,
            "bindings": [{"source": source.name, "target": target.name,
                          "bone": source.parent_bone,
                          "target_world": _matrix(target.matrix_world)}
                         for source, target in selected.values()],
            "counts": {"bindings": len(selected), "bones": len(bone_plans),
                       "actions": sum(len(b["actions"]) for b in bone_plans)}}


def apply_bone_hierarchy_transfer(plan: Mapping[str, Any], collection: bpy.types.Collection) -> dict[str, Any]:
    """Create the reviewed Empty hierarchy and attach neutral snapshot objects."""
    if plan.get("operation") != "bone_hierarchy_transfer" or plan.get("issues"):
        raise ValueError("Bone hierarchy plan has unresolved findings")
    if (plan["scene"] != bpy.context.scene.name or plan["filepath"] != bpy.data.filepath
            or abs(plan["frame"] - bpy.context.scene.frame_current - bpy.context.scene.frame_subframe) > 1e-5):
        raise ValueError("Scene/file/frame changed after planning")
    for bone in plan["bones"]:
        for name in (bone["base"], *(action["object"] for action in bone["actions"])):
            if bpy.data.objects.get(name):
                raise ValueError(f"Planned control already exists: {name}")
        for target in bone["targets"]:
            obj = bpy.data.objects.get(target)
            if obj is None or obj.parent:
                raise ValueError(f"Planned target changed: {target}")

    def mutate():
        final = {}
        control_targets = []
        action_controls = []
        for bone in plan["bones"]:
            parent = final.get(bone["parent"])
            base = bpy.data.objects.new(bone["base"], None)
            collection.objects.link(base)
            base.rotation_mode = "QUATERNION"
            if parent:
                base.parent = parent
                base.matrix_parent_inverse = Matrix.Identity(4)
            base.matrix_basis = Matrix(bone["neutral_local"])
            current = base
            for action in bone["actions"]:
                obj = bpy.data.objects.new(action["object"], None)
                collection.objects.link(obj)
                obj.parent = current
                obj.rotation_mode = "QUATERNION"
                obj.matrix_parent_inverse = Matrix.Identity(4)
                obj.matrix_basis = Matrix.Identity(4)
                action_controls.append((obj, action))
                current = obj
            final[bone["bone"]] = current
            for target in bone["targets"]:
                control_targets.append((bpy.data.objects[target], current))
        bpy.context.view_layer.update()
        for target, parent in control_targets:
            world = target.matrix_world.copy()
            target.parent = parent
            target.matrix_world = world
        for control, action in action_controls:
            _key_control_matrices(control, action["samples"], action["new_action"])
            set_frame(100)
        return {"operation": plan["operation"], "controls": len(action_controls),
                "bones": len(final), "attached": len(control_targets)}

    return run_mutation("Transfer source bone hierarchy to EDM controls", True, mutate)


def fit_bone_hierarchy_interpolation(
    plan: Mapping[str, Any], neutral_pose: Mapping[str, Mapping[str, Any]], *,
    axis_matrix: Matrix, frames: tuple[float, ...], tolerance: float = .015,
    max_extra_keys: int | Mapping[str, int] = 24,
) -> dict[str, Any]:
    """Add keys only where the exporter-unaware source curve misses geometry.

    Original Action keys remain. Source frames are evaluated read-only; error
    uses neutral snapshot vertices in each owning bone's local space. Source
    Bezier handles and constraint evaluation do not export as object F-curves.
    """
    if (plan.get("operation") != "bone_hierarchy_transfer" or plan.get("issues")
            or not frames or any(not 0 <= frame <= 200 for frame in frames)
            or not 0 < tolerance < 1):
        raise ValueError("Supply an applied bone plan and finite argument frames/tolerance")
    rig = bpy.data.objects.get(plan["rig"])
    if rig is None or rig.type != "ARMATURE" or set(neutral_pose) != set(rig.pose.bones.keys()):
        raise ValueError("Keep the source armature and its chosen neutral pose until validation")
    rotation = axis_rotation(axis_matrix)
    frame_set = tuple(sorted(set(float(frame) for frame in frames)))
    bone_plans = {bone["bone"]: bone for bone in plan["bones"]}
    object_points: dict[str, list[Vector]] = {}
    for bone_name, bone in bone_plans.items():
        inverse = Matrix(bone["neutral_world"]).inverted()
        points = []
        for binding in plan["bindings"]:
            source_bone = rig.data.bones[binding["bone"]]
            if bone_name != source_bone.name and bone_name not in {p.name for p in source_bone.parent_recursive}:
                continue
            target = bpy.data.objects.get(binding["target"])
            if target is None or target.type != "MESH" or not target.data.vertices:
                continue
            world = Matrix(binding["target_world"])
            count = len(target.data.vertices)
            indices = {round(i * (count - 1) / 15) for i in range(16)}
            points.extend(inverse @ world @ target.data.vertices[i].co for i in indices)
        object_points[bone_name] = points or [Vector((0, 0, 0)), Vector((1, 0, 0)),
                                               Vector((0, 1, 0)), Vector((0, 0, 1))]

    def limit(action_name):
        return (max_extra_keys.get(action_name, 24) if isinstance(max_extra_keys, Mapping)
                else max_extra_keys)

    reports = []
    with restored_rig(rig):
        for action_name in dict.fromkeys(a["action"] for b in plan["bones"] for a in b["actions"]):
            items = [(b, a, bpy.data.objects[a["object"]])
                     for b in plan["bones"] for a in b["actions"] if a["action"] == action_name]
            action = bpy.data.actions[action_name]
            start, end = legacy_action_range(action)
            rig.animation_data.action = None
            set_rig_pose(rig, neutral_pose)
            set_frame(100)
            rig.animation_data.action = action
            set_frame(start)
            expected: dict[str, dict[float, Matrix]] = {b["bone"]: {} for b, _, _ in items}
            for official_frame in frame_set:
                source_frame = start + (end - start) * official_frame / 200
                set_frame(source_frame)
                for bone, item, _ in items:
                    pose_bone = rig.pose.bones[bone["bone"]]
                    world = _source_world(rig, pose_bone, rotation)
                    parent = rig.data.bones[bone["bone"]].parent
                    if parent:
                        world = _source_world(rig, rig.pose.bones[parent.name], rotation).inverted() @ world
                    expected[bone["bone"]][official_frame] = Matrix(item["reference_local"]).inverted() @ world
            for bone, item, control in items:
                samples = {float(sample["frame"]): Matrix(sample["matrix"])
                           for sample in item["samples"]}
                points = object_points[bone["bone"]]
                world = Matrix(bone["neutral_world"])
                added = 0
                while True:
                    worst = (0.0, None)
                    for frame in frame_set:
                        set_frame(frame)
                        actual = control.matrix_basis.copy()
                        target = expected[bone["bone"]][frame]
                        error = max((world @ actual @ point - world @ target @ point).length
                                    for point in points)
                        if error > worst[0]:
                            worst = (error, frame)
                    if worst[0] <= tolerance:
                        break
                    frame = worst[1]
                    if frame is None or frame in samples or added >= limit(action_name):
                        raise RuntimeError(f"Cannot fit {action_name} on {bone['bone']} at "
                                           f"frame {frame}: {worst[0]:.5f} m")
                    samples[frame] = _minimum_invertible_scale(
                        expected[bone["bone"]][frame], item.get("minimum_scale"))
                    old = control.animation_data.action if control.animation_data else None
                    if old is None:
                        raise RuntimeError(f"Converted Action was removed: {item['new_action']}")
                    control.animation_data.action = None
                    if old.users == 0:
                        bpy.data.actions.remove(old)
                    _key_control_matrices(control,
                        [{"frame": frame, "matrix": _matrix(matrix)}
                         for frame, matrix in sorted(samples.items())], item["new_action"])
                    added += 1
                reports.append({"action": action_name, "bone": bone["bone"],
                                "authored_keys": len(item["samples"]),
                                "extra_keys": added, "error_m": worst[0]})
    set_frame(100)
    return {"controls": reports, "added": sum(r["extra_keys"] for r in reports),
            "max_error_m": max((r["error_m"] for r in reports), default=0.0)}


def audit_bone_hierarchy_motion(
    plan: Mapping[str, Any], neutral_pose: Mapping[str, Mapping[str, Any]], *,
    axis_matrix: Matrix, frames: tuple[float, ...], tolerance: float,
) -> dict[str, Any]:
    """Compare source and converted mesh vertices for each isolated Action.

    Hold other controls at their source reference pose (including a coupled
    operating state or a deployed invertible scale), then evaluate both rigs.
    This is a scene-geometry audit, not an exported-EDM runtime check.
    """
    if not frames or not 0 < tolerance < 1 or plan.get("issues"):
        raise ValueError("Provide an applied, issue-free hierarchy and validation frames")
    rig = bpy.data.objects.get(plan["rig"])
    if rig is None or set(neutral_pose) != set(rig.pose.bones.keys()):
        raise ValueError("The original rig and its neutral pose must remain available")
    rotation = axis_rotation(axis_matrix)
    controls = [(b, action, bpy.data.objects[action["object"]])
                for b in plan["bones"] for action in b["actions"]]
    tree_controls = {control for _, _, control in controls}
    export = bpy.data.collections.get("EXPORT")
    extra_controls = ([obj for obj in export.all_objects
                       if obj not in tree_controls and obj.animation_data and obj.animation_data.action]
                      if export else [])
    owners = defaultdict(list)
    for bone, action, control in controls:
        owners[action["action"]].append((bone, action, control))
    reports = []
    with restored_rig(rig):
        for action_name, animated in owners.items():
            source_action = bpy.data.actions[action_name]
            start, end = legacy_action_range(source_action)
            affected = set()
            for bone, _, _ in animated:
                affected.add(bone["bone"])
            bindings = []
            for binding in plan["bindings"]:
                source_bone = rig.data.bones[binding["bone"]]
                family = {source_bone.name} | {parent.name for parent in source_bone.parent_recursive}
                if affected & family and bpy.data.objects[binding["source"]].type == "MESH":
                    bindings.append(binding)
            set_frame(100)
            suspended = []
            try:
                for bone, item, control in controls:
                    if item["action"] == action_name:
                        continue
                    own = control.animation_data.action
                    operating_frame = next(
                        (float(reference[1]) for selected_bone, selected_action, _control in animated
                         if (reference := selected_action.get("operating"))
                         and reference[0] == item["action"]
                         and selected_bone["bone"] == bone["bone"]), None)
                    held_frame = (operating_frame if operating_frame is not None
                                  else float(item["reference_frame"]))
                    set_frame(held_frame)
                    state = control.matrix_basis.copy()
                    set_frame(100)
                    control.animation_data.action = None
                    control.matrix_basis = state
                    suspended.append((control, own))
                set_frame(100)
                for control in extra_controls:
                    own = control.animation_data.action
                    control.animation_data.action = None
                    suspended.append((control, own))
                rig.animation_data.action = None
                set_rig_pose(rig, neutral_pose)
                set_frame(100)
                rig.animation_data.action = source_action
                worst = (0.0, None, None)
                for official in frames:
                    source_frame = start + (end - start) * official / 200
                    set_frame(source_frame)
                    graph = bpy.context.evaluated_depsgraph_get()
                    old_positions = {}
                    for binding in bindings:
                        old = bpy.data.objects[binding["source"]].evaluated_get(graph)
                        mesh = old.to_mesh()
                        try:
                            count = len(mesh.vertices)
                            indices = {round(i * (count - 1) / 15) for i in range(16)}
                            matrix = rotation @ old.matrix_world
                            old_positions[binding["source"]] = {
                                i: matrix @ mesh.vertices[i].co for i in indices}
                        finally:
                            old.to_mesh_clear()
                    set_frame(official)
                    graph = bpy.context.evaluated_depsgraph_get()
                    for binding in bindings:
                        new = bpy.data.objects[binding["target"]].evaluated_get(graph)
                        mesh = new.to_mesh()
                        try:
                            for i, old in old_positions[binding["source"]].items():
                                error = (old - new.matrix_world @ mesh.vertices[i].co).length
                                if error > worst[0]:
                                    worst = (error, official, binding["source"])
                        finally:
                            new.to_mesh_clear()
                reports.append({"action": action_name, "max_error_m": worst[0],
                                "frame": worst[1], "mesh": worst[2], "meshes": len(bindings)})
            finally:
                for control, action in suspended:
                    control.animation_data.action = action
                rig.animation_data.action = None
                set_rig_pose(rig, neutral_pose)
                set_frame(100)
    maximum = max((entry["max_error_m"] for entry in reports), default=0.0)
    return {"ready": maximum <= tolerance, "max_error_m": maximum,
            "tolerance_m": tolerance, "actions": reports}
