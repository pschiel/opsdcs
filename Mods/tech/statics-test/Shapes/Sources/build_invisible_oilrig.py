"""Export a non-rendering EDM containing only a 200 x 200 x 0.2 m bounding box.

Skills: dcs-edm (Object types), dcs-surface-unit (static heliport registration).

Run in Blender with the official ED exporter enabled. The box is for model
bounds, not four separate parking positions or a collision surface.
"""

from pathlib import Path

import bpy


EDM = Path(__file__).resolve().parents[1] / "st_invisible_oilrig.edm"


def build():
    if not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError("Official ED Blender EDM exporter is not enabled")

    bpy.ops.wm.read_homefile(use_empty=True)
    bounds = bpy.data.objects.new("Invisible_Oilrig_Bounds", None)
    bpy.context.scene.collection.objects.link(bounds)
    bounds.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"
    bounds.scale = (100.0, 100.0, 0.1)

    result = bpy.ops.edm.export(filepath=str(EDM), check_existing=False)
    if "FINISHED" not in result or not EDM.exists() or EDM.stat().st_size == 0:
        raise RuntimeError(f"EDM export failed: {result}")
    print(f"Exported {EDM} ({EDM.stat().st_size} bytes)")


if __name__ == "__main__":
    build()
