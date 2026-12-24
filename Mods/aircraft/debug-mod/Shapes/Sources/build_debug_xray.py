"""Build debug-mod_x-ray.edm, the X-ray (XRayShape) model of the debug-mod gunnery fixture.

Run: blender -b --python build_debug_xray.py

Used by the DebugMod-XRay variant (variants.lua), which has a piston engine: a hit on XEng0Case crashes DCS on a jet.

An X-ray model holds only COLLISION_SHELL objects; each is named exactly like an `innards` id in
the aircraft Damage table. A round that hits a damage cell is ray-cast through these shells; wall
thickness and skin material of each innard decide penetration, and the innard type (name prefix)
decides the effect. Layout (Blender: X forward, Y left, Z up; right side = -Y):

  cell 82 FUSELAGE_BOTTOM (body box X +-2.225, Y +-1.275, Z 1.11..2.13)
    lane A, rear:  XArmor00 plate just inside the right wall, XCrew0 box behind it (penetration test)
    lane B, front: XFuelTank0 box without armour (fuel fire/leak)
  cell 82, left side
    lane C, rear:  XArmor01 plate just inside the left wall, XFuelTank1 behind it (armour vs. tank fire)
    lane E, front: engine 0 parts in a row from the front: XEng0WaterRadiator, XEng0OilTank, XEng0Carb, XEng0Case
  cell 24 WING_R_OUT (outer right wing, Y -1.725..-4.20)
    XJoint at the outer-wing root (breakoff on penetration), XSparWRHOut along the span (FlangeBeam spar)
"""
import pathlib
import sys

import bpy

SOURCES = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(SOURCES))
from build_debug_mod import SHAPES, WING_X, WING_Z, box  # noqa: E402

EDM = SHAPES / "debug-mod_x-ray.edm"


def span(a, b):
    """(center, size) of an interval."""
    return (a + b) / 2, abs(b - a)


def shell(collection, name, x, y, z):
    (cx, sx), (cy, sy), (cz, sz) = span(*x), span(*y), span(*z)
    return box(collection, name, (cx, cy, cz), (sx, sy, sz), special="COLLISION_SHELL")


# name: (X range, Y range, Z range)
SHELLS = {
    "XArmor00": ((-1.8, -0.2), (-1.10, -1.08), (1.25, 2.00)),
    "XCrew0": ((-1.4, -0.6), (-0.80, -0.40), (1.30, 1.90)),
    "XFuelTank0": ((0.4, 1.8), (-1.00, -0.30), (1.30, 1.90)),
    "XArmor01": ((-1.8, -0.2), (1.08, 1.10), (1.25, 2.00)),
    "XFuelTank1": ((-1.6, -0.4), (0.30, 1.00), (1.30, 1.90)),
    "XEng0WaterRadiator": ((1.65, 1.80), (0.30, 1.00), (1.30, 1.90)),
    "XEng0OilTank": ((1.35, 1.55), (0.30, 1.00), (1.30, 1.90)),
    "XEng0Carb": ((1.05, 1.25), (0.30, 1.00), (1.30, 1.90)),
    "XEng0Case": ((0.40, 0.95), (0.30, 1.00), (1.30, 1.90)),
    "XJoint": (WING_X, (-1.90, -1.75), WING_Z),
    "XSparWRHOut": ((-0.12, -0.08), (-4.15, -1.75), (WING_Z[0] + 0.005, WING_Z[1] - 0.005)),
}


def main():
    bpy.ops.wm.read_homefile(use_empty=True)
    collection = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(collection)
    for name, (x, y, z) in SHELLS.items():
        shell(collection, name, x, y, z)
    # Same BOUNDING_BOX as debug-mod.edm (Model_Bounds): without it the root bounds of a shell-only model
    # do not cover the shells and ModelViewer frames the camera inside them.
    bounds = bpy.data.objects.new("XRay_Bounds", None)
    collection.objects.link(bounds)
    bounds.empty_display_type = "CUBE"
    bounds.location = (0, 0, 1.8)
    bounds.scale = (8.0, 9.4, 4.0)
    bounds.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"
    result = bpy.ops.edm.export(filepath=str(EDM), check_existing=False)
    if result != {"FINISHED"} or not EDM.is_file() or not EDM.stat().st_size:
        raise RuntimeError(f"X-ray export failed: {EDM}")
    print(f"Exported {EDM} ({EDM.stat().st_size} bytes)")
    for obj in collection.objects:
        print(f"  {obj.name}: {obj.EDMProps.SPECIAL_TYPE} dims {tuple(round(v, 3) for v in obj.dimensions)}")


if __name__ == "__main__":
    main()
