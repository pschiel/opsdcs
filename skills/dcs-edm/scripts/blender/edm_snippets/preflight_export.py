"""Read-only EDM preflight and explicit, guarded export smoke test."""

from __future__ import annotations

from pathlib import Path
from typing import Any

import bpy  # type: ignore[import-not-found]

from .audit_animation import audit_animation
from .audit_materials import _needs_render_material, audit_materials
from .audit_textures import audit_textures


def _export_layer():
    def visit(layer):
        if layer.name == "EXPORT":
            return layer
        for child in layer.children:
            found = visit(child)
            if found:
                return found
        return None
    return visit(bpy.context.view_layer.layer_collection)


def _export_objects(layer) -> tuple[list[bpy.types.Object], list[str]]:
    objects, excluded = [], []

    def visit(current):
        if current.visible_get():
            objects.extend(current.collection.objects)
        else:
            excluded.append(current.name)
        for child in current.children:
            visit(child)

    visit(layer)
    return list(dict.fromkeys(objects)), excluded


def _visible_objects() -> list[bpy.types.Object]:
    """Objects the exporter reads: all in visible collections; object hiding has no effect."""
    found = []

    def visit(current):
        if current.visible_get():
            found.extend(current.collection.objects)
        for child in current.children:
            visit(child)

    visit(bpy.context.view_layer.layer_collection)
    return list(dict.fromkeys(found))


def _has_exported_data(obj: bpy.types.Object) -> bool:
    return (obj.type in {"MESH", "ARMATURE"}
            or (obj.type == "LIGHT" and obj.data.type in {"POINT", "SPOT"})
            or obj.EDMProps.SPECIAL_TYPE != "UNKNOWN_TYPE")


def preflight_export(filepath: str, *, overwrite: bool = False) -> dict[str, Any]:
    """Check the scene and output path without exporting or changing Blender data."""
    destination = Path(filepath).expanduser().resolve()
    issues = []

    def issue(level, code, message):
        issues.append({"level": level, "code": code, "message": message})

    if bpy.context.mode != "OBJECT":
        issue("error", "OBJECT_MODE_REQUIRED", "Export from Object Mode")
    if destination.suffix.lower() != ".edm":
        issue("error", "EDM_EXTENSION_REQUIRED", "Destination must end in .edm")
    if not destination.parent.is_dir():
        issue("error", "OUTPUT_DIRECTORY_MISSING", "Destination directory does not exist")
    if destination.exists() and not overwrite:
        issue("error", "OVERWRITE_NOT_APPROVED", "Existing EDM requires overwrite=True")
    if not hasattr(bpy.ops.edm, "export"):
        issue("error", "EDM_EXPORTER_MISSING", "Official EDM exporter operator is unavailable")
    layer = _export_layer()
    objects, excluded = _export_objects(layer) if layer else ([], [])
    if layer is None or not layer.visible_get():
        issue("error", "EXPORT_COLLECTION_EXCLUDED",
              "Enable an EXPORT collection in the current view layer (checkbox, eye and monitor icon)")
    elif not any(obj.type == "MESH" for obj in objects):
        issue("error", "EXPORT_COLLECTION_EMPTY", "EXPORT collection has no meshes")
    for name in excluded:
        if layer and name != layer.name:
            issue("warning", "EXPORT_CHILD_EXCLUDED",
                  f"Subcollection not exported (checkbox, eye or monitor icon off): {name}")
    known = set(objects)
    visible = _visible_objects()
    for obj in visible:
        if obj.parent and obj.parent not in visible:
            issue("error", "PARENT_NOT_EXPORTED",
                  f"The export fails: parent {obj.parent.name} is not in a visible collection: {obj.name}")
        if obj.type == "LIGHT" and obj.data.type in {"SUN", "AREA"}:
            issue("error", "UNSUPPORTED_LAMP",
                  f"The exporter fails on a {obj.data.type} lamp in a visible collection: {obj.name}")
        elif obj not in known and _has_exported_data(obj):
            issue("warning", "EXPORTED_OUTSIDE_EXPORT",
                  f"Outside EXPORT but in a visible collection, so it is exported too: {obj.name}")

    materials = list(dict.fromkeys(slot.material for obj in objects
                                   if obj.type == "MESH" and _needs_render_material(obj)
                                   for slot in obj.material_slots if slot.material))
    audits = {"materials": audit_materials(materials=materials, objects=objects),
              "textures": audit_textures(materials=materials, edm_only=True),
              "animation": audit_animation(objects=objects)}
    for name, audit in audits.items():
        for finding in audit["issues"]:
            issues.append({"level": finding["level"], "code": finding["code"],
                           "message": f"{name}: {finding.get('message', finding['code'])}",
                           "finding": finding})
    counts = {level: sum(entry["level"] == level for entry in issues)
              for level in ("error", "warning", "info")}
    return {"filepath": str(destination), "ready": counts["error"] == 0,
            "counts": counts, "issues": issues, "audits": audits}


def smoke_test_export(filepath: str, *, overwrite: bool = False) -> dict[str, Any]:
    """Export an explicitly named EDM after preflight; leave the .blend unsaved."""
    report = preflight_export(filepath, overwrite=overwrite)
    if not report["ready"]:
        return {"result": "BLOCKED", "preflight": report}
    destination = Path(report["filepath"])
    before = destination.stat().st_mtime_ns if destination.exists() else None
    try:
        result = bpy.ops.edm.export(filepath=str(destination), check_existing=False)
    except RuntimeError as exc:
        return {"result": "FAILED", "filepath": str(destination), "error": str(exc),
                "preflight": report, "operator_reports_captured": False}
    exists = destination.is_file()
    size = destination.stat().st_size if exists else 0
    after = destination.stat().st_mtime_ns if exists else None
    return {"result": "FINISHED" if result == {"FINISHED"} and size > 0 else "FAILED",
            "filepath": str(destination), "size": size, "modified": before != after,
            "preflight": report,
            "operator_reports_captured": False}
