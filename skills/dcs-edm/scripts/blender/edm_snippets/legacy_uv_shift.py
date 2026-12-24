"""Port Tobsen material-owned diffuse-shift Actions to official EDM UV Mapping."""

from __future__ import annotations

import math
import re
from typing import Any

import bpy  # type: ignore[import-not-found]

from .legacy_source import action_curves
from .material_graph import _active_edm_node
from .mutation import run_mutation
from .scaffold_argument import _linear_action


def plan_legacy_diffuse_shift(
    material_name: str, action_name: str, *, argument: int,
    edm_input: str, uv_layer: str, source_property: str = "EDMDiffuseShift",
) -> dict[str, Any]:
    """Plan one explicit UV-shift transfer; do not infer image/UV/argument roles."""
    material = bpy.data.materials.get(material_name)
    action = bpy.data.actions.get(action_name)
    if material is None or action is None:
        raise ValueError("Material and source Action must exist")
    if not isinstance(argument, int) or argument < 0 or not uv_layer:
        raise ValueError("Supply a nonnegative argument and an explicit UV layer")
    if not re.fullmatch(r"[A-Za-z0-9_]+", source_property):
        raise ValueError("source_property must be a simple named vector property")
    node = _active_edm_node(material)
    socket = node.inputs.get(edm_input)
    if socket is None or len(socket.links) != 1 or socket.links[0].from_node.type != "TEX_IMAGE":
        raise ValueError(f"{edm_input} must have one direct EDM image connection")
    image = socket.links[0].from_node
    if image.image is None or image.inputs["Vector"].is_linked:
        raise ValueError("Source EDM image must exist and have an unconnected Vector input")
    alpha_name = {"Base Color": "Base Alpha*", "Diffuse Color (Dirt)": "Diffuse Alpha*"}.get(edm_input)
    alpha = node.inputs.get(alpha_name) if alpha_name else None
    if alpha is not None and alpha.is_linked and any(link.from_node != image for link in alpha.links):
        raise ValueError("Animated color and alpha must share the same image node and UV Mapping")
    affected = [input.name for input in node.inputs
                if any(link.from_node == image for link in input.links)]
    users = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"
             and any(slot.material == material for slot in obj.material_slots)]
    if not users or any(uv_layer not in obj.data.uv_layers for obj in users):
        raise ValueError("Every render user of this material needs the selected UV layer")
    curves = [curve for curve in action_curves(action) if curve.data_path == source_property]
    if len(curves) != 2 or {curve.array_index for curve in curves} != {0, 1}:
        raise ValueError("Legacy UV shift must have both indexed vector components")
    curves.sort(key=lambda curve: curve.array_index)
    start, end = (float(value) for value in (action.frame_range if action.get("EDMAutoRange", True)
                          else (action.get("EDMStartFrame", 0), action.get("EDMEndFrame", 200))))
    if not all(map(math.isfinite, (start, end))) or end <= start:
        raise ValueError("Legacy Action range must be finite and increasing")
    keys = sorted({start, end, (start + end) / 2} |
                  {float(key.co.x) for curve in curves for key in curve.keyframe_points
                   if start <= key.co.x <= end})
    samples = [{"frame": 200 * (frame - start) / (end - start),
                "location": (float(curves[0].evaluate(frame)),
                             float(curves[1].evaluate(frame)), 0.0)} for frame in keys]
    if any(not all(map(math.isfinite, sample["location"])) for sample in samples):
        raise ValueError("UV Action has non-finite values")
    previous_arg = material.get("EDMDiffuseShiftArgument")
    if previous_arg is not None and int(previous_arg) != argument:
        raise ValueError("Requested argument differs from saved legacy material argument")
    if material.node_tree.animation_data and material.node_tree.animation_data.action:
        raise ValueError("Material node tree already owns an Action")
    slug = re.sub(r"[^A-Za-z0-9]+", "_", material.name).strip("_")
    target_action = f"{argument}_{slug}_UV"
    if bpy.data.actions.get(target_action):
        raise ValueError(f"Target Action already exists: {target_action}")
    return {"operation": "legacy_diffuse_shift", "material": material.name,
            "source_action": action.name, "source_property": source_property,
            "argument": argument,
            "edm_node": node.name, "edm_input": edm_input,
            "image_node": image.name, "image": image.image.name,
            "affected_inputs": affected, "uv_layer": uv_layer,
            "users": [obj.name for obj in users], "target_action": target_action,
            "source_range": (start, end), "samples": samples,
            "node_count": len(material.node_tree.nodes)}


def apply_legacy_diffuse_shift(plan: dict[str, Any]) -> dict[str, Any]:
    """Apply a reviewed Mapping location Action; preserve source Action data."""
    if plan.get("operation") != "legacy_diffuse_shift":
        raise ValueError("Not a legacy diffuse-shift plan")
    material = bpy.data.materials.get(plan["material"])
    action = bpy.data.actions.get(plan["source_action"])
    if material is None or action is None or material.node_tree is None:
        raise ValueError("Material or source Action disappeared")
    tree = material.node_tree
    node = tree.nodes.get(plan["edm_node"])
    image = tree.nodes.get(plan["image_node"])
    if (node is None or image is None or image.type != "TEX_IMAGE"
            or image.image is None or image.image.name != plan["image"]
            or len(tree.nodes) != plan["node_count"]
            or image.inputs["Vector"].is_linked
            or len(node.inputs[plan["edm_input"]].links) != 1
            or node.inputs[plan["edm_input"]].links[0].from_node != image
            or bpy.data.actions.get(plan["target_action"])):
        raise ValueError("EDM material graph or target Action changed since planning")
    if any(name not in bpy.data.objects or plan["uv_layer"] not in bpy.data.objects[name].data.uv_layers
           for name in plan["users"]):
        raise ValueError("Material UV users changed since planning")
    curves = {curve.array_index: curve for curve in action_curves(action)
              if curve.data_path == plan["source_property"]}
    if set(curves) != {0, 1}:
        raise ValueError("Legacy UV Action channels changed since planning")
    start, end = plan["source_range"]
    for sample in plan["samples"]:
        source_frame = start + (end - start) * sample["frame"] / 200
        if any(abs(curves[i].evaluate(source_frame) - sample["location"][i]) > 1e-5
               for i in (0, 1)):
            raise ValueError("Legacy UV Action keys changed since planning")

    def mutate() -> dict[str, Any]:
        action.use_fake_user = True
        uv = tree.nodes.new("ShaderNodeUVMap")
        uv.uv_map = plan["uv_layer"]
        mapping = tree.nodes.new("ShaderNodeMapping")
        mapping.label = f"{plan['argument']}_UVShift"
        tree.links.new(uv.outputs["UV"], mapping.inputs["Vector"])
        tree.links.new(mapping.outputs["Vector"], image.inputs["Vector"])
        for sample in plan["samples"]:
            mapping.inputs["Location"].default_value = sample["location"]
            mapping.inputs["Location"].keyframe_insert(data_path="default_value", frame=sample["frame"])
        new_action = tree.animation_data.action
        new_action.name = plan["target_action"]
        _linear_action(new_action, "LINEAR")
        return {"operation": plan["operation"], "material": material.name,
                "source_action": action.name, "action": new_action.name,
                "uv_layer": plan["uv_layer"], "affected_inputs": plan["affected_inputs"],
                "frames": [sample["frame"] for sample in plan["samples"]]}

    return run_mutation(f"Port legacy UV shift on {material.name}", True, mutate)
