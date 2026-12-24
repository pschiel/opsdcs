"""Read-only inventory and validation of images used by material nodes."""

from __future__ import annotations

import os
from collections import defaultdict
from collections.abc import Iterable
from typing import Any

import bpy  # type: ignore[import-not-found]

from .edm_api import exported_resource_name, material_image_nodes


def audit_textures(materials: Iterable[bpy.types.Material] | None = None,
                   *, edm_only: bool = False) -> dict[str, Any]:
    users = defaultdict(list)
    for material in materials if materials is not None else bpy.data.materials:
        if not material.use_nodes or material.node_tree is None:
            continue
        for node in material_image_nodes(material) if edm_only else material.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image is not None:
                users[node.image].append({"material": material.name, "node": node.name})

    images = []
    issues = []
    resources = defaultdict(list)
    for image, image_users in users.items():
        absolute = bpy.path.abspath(image.filepath) if image.filepath else ""
        exists = bool(absolute and os.path.isfile(absolute))
        packed = image.packed_file is not None
        resource = exported_resource_name(image)
        file_stem = os.path.splitext(bpy.path.basename(image.filepath))[0] if image.filepath else ""
        resources[resource.casefold()].append(image.name)
        images.append({
            "name": image.name,
            "filepath": image.filepath,
            "absolute_path": absolute,
            "path_style": "relative" if image.filepath.startswith("//") else "absolute",
            "source": image.source,
            "packed": packed,
            "exists": exists,
            "colorspace": image.colorspace_settings.name,
            "resource_name": resource,
            "file_stem": file_stem,
            "users": image_users,
        })
        if not packed and not exists:
            issues.append({"level": "error", "code": "MISSING_IMAGE", "image": image.name, "path": absolute})
        if file_stem and file_stem.casefold() != resource.casefold():
            issues.append({"level": "warning", "code": "RESOURCE_NAME_MISMATCH", "image": image.name,
                           "resource_name": resource, "file_stem": file_stem,
                           "message": f"The EDM looks for {resource!r} (from the Blender image name), but the file is "
                                      f"{file_stem!r}. Rename the image, or mount the texture as {resource!r}."})
        if packed:
            issues.append({"level": "info", "code": "PACKED_IMAGE", "image": image.name, "message": "EDM exports a resource name, not packed image contents."})

    for resource, names in resources.items():
        if len(names) > 1:
            issues.append({"level": "warning", "code": "DUPLICATE_RESOURCE_NAME", "resource_name": resource, "images": sorted(names)})

    counts = {level: sum(issue["level"] == level for issue in issues) for level in ("error", "warning", "info")}
    return {"image_count": len(images), "counts": counts, "images": images, "issues": issues}
