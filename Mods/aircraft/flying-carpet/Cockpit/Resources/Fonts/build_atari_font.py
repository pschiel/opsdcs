"""Build the Atari indicator font atlas from atari.ttf ("Atari Classic Chunky" by Mark Simonson), read from
<BLENDER_ORIGINALS, default D:/Blender>/Fonts/Atari Classic Chunky/.

The TTF is a pixel font: at 8 px each glyph is the Atari 8x8 character cell.
Each cell is rendered at 8 px and scaled x8 (nearest) into a 64 px atlas cell.
Atlas cell index = character code (16 x 16 cells, codes 0..255); codes 32..126
contain font glyphs and code 127 is a solid block (text cursor). The TTF lacks the
ATASCII graphics set; LINE_GLYPHS draws its box-drawing characters at their ATASCII
codes (2 px lines on the centre of the cell, matching the font's `|`); INVERSE_GLYPHS
holds inverse letters. QUARTER_CODES
holds quarter blocks for 2 x 2 pixels per cell (mask bit 0 top-left, 1 top-right,
2 bottom-left, 3 bottom-right). Output: ../IndicationTextures/atari_font.dds (white glyphs
on transparent; MakeFont colours them), BC3 with box-filtered mip levels: every 64 px cell
stays separate down to 1 px. A PNG atlas gets its mip levels from DCS, whose filter bleeds
neighbouring cells into light lines at the cell borders on small screens.

Usage: python build_atari_font.py   (requires Pillow and DirectXTex texconv)
"""

import os
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
FONT = Path(os.environ.get("BLENDER_ORIGINALS", "D:/Blender")) / "Fonts/Atari Classic Chunky/atari.ttf"
OUT_DIR = HERE.parent / "IndicationTextures"
GLYPH = 8
SCALE = 8
COLUMNS, ROWS = 16, 16

# ATASCII box-drawing codes -> arms drawn from the cell centre (Left, Right, Up, Down).
LINE_GLYPHS = {
    0x03: "UL",    # ┘
    0x05: "LD",    # ┐
    0x11: "RD",    # ┌
    0x12: "LR",    # ─
    0x13: "LRUD",  # ┼
    0x17: "LRD",   # ┬
    0x18: "LRU",   # ┴
    0x1A: "UR",    # └
}

# Inverse letters (solid cell, letter cut out) for radar contacts in RADAR.BAS:
# F friendly IFF reply, H no friendly reply. Replace the unused junctions ├ ┤.
INVERSE_GLYPHS = {0x01: "F", 0x04: "H"}

# Quarter-block glyph codes for masks 1..15 (mask 0 is a space). Single-byte codes
# below 0x80 not used by LINE_GLYPHS, skipping 0x08..0x0D (backspace, tab, line
# feed, vertical tab, form feed, carriage return): DCS text decodes bytes >= 0x80 as
# UTF-8 and loses multi-byte characters on long rows. Mirrored in
# Cockpit/Scripts/Systems/Atari.lua (QUARTER_CODES).
QUARTER_CODES = [0x02, 0x06, 0x07, 0x0E, 0x0F, 0x10, 0x14, 0x15,
                 0x16, 0x19, 0x1B, 0x1C, 0x1D, 0x1E, 0x1F]


def quarter_glyph(mask):
    """8 x 8 mask with the 4 x 4 quadrants set by bits TL 1, TR 2, BL 4, BR 8."""
    glyph = Image.new("L", (GLYPH, GLYPH), 0)
    draw = ImageDraw.Draw(glyph)
    for bit, (x, y) in enumerate(((0, 0), (4, 0), (0, 4), (4, 4))):
        if mask & (1 << bit):
            draw.rectangle((x, y, x + 3, y + 3), fill=255)
    return glyph


def line_glyph(arms):
    """8 x 8 mask with 2 px arms from the centre square (columns/rows 3-4)."""
    glyph = Image.new("L", (GLYPH, GLYPH), 0)
    draw = ImageDraw.Draw(glyph)
    draw.rectangle((3, 3, 4, 4), fill=255)
    if "L" in arms: draw.rectangle((0, 3, 4, 4), fill=255)
    if "R" in arms: draw.rectangle((3, 3, 7, 4), fill=255)
    if "U" in arms: draw.rectangle((3, 0, 4, 4), fill=255)
    if "D" in arms: draw.rectangle((3, 3, 4, 7), fill=255)
    return glyph


def main():
    font = ImageFont.truetype(str(FONT), GLYPH)
    cell = GLYPH * SCALE
    atlas = Image.new("RGBA", (COLUMNS * cell, ROWS * cell), (255, 255, 255, 0))
    for code in [*LINE_GLYPHS, *INVERSE_GLYPHS, *QUARTER_CODES, *range(32, 128)]:
        if code in LINE_GLYPHS:
            glyph = line_glyph(LINE_GLYPHS[code])
        elif code in INVERSE_GLYPHS:
            glyph = Image.new("L", (GLYPH, GLYPH), 0)
            ImageDraw.Draw(glyph).text((0, 0), INVERSE_GLYPHS[code], font=font, fill=255)
            glyph = glyph.point(lambda v: 0 if v > 127 else 255)
        elif code in QUARTER_CODES:
            glyph = quarter_glyph(QUARTER_CODES.index(code) + 1)
        else:
            glyph = Image.new("L", (GLYPH, GLYPH), 255 if code == 127 else 0)
            if code < 127:
                ImageDraw.Draw(glyph).text((0, 0), chr(code), font=font, fill=255)
        mask = glyph.point(lambda v: 255 if v > 127 else 0).resize((cell, cell), Image.NEAREST)
        white = Image.new("RGBA", (cell, cell), (255, 255, 255, 255))
        x, y = (code % COLUMNS) * cell, (code // COLUMNS) * cell
        atlas.paste(white, (x, y), mask)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    png = OUT_DIR / "atari_font.png"
    atlas.save(png)
    subprocess.run(["texconv", "-y", "-f", "BC3_UNORM", "-if", "BOX", "-o", str(OUT_DIR), str(png)], check=True)
    png.unlink()
    print(OUT_DIR / "atari_font.dds")


if __name__ == "__main__":
    main()
