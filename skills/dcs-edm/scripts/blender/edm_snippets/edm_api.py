"""Runtime inspection helpers for the official Eagle Dynamics EDM exporter."""

from __future__ import annotations

import importlib
from pathlib import Path
from typing import Any, Iterable

import bpy  # type: ignore[import-not-found]


EDM_NODE_PREFIX = "Edm"
DEFAULT_MATERIAL_NODE = "EdmDefaultShaderNodeType"
DEFAULT_MATERIAL_NAME = "EDM_Default_Material"


def enum_items(owner: Any, property_name: str) -> list[str]:
    """Return valid identifiers for an RNA enum property."""
    prop = owner.bl_rna.properties.get(property_name)
    if prop is None or prop.type != "ENUM":
        return []
    return [item.identifier for item in prop.enum_items]


def find_edm_nodes(material: bpy.types.Material) -> list[bpy.types.Node]:
    if not material.use_nodes or material.node_tree is None:
        return []
    return [
        node
        for node in material.node_tree.nodes
        if node.bl_idname.startswith(EDM_NODE_PREFIX)
    ]


def surface_nodes(material: bpy.types.Material) -> list[bpy.types.Node]:
    """Return nodes directly connected to an active material output surface."""
    if not material.use_nodes or material.node_tree is None:
        return []
    result = []
    for output in material.node_tree.nodes:
        if output.type != "OUTPUT_MATERIAL" or not output.is_active_output:
            continue
        surface = output.inputs.get("Surface")
        if surface is not None:
            result.extend(link.from_node for link in surface.links)
    return result


def is_edm_material(material: bpy.types.Material) -> bool:
    return any(node.bl_idname.startswith(EDM_NODE_PREFIX) for node in surface_nodes(material))


def upstream_nodes(
    material: bpy.types.Material | bpy.types.NodeTree, roots: Iterable[bpy.types.Node]
) -> set[bpy.types.Node]:
    """Return all nodes feeding roots, including the roots themselves."""
    if isinstance(material, bpy.types.Material) and material.node_tree is None:
        return set()
    pending = list(roots)
    visited = set()
    while pending:
        node = pending.pop()
        if node in visited:
            continue
        visited.add(node)
        for socket in node.inputs:
            pending.extend(link.from_node for link in socket.links)
    return visited


def material_image_nodes(
    material: bpy.types.Material, edm_only: bool = True
) -> list[bpy.types.ShaderNodeTexImage]:
    if material.node_tree is None:
        return []
    nodes = material.node_tree.nodes
    if edm_only:
        roots = [node for node in surface_nodes(material) if node.bl_idname.startswith(EDM_NODE_PREFIX)]
        candidates = upstream_nodes(material, roots)
    else:
        candidates = set(nodes)
    return [node for node in candidates if node.type == "TEX_IMAGE"]


def indirect_image_inputs(node: bpy.types.Node) -> list[str]:
    """Inputs whose image the exporter ignores: it reads only a directly linked Image Texture."""
    result = []
    for socket in node.inputs:
        for link in socket.links:
            if link.from_node.type != "TEX_IMAGE" and any(
                    source.type == "TEX_IMAGE"
                    for source in upstream_nodes(node.id_data, [link.from_node])):
                result.append(socket.name)
    return result


def exported_resource_name(image: bpy.types.Image) -> str:
    """Texture name in the EDM: from the Blender image name, without its last two suffixes."""
    return Path(Path(image.name).stem).stem


def load_texture(path: str, colorspace: str, stored_path: str) -> bpy.types.Image:
    """Reuse an image of this file only if its name exports the file's own name; otherwise load it."""
    target = Path(path)
    resource = Path(target.stem).stem
    for image in bpy.data.images:
        if (image.source == "FILE" and image.packed_file is None and image.filepath
                and image.colorspace_settings.name == colorspace
                and exported_resource_name(image) == resource
                and Path(bpy.path.abspath(image.filepath)).resolve() == target):
            return image
    image = bpy.data.images.load(path, check_existing=False)
    image.filepath = stored_path
    image.colorspace_settings.name = colorspace
    return image


