"""Read-only audit of EDM texture-damage bindings and render-region coverage."""

from __future__ import annotations

import os
import re
from collections.abc import Iterable
from typing import Any

import bpy  # type: ignore[import-not-found]

from .audit_materials import _needs_render_material
from .material_graph import _active_edm_node

_GROUP = re.compile(r"DMG_(\d+)\Z")
_SOCKET_COLORS = {"Damage Base": "sRGB", "Damage Map (Non-Color)": "Non-Color",
                  "Damage Normal (Non-Color)": "Non-Color"}


def audit_damage_setup(
    objects: Iterable[bpy.types.Object] | None = None,
    *,
    expected_arguments: Iterable[int] | None = None,
    require_damage: bool = False,
) -> dict[str, Any]:
    """Inspect existing render damage; never infer region ownership from shells.

    expected_arguments is an explicit unit-descriptor argument list. Source-mesh
    triangles are counted; topology-changing modifiers require evaluated review.
    Run audit_materials/audit_textures as well for unrelated EDM graph problems.
    """
    selected = list(objects) if objects is not None else list(bpy.context.scene.objects)
    expected = set(expected_arguments) if expected_arguments is not None else None
    issues: list[dict[str, Any]] = []
    reports: list[dict[str, Any]] = []
    materials: dict[str, dict[str, Any]] = {}
    used_arguments: set[int] = set()

    def issue(level: str, code: str, **context: Any) -> None:
        issues.append({"level": level, "code": code, **context})

    for obj in selected:
        if obj.type != "MESH" or not _needs_render_material(obj):
            continue
        props = getattr(obj, "EDMProps", None)
        object_arg = int(props.DAMAGE_ARG) if props is not None else -1
        groups = {}
        for group in obj.vertex_groups:
            match = _GROUP.fullmatch(group.name)
            if match:
                groups[group.index] = int(match.group(1))
            elif group.name.startswith("DMG_"):
                issue("warning", "INVALID_DAMAGE_GROUP_NAME", object=obj.name, group=group.name)
        if object_arg >= 0 and groups:
            issue("error", "CONFLICTING_DAMAGE_ASSIGNMENT", object=obj.name, object_arg=object_arg,
                  groups=[obj.vertex_groups[i].name for i in groups])

        material_names = []
        for slot in obj.material_slots:
            material = slot.material
            if material is None or material.name in materials:
                continue
            try:
                node = _active_edm_node(material)
            except (ValueError, AttributeError):
                continue  # audit_materials owns the missing/non-EDM graph diagnostics.
            inputs = {}
            for name, colorspace in _SOCKET_COLORS.items():
                socket = node.inputs.get(name)
                if socket is None or not socket.is_linked:
                    inputs[name] = None
                    continue
                link = socket.links[0]
                source = link.from_node
                image = source.image if source.type == "TEX_IMAGE" else None
                inputs[name] = {"node": source.name, "image": image.name if image else None,
                                "path": image.filepath if image else None,
                                "colorspace": image.colorspace_settings.name if image else None}
                if image is None:
                    issue("error", "DAMAGE_INPUT_NOT_IMAGE", material=material.name, socket=name)
                else:
                    if image.colorspace_settings.name != colorspace:
                        issue("warning", "DAMAGE_IMAGE_COLORSPACE", material=material.name, socket=name,
                              image=image.name, actual=image.colorspace_settings.name, expected=colorspace)
                    if not image.filepath or not os.path.isfile(bpy.path.abspath(image.filepath)):
                        issue("error", "DAMAGE_IMAGE_MISSING", material=material.name, socket=name,
                              image=image.name, path=image.filepath)
            materials[material.name] = {"material": material.name, "edm_family": node.bl_idname,
                                        "inputs": inputs}

        for slot in obj.material_slots:
            if slot.material and slot.material.name in materials:
                material_names.append(slot.material.name)
        assigned = object_arg >= 0 or bool(groups)
        if assigned:
            used_arguments.update(([object_arg] if object_arg >= 0 else []) + list(groups.values()))
            if expected is not None:
                for arg in sorted(({object_arg} if object_arg >= 0 else set()) | set(groups.values())):
                    if arg not in expected:
                        issue("warning", "UNEXPECTED_DAMAGE_ARGUMENT", object=obj.name, argument=arg)
        if assigned or require_damage:
            if not assigned:
                issue("warning", "NO_DAMAGE_ARGUMENT", object=obj.name)
            used_slots = {poly.material_index for poly in obj.data.polygons}
            for index in sorted(used_slots):
                material = obj.material_slots[index].material if index < len(obj.material_slots) else None
                inputs = materials.get(material.name, {}).get("inputs", {}) if material else {}
                if not inputs.get("Damage Base") or not inputs.get("Damage Map (Non-Color)"):
                    issue("error", "DAMAGE_MATERIAL_INCOMPLETE", object=obj.name, slot=index,
                          material=material.name if material else None)

        triangles = {"total": 0, "assigned": 0, "unassigned": 0, "mixed": 0, "overlapping": 0}
        group_coverage = {argument: 0 for argument in groups.values()}
        if assigned or require_damage:
            if obj.modifiers:
                issue("info", "SOURCE_MESH_TRIANGLES_ONLY", object=obj.name,
                      modifiers=[modifier.name for modifier in obj.modifiers])
            mesh = obj.data
            mesh.calc_loop_triangles()
            vertex_groups = [set(groups[member.group] for member in vertex.groups
                                 if member.group in groups) for vertex in mesh.vertices]
            for tri in mesh.loop_triangles:
                triangles["total"] += 1
                if not groups:
                    if assigned:
                        triangles["assigned"] += 1
                    else:
                        triangles["unassigned"] += 1
                    continue
                per_vertex = [vertex_groups[i] for i in tri.vertices]
                common = set.intersection(*per_vertex)
                if len(common) > 1:
                    triangles["overlapping"] += 1
                if common:
                    triangles["assigned"] += 1
                    for argument in common:
                        group_coverage[argument] += 1
                elif any(per_vertex):
                    triangles["mixed"] += 1
                else:
                    triangles["unassigned"] += 1
            if triangles["mixed"]:
                issue("warning", "MIXED_DAMAGE_TRIANGLES", object=obj.name,
                      count=triangles["mixed"])
            if triangles["overlapping"]:
                issue("warning", "OVERLAPPING_DAMAGE_TRIANGLES", object=obj.name,
                      count=triangles["overlapping"])
            for argument, count in sorted(group_coverage.items()):
                if not count:
                    issue("warning", "UNUSED_DAMAGE_GROUP", object=obj.name, argument=argument)

        reports.append({"object": obj.name, "object_arg": object_arg,
                        "groups": {obj.vertex_groups[i].name: arg for i, arg in groups.items()},
                        "group_triangle_coverage": group_coverage,
                        "materials": sorted(set(material_names)), "triangles": triangles})

    counts = {level: sum(entry["level"] == level for entry in issues)
              for level in ("error", "warning", "info")}
    return {"objects": reports, "materials": list(materials.values()),
            "expected_arguments": sorted(expected) if expected is not None else None,
            "used_arguments": sorted(used_arguments), "counts": counts, "issues": issues}
