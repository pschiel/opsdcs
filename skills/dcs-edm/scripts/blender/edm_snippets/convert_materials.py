"""Plan and apply explicit, source-preserving Principled-to-EDM conversions."""

from __future__ import annotations

import math
from collections.abc import Mapping
from pathlib import Path
from typing import Any

import bpy  # type: ignore[import-not-found]

from .edm_api import DEFAULT_MATERIAL_NAME, _material_descriptions, create_material_node, enum_items, find_edm_nodes, load_texture
from .material_graph import _default_colorspace, _resolve_assignment, _validate_image_output
from .mutation import run_mutation


def _source(material: bpy.types.Material) -> tuple[bpy.types.Node, bpy.types.Node] | None:
    if not material.use_nodes or material.node_tree is None:
        return None
    outputs = [node for node in material.node_tree.nodes
               if node.type == "OUTPUT_MATERIAL" and node.is_active_output]
    if len(outputs) != 1:
        return None
    surface = outputs[0].inputs.get("Surface")
    if surface is None or len(surface.links) != 1 or surface.links[0].from_node.type != "BSDF_PRINCIPLED":
        return None
    return outputs[0], surface.links[0].from_node


def _color(value: Any) -> tuple[float, float, float, float]:
    try:
        channels = tuple(float(channel) for channel in value)
    except (ValueError, TypeError) as exc:
        raise ValueError("base_color must be RGB or opaque RGBA in 0..1") from exc
    if len(channels) not in (3, 4) or any(not math.isfinite(c) or not 0 <= c <= 1 for c in channels):
        raise ValueError("base_color must be RGB or opaque RGBA in 0..1")
    if len(channels) == 3:
        channels += (1.0,)
    if channels[3] != 1.0:
        raise ValueError("Use exporter transparency controls for non-opaque materials")
    return channels[0], channels[1], channels[2], channels[3]


def _controls(family: str, names: tuple[str, ...]) -> dict[str, list[str]]:
    """Read valid material settings from the installed exporter without retaining probes."""
    previous_groups = set(bpy.data.node_groups)
    temporary = bpy.data.materials.new("__edm_converter_probe__")
    try:
        shader = create_material_node(temporary, family)
        return {name: enum_items(shader, name) for name in names}
    finally:
        bpy.data.materials.remove(temporary)
        for group in set(bpy.data.node_groups) - previous_groups:
            if group.users == 0:
                bpy.data.node_groups.remove(group)


