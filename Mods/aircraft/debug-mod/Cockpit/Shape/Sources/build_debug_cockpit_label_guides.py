"""Draw transparent guide overlays for the Debug Mod cockpit label textures.

Input: label_guides/layout.json, written by build_debug_cockpit.py.
Output: label_guides/<texture>_guide.png, same size as the texture. Load a guide
as a layer above Cockpit/Textures/<texture>.png, paint labels on the texture
layer, then hide or delete the guide before saving the PNG.

Run with Python 3 and Pillow:
    python Mods/aircraft/debug-mod/Cockpit/Shape/Sources/build_debug_cockpit_label_guides.py

--mark-centers <texture dir> instead paints a red 5 px dot at every control and
gauge centre into the textures in that directory (edits them in place).

Scale from layout.json px_per_m (1000 = 1 px per mm). Grey grid lines every
10 mm, brighter every 50 mm.
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

GUIDES = Path(__file__).resolve().parent / "label_guides"
OUTLINE = (255, 60, 200, 255)
TEXT = (255, 230, 0, 255)


def font(size):
    for name in ("arial.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def draw_plate(plate, px_per_m):
    width, height = plate["size"]
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    step = px_per_m / 100  # 10 mm
    for index in range(int(width / step) + 1):
        x = round(index * step)
        draw.line([(x, 0), (x, height)], fill=(255, 255, 255, 110 if index % 5 == 0 else 40))
    for index in range(int(height / step) + 1):
        y = round(height - index * step)  # grid from the bottom edge
        draw.line([(0, y), (width, y)], fill=(255, 255, 255, 110 if index % 5 == 0 else 40))
    draw.rectangle([0, 0, width - 1, height - 1], outline=OUTLINE, width=3)
    label_font = font(11)
    for item in plate["items"]:
        (cx, cy), (w, h) = item["center"], item["size"]
        box = [cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2]
        if item["shape"] == "circle":
            draw.ellipse(box, outline=OUTLINE, width=2)
        else:
            draw.rectangle(box, outline=OUTLINE, width=2)
        draw.text((cx, box[3] + 4), item["label"], fill=TEXT, font=label_font, anchor="mt")
    title = (f"{plate['texture']}  {width}x{height}  {px_per_m / 1000:g} px = 1 mm"
             "  (guide layer, not in game)")
    draw.text((8, 6), title, fill=TEXT, font=font(16))
    return image


def mark_centers(plate, texture_dir, radius=2):
    """Paint a red dot at every control/gauge centre into the texture itself."""
    path = Path(texture_dir) / plate["texture"]
    image = Image.open(path).convert("RGB")
    scale_x, scale_y = image.width / plate["size"][0], image.height / plate["size"][1]
    draw = ImageDraw.Draw(image)
    for item in plate["items"]:
        cx, cy = item["center"][0] * scale_x, item["center"][1] * scale_y
        draw.ellipse([cx - radius, cy - radius, cx + radius, cy + radius], fill=(220, 0, 0))
    image.save(path)
    print(f"Marked {len(plate['items'])} centres in {path}")


def main():
    layout = json.loads((GUIDES / "layout.json").read_text(encoding="utf-8"))
    if len(sys.argv) == 3 and sys.argv[1] == "--mark-centers":
        for plate in layout["plates"]:
            mark_centers(plate, sys.argv[2])
        return
    for plate in layout["plates"]:
        path = GUIDES / (Path(plate["texture"]).stem + "_guide.png")
        draw_plate(plate, layout["px_per_m"]).save(path)
        print(f"Wrote {path}")


if __name__ == "__main__":
    main()
