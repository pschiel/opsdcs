"""Build the diagnostic particle texture Textures/debug-mod_checker.dds.

uh1h_pipeJetFire samples a volume texture (Texture3D): width x height is the puff
image, depth slices are particle age from young to old (stock firePuff_05.dds:
128x128x32). This writes an uncompressed BGRA8 volume DDS of the same size: an
8x8 checkerboard with a red cross and a soft round alpha edge (25 % colour, 40 % alpha:
the shader triples the colour and blends additively), blue/yellow in the
first slice fading to green/magenta in the last, used by
Effects/debug-mod_startup_flame.lua (Texture = "debug-mod_checker.dds").

Run from the repository root with Python 3:
    python Mods/aircraft/debug-mod/Shapes/Sources/build_debug_effect_textures.py
"""

import math
import struct
from pathlib import Path

SIZE = 128
DEPTH = 32
CELLS = 8
OUT = Path(__file__).resolve().parents[2] / "Textures" / "debug-mod_checker.dds"

BRIGHTNESS = 0.25  # the uh1h_pipeJetFire shader triples the colour and blends additively
ALPHA = 0.4
YOUNG = ((0, 80, 255), (255, 230, 0))   # blue, yellow
OLD = ((0, 220, 0), (255, 0, 255))      # green, magenta


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def header():
    flags = 0x1 | 0x2 | 0x4 | 0x8 | 0x1000 | 0x800000  # caps, height, width, pitch, pixelformat, depth
    pixel_format = struct.pack("<II4sIIIII", 32, 0x41, b"\0\0\0\0", 32,
                               0x00FF0000, 0x0000FF00, 0x000000FF, 0xFF000000)
    return (b"DDS " + struct.pack("<IIIIIII", 124, flags, SIZE, SIZE, SIZE * 4, DEPTH, 0)
            + b"\0" * 44 + pixel_format
            + struct.pack("<IIIII", 0x1008, 0x200000, 0, 0, 0))  # complex texture, volume


def main():
    cell = SIZE // CELLS
    data = bytearray()
    for z in range(DEPTH):
        t = z / (DEPTH - 1)
        colors = (mix(YOUNG[0], OLD[0], t), mix(YOUNG[1], OLD[1], t))
        for y in range(SIZE):
            for x in range(SIZE):
                if abs(x - SIZE / 2) < 3 or abs(y - SIZE / 2) < 3:
                    r, g, b = 255, 0, 0
                else:
                    r, g, b = colors[(x // cell + y // cell) % 2]
                radius = math.hypot(x - SIZE / 2 + 0.5, y - SIZE / 2 + 0.5) / (SIZE / 2)
                a = round(255 * ALPHA * max(0.0, min(1.0, (1.0 - radius) / 0.15)))
                r, g, b = (round(v * BRIGHTNESS) for v in (r, g, b))
                data += bytes((b, g, r, a))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(header() + data)
    print(f"Wrote {OUT} ({SIZE}x{SIZE}x{DEPTH} BGRA8 volume)")


if __name__ == "__main__":
    main()