def plan_edm_material_conversion(
    specifications: Mapping[str, Mapping[str, Any]],
    *,
    texture_root: str | None = None,
    relative_to_blend: bool = True,
) -> dict[str, Any]:
    """Review named material families and exact EDM-socket-to-file assignments.

    No existing material, node, image, or object is changed. Glass requires
    explicit exporter enum choices. Other special families remain unsupported.

    specifications example:
        {"Hull": {"family": "EDM_Default_Material",
                  "textures": {"Base Color": "Hull.dds",
                               "Normal (Non-Color)": "Hull_Normal.dds"}}}
    Use "base_color": (r, g, b) instead of a Base Color texture for a solid.
    Default accepts optional controls: transparency, shadow_caster.
    Glass needs controls: glass_type, glass_transparency, glass_shadow_caster.
    Its filter is "glass_color": (r, g, b), or a "Glass Color (Color Filter)" texture.
    Textured Glass uses "Diffuse Color (Dirt)": "Glass.dds" and
    "Diffuse Alpha*": {"path": "Glass.dds", "output": "Alpha"}.
    """
    families, descriptions = _material_descriptions()
    used = {spec.get("family") for spec in specifications.values() if isinstance(spec, Mapping)}
    glass_schema = _controls("EDM_Glass_Material", (
        "glass_type", "glass_transparency", "glass_shadow_caster")) if "EDM_Glass_Material" in used else {}
    default_schema = _controls(DEFAULT_MATERIAL_NAME, (
        "transparency", "shadow_caster")) if DEFAULT_MATERIAL_NAME in used else {}
    root = Path(bpy.path.abspath(texture_root)).resolve() if texture_root else None
    entries = []
    for material_name, spec in specifications.items():
        if not isinstance(spec, Mapping):
            raise ValueError(f"Material specification must be a mapping: {material_name}")
        entry: dict[str, Any] = {"material": material_name, "status": "invalid",
                                 "family": spec.get("family"), "assignments": [], "issues": []}
        issues = entry["issues"]
        material = bpy.data.materials.get(material_name)
        if material is None:
            issues.append("Material does not exist")
            entries.append(entry)
            continue
        source = _source(material)
        if source is None or find_edm_nodes(material):
            issues.append("Expected an active Principled surface and no existing EDM nodes")
            entries.append(entry)
            continue
        output, principled = source
        family = spec.get("family")
        if family not in families or family not in descriptions:
            issues.append("EDM material family is unavailable in the installed exporter")
        elif family not in (DEFAULT_MATERIAL_NAME, "EDM_Glass_Material"):
            issues.append("Mirror and other special families need separate exporter-control review")
        valid_inputs = {socket.name: socket.bl_socket_idname for socket in descriptions[family].inputs} if family in descriptions else {}
        controls = spec.get("controls", {})
        if not isinstance(controls, Mapping):
            issues.append("controls must map exporter property names to enum values")
            controls = {}
        if family == "EDM_Glass_Material":
            for name, allowed in glass_schema.items():
                if controls.get(name) not in allowed:
                    issues.append(f"Choose {name} explicitly from {allowed}")
            if set(controls) != set(glass_schema):
                issues.append("Glass requires exactly glass_type, glass_transparency, glass_shadow_caster")
        elif controls:
            for name, value in controls.items():
                allowed = default_schema.get(name)
                if allowed is None:
                    issues.append(f"Default materials accept only these controls: {sorted(default_schema)}")
                elif value not in allowed:
                    issues.append(f"Choose {name} from {allowed}")
        textures = spec.get("textures", {})
        if not isinstance(textures, Mapping):
            issues.append("textures must map EDM socket names to paths")
            textures = {}
        if family == "EDM_Glass_Material" and not all(
                name in textures for name in ("Diffuse Color (Dirt)", "Diffuse Alpha*")):
            issues.append("Textured Glass requires explicit Diffuse Color (Dirt) and Diffuse Alpha* assignments; Glass Color alone is a filter")
        color = None
        if "base_color" in spec:
            try:
                color = _color(spec["base_color"])
            except ValueError as exc:
                issues.append(str(exc))
        if not textures and color is None:
            issues.append("Specify at least one texture or an explicit opaque base_color")
        if color is not None and "Base Color" in textures:
            issues.append("Choose either Base Color image or base_color value")
        if color is not None and family != DEFAULT_MATERIAL_NAME:
            issues.append("base_color is only supported for EDM Default materials")

        glass_color = None
        if "glass_color" in spec:
            try:
                glass_color = _color(spec["glass_color"])
            except ValueError:
                issues.append("glass_color must be RGB in 0..1")
            if family != "EDM_Glass_Material":
                issues.append("glass_color is only supported for EDM Glass materials")
            if "Glass Color (Color Filter)" in textures:
                issues.append("Choose either a Glass Color texture or a glass_color value")

        users = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"
                 and any(slot.material == material for slot in obj.material_slots)]
        if textures and any(not obj.data.uv_layers for obj in users):
            issues.append("A material user has no UV layer")
        animation = material.animation_data
        graph_animation = material.node_tree.animation_data
        if ((animation and (animation.action or animation.nla_tracks))
                or (graph_animation and (graph_animation.action or graph_animation.nla_tracks))):
            issues.append("Material owns an Action; review its argument/UV animation separately")
        entry.update(source_output=output.name, source_shader=principled.name,
                     source_nodes=[node.name for node in material.node_tree.nodes],
                     source_images=[{"node": node.name, "image": node.image.name,
                                     "path": node.image.filepath}
                                    for node in material.node_tree.nodes
                                    if node.type == "TEX_IMAGE" and node.image],
                     users=[{"object": obj.name, "uv_layers": list(obj.data.uv_layers.keys())}
                            for obj in users], base_color=color, glass_color=glass_color,
                     controls=dict(controls),
                     relative_to_blend=relative_to_blend,
                     source_node_count=len(material.node_tree.nodes))
        for socket_name, requested_spec in textures.items():
            assignment: dict[str, Any] = {"socket": socket_name, "status": "invalid"}
            entry["assignments"].append(assignment)
            if socket_name not in valid_inputs:
                issues.append(f"Unsupported EDM input: {socket_name}")
                continue
            if isinstance(requested_spec, str):
                path_text = requested_spec
                colorspace = _default_colorspace(socket_name)
                output_name = "Color"
            elif isinstance(requested_spec, Mapping) and isinstance(requested_spec.get("path"), str):
                path_text = requested_spec["path"]
                colorspace = requested_spec.get("colorspace", _default_colorspace(socket_name))
                output_name = requested_spec.get("output", "Color")
            else:
                issues.append(f"Missing path for {socket_name}")
                continue
            invalid_output = _validate_image_output(valid_inputs[socket_name], output_name)
            if invalid_output:
                issues.append(f"{socket_name}: {invalid_output}")
                continue
            if colorspace not in {"sRGB", "Non-Color"}:
                issues.append(f"Unsupported colorspace for {socket_name}: {colorspace}")
                continue
            requested = Path(bpy.path.abspath(path_text)) if path_text.startswith("//") else Path(path_text)
            if not requested.is_absolute():
                if root is None:
                    issues.append(f"Relative {socket_name} path needs texture_root")
                    continue
                requested = root / requested
            match, candidates = _resolve_assignment(requested)
            assignment.update(requested_path=path_text, colorspace=colorspace,
                              output=output_name, match=match)
            if match == "missing":
                assignment["status"] = "missing"
                issues.append(f"Missing {socket_name} texture: {requested}")
            elif match == "ambiguous":
                assignment["status"] = "ambiguous"
                assignment["candidates"] = [str(path) for path in candidates]
                issues.append(f"Ambiguous {socket_name} texture: {requested}")
            else:
                target = str(candidates[0])
                assignment.update(status="ready", new_absolute_path=target,
                                   new_path=bpy.path.relpath(target).replace("\\", "/")
                                   if relative_to_blend and bpy.data.filepath else target)
        if not issues:
            entry["status"] = "ready"
        entries.append(entry)
    counts = {status: sum(entry["status"] == status for entry in entries)
              for status in ("ready", "invalid")}
    return {"operation": "convert_edm_materials", "texture_root": str(root) if root else None,
            "counts": counts, "entries": entries}


