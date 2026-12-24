"""Read-only inventory of EDM argument Action and NLA ownership."""

from __future__ import annotations

import re
from collections.abc import Iterable
from typing import Any

import bpy  # type: ignore[import-not-found]


_PREFIX = re.compile(r"^(\d+)")  # the exporter reads any leading number
_TRANSFORMS = {"location", "scale", "rotation_euler", "rotation_quaternion"}


def _curves(action: bpy.types.Action):
    if action.layers:
        return (curve for layer in action.layers for strip in layer.strips
                for bag in strip.channelbags for curve in bag.fcurves)
    return iter(action.fcurves)


def _moves(action: bpy.types.Action) -> bool:
    return any(curve.data_path in _TRANSFORMS for curve in _curves(action))


def _has_object_keys(action: bpy.types.Action) -> bool:
    return any(curve.data_path in _TRANSFORMS or curve.data_path == "VISIBLE"
               for curve in _curves(action))


def _exported_paths(action: bpy.types.Action, object_type: str) -> bool:
    """Match the exporter's supported object and armature Action channels."""
    for curve in _curves(action):
        path = curve.data_path
        if path in _TRANSFORMS or path == "VISIBLE":
            return True
        if object_type == "ARMATURE" and path.startswith('pose.bones[\"') and any(
                path.endswith("." + name) for name in _TRANSFORMS):
            return True
    return False


def _armature_parent(obj: bpy.types.Object) -> bpy.types.Object | None:
    parent = obj.parent
    while parent and parent.type != "ARMATURE":
        parent = parent.parent
    return parent


def audit_animation(objects: Iterable[bpy.types.Object] | None = None) -> dict[str, Any]:
    selected = list(objects) if objects is not None else list(bpy.context.scene.objects)
    selected_set = set(selected)
    issues: list[dict[str, Any]] = []
    entries = []
    for obj in selected:
        data = obj.animation_data
        if data is None:
            continue
        if data.action:
            action = data.action
            match = _PREFIX.match(action.name)
            exported = _exported_paths(action, obj.type)
            if not exported:
                issues.append({"level": "info", "code": "UNEXPORTED_OBJECT_ACTION",
                               "object": obj.name, "action": action.name,
                               "message": "Action contains no exporter-supported channels for this object type."})
            elif not match:
                issues.append({"level": "error", "code": "ACTION_ARGUMENT_MISSING",
                               "object": obj.name, "action": action.name})
            armature = _armature_parent(obj)
            if armature and obj.parent_bone and _has_object_keys(action):
                issues.append({"level": "error", "code": "BONE_CHILD_ACTION_LOST",
                               "object": obj.name, "action": action.name,
                               "message": "The exporter drops movement and VISIBLE keys of an object parented to a bone; "
                                          "put an unanimated Empty between the bone and the animated object."})
            if (armature and obj.type == "MESH" and obj.EDMProps.SPECIAL_TYPE == "UNKNOWN_TYPE"
                    and match and _moves(action)):
                issues.append({"level": "error", "code": "MESH_UNDER_ARMATURE_ACTION",
                               "object": obj.name, "action": action.name,
                               "message": "The exporter fails on a mesh below an armature with its own movement; "
                                          "animate an Empty and parent the mesh to it."})
            if exported and (action.frame_range[0] < 0 or action.frame_range[1] > 200):
                issues.append({"level": "warning", "code": "ACTION_OUTSIDE_ARGUMENT_RANGE",
                               "object": obj.name, "action": action.name,
                               "frames": tuple(action.frame_range)})
            if exported and obj.type != "ARMATURE" and abs(obj.matrix_basis.determinant()) < 1e-10:
                issues.append({"level": "error", "code": "SINGULAR_ANIMATED_BASIS",
                               "object": obj.name, "action": action.name,
                               "message": "The EDM exporter inverts an animated object's current basis; avoid zero scale."})
            if obj.type == "ARMATURE" and data.use_nla and data.nla_tracks and exported:
                only_visible = not any(curve.data_path != "VISIBLE" for curve in _curves(action))
                if not only_visible:
                    issues.append({"level": "warning", "code": "ARMATURE_ACTION_IGNORED",
                                   "object": obj.name, "action": action.name,
                                   "message": "With NLA on, any track (also an empty one) replaces the movement in the "
                                              "active Action. Remove the tracks, turn NLA off, or use CLIP strips."})
                exported = any(curve.data_path == "VISIBLE" for curve in _curves(action))
            entries.append({"object": obj.name, "source": "action", "name": action.name,
                             "argument": int(match.group(1)) if match else None,
                             "frames": tuple(action.frame_range), "exported": exported})
        for track in data.nla_tracks:
            for strip in track.strips:
                if obj.type != "ARMATURE":
                    issues.append({"level": "warning", "code": "NON_ARMATURE_NLA_IGNORED",
                                   "object": obj.name, "strip": strip.name})
                    continue
                match = _PREFIX.match(strip.name)
                if not match:
                    issues.append({"level": "error", "code": "STRIP_ARGUMENT_MISSING",
                                   "object": obj.name, "strip": strip.name})
                entries.append({"object": obj.name, "source": "nla", "name": strip.name,
                                "argument": int(match.group(1)) if match else None})
    for obj in selected:
        action = obj.animation_data.action if obj.animation_data else None
        match = _PREFIX.match(action.name) if action else None
        if match is None or not _exported_paths(action, obj.type):
            continue
        argument = match.group(1)
        parent = obj.parent
        while parent:
            parent_action = parent.animation_data.action if parent.animation_data else None
            parent_match = _PREFIX.match(parent_action.name) if parent_action else None
            if (parent in selected_set and parent_match and parent_match.group(1) == argument
                    and _exported_paths(parent_action, parent.type)):
                issues.append({"level": "warning", "code": "NESTED_SAME_ARGUMENT_VERIFY_RUNTIME",
                               "object": obj.name, "parent": parent.name, "argument": int(argument),
                               "message": "Parent and descendant use the same argument; verify their exported composition in ModelViewer."})
                break
            parent = parent.parent
    counts = {level: sum(issue["level"] == level for issue in issues)
              for level in ("error", "warning", "info")}
    return {"objects_checked": [obj.name for obj in selected], "animations": entries,
            "counts": counts, "issues": issues}
