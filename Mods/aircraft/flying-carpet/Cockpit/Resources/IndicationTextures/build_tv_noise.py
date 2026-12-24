"""Build tv_noise.png: a 4 x 4 atlas of grayscale TV static frames.

The TV static layer (Cockpit/Scripts/Displays/TV/indicator/Pages/static.lua) shows one cell at a time on
channel 0; Displays/TV/device/TV.lua picks a random cell every update.
Each cell holds GRAIN_W x GRAIN_H noise pixels scaled up without filtering, with a
slight horizontal smear for an analog look.
Usage: python build_tv_noise.py   (requires Pillow)
"""

import random
from pathlib import Path

from PIL import Image

CELLS = 4            # atlas is CELLS x CELLS frames
CELL_SIZE = 256      # pixels per cell edge in the texture
GRAIN_W, GRAIN_H = 128, 96  # noise pixels per frame (screen is about 4:3)
MEAN, SPREAD = 150, 70      # brightness distribution of the grains
SMEAR = 0.35         # share of the left neighbour mixed into each grain
SEED = 1983


def frame(rng):
    """One frame of noise at grain resolution."""
    image = Image.new("L", (GRAIN_W, GRAIN_H))
    pixels = image.load()
    for y in range(GRAIN_H):
        previous = MEAN
        for x in range(GRAIN_W):
            value = rng.gauss(MEAN, SPREAD)
            value = (1 - SMEAR) * value + SMEAR * previous
            previous = value
            pixels[x, y] = max(0, min(255, round(value)))
    return image.resize((CELL_SIZE, CELL_SIZE), Image.NEAREST)


def main():
    rng = random.Random(SEED)
    atlas = Image.new("L", (CELLS * CELL_SIZE, CELLS * CELL_SIZE))
    for index in range(CELLS * CELLS):
        atlas.paste(frame(rng), ((index % CELLS) * CELL_SIZE, (index // CELLS) * CELL_SIZE))
    out = Path(__file__).resolve().parent / "tv_noise.png"
    atlas.convert("RGB").save(out)
    print(out)


if __name__ == "__main__":
    main()
