"""Layout of the keypad on the Coding Spacemap (center console), its labels, and the letters beside the gear selector.

The download has the codes A 2 3 4 to H 2 3 4. The mod has a general input pad instead (Systems/Center_Console.lua):
the numbers with # and . (green), OK and CL beside them (red) with + and - (blue), the cursor with N E S W in its
corners (blue), X Y Z beside it (green), and A B C D (red). The labels stay white, and the bar above every key has the
color of its group. Rows from the back to the front (row A of the download first), keys from left to right.

The build scripts import KEYPAD. Run alone, it draws the labels into LABELS (white on black, only the keys of the
console image), which build_kitt_textures.py paints onto the keys, and the gear letters into GEAR_IMAGE:
    uv run --no-project --with pillow python build_kitt_keypad.py
Font: Microgramma Bold Extended of the KR Creators Tool Kit, the closest to the square labels of the download.
"""

import os
from pathlib import Path

GREEN, RED, BLUE = "green", "red", "blue"
# name (key in arguments.CENTER_CONSOLE.KEYS and KEY_LIGHTS, device_commands.CENTER_CONSOLE.KEYS), label, tooltip, bar
_DIGITS = {str(number): (str(number), str(number), GREEN) for number in range(10)}
_LETTERS = {**{letter: (letter, letter, BLUE) for letter in "NESW"}, **{letter: (letter, letter, GREEN) for letter in "XYZ"},
            **{letter: (letter, letter, RED) for letter in "ABCD"}}
_KEYS = {**_DIGITS, **_LETTERS,
         "HASH": ("#", "#", GREEN), "DOT": (".", ".", GREEN),
         "MINUS": ("-", "-", BLUE), "PLUS": ("+", "+", BLUE),
         "UP": ("UP", "Up", BLUE), "DOWN": ("DOWN", "Down", BLUE), "LEFT": ("LEFT", "Left", BLUE),
         "RIGHT": ("RIGHT", "Right", BLUE), "CENTER": ("RING", "Center", BLUE),
         "CLEAR": ("CL", "CL (clear)", RED), "OK": ("OK", "OK (enter)", RED)}
ROWS = (("1", "2", "3", "OK"), ("4", "5", "6", "PLUS"), ("7", "8", "9", "MINUS"), ("HASH", "0", "DOT", "CLEAR"),
        ("N", "UP", "E", "X"), ("LEFT", "CENTER", "RIGHT", "Y"), ("S", "DOWN", "W", "Z"),
        ("A", "B", "C", "D"))
KEYPAD = {name: _KEYS[name] for row in ROWS for name in row}

# Keys in the console image (2048 px): inside of the frame of the first key, and the distances of the columns and rows.
KEY_INSIDE, KEY_STEP = (141, 181, 167, 197), (42, 38)
LABEL_HEIGHT, LABEL_WIDTH = 10, 22  # pixels, as the letters of the download; a wider label becomes narrower
LABELS = Path(__file__).resolve().parents[2] / "Cockpit/Resources/Fonts/keypad_labels.png"
FONT = (Path(os.environ.get("KITT_WORK", "D:/Blender/Vehicles/KITT"))
        / "Fonts/Dashboard/Microgramma.TTF")
OVERSAMPLE = 8
# Letters beside the gear selector, from the front: one square cell each in GEAR_IMAGE. build_kitt_controls.py places
# them; their height is GEAR_LETTER_HEIGHT of a cell.
GEAR_LETTERS, GEAR_CELL, GEAR_LETTER_HEIGHT = "RND21", 128, 0.65
GEAR_IMAGE = LABELS.parent / "gear_letters.png"


def key_box(index):
    """Inside of the frame of a key in the console image: left, top, right, bottom."""
    left, top, right, bottom = KEY_INSIDE
    dx, dy = index % 4 * KEY_STEP[0], index // 4 * KEY_STEP[1]
    return left + dx, top + dy, right + dx, bottom + dy


def draw_label(label):
    from PIL import Image, ImageDraw, ImageFont

    size = OVERSAMPLE
    left, top, right, bottom = KEY_INSIDE
    image = Image.new("L", ((right - left) * size, (bottom - top) * size), 0)
    draw = ImageDraw.Draw(image)
    cx, cy, half = image.width / 2, image.height / 2, LABEL_HEIGHT * size / 2
    if label in ("UP", "DOWN", "LEFT", "RIGHT"):
        s = half
        draw.polygon({"UP": [(cx, cy - s), (cx + s, cy + s), (cx - s, cy + s)],
                      "DOWN": [(cx, cy + s), (cx + s, cy - s), (cx - s, cy - s)],
                      "LEFT": [(cx - s, cy), (cx + s, cy - s), (cx + s, cy + s)],
                      "RIGHT": [(cx + s, cy), (cx - s, cy - s), (cx - s, cy + s)]}[label], fill=255)
    elif label == "RING":
        r = half * 0.8
        draw.ellipse((cx - r, cy - r, cx + r, cy + r), outline=255, width=round(2 * size))
    else:
        # Letters as high as the download's, on the same baseline, so that "." and "-" stay at their height.
        font = ImageFont.truetype(str(FONT), 100)
        cap = font.getbbox("H", anchor="ls")
        font = ImageFont.truetype(str(FONT), round(100 * 2 * half / (cap[3] - cap[1])))
        x0, _, x1, _ = font.getbbox(label, anchor="ls")
        squeeze = min(1.0, LABEL_WIDTH * size / (x1 - x0))
        text = Image.new("L", (round((x1 - x0) + 4 * size), image.height), 0)
        ImageDraw.Draw(text).text((2 * size - x0, cy + half), label, font=font, fill=255, anchor="ls")
        if squeeze < 1:
            text = text.resize((round(text.width * squeeze), text.height), Image.LANCZOS)
        image.paste(text, (round(cx - text.width / 2), 0))
    return image.resize((right - left, bottom - top), Image.BOX)


def draw_gear_letters():
    """White letters on transparent, one square cell each, for the letters beside the gear selector."""
    from PIL import Image, ImageDraw, ImageFont

    size = GEAR_CELL * OVERSAMPLE
    height = GEAR_LETTER_HEIGHT * size
    font = ImageFont.truetype(str(FONT), 100)
    cap = font.getbbox("H", anchor="ls")
    font = ImageFont.truetype(str(FONT), round(100 * height / (cap[3] - cap[1])))
    mask = Image.new("L", (size * len(GEAR_LETTERS), size), 0)
    draw = ImageDraw.Draw(mask)
    for index, letter in enumerate(GEAR_LETTERS):
        draw.text((index * size + size / 2, (size + height) / 2), letter, font=font, fill=255, anchor="ms")
    mask = mask.resize((GEAR_CELL * len(GEAR_LETTERS), GEAR_CELL), Image.BOX)
    image = Image.new("RGBA", mask.size, (255, 255, 255, 0))
    image.putalpha(mask)
    image.save(GEAR_IMAGE)
    print(f"Wrote {GEAR_IMAGE}")


def main():
    from PIL import Image

    draw_gear_letters()
    left, top, _, _ = key_box(0)
    _, _, right, bottom = key_box(len(KEYPAD) - 1)
    sheet = Image.new("L", (right - left, bottom - top), 0)
    for index, (label, _, _) in enumerate(KEYPAD.values()):
        x, y, _, _ = key_box(index)
        sheet.paste(draw_label(label), (x - left, y - top))
    sheet.save(LABELS)
    print(f"Wrote {LABELS} ({sheet.width} x {sheet.height}, from pixel {left}, {top} of the console image)")


if __name__ == "__main__":
    main()
