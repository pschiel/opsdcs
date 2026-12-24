"""Build the indicator font atlases of the dashboard displays.

segment7_font.dds   red numbers (MPH, kRPM, the number with a decimal point)
segment14_font.dds  turquoise text display (10 characters)
segment7_unlit.png  all segments of one red number, without and with the decimal point, in the size of the dashboard
                    image. build_kitt_textures.py paints them darker into the red windows.

The segments are polygons traced from the dashboard images of the download, in their 4096 px
pixels, so the fonts fit the printed display (gray segments in Dashboard_OFF.jpg). A character
looks the same after a 180 degree turn, so only half of the segments are listed. The numbers
only have a 0 there: their middle segment and the gaps between the segments are added.

Atlas: only the font's own characters, one 256 px cell each, sorted by character code, row by row
in the smallest square grid (DCS reads font grids correctly only when they are square); white on
transparent (MakeFont colors it). The character order and grid go to
Cockpit/Scripts/Displays/LCD/LCD_font_cells.lua for LCD_fonts.lua.
One cell is one display position, so the text keeps the printed spacing. "#" has every segment
and mark, for the unlit layer. Lowercase letters are not included.
The marks (. , : and the decimal point) are at their place in the cell, beside the character.
On the real display they share the position of the character before them, so they are drawn
by a second text element in the same place: "HEADING NE" and "        ..".

Usage: python build_segment_fonts.py   (requires Pillow and DirectXTex texconv)
"""

import math
import subprocess
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

OUT_DIR = Path(__file__).resolve().parent.parent / "IndicationTextures"
CELLS_LUA = Path(__file__).resolve().parents[2] / "Scripts/Displays/LCD/LCD_font_cells.lua"
CELL = 256  # px in the atlas
OVERSAMPLE = 4


def turned(points, center):
    """Points after a 180 degree turn around center."""
    return [(2 * center[0] - x, 2 * center[1] - y) for x, y in points]


def circle(x, y, radius):
    return ("circle", x, y, radius)


