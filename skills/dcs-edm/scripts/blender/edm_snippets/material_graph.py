"""Plan and apply explicit EDM material graph repairs."""

from __future__ import annotations

import re
from pathlib import Path
from typing import Any, Iterable, Mapping

import bpy  # type: ignore[import-not-found]

from .edm_api import find_edm_nodes, load_texture, surface_nodes, upstream_nodes
from .mutation import run_mutation


def _active_edm_node(material: bpy.types.Material) -> bpy.types.Node:
    connected = [node for node in surface_nodes(material) if node in find_edm_nodes(material)]
    if len(connected) != 1:
        raise ValueError(f"Expected one active EDM surface node in {material.name}, found {len(connected)}")
    return connected[0]


def _active_output(material: bpy.types.Material, edm_node: bpy.types.Node) -> bpy.types.Node:
    outputs = [
        node
        for node in material.node_tree.nodes
        if node.type == "OUTPUT_MATERIAL"
        and node.is_active_output
        and any(link.from_node == edm_node for link in node.inputs["Surface"].links)
    ]
    if len(outputs) != 1:
        raise ValueError(f"Expected one active EDM material output in {material.name}, found {len(outputs)}")
    return outputs[0]


def plan_prune_inactive_material_nodes(
    materials: str | bpy.types.Material | Iterable[str | bpy.types.Material] | None = None,
) -> dict[str, Any]:
    """List nodes outside each material's active EDM output graph. Accepts one or more materials or names."""
    if materials is None:
        selected = list(bpy.data.materials)
    elif isinstance(materials, (str, bpy.types.Material)):
        selected = [materials]
    else:
        selected = list(materials)
    missing = [name for name in selected if isinstance(name, str) and name not in bpy.data.materials]
    if missing:
        raise ValueError(f"Materials do not exist: {missing}")
    checked = [bpy.data.materials[item] if isinstance(item, str) else item for item in selected]
    entries = []
    for material in checked:
        try:
            edm_node = _active_edm_node(material)
            output = _active_output(material, edm_node)
        except ValueError as exc:
            entries.append({"material": material.name, "status": "skipped", "reason": str(exc)})
            continue
        keep = upstream_nodes(material, [output])
        remove = sorted(node.name for node in material.node_tree.nodes if node not in keep)
        entries.append({
            "material": material.name,
            "status": "ready" if remove else "skipped",
            "reason": None if remove else "no inactive nodes",
            "keep_nodes": sorted(node.name for node in keep),
            "remove_nodes": remove,
        })
    counts = {status: sum(entry["status"] == status for entry in entries) for status in ("ready", "skipped")}
    return {"operation": "prune_inactive_material_nodes", "counts": counts, "entries": entries}


def apply_prune_inactive_material_nodes(plan: dict[str, Any]) -> dict[str, Any]:
    """Remove exactly the inactive nodes recorded by a reviewed plan."""
    if plan.get("operation") != "prune_inactive_material_nodes":
        raise ValueError("Not a prune_inactive_material_nodes plan")
    prepared = []
    for entry in plan["entries"]:
        if entry["status"] != "ready":
            continue
        material = bpy.data.materials.get(entry["material"])
        if material is None or material.node_tree is None:
            raise ValueError(f"Material no longer exists: {entry['material']}")
        missing = [name for name in entry["remove_nodes"] if material.node_tree.nodes.get(name) is None]
        if missing:
            raise ValueError(f"Material graph changed after planning for {material.name}: {missing}")
        prepared.append((material, entry))

    def mutate() -> dict[str, Any]:
        changed = {}
        for material, entry in prepared:
            for name in entry["remove_nodes"]:
                material.node_tree.nodes.remove(material.node_tree.nodes[name])
            changed[material.name] = entry["remove_nodes"]
        return {**plan, "applied": True, "changed": changed}

    return run_mutation("Prune inactive EDM material nodes", bool(prepared), mutate)


def _resolve_assignment(requested: Path) -> tuple[str, list[Path]]:
    if requested.is_file():
        return "exact", [requested.resolve()]
    if not requested.parent.is_dir():
        return "missing", []
    matches = sorted(
        (path.resolve() for path in requested.parent.iterdir() if path.is_file() and path.stem.casefold() == requested.stem.casefold()),
        key=lambda path: str(path).casefold(),
    )
    if len(matches) == 1:
        return "stem", matches
    if len(matches) > 1:
        return "ambiguous", matches
    return "missing", []


def _default_colorspace(socket_name: str) -> str:
    non_color = ("Non-Color" in socket_name or socket_name.startswith(("RoughMet", "Normal", "LightMap", "Damage Map")))
    return "Non-Color" if non_color else "sRGB"


def _validate_image_output(socket_type: str, output_name: str) -> str | None:
    if output_name not in {"Color", "Alpha"}:
        return "Image output must be Color or Alpha"
    if socket_type == "NodeSocketFloat" and output_name != "Alpha":
        return "A float EDM input requires the image Alpha output"
    if socket_type == "NodeSocketColor" and output_name != "Color":
        return "A color EDM input requires the image Color output"
    return None


