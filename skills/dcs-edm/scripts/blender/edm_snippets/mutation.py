"""Shared dirty-state and undo tracking for Blender mutations."""

from __future__ import annotations

from collections.abc import Callable
from typing import Any, TypeVar

import bpy  # type: ignore[import-not-found]


T = TypeVar("T", bound=dict[str, Any])


def _track_change(label: str, dirty_before: bool) -> dict[str, Any]:
    undo_available = bpy.ops.ed.undo_push.poll()
    undo_pushed = False
    error = None
    if undo_available:
        try:
            undo_pushed = "FINISHED" in bpy.ops.ed.undo_push(message=label)
        except RuntimeError as exc:
            error = str(exc)

    dirty_after = bool(bpy.data.is_dirty)
    tracked = undo_pushed and dirty_after
    warning = None
    if not tracked:
        warning = "Changes were applied, but Blender did not create an undo checkpoint; the title-bar * and exit save prompt may not appear."
        print(f"WARNING: {warning}")
    return {
        "label": label,
        "dirty_before": dirty_before,
        "dirty_after": dirty_after,
        "undo_available": undo_available,
        "undo_pushed": undo_pushed,
        "tracked": tracked,
        "warning": warning,
        "error": error,
    }


def run_mutation(label: str, will_change: bool, operation: Callable[[], T]) -> T:
    """Run an approved mutation and report whether Blender tracks it as dirty."""
    dirty_before = bool(bpy.data.is_dirty)
    if not will_change:
        result = operation()
        result["tracking"] = {
            "label": label,
            "dirty_before": dirty_before,
            "dirty_after": bool(bpy.data.is_dirty),
            "undo_available": bpy.ops.ed.undo_push.poll(),
            "undo_pushed": False,
            "tracked": False,
            "warning": None,
            "error": None,
        }
        return result

    try:
        result = operation()
    except Exception:
        _track_change(f"{label} (partial/failed)", dirty_before)
        raise
    result["tracking"] = _track_change(label, dirty_before)
    return result
