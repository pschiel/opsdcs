"""Make the Debug Mod wing damage textures; requires Pillow and DirectXTex texconv.

Run with system Python (not Blender) from the repository root:
    python Mods/aircraft/debug-mod/Shapes/Sources/build_debug_wing_damage_textures.py

256 x 256 tile, mapped once per 0.825 m of wing span (u) and across the 0.40 m
chord (v). All features are aligned to 4 x 4 BC blocks.
- Chord half v 0..0.5 (image top): stage counter. Four 64 px columns along the
  span; channel R fills column 1, G columns 1-2, B columns 1-3, A columns 1-4,
  at 0.6. The number of red columns shows the selected damage stage.
- Chord half v 0.5..1 (image bottom): 64 px hole squares at 1.0. B (arguments
  0.7..<1.0, the stage before breakoff) has the first square; A (1.0) has both
  at the same positions.
Damage Base is solid dark red.
"""

import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

SOURCES = Path(__file__).resolve().parent
TEXTURES = SOURCES.parents[1] / "Textures"
ROOT = SOURCES.parents[4]
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts"))
from pack_damage_mask import pack_damage_mask  # noqa: E402

SIZE = 256
STRIPE = 153
HOLES = ((32, 160, 95, 223), (160, 160, 223, 223))


def stage_image(stage):
    image = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(image)
    for column in range(stage + 1):
        draw.rectangle((column * 64, 0, column * 64 + 63, SIZE // 2 - 1), fill=STRIPE)
    for box in HOLES[:{2: 1, 3: 2}.get(stage, 0)]:
        draw.rectangle(box, fill=255)
    return image


def main():
    with tempfile.TemporaryDirectory() as work:
        work = Path(work)
        # texconv names the DDS after the PNG.
        base = work / "debug-mod_wing-damage-base.png"
        Image.new("RGB", (SIZE, SIZE), (150, 20, 20)).save(base)
        subprocess.run(["texconv", "-nologo", "-y", "-f", "BC1_UNORM", "-m", "1",
                        "-o", str(TEXTURES), str(base)], check=True)
        stages = []
        for stage, channel in enumerate("RGBA"):
            path = work / f"debug-mod_wing-damage-mask_{channel}.png"
            stage_image(stage).save(path)
            stages.append(path)
        report = pack_damage_mask(stages, TEXTURES / "debug-mod_wing-damage-mask.dds", overwrite=True)
    for stage in report["stages"]:
        print(stage)
    print("DEBUG_WING_DAMAGE_TEXTURES", TEXTURES)


main()
