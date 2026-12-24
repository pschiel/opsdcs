"""Build the indicator font atlas of the TV pages from DS-DIGI.TTF (DS-Digital), read from
<KITT_WORK, default D:/Blender/Vehicles/KITT>/Fonts/Dashboard/.

Output: ../IndicationTextures/ds_digi_font.dds, white glyphs on transparent (MakeFont colors them). 10 x 10 cells of
CELL_WIDTH x CELL_HEIGHT px (DCS reads the grid correctly only when it is square) for the codes 32 to 126, row by row:
cell index = code - 32. The font is proportional; every character
is centered in its cell, so the text has the even spacing of the displays in the series. Cockpit/Scripts/Displays/
TV/TV_fonts.lua has the same layout.

Usage: uv run --no-project --with pillow python build_tv_font.py   (also requires DirectXTex texconv)
"""

import os
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
FONT = Path(os.environ.get("KITT_WORK", "D:/Blender/Vehicles/KITT")) / "Fonts/Dashboard/DS-DIGI.TTF"
OUT_DIR = HERE.parent / "IndicationTextures"
COLUMNS, ROWS = 10, 10
FIRST_CODE, LAST_CODE = 32, 126
CELL_WIDTH, CELL_HEIGHT = 96, 128
SIZE = 150      # font size in px: the capitals are about 96 px high
BASELINE = 112  # px from the top of a cell


def main():
    font = ImageFont.truetype(str(FONT), SIZE)
    atlas = Image.new("RGBA", (COLUMNS * CELL_WIDTH, ROWS * CELL_HEIGHT), (255, 255, 255, 0))
    white = Image.new("RGBA", (CELL_WIDTH, CELL_HEIGHT), (255, 255, 255, 255))
    for code in range(FIRST_CODE, LAST_CODE + 1):
        mask = Image.new("L", (CELL_WIDTH, CELL_HEIGHT), 0)
        ImageDraw.Draw(mask).text((CELL_WIDTH / 2, BASELINE), chr(code), font=font, fill=255, anchor="ms")
        index = code - FIRST_CODE
        atlas.paste(white, (index % COLUMNS * CELL_WIDTH, index // COLUMNS * CELL_HEIGHT), mask)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    png = OUT_DIR / "ds_digi_font.png"
    atlas.save(png)
    subprocess.run(["texconv", "-nologo", "-y", "-sepalpha", "-f", "BC7_UNORM", "-o", str(OUT_DIR), str(png)],
                   check=True)
    png.unlink()
    print(OUT_DIR / "ds_digi_font.dds")


if __name__ == "__main__":
    main()
