"""Read-only EDM material audit."""

from __future__ import annotations

import os
from typing import Any, Iterable

import bpy  # type: ignore[import-not-found]

from .edm_api import (
    _material_descriptions,
    find_edm_nodes,
    indirect_image_inputs,
    material_image_nodes,
    surface_nodes,
    upstream_nodes,
)

NON_RENDER_MESH_TYPES = {"COLLISION_LINE", "COLLISION_SHELL"}


def _needs_render_material(obj: bpy.types.Object) -> bool:
    props = getattr(obj, "EDMProps", None)
    return props is None or props.SPECIAL_TYPE not in NON_RENDER_MESH_TYPES


def _issue(level: str, code: str, message: str, **context: Any) -> dict[str, Any]:
    return {"level": level, "code": code, "message": message, **context}


def _material_users(material: bpy.types.Material,
                    objects: list[bpy.types.Object]) -> list[bpy.types.Object]:
    return [
        obj
        for obj in objects
        if obj.type == "MESH"
        and _needs_render_material(obj)
        and any(slot.material == material for slot in obj.material_slots)
    ]


def audit_materials(
    materials: Iterable[bpy.types.Material] | None = None,
    expected_inputs: dict[str, Iterable[str]] | None = None,
    objects: Iterable[bpy.types.Object] | None = None,
) -> dict[str, Any]:
    selected = list(objects) if objects is not None else list(bpy.context.scene.objects)
    if materials is not None:
        checked = list(materials)
    elif objects is not None:
        checked = list(dict.fromkeys(slot.material for obj in selected
                                     if obj.type == "MESH" and _needs_render_material(obj)
                                     for slot in obj.material_slots if slot.material))
    else:
        checked = list(bpy.data.materials)
    try:
        families, descriptions = _material_descriptions()
        versions = {definition.node_group_name: descriptions[name].version
                    for name, definition in families.items() if name in descriptions}
    except (ImportError, AttributeError):
        versions = {}
    issues = []
    details = []

    for obj in selected:
        if obj.type != "MESH" or not _needs_render_material(obj):
            continue
        used_indices = {polygon.material_index for polygon in obj.data.polygons}
        for index in sorted(used_indices):
            material = obj.material_slots[index].material if index < len(obj.material_slots) else None
            if material is None:
                issues.append(_issue("error", "EMPTY_USED_SLOT", "A used material slot is empty.", object=obj.name, slot=index))

    for material in checked:
        users = _material_users(material, selected)
        edm_nodes = find_edm_nodes(material)
        connected = [node for node in surface_nodes(material) if node in edm_nodes]
        detail = {
            "material": material.name,
            "active_edm_node": connected[0].name if connected else None,
            "connected_inputs": [],
            "inactive_nodes": [],
        }
        if users and not connected:
            issues.append(_issue("error", "NON_EDM_MATERIAL", "Used material does not feed the surface from an EDM node.", material=material.name, objects=[obj.name for obj in users]))
        if len(edm_nodes) > 1:
            issues.append(_issue("error", "DUPLICATE_EDM_NODES", "Material contains multiple EDM shader nodes.", material=material.name, count=len(edm_nodes)))
        if connected:
            node = connected[0]
            detail["connected_inputs"] = [socket.name for socket in node.inputs if socket.is_linked]
            version = node.inputs.get("Version")
            current_version = versions.get(node.bl_idname)
            if current_version is not None and version is not None and version.default_value != current_version:
                issues.append(_issue("error", "OUTDATED_EDM_NODE", "EDM material version differs from the installed exporter template; the export fails.", material=material.name, actual=version.default_value, expected=current_version))

            base = node.inputs.get("Base Color")
            if (node.bl_idname == "EdmDefaultShaderNodeType" and base is not None and not base.is_linked
                    and node.transparency != "SUM_BLENDING_SI" and tuple(base.default_value) == (0.0, 0.0, 0.0, 1.0)):
                issues.append(_issue("error", "BLACK_BASE_COLOR", "The export fails if Base Color is exactly black. Use for example 0.001.", material=material.name))

            decal = node.inputs.get("DecalId")
            if decal is not None and decal.bl_idname != "NodeSocketInt" and decal.default_value:
                issues.append(_issue("error", "DECAL_ID_NOT_EXPORTED", "The exporter reads DecalId only from an Int input and writes 0. Set its socket_type in node_tree.interface to NodeSocketInt, then set the value again.", material=material.name, value=decal.default_value))

            normal = node.inputs.get("Normal/Scratches (Non-Color)")
            if (node.bl_idname == "EdmGlassShaderNodeType" and node.glass_type == "GLASS_COCKPIT"
                    and normal is not None and not normal.is_linked):
                issues.append(_issue("warning", "COCKPIT_GLASS_WITHOUT_NORMAL", "Raindrops are not visible on Cockpit glass without a normal map. A flat one is enough.", material=material.name))

            indirect = indirect_image_inputs(node)
            if indirect:
                issues.append(_issue("error", "INDIRECT_IMAGE_LINK", "The exporter ignores images behind another node (Normal Map, Mix, Reroute, ...). Link the Image Texture directly to the EDM input.", material=material.name, inputs=indirect))

            active_outputs = [
                output
                for output in material.node_tree.nodes
                if output.type == "OUTPUT_MATERIAL"
                and output.is_active_output
                and any(link.from_node == node for link in output.inputs["Surface"].links)
            ]
            active_graph = upstream_nodes(material, active_outputs)
            inactive = sorted(candidate.name for candidate in material.node_tree.nodes if candidate not in active_graph)
            detail["inactive_nodes"] = inactive
            if inactive:
                issues.append(_issue("info", "INACTIVE_MATERIAL_NODES", "Nodes outside the active EDM surface graph remain in the material.", material=material.name, nodes=inactive))

            required = list((expected_inputs or {}).get(material.name, ()))
            missing = [name for name in required if node.inputs.get(name) is None or not node.inputs[name].is_linked]
            if missing:
                issues.append(_issue("error", "MISSING_EXPECTED_EDM_INPUT", "Expected EDM material inputs are not connected.", material=material.name, inputs=missing))

            upstream = upstream_nodes(material, connected)

            for image_node in material_image_nodes(material, edm_only=True):
                image = image_node.image
                if image is None:
                    issues.append(_issue("error", "IMAGE_NODE_EMPTY", "An EDM image node has no image.", material=material.name, node=image_node.name))
                    continue
                path = bpy.path.abspath(image.filepath) if image.filepath else ""
                if image.packed_file is None and (not path or not os.path.isfile(path)):
                    issues.append(_issue("error", "MISSING_IMAGE", "An EDM texture file is missing.", material=material.name, node=image_node.name, image=image.name, path=path))

            uv_nodes = [node for node in material.node_tree.nodes if node.type == "UVMAP" and node in upstream]
            for uv_node in uv_nodes:
                for obj in users:
                    if uv_node.uv_map and uv_node.uv_map not in obj.data.uv_layers:
                        issues.append(_issue("error", "MISSING_UV_LAYER", "Referenced UV map does not exist on a material user.", material=material.name, object=obj.name, uv_map=uv_node.uv_map))

        if material.animation_data and material.animation_data.action and len(users) > 1:
            issues.append(_issue("warning", "SHARED_ANIMATED_MATERIAL", "Animated material is shared by multiple objects.", material=material.name, objects=[obj.name for obj in users]))
        details.append(detail)

    counts = {level: sum(issue["level"] == level for issue in issues) for level in ("error", "warning", "info")}
    return {"materials_checked": [material.name for material in checked], "counts": counts, "materials": details, "issues": issues}
