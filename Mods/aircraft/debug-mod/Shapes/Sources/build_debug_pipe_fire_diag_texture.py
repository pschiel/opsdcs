"""Write a diagnostic replacement for the stock piston stack-fire texture.

Same format and name as $DCS_GAME_ROOT/Bazar/Effects/ParticleSystem2/firePuff_03_low2.dds
(uncompressed 32-bit BGRA volume, 128x128x32), written to Textures/ so the mod's texture
mount overrides the stock file (DCS logs "IC fail" and taints the textures category).

pistonEnginePipeFire.fx loops uv.z through the slices over time, sums 4 samples a quarter of
the loop apart (each shifted uv.y + 0.05), multiplies by the orange/blue flame colour and drops
alpha < 0.1. Every element is white so the flame colour tints it; alpha stays low for the sum.

    border        edges of the texture: shows clipping
    grid          lines at u, v = 0.25, 0.5, 0.75
    arrow         points to texture top (row 0), dot at u = 0: orientation and mirroring
    band          horizontal band, bottom (slice 0) to top (slice 31): frame loop speed
    slices 0..7   brighter: loop wrap

    python Mods/aircraft/debug-mod/Shapes/Sources/build_debug_pipe_fire_diag_texture.py
"""

import os
from pathlib import Path

GAME = Path(os.environ.get("DCS_GAME_ROOT", "C:/Program Files/Eagle Dynamics/DCS World"))
STOCK = GAME / "Bazar/Effects/ParticleSystem2/firePuff_03_low2.dds"
DST = Path(__file__).resolve().parents[2] / "Textures/firePuff_03_low2.dds"
SIZE, DEPTH = 128, 32


def slice_alpha(z):
    """Alpha per pixel (0..255) for slice z; rows run from the texture top (row 0) down."""
    a = [[0] * SIZE for _ in range(SIZE)]

    def put(x, y, value):
        if 0 <= x < SIZE and 0 <= y < SIZE:
            a[y][x] = max(a[y][x], value)

    for i in range(SIZE):  # border, 2 px
        for t in (0, 1, SIZE - 2, SIZE - 1):
            put(i, t, 60)
            put(t, i, 60)
    for q in (32, 64, 96):  # grid
        for i in range(SIZE):
            put(i, q, 25)
            put(q, i, 25)
    for y in range(28, 100):  # arrow shaft, centred, tip at row 20
        for x in range(61, 67):
            put(x, y, 70)
    for k in range(16):  # arrow head
        for x in range(64 - k, 64 + k):
            put(x, 20 + k, 70)
    for y in range(104, 116):  # dot at u = 0 side
        for x in range(8, 20):
            put(x, y, 70)
    band_y = int((SIZE - 12) * (1 - z / (DEPTH - 1)))  # slice 0 bottom, slice 31 top
    level = 80 if z < 8 else 45
    for y in range(band_y, band_y + 8):
        for x in range(4, SIZE - 4):
            put(x, y, level)
    return a


def main():
    out = bytearray(STOCK.read_bytes()[:128])
    for z in range(DEPTH):
        for row in slice_alpha(z):
            for alpha in row:
                grey = 255 if alpha else 0
                out += bytes((grey, grey, grey, alpha))
    DST.write_bytes(out)
    print("wrote", DST, len(out), "bytes")


if __name__ == "__main__":
    main()
