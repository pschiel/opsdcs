"""Build crt_vignette.png: black with alpha rising toward the edges and corners.

Drawn over a whole indicator page to darken a CRT picture toward the tube rim.
Usage: python build_crt_vignette.py   (requires Pillow)
"""

from pathlib import Path

from PIL import Image

SIZE = 256
INNER = 0.75      # normalized radius where darkening starts
MAX_ALPHA = 0.25  # alpha in the corners


def main():
    image = Image.new("RGBA", (SIZE, SIZE))
    pixels = image.load()
    for y in range(SIZE):
        for x in range(SIZE):
            u = (x + 0.5) / SIZE * 2 - 1
            v = (y + 0.5) / SIZE * 2 - 1
            # Superellipse distance keeps the bright area screen-shaped.
            r = (abs(u) ** 4 + abs(v) ** 4) ** 0.25
            t = min(max((r - INNER) / (1.0 - INNER), 0.0), 1.0)
            t = t * t * (3 - 2 * t)
            pixels[x, y] = (0, 0, 0, round(255 * MAX_ALPHA * t))
    out = Path(__file__).resolve().parent / "crt_vignette.png"
    image.save(out)
    print(out)


if __name__ == "__main__":
    main()
