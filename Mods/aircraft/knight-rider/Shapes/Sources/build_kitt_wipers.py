"""Mask of the windshield areas that the wipers clear of raindrops: ../../Textures/kitt_cockpit_glass_wipers.png

build_kitt.py calls write_mask(). Alone, it only writes the mask, from <KITT_WORK>/kitt.blend, which it does not save:
    blender -b <KITT_WORK>/kitt.blend --python-exit-code 1 --python build_kitt_wipers.py

CockpitAIS_Texture in Cockpit_KITT.edm.lua names the mask. It has the UVs of the windows. Red is for de-icing (none).
While the cockpit parameter WINDSHIELD_WIPER_0 is above 0, DCS removes the raindrops where the mask is green;
WINDSHIELD_WIPER_1 does the same for blue. It clears each color as a whole.

Both wipers move together on one argument, so the colors are not the two wipers, but the two halves of their way:
green from the parked position to the middle, blue from there to the end. With this, the cleared area can roughly
follow the blades. Both parameters together clear everything that the blades touch.
"""

import math
import os
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCE.parents[4])))
sys.path[:0] = [str(SOURCE), str(ROOT / "skills/dcs-edm/scripts/blender")]
import build_kitt_animations as animations
import build_kitt_textures as textures

MASK = "kitt_cockpit_glass_wipers.png"
SIZE = 2048  # DCS simulates the drops in a texture of this size
WINDSHIELD = "Front_Glass"
BLADES = {side: f"Wiper_Plastic_{side}" for side in animations.WIPERS}  # the rubber on the glass


def polar(points, pivot, axis):
    """Distance from the wiper axis and angle around it."""
    axis = Vector(axis).normalized()
    first = axis.orthogonal().normalized()
    second = axis.cross(first)
    points = points - np.array(pivot)
    x, y = points @ np.array(first), points @ np.array(second)
    return np.hypot(x, y), np.arctan2(y, x)


def world_vertices(obj):
    return np.array([obj.matrix_world @ vertex.co for vertex in obj.data.vertices])


def windshield_points():
    """Yield the pixels (rows, columns) of every windshield triangle and their positions."""
    obj = bpy.data.objects[WINDSHIELD]
    mesh = obj.data
    vertices = world_vertices(obj)
    mesh.calc_loop_triangles()
    for triangle in mesh.loop_triangles:
        uv = np.array([mesh.uv_layers[0].data[loop].uv for loop in triangle.loops])
        corners = np.column_stack((uv[:, 0], 1 - uv[:, 1])) * SIZE - 0.5  # pixel centers, top row first
        a, b, c = corners
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9:
            continue
        low, high = np.floor(corners.min(axis=0)).astype(int), np.ceil(corners.max(axis=0)).astype(int)
        x, y = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
        wb = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / area
        wc = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / area
        weights = np.stack((1 - wb - wc, wb, wc), axis=-1)
        inside = (weights >= -1e-6).all(axis=-1)
        yield y[inside], x[inside], weights[inside] @ vertices[list(triangle.vertices)]


def write_mask():
    bpy.context.scene.frame_set(100)  # wipers parked
    wipers = []
    for side, (pivot, axis, angle) in animations.WIPERS.items():
        radius, blade = polar(world_vertices(bpy.data.objects[BLADES[side]]), pivot, axis)
        order = np.argsort(radius)
        wipers.append((pivot, axis, math.radians(angle), radius[order], blade[order]))

    pixels = np.zeros((SIZE, SIZE, 4), dtype=np.uint8)
    pixels[..., 3] = 255
    for rows, columns, points in windshield_points():
        for pivot, axis, angle, blade_radius, blade_angle in wipers:
            radius, position = polar(points, pivot, axis)
            turned = position - np.interp(radius, blade_radius, blade_angle)
            turned = (turned + math.pi) % (2 * math.pi) - math.pi
            value = turned / angle  # value of the wiper argument when the blade is here
            wiped = (radius >= blade_radius[0]) & (radius <= blade_radius[-1]) & (value >= 0) & (value <= 1)
            for channel, half in ((1, value < 0.5), (2, value >= 0.5)):
                pixels[rows[wiped & half], columns[wiped & half], channel] = 255
    if not pixels[..., 1].any() or not pixels[..., 2].any():
        raise RuntimeError("The wipers do not reach the windshield")
    textures.write_png(MASK, pixels)
    print("Wiper mask: green", int((pixels[..., 1] > 0).sum()), "blue", int((pixels[..., 2] > 0).sum()), "pixels")


if __name__ == "__main__":
    write_mask()