def apply_edm_material_conversion(plan: dict[str, Any]) -> dict[str, Any]:
    """Switch reviewed materials to EDM outputs, preserving their source nodes."""
    if plan.get("operation") != "convert_edm_materials" or plan.get("counts", {}).get("invalid"):
        raise ValueError("Conversion plan is invalid or contains unresolved materials")
    if not plan.get("entries"):
        raise ValueError("Conversion plan is empty")
    prepared = []
    for entry in plan["entries"]:
        material = bpy.data.materials.get(entry["material"])
        source = _source(material) if material else None
        if (source is None or source[0].name != entry["source_output"]
                or source[1].name != entry["source_shader"]
                or len(material.node_tree.nodes) != entry["source_node_count"]
                or find_edm_nodes(material)):
            raise ValueError(f"Material graph changed since planning: {entry['material']}")
        for assignment in entry["assignments"]:
            if not Path(assignment["new_absolute_path"]).is_file():
                raise ValueError(f"Texture disappeared: {assignment['new_absolute_path']}")
        prepared.append((material, source[0], entry))

    def mutate() -> dict[str, Any]:
        changed = []
        staged_images = {}
        for material, output, entry in prepared:
            tree = material.node_tree
            edm = create_material_node(material, entry["family"])
            staged_nodes = {}
            for property_name, value in entry["controls"].items():
                setattr(edm, property_name, value)
            if entry["base_color"] is not None:
                edm.inputs["Base Color"].default_value = entry["base_color"]
            if entry["glass_color"] is not None:
                edm.inputs["Glass Color (Color Filter)"].default_value = entry["glass_color"]
            for assignment in entry["assignments"]:
                key = (assignment["new_absolute_path"], assignment["colorspace"])
                image = staged_images.get(key)
                if image is None:
                    image = load_texture(*key, assignment["new_path"])
                    staged_images[key] = image
                node = staged_nodes.get(key)
                if node is None:
                    node = tree.nodes.new("ShaderNodeTexImage")
                    staged_nodes[key] = node
                node.image = image
                node.label = assignment["socket"]
                tree.links.new(node.outputs[assignment["output"]], edm.inputs[assignment["socket"]])
            tree.links.new(edm.outputs["BSDF"], output.inputs["Surface"])
            changed.append({"material": material.name, "edm_node": edm.name,
                            "source_shader": entry["source_shader"],
                            "textures": [assignment["new_absolute_path"] for assignment in entry["assignments"]]})
        return {**plan, "applied": True, "changed": changed}

    return run_mutation("Convert selected materials to EDM", True, mutate)