def _operator_names() -> list[str]:
    names = []
    for module_name in dir(bpy.ops):
        if "edm" not in module_name.casefold():
            continue
        module = getattr(bpy.ops, module_name)
        names.extend(
            f"{module_name}.{operator_name}"
            for operator_name in dir(module)
            if not operator_name.startswith("_")
        )
    return sorted(names)


def _material_descriptions() -> tuple[dict[str, Any], dict[str, Any]]:
    """Read the active exporter's material registry and generated descriptors."""
    module = importlib.import_module("materials.materials")
    return module.MATERIALS, module.build_material_descriptions()


def create_material_node(
    material: bpy.types.Material,
    material_name: str = DEFAULT_MATERIAL_NAME,
) -> bpy.types.Node:
    """Create a fully initialized current-exporter EDM material node."""
    if not material.use_nodes or material.node_tree is None:
        material.use_nodes = True
    node_tree = material.node_tree
    if node_tree is None:
        raise RuntimeError(f"Could not enable nodes on material: {material.name}")
    registry, descriptions = _material_descriptions()
    definition = registry.get(material_name)
    description = descriptions.get(material_name)
    if definition is None or description is None:
        raise ValueError(f"Unsupported EDM material family: {material_name}")
    node = node_tree.nodes.new(definition.node_group_name)
    node.post_init(description)
    # The exporter creates DecalId as a Float input, but exports only an Int one.
    for item in node.node_tree.interface.items_tree:
        if item.item_type == "SOCKET" and item.in_out == "INPUT" and item.name == "DecalId":
            if item.socket_type != "NodeSocketInt":
                item.socket_type = "NodeSocketInt"
    return node


def _object_property_schema() -> dict[str, Any]:
    obj = next(iter(bpy.data.objects), None)
    props = getattr(obj, "EDMProps", None) if obj is not None else None
    if props is None:
        return {"available": hasattr(bpy.types.Object, "EDMProps"), "properties": {}}
    result = {}
    for prop in props.bl_rna.properties:
        if prop.identifier == "rna_type":
            continue
        entry = {"type": prop.type, "readonly": prop.is_readonly}
        if prop.type == "ENUM":
            entry["items"] = [item.identifier for item in prop.enum_items]
        result[prop.identifier] = entry
    return {"available": True, "properties": result}


def probe_default_material() -> dict[str, Any]:
    """Create and remove a temporary node tree to query the current EDM schema."""
    material = bpy.data.materials.new("__edm_snippets_probe__")
    material.use_nodes = True
    previous_groups = set(bpy.data.node_groups)
    try:
        node = create_material_node(material)
        version = node.inputs.get("Version")
        return {
            "available": True,
            "bl_idname": node.bl_idname,
            "inputs": [socket.name for socket in node.inputs],
            "outputs": [socket.name for socket in node.outputs],
            "version": version.default_value if version is not None else None,
            "shadow_caster_items": enum_items(node, "shadow_caster"),
            "transparency_items": enum_items(node, "transparency"),
        }
    except (ImportError, RuntimeError, ValueError) as exc:
        return {"available": False, "error": str(exc)}
    finally:
        bpy.data.materials.remove(material)
        for node_group in set(bpy.data.node_groups) - previous_groups:
            if node_group.users == 0:
                bpy.data.node_groups.remove(node_group)


def inspect_exporter() -> dict[str, Any]:
    addons = [name for name in bpy.context.preferences.addons.keys() if "edm" in name.casefold()]
    try:
        registry, _ = _material_descriptions()
        material_families = {
            name: definition.node_group_name for name, definition in registry.items()
        }
    except (ImportError, AttributeError) as exc:
        material_families = {"error": str(exc)}
    return {
        "blender_version": bpy.app.version_string,
        "addons": addons,
        "operators": _operator_names(),
        "material_families": material_families,
        "default_material": probe_default_material(),
        "object_properties": _object_property_schema(),
    }
