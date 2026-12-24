"""Build the textures of the TRAJECTORY GUIDE TV page (Cockpit/Scripts/Displays/TV/Pages/trajectory.lua) from the
pictures in <KITT_WORK, default D:/Blender/Vehicles/KITT>/TV Content/.

Output, next to this script:
  trajectory_guide.png  the chart (trajectory-guide.jpg as PNG)
  trajectory_kitt.png   KITT's silhouette (trajectory-kitt.jpg) on transparent: the white background becomes alpha,
                        the red glow is stronger and wider (GLOW_*), and the picture gets PAD px of room for it.

Prints the numbers that trajectory.lua uses: the chart origin and the angles of the chart lines (measured), the size of
the silhouette and its pivot (the rear end at the ground, which sits on the chart origin).

Usage: uv run --no-project --with pillow --with numpy python build_trajectory_guide.py
"""

import math
import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
SOURCE = Path(os.environ.get("KITT_WORK", "D:/Blender/Vehicles/KITT")) / "TV Content"

# Chart: origin of the lines (px), and the labels of the lines whose angle is measured
CHART_ORIGIN = 128.5, 799.0
CHART_LABELS = (10, 20, 30, 45, 60, 75, 80)
# Silhouette: dark pixels are the car; its rear end (leftmost body px) at the bottom of the wheels is the pivot
BODY_DARK = 60
PAD = 24
GLOW_GAIN = 1.6          # alpha of the glow: 1 - (1 - a) ^ GLOW_GAIN
HALO_RADIUS, HALO = 12, 0.55  # extra halo: blurred car, its alpha


def build_chart():
    chart = Image.open(SOURCE / "trajectory-guide.jpg").convert("RGB")
    chart.save(HERE / "trajectory_guide.png")
    gray = np.asarray(chart.convert("L")).astype(float)
    ox, oy = CHART_ORIGIN

    def darkness(degrees):  # mean darkness along the straight start of a line
        t = math.radians(degrees)
        values = [255 - gray[int(round(oy - r * math.sin(t))), int(round(ox + r * math.cos(t)))]
                  for r in range(40, 400)]
        return sum(values) / len(values)

    angles = {}
    for label in CHART_LABELS:  # the lines can be some degrees off their label
        candidates = np.arange(label - 6, label + 3, 0.1)
        angles[label] = round(float(max(candidates, key=darkness)), 1)
    print(f"chart {chart.width} x {chart.height} px, origin {CHART_ORIGIN}, line angles {angles}")


def build_kitt():
    rgb = np.asarray(Image.open(SOURCE / "trajectory-kitt.jpg").convert("RGB")).astype(float) / 255
    height, width, _ = rgb.shape
    # Over white: pixel = a * color + (1 - a). The lightest channel gives the least alpha that explains the pixel.
    alpha = 1 - rgb.min(axis=2)
    color = np.where(alpha[..., None] > 0.004, (rgb - (1 - alpha[..., None])) / np.maximum(alpha[..., None], 0.004), 0)
    body = rgb.max(axis=2) * 255 < BODY_DARK
    glow = 1 - (1 - alpha) ** GLOW_GAIN
    alpha = np.where(body, alpha, glow)

    size = width + 2 * PAD, height + 2 * PAD
    out_alpha = np.zeros((size[1], size[0]))
    out_color = np.zeros((size[1], size[0], 3))
    out_color[...] = (1, 0, 0)  # transparent pixels: glow red, so filtering does not darken the edge
    out_alpha[PAD:PAD + height, PAD:PAD + width] = alpha
    out_color[PAD:PAD + height, PAD:PAD + width] = np.clip(color, 0, 1)
    # Halo: the car blurred, red, under the glow
    mask = Image.fromarray(((np.pad(body, PAD)) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(HALO_RADIUS))
    halo = np.asarray(mask).astype(float) / 255 * HALO
    halo_only = halo * (1 - out_alpha)
    total = out_alpha + halo_only
    out_color = (out_color * out_alpha[..., None] + np.array((1, 0, 0)) * halo_only[..., None]) / np.maximum(
        total[..., None], 1e-6)
    out_color[total <= 0] = (1, 0, 0)
    pixels = np.dstack((out_color, total)).clip(0, 1) * 255
    Image.fromarray(pixels.round().astype(np.uint8), "RGBA").save(HERE / "trajectory_kitt.png")

    ys, xs = np.nonzero(body)
    rear, ground, front = xs.min() + PAD, ys.max() + PAD, xs.max() + PAD
    print(f"kitt {size[0]} x {size[1]} px, pivot (rear at the ground) {rear}, {ground}, car length {front - rear} px")


if __name__ == "__main__":
    build_chart()
    build_kitt()
