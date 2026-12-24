"""Build the 512x512 RGBA placeholders that EFM/src/cockpit/radar_texture.cpp replaces with native radar pictures.

The four corner pixels are the signature; the blue of the bottom right one is 34 + slot (radar_texture::SLOTS).
Do not filter, resize, or recompress the images with a palette. The visible fallback (dark grid and the page name)
shows that the replacement is not active.
Usage: uv run --no-project --with pillow python build_radar_signatures.py
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


SIZE = 512
# Same values as radar_texture.cpp: top left, top right, bottom left; bottom right (230, 11, 34 + slot).
TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT = (23, 46, 69, 255), (92, 115, 138, 255), (161, 184, 207, 255)
# Slot, file, fallback label (radar_texture::GROUND_MAP, AIR_AZ_EL, AIR_SA, AIR_SIDE)
PLACEHOLDERS = (
    (0, "cockpit_debug-mod_ground-radar-signature.png", "NO RADAR TEXTURE"),
    (1, "cockpit_debug-mod_air-radar-azel-signature.png", "NO AZ/EL TEXTURE"),
    (2, "cockpit_debug-mod_air-radar-sa-signature.png", "NO SA TEXTURE"),
    (3, "cockpit_debug-mod_air-radar-side-signature.png", "NO SIDE TEXTURE"),
)


def build(slot, name, label):
    image = Image.new("RGBA", (SIZE, SIZE), (0, 12, 0, 255))
    draw = ImageDraw.Draw(image)
    for i in range(0, SIZE, 64):
        draw.line((i, 0, i, SIZE), fill=(0, 60, 0, 255))
        draw.line((0, i, SIZE, i), fill=(0, 60, 0, 255))
    font = ImageFont.load_default()
    small = Image.new("RGBA", (120, 14))
    ImageDraw.Draw(small).text((2, 1), label, font=font, fill=(0, 255, 0, 255))
    image.alpha_composite(small.resize((480, 56), Image.Resampling.NEAREST), (16, 228))
    corners = ((0, 0, TOP_LEFT), (SIZE - 1, 0, TOP_RIGHT), (0, SIZE - 1, BOTTOM_LEFT), (SIZE - 1, SIZE - 1, (230, 11, 34 + slot, 255)))
    for x, y, color in corners:
        image.putpixel((x, y), color)
    destination = Path(__file__).with_name(name)
    image.save(destination)
    print(destination)


def main():
    for placeholder in PLACEHOLDERS:
        build(*placeholder)


if __name__ == "__main__":
    main()
