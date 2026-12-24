"""Build the 512x512 RGBA source recognized by EFM/src/cockpit/texture_replace.cpp.

Its four corner pixels are the signature; do not filter, resize, or recompress
the image with a palette. The visible fallback identifies an inactive hook.
Usage: uv run --no-project --with pillow python build_tv_draw_signature.py
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


SIZE = 512
CORNER_COLORS = (
    (17, 34, 51, 255),
    (68, 85, 102, 255),
    (119, 136, 153, 255),
    (170, 187, 204, 255),
)


def label(image, text, x, y, scale=3):
    font = ImageFont.load_default()
    bounds = font.getbbox(text)
    small = Image.new("RGBA", (bounds[2] + 4, bounds[3] + 4))
    ImageDraw.Draw(small).text((2, 2), text, font=font, fill=(255, 220, 75, 255))
    image.alpha_composite(small.resize((small.width * scale, small.height * scale), Image.Resampling.NEAREST), (x, y))


def main():
    image = Image.new("RGBA", (SIZE, SIZE), (8, 16, 32, 255))
    draw = ImageDraw.Draw(image)
    for y in range(0, SIZE, 32):
        for x in range(0, SIZE, 32):
            if (x // 32 + y // 32) % 2 == 0:
                draw.rectangle((x, y, x + 31, y + 31), fill=(20, 40, 90, 255))
    draw.line((SIZE // 2, 0, SIZE // 2, SIZE), fill=(0, 230, 210, 255), width=3)
    draw.line((0, SIZE // 2, SIZE, SIZE // 2), fill=(0, 230, 210, 255), width=3)
    draw.rectangle((5, 5, SIZE - 6, SIZE - 6), outline=(255, 220, 75, 255), width=5)
    label(image, "TV CH 7", 145, 140, 4)
    label(image, "SOURCE TEXTURE", 94, 325, 3)
    for x, y, color in (
        (0, 0, CORNER_COLORS[0]),
        (SIZE - 1, 0, CORNER_COLORS[1]),
        (0, SIZE - 1, CORNER_COLORS[2]),
        (SIZE - 1, SIZE - 1, CORNER_COLORS[3]),
    ):
        image.putpixel((x, y), color)
    destination = Path(__file__).with_name("tv_draw_signature.png")
    image.save(destination)
    print(destination)


if __name__ == "__main__":
    main()
