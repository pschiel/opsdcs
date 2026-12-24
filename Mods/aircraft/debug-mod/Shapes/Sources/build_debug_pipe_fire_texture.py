"""Write a replacement for the stock piston stack-fire texture (global-override test).

Reads assets/flame.png (upright flame drawing on white, root at the bottom), keys out the white
background, converts it to grey (the shader tints with the orange/blue flame colour) and writes it
into an uncompressed 32-bit BGRA volume DDS with the stock header of
$DCS_GAME_ROOT/Bazar/Effects/ParticleSystem2/firePuff_03_low2.dds (128x128x32).

pistonEnginePipeFire.fx layout (see build_debug_pipe_fire_diag_texture.py): texture bottom = root
at the stack, top = downstream; slices are animation frames looped over time; 4 samples are
summed, each shifted 0.05 in v, so alpha stays at most ALPHA_MAX and the flame keeps out of the
top quarter. Each slice shifts the flame a few pixels and varies its brightness.

Output: Textures/firePuff_03_low2.dds. The stock name makes the mod's texture mount
override it for every aircraft; DCS logs "IC fail ... Manifest check failed" and
DCS.getTaintedCategories() reports textures = true.

    python Mods/aircraft/debug-mod/Shapes/Sources/build_debug_pipe_fire_texture.py
"""

import math
import os
from pathlib import Path

from PIL import Image

GAME = Path(os.environ.get("DCS_GAME_ROOT", "C:/Program Files/Eagle Dynamics/DCS World"))
STOCK = GAME / "Bazar/Effects/ParticleSystem2/firePuff_03_low2.dds"
SOURCES = Path(__file__).resolve().parent
SRC = SOURCES / "assets/flame.png"
DST = SOURCES.parents[1] / "Textures/firePuff_03_low2.dds"
SIZE, DEPTH, ALPHA_MAX = 128, 32, 60
TOP_MARGIN, BOTTOM_MARGIN = 32, 6  # pixels kept free above the tip and below the root


def flame_image():
    im = Image.open(SRC).convert("RGBA")
    im = im.crop(im.convert("L").point(lambda v: 255 if v < 245 else 0).getbbox())
    pixels = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, _ = pixels[x, y]
            alpha = 255 - min(r, g, b)  # white -> transparent
            grey = int(0.3 * r + 0.59 * g + 0.11 * b)
            pixels[x, y] = (grey, grey, grey, alpha)
    height = SIZE - TOP_MARGIN - BOTTOM_MARGIN
    width = max(1, round(2 * im.width * height / im.height))  # 2x wider: the stock puff fills about half the width
    return im.resize((width, height), Image.LANCZOS)


def main():
    flame = flame_image()
    out = bytearray(STOCK.read_bytes()[:128])
    for z in range(DEPTH):
        frame = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        shift = round(2 * math.sin(2 * math.pi * z / DEPTH))  # small up/down sway
        frame.paste(flame, ((SIZE - flame.width) // 2, TOP_MARGIN + shift), flame)
        flicker = 0.85 + 0.15 * math.sin(2 * math.pi * 3 * z / DEPTH)
        for grey, _, _, a in frame.getdata():
            value = int(grey * flicker)
            out += bytes((value, value, value, int(a * ALPHA_MAX / 255)))
    DST.write_bytes(out)
    print("wrote", DST, len(out), "bytes; flame", flame.size)


if __name__ == "__main__":
    main()