class Font:
    """box = cell (left, top, right, bottom) in image px; its width is the printed spacing.
    cuts = lines between neighboring segments that stay empty, gap = their width in image px."""

    def __init__(self, name, box, segments, marks, glyphs, cuts=(), gap=0.0):
        self.name, self.box, self.cuts, self.gap = name, box, cuts, gap
        self.shapes = {**segments, **marks}
        self.glyphs = {char: names.split() for char, names in glyphs.items()}
        self.glyphs["#"] = list(self.shapes)

    def shape_mask(self, name):
        size = CELL * OVERSAMPLE
        left, top, right, bottom = self.box
        sx, sy = size / (right - left), size / (bottom - top)
        mask = Image.new("L", (size, size), 0)
        draw = ImageDraw.Draw(mask)
        shape = self.shapes[name]
        if shape[0] == "circle":
            _, x, y, r = shape
            draw.ellipse(((x - r - left) * sx, (y - r - top) * sy, (x + r - left) * sx, (y + r - top) * sy), fill=255)
        else:
            points = [((x - left) * sx, (y - top) * sy) for x, y in shape]
            draw.polygon(points, fill=255)
            for cut in self.cuts:
                line = [((x - left) * sx, (y - top) * sy) for x, y in cut]
                draw.line(line, fill=0, width=round(self.gap * (sx + sy) / 2))
        return mask

    def glyph(self, names, size):
        glyph = Image.new("L", (CELL * OVERSAMPLE, CELL * OVERSAMPLE), 0)
        for name in names:
            glyph = ImageChops.lighter(glyph, self.shape_mask(name))
        return glyph.resize(size, Image.Resampling.LANCZOS)

    def codes(self):
        """Character codes in cell order."""
        return sorted(ord(char) for char in self.glyphs)

    def grid(self):
        """Cells per row and column."""
        return math.ceil(math.sqrt(len(self.glyphs)))

    def atlas(self):
        masks = {name: self.shape_mask(name) for name in self.shapes}
        grid = self.grid()
        alpha = Image.new("L", (grid * CELL, grid * CELL), 0)
        for index, code in enumerate(self.codes()):
            glyph = Image.new("L", (CELL * OVERSAMPLE, CELL * OVERSAMPLE), 0)
            for name in self.glyphs[chr(code)]:
                glyph = ImageChops.lighter(glyph, masks[name])
            place = (index % grid * CELL, index // grid * CELL)
            alpha.paste(glyph.resize((CELL, CELL), Image.Resampling.LANCZOS), place)
        # White also where it is transparent: smaller mipmaps get no dark edges.
        image = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
        image.putalpha(alpha)
        return image


# 7 segments: a top, b/c right, d bottom, e/f left, g middle.
CENTER7 = (45, 63)
A7 = [(28, 10), (35, 4), (76, 4), (81, 10), (74, 17), (32, 17)]
B7 = [(81, 10), (86, 16), (79.2, 57), (71.3, 62.5), (66, 57), (74, 17)]
F7 = [(21, 16), (28, 10), (32, 17), (26.7, 57), (19, 62.3), (13.3, 57)]
# Corners, then both edges of the pointed left end of the middle segment.
CUTS7 = [
    [(26.8, 8), (32.6, 18)], [(82.7, 8), (73.3, 18)],
    [(18.5, 63.6), (27.6, 56.2)], [(18.5, 61.6), (25.2, 70)],
]
SEGMENT7 = Font(
    "segment7_font",
    box=(-2.2, -5, 105.8, 131),
    cuts=CUTS7 + [turned(cut, CENTER7) for cut in CUTS7],
    gap=1.6,
    segments={
        "a": A7, "b": B7, "f": F7,
        "d": turned(A7, CENTER7), "e": turned(B7, CENTER7), "c": turned(F7, CENTER7),
        "g": [(20.2, 63), (27, 57), (65.5, 57), (69.8, 63), (63, 69), (24.5, 69)],
    },
    marks={"point": circle(91.3, 114, 8.2)},
    glyphs={
        "0": "a b c d e f", "1": "b c", "2": "a b d e g", "3": "a b c d g", "4": "b c f g",
        "5": "a c d f g", "6": "a c d e f g", "7": "a b c", "8": "a b c d e f g", "9": "a b c d f g",
        "A": "a b c e f g", "B": "c d e f g", "C": "a d e f", "D": "b c d e g", "E": "a d e f g",
        "F": "a e f g", "H": "b c e f g", "L": "d e f", "N": "c e g", "O": "c d e g",
        "P": "a b e f g", "R": "e g", "T": "d e f g", "U": "b c d e f", "Y": "b c d f g",
        " ": "", "-": "g", "_": "d", ".": "point",
    },
)

# 14 segments: a top, b/c right, d bottom, e/f left, g1/g2 middle left/right,
# upper half h \ i | j /, lower half k / l | m \.
CENTER14 = (26.5, 37)
A14 = [(17.8, 7), (20.3, 4), (44, 4), (46, 7.2), (43.5, 10), (20, 10)]
B14 = [(43.2, 10.8), (46.8, 8), (49, 10.5), (45.2, 33.8), (41.5, 36), (39.3, 34)]
F14 = [(13, 10.5), (16.8, 8), (18.2, 10.5), (15, 34), (11.8, 36), (9.2, 33.8)]
G1 = [(12.2, 37), (15, 34), (23.8, 34), (25.6, 36.5), (23.2, 40), (14, 40)]
H14 = [(18.6, 10.8), (20, 10.5), (25.3, 24), (25, 30.6), (23, 30.3), (17.9, 18)]
I14 = [(28, 10.5), (34, 10.5), (29.5, 33.6), (26.8, 35.8), (25.3, 33.5)]
J14 = [(42.6, 10.9), (41.3, 18.3), (32.8, 29.8), (31.1, 29.8), (31.9, 23.8)]
SEGMENT14 = Font(
    "segment14_font",
    box=(-7.33, -2, 66.34, 82),
    segments={
        "a": A14, "b": B14, "f": F14, "g1": G1, "h": H14, "i": I14, "j": J14,
        "d": turned(A14, CENTER14), "e": turned(B14, CENTER14), "c": turned(F14, CENTER14),
        "g2": turned(G1, CENTER14), "m": turned(H14, CENTER14), "l": turned(I14, CENTER14),
        "k": turned(J14, CENTER14),
    },
    marks={
        "dot": [(49, 40.8), (52.2, 38), (55, 40.3), (51.5, 43.8)],
        "comma": [(44, 67), (47.5, 64), (50, 66.5), (49, 72.8), (45.5, 76), (43, 73)],
    },
    glyphs={
        "0": "a b c d e f", "1": "b c", "2": "a b d e g1 g2", "3": "a b c d g1 g2", "4": "b c f g1 g2",
        "5": "a c d f g1 g2", "6": "a c d e f g1 g2", "7": "a b c", "8": "a b c d e f g1 g2",
        "9": "a b c d f g1 g2",
        "A": "a b c e f g1 g2", "B": "a b c d g2 i l", "C": "a d e f", "D": "a b c d i l",
        "E": "a d e f g1 g2", "F": "a e f g1 g2", "G": "a c d e f g2", "H": "b c e f g1 g2",
        "I": "a d i l", "J": "b c d e", "K": "e f g1 j m", "L": "d e f", "M": "b c e f h j",
        "N": "b c e f h m", "O": "a b c d e f", "P": "a b e f g1 g2", "Q": "a b c d e f m",
        "R": "a b e f g1 g2 m", "S": "a c d f g1 g2", "T": "a i l", "U": "b c d e f", "V": "e f j k",
        "W": "b c e f k m", "X": "h j k m", "Y": "h j l", "Z": "a d j k",
        " ": "", "-": "g1 g2", "+": "g1 g2 i l", "*": "g1 g2 h i j k l m", "/": "j k", "\\": "h m",
        "=": "d g1 g2", "_": "d", "?": "a b g2 l", "'": "j", '"': "f i", "<": "j m", ">": "h k",
        "(": "j m", ")": "h k", "[": "a d e f", "]": "a b c d", "$": "a c d f g1 g2 i l", "%": "c f j k",
        ".": "comma", ",": "comma", ":": "dot comma",
    },
)

FONTS = (SEGMENT7, SEGMENT14)


def write_unlit():
    left, top, right, bottom = SEGMENT7.box
    size = round(right - left), round(bottom - top)
    image = Image.new("L", (size[0] * 2, size[1]), 0)
    for i, char in enumerate("8#"):
        image.paste(SEGMENT7.glyph(SEGMENT7.glyphs[char], size), (i * size[0], 0))
    path = Path(__file__).resolve().parent / "segment7_unlit.png"
    image.save(path)
    print(path)


def write_cells():
    lines = ["-- Written by Cockpit/Resources/Fonts/build_segment_fonts.py: per segment font atlas the cells per row and",
             "-- column, and the character codes of its cells, row by row.",
             "font_cells = {"]
    for font in FONTS:
        codes = ", ".join(str(code) for code in font.codes())
        lines.append(f"    {font.name} = {{ grid = {font.grid()}, codes = {{ {codes} }} }},")
    lines += ["}", ""]
    CELLS_LUA.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(CELLS_LUA)


def main():
    write_unlit()
    write_cells()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for font in FONTS:
        png = OUT_DIR / f"{font.name}.png"
        font.atlas().save(png)
        # -sepalpha: alpha does not change the white color in the mipmaps.
        subprocess.run(["texconv", "-nologo", "-y", "-sepalpha", "-f", "BC7_UNORM", "-o", str(OUT_DIR), str(png)],
                       check=True)
        png.unlink()
        print(OUT_DIR / f"{font.name}.dds")


if __name__ == "__main__":
    main()
