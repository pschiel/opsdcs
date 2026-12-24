"""Transfer Tobsen mesh hide_render Actions to official EDM VISIBLE Actions."""

from __future__ import annotations

from collections.abc import Mapping
from typing import Any

import bpy  # type: ignore[import-not-found]

from .legacy_source import action_curves


def plan_legacy_visibility_transfer(
    source_action: str, bindings: Mapping[str, str], *, argument: int,
) -> dict[str, Any]:
    """Review explicitly bound meshes and the source visibility keyframes."""
    action = bpy.data.actions.get(source_action)
    if action is None or not action.get("exportToEDM") or not isinstance(argument, int) or argument < 0:
        raise ValueError("Select an exported legacy Action and a nonnegative argument")
    if int(action.get("animationArgument", -1)) != argument:
        raise ValueError("Requested argument differs from the source Action")
    curves = action_curves(action)
    if len(curves) != 1 or curves[0].data_path != "hide_render":
        raise ValueError("Source Action must only animate hide_render")
    curve = curves[0]
    start, end = (action.frame_range if action.get("EDMAutoRange", True) else
                  (action.get("EDMStartFrame", 0), action.get("EDMEndFrame", 200)))
    start, end = float(start), float(end)
    if end <= start or not bindings or len(set(bindings.values())) != len(bindings):
        raise ValueError("Select distinct mesh bindings and an increasing Action range")
    for source_name, target_name in bindings.items():
        source, target = bpy.data.objects.get(source_name), bpy.data.objects.get(target_name)
        if (source is None or target is None or source.type != "MESH" or target.type != "MESH"
                or source.animation_data is None or source.animation_data.action != action
                or target.animation_data and target.animation_data.action):
            raise ValueError(f"Unmatched visibility mesh or existing target Action: {source_name}")
    samples = [{"frame": 200 * (key.co.x - start) / (end - start),
                "visible": not bool(round(key.co.y))}
               for key in curve.keyframe_points if start <= key.co.x <= end]
    if not samples or any(not 0 <= sample["frame"] <= 200 for sample in samples):
        raise ValueError("No valid visibility keyframes")
    return {"source_action": source_action, "argument": argument,
            "bindings": dict(bindings), "samples": samples}


def apply_legacy_visibility_transfer(plan: dict[str, Any]) -> dict[str, Any]:
    """Key the official Object.VISIBLE property and share one Action across meshes."""
    action_name = f'{plan["argument"]}_{plan["source_action"].replace(" ", "_")}'
    if bpy.data.actions.get(action_name):
        raise ValueError(f"Target Action already exists: {action_name}")
    shared = None
    for source_name, target_name in plan["bindings"].items():
        target = bpy.data.objects[target_name]
        if shared is None:
            for sample in plan["samples"]:
                target.VISIBLE = sample["visible"]
                target.keyframe_insert(data_path="VISIBLE", frame=sample["frame"])
            shared = target.animation_data.action
            shared.name = action_name
            for curve in action_curves(shared):
                for key in curve.keyframe_points:
                    key.interpolation = "CONSTANT"
        else:
            target.animation_data_create().action = shared
        target.VISIBLE = True
    return {"action": shared.name, "argument": plan["argument"],
            "targets": list(plan["bindings"].values()), "samples": plan["samples"]}
