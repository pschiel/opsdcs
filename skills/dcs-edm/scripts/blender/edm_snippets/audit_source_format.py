"""Read-only identification of saved legacy and official Blender EDM markers."""

from __future__ import annotations

from typing import Any

import bpy  # type: ignore[import-not-found]

from .edm_api import is_edm_material


_LEGACY_OBJECT = ("EDMRenderType", "EDMEmptyType", "EDMAlternativeName")
_LEGACY_MATERIAL = ("EDMMaterialType", "EDMDiffuseMapName", "EDMDiffuseShiftArgument")
_LEGACY_ACTION = ("exportToEDM", "animationArgument")
_LEGACY_ARMATURE = ("EDMArmatureExport", "EDMAutoCalcBoxes", "EDMBoundingBoxMin")


def _markers(datablocks, keys: tuple[str, ...]) -> dict[str, list[str]]:
    return {key: sorted(block.name for block in datablocks if key in block.keys())
            for key in keys if any(key in block.keys() for block in datablocks)}


def audit_source_format() -> dict[str, Any]:
    """Report Tobsen, official, mixed, or unknown evidence in the open scene.

    Markers must be stored in the .blend. The official add-on registering
    EDMProps on an old object is not by itself evidence of conversion.
    """
    objects = list(bpy.context.scene.objects)
    materials = list(bpy.data.materials)
    actions = list(bpy.data.actions)
    armatures = [obj.data for obj in objects if obj.type == "ARMATURE"]
    legacy = {
        "objects": _markers(objects, _LEGACY_OBJECT),
        "materials": _markers(materials, _LEGACY_MATERIAL),
        "actions": _markers(actions, _LEGACY_ACTION),
        "armatures": _markers(armatures, _LEGACY_ARMATURE),
    }
    official_materials = sorted(material.name for material in materials if is_edm_material(material))
    official_objects = sorted(obj.name for obj in objects if getattr(obj, "EDMProps", None)
                              and obj.EDMProps.SPECIAL_TYPE not in {"UNKNOWN_TYPE", "unknown_type"})
    official = {"active_edm_materials": official_materials, "special_objects": official_objects}
    legacy_domains = sum(bool(markers) for markers in legacy.values())
    current = bool(official_materials or official_objects)
    if current and legacy_domains:
        source_format = "mixed"
    elif current:
        source_format = "official"
    elif legacy_domains >= 2:
        source_format = "tobsen"
    else:
        source_format = "unknown"
    return {"source_format": source_format, "legacy_domains": legacy_domains,
            "legacy": legacy, "official": official,
            "scene": bpy.context.scene.name, "filepath": bpy.data.filepath}