def plan_edm_texture_assignments(
    material_name: str,
    assignments: Mapping[str, str | Mapping[str, str] | None],
    texture_root: str | None = None,
    relative_to_blend: bool = True,
) -> dict[str, Any]:
    """Plan exact socket connections without changing Blender.

    Use {"path": "Glass.dds", "output": "Alpha"} for float alpha inputs;
    use None to disconnect an input while retaining its old image node.
    """
    material = bpy.data.materials.get(material_name)
    if material is None:
        raise ValueError(f"Material does not exist: {material_name}")
    edm_node = _active_edm_node(material)
    root = Path(bpy.path.abspath(texture_root)).resolve() if texture_root else None
    entries = []
    for socket_name, specification in assignments.items():
        socket = edm_node.inputs.get(socket_name)
        if socket is None:
            entries.append({"socket": socket_name, "status": "invalid", "reason": "EDM input does not exist"})
            continue
        if specification is None:
            entries.append({"socket": socket_name, "status": "ready", "action": "disconnect"})
            continue
        if isinstance(specification, str):
            path_text = specification
            colorspace = _default_colorspace(socket_name)
            output_name = "Color"
        elif isinstance(specification, Mapping) and isinstance(specification.get("path"), str):
            path_text = specification["path"]
            colorspace = specification.get("colorspace", _default_colorspace(socket_name))
            output_name = specification.get("output", "Color")
        else:
            entries.append({"socket": socket_name, "status": "invalid", "reason": "Missing image path"})
            continue
        entry: dict[str, Any] = {"socket": socket_name, "action": "assign",
                                 "requested_path": path_text, "colorspace": colorspace,
                                 "output": output_name}
        invalid_output = _validate_image_output(socket.bl_idname, output_name)
        if invalid_output or colorspace not in {"sRGB", "Non-Color"}:
            entry.update(status="invalid", reason=invalid_output or "Unsupported color space")
            entries.append(entry)
            continue
        requested = Path(bpy.path.abspath(path_text)) if path_text.startswith("//") else Path(path_text)
        if not requested.is_absolute():
            if root is None:
                entry.update(status="invalid", reason="relative path requires texture_root")
                entries.append(entry)
                continue
            requested = root / requested
        match, candidates = _resolve_assignment(requested)
        if match == "missing":
            entry.update(status="missing", reason="no exact or same-stem file")
        elif match == "ambiguous":
            entry.update(status="ambiguous", candidates=[str(path) for path in candidates])
        else:
            target = str(candidates[0])
            new_path = bpy.path.relpath(target) if relative_to_blend and bpy.data.filepath else target
            entry.update(status="ready", match=match, new_path=new_path, new_absolute_path=target)
        entries.append(entry)
    statuses = ("ready", "missing", "ambiguous", "invalid")
    counts = {status: sum(entry["status"] == status for entry in entries) for status in statuses}
    return {
        "operation": "assign_edm_textures",
        "material": material.name,
        "edm_node": edm_node.name,
        "relative_to_blend": relative_to_blend,
        "counts": counts,
        "entries": entries,
    }


def _arrange_active_graph(material: bpy.types.Material, edm_node: bpy.types.Node) -> None:
    output = _active_output(material, edm_node)
    edm_node.location = (420.0, 80.0)
    output.location = (900.0, 80.0)
    linked_images = []
    for socket in edm_node.inputs:
        if socket.is_linked and socket.links[0].from_node.type == "TEX_IMAGE":
            node = socket.links[0].from_node
            if node not in linked_images:
                linked_images.append(node)
    for index, node in enumerate(linked_images):
        node.location = (60.0, 330.0 - index * 300.0)


def apply_edm_texture_assignments(plan: dict[str, Any], arrange: bool = True) -> dict[str, Any]:
    """Apply a reviewed, unambiguous EDM texture assignment plan."""
    if plan.get("operation") != "assign_edm_textures":
        raise ValueError("Not an assign_edm_textures plan")
    blocked = sum(plan.get("counts", {}).get(status, 0) for status in ("missing", "ambiguous", "invalid"))
    if blocked:
        raise ValueError("Texture assignment plan contains unresolved entries")
    material = bpy.data.materials.get(plan["material"])
    if material is None or material.node_tree is None:
        raise ValueError(f"Material no longer exists: {plan['material']}")
    edm_node = material.node_tree.nodes.get(plan["edm_node"])
    if edm_node is None or not edm_node.bl_idname.startswith("Edm"):
        raise ValueError("EDM node no longer matches the plan")
    prepared = []
    for entry in plan["entries"]:
        socket = edm_node.inputs.get(entry["socket"])
        if socket is None:
            raise ValueError(f"EDM input no longer exists: {entry['socket']}")
        prepared.append((entry, socket))

    def mutate() -> dict[str, Any]:
        changed = []
        staged_images = {}
        staged_nodes = {}
        for entry, socket in prepared:
            if entry["action"] == "disconnect":
                removed = [link.from_node.name for link in socket.links]
                for link in list(socket.links):
                    material.node_tree.links.remove(link)
                changed.append({"socket": entry["socket"], "disconnected": removed})
                continue
            key = (entry["new_absolute_path"], entry["colorspace"])
            image = staged_images.get(key)
            if image is None:
                image = load_texture(*key, entry["new_path"])
                staged_images[key] = image
            existing = socket.links[0].from_node if socket.is_linked and socket.links[0].from_node.type == "TEX_IMAGE" and socket.links[0].from_node.image == image else None
            for link in list(socket.links):
                material.node_tree.links.remove(link)
            node = existing or staged_nodes.get(key) or material.node_tree.nodes.new("ShaderNodeTexImage")
            if node not in staged_nodes.values():
                node.name = f"EDM_{re.sub(r'[^A-Za-z0-9]+', '_', entry['socket']).strip('_')}"
            node.image = image
            staged_nodes[key] = node
            material.node_tree.links.new(node.outputs[entry["output"]], socket)
            changed.append({"socket": entry["socket"], "node": node.name,
                            "output": entry["output"], "image": image.name})
        if arrange:
            _arrange_active_graph(material, edm_node)
        return {**plan, "applied": True, "changed": changed}

    return run_mutation("Assign EDM material textures", bool(prepared), mutate)
