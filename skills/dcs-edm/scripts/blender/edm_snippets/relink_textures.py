"""Plan, apply, and restore unambiguous texture-root changes."""

from __future__ import annotations

import os
from collections import defaultdict
from pathlib import Path
from typing import Any, Iterable

import bpy  # type: ignore[import-not-found]

from .mutation import run_mutation


def _referenced_images() -> list[bpy.types.Image]:
    result = set()
    for material in bpy.data.materials:
        if not material.use_nodes or material.node_tree is None:
            continue
        for node in material.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image is not None:
                result.add(node.image)
    return sorted(result, key=lambda image: image.name.casefold())


def _file_indexes(root: Path) -> tuple[dict[str, list[Path]], dict[str, list[Path]]]:
    names = defaultdict(list)
    stems = defaultdict(list)
    for path in root.rglob("*"):
        if path.is_file():
            names[path.name.casefold()].append(path)
            stems[path.stem.casefold()].append(path)
    return names, stems


def _relative_candidates(root: Path, source: Path) -> tuple[list[Path], str] | None:
    """Prefer the longest matching source directory suffix inside the new root."""
    parts = source.parent.parts[1:] if source.parent.anchor else source.parent.parts
    for depth in range(len(parts), 0, -1):
        directory = root.joinpath(*parts[-depth:])
        if not directory.is_dir():
            continue
        files = [path for path in directory.iterdir() if path.is_file()]
        exact = [path for path in files if path.name.casefold() == source.name.casefold()]
        if exact:
            return exact, "relative_exact"
        stem = [path for path in files if path.stem.casefold() == source.stem.casefold()]
        if stem:
            return stem, "relative_stem"
    return None


def plan_relink(
    texture_root: str,
    images: Iterable[bpy.types.Image] | None = None,
    relative_to_blend: bool = True,
) -> dict[str, Any]:
    root = Path(bpy.path.abspath(texture_root)).resolve()
    if not root.is_dir():
        raise ValueError(f"Texture root is not a directory: {root}")
    names, stems = _file_indexes(root)
    entries = []
    for image in images if images is not None else _referenced_images():
        old_path = image.filepath
        old_absolute = bpy.path.abspath(old_path) if old_path else ""
        requested = Path(old_absolute or image.name)
        relative = _relative_candidates(root, Path(old_absolute)) if old_absolute else None
        if relative is not None:
            candidates, match = relative
        else:
            candidates = names.get(requested.name.casefold(), [])
            match = "exact"
            if not candidates:
                candidates = stems.get(requested.stem.casefold(), [])
                match = "stem"
        entry = {"image": image.name, "old_path": old_path, "old_absolute_path": old_absolute}
        if image.packed_file is not None:
            entry.update(status="skipped", reason="packed")
        elif len(candidates) == 0:
            entry.update(status="missing", reason="no matching filename")
        elif len(candidates) > 1:
            entry.update(status="ambiguous", candidates=[str(path) for path in candidates])
        else:
            target = str(candidates[0])
            new_path = bpy.path.relpath(target) if relative_to_blend and bpy.data.filepath else target
            entry.update(status="ready", match=match, new_path=new_path, new_absolute_path=target)
        entries.append(entry)
    counts = {status: sum(entry["status"] == status for entry in entries) for status in ("ready", "missing", "ambiguous", "skipped")}
    return {"operation": "relink_textures", "texture_root": str(root), "relative_to_blend": relative_to_blend, "counts": counts, "entries": entries}


def apply_relink(plan: dict[str, Any], reload_images: bool = True) -> dict[str, Any]:
    if plan.get("operation") != "relink_textures":
        raise ValueError("Not a relink_textures plan")
    if plan.get("counts", {}).get("ambiguous", 0):
        raise ValueError("Relink plan contains ambiguous targets")
    ready = [entry for entry in plan["entries"] if entry["status"] == "ready"]
    for entry in ready:
        if bpy.data.images.get(entry["image"]) is None:
            raise ValueError(f"Image no longer exists: {entry['image']}")

    def mutate() -> dict[str, Any]:
        changed = []
        for entry in ready:
            image = bpy.data.images[entry["image"]]
            image.filepath = entry["new_path"]
            if reload_images:
                image.reload()
            changed.append(entry["image"])
        return {**plan, "applied": True, "changed": changed}

    return run_mutation("Relink EDM textures", bool(ready), mutate)


def restore_relink(manifest: dict[str, Any], reload_images: bool = True) -> dict[str, Any]:
    ready = [
        entry
        for entry in manifest.get("entries", [])
        if entry.get("status") == "ready" and bpy.data.images.get(entry["image"]) is not None
    ]

    def mutate() -> dict[str, Any]:
        restored = []
        for entry in ready:
            image = bpy.data.images[entry["image"]]
            image.filepath = entry["old_path"]
            if reload_images and (image.packed_file is not None or os.path.isfile(bpy.path.abspath(image.filepath))):
                image.reload()
            restored.append(entry["image"])
        return {"operation": "restore_relink", "restored": restored}

    return run_mutation("Restore EDM texture paths", bool(ready), mutate)
