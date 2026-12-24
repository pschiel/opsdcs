"""Create new, constant-color materials for the installed EDM exporter."""

from __future__ import annotations

import math
from typing import Sequence

import bpy  # type: ignore[import-not-found]

from .edm_api import create_material_node
from .mutation import run_mutation


def create_constant_material(
    name: str,
    color: Sequence[float],
    *,
    material_family: str = "EDM_Default_Material",
) -> dict:
    """Create a new EDM material; never replace a pre-existing material graph."""
    if not name or bpy.data.materials.get(name) is not None:
        raise ValueError(f"Material name is empty or already in use: {name!r}")
    rgba = tuple(float(channel) for channel in color)
    if len(rgba) == 3:
        rgba += (1.0,)
    if len(rgba) != 4 or not all(math.isfinite(value) and 0 <= value <= 1 for value in rgba):
        raise ValueError("color must contain 3 or 4 finite channels in [0, 1]")
    if rgba[3] != 1.0:
        raise ValueError("Transparency requires explicit EDM material controls; alpha must be 1")

    def apply() -> dict:
        material = bpy.data.materials.new(name)
        try:
            material.use_nodes = True
            material.node_tree.nodes.clear()
            shader = create_material_node(material, material_family)
            base = shader.inputs.get("Base Color")
            if base is None:
                raise ValueError(f"{material_family} does not expose Base Color")
            base.default_value = rgba
            output = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
            material.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
            material.diffuse_color = rgba
        except Exception:
            bpy.data.materials.remove(material)
            raise
        return {"name": material.name, "family": material_family, "color": rgba}

    return run_mutation(f"Create EDM material {name}", True, apply)
