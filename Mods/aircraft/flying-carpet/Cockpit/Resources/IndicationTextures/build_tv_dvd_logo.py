"""Build tv_dvd_logo.png: the DVD-Video logo as a white mask for TV channel 7.

Source: Wikimedia Commons "DVD-Video Logo.svg" (public-domain text logo; DVD is
a trademark of DVD Format/Logo Licensing Corporation), downloaded as
Wikimedia's 960 px PNG rendering. The page (Cockpit/Scripts/Displays/TV/indicator/Pages/dvd.lua)
tints the white logo through its material color; Displays/TV/device/TV.lua bounces it.
Usage: python build_tv_dvd_logo.py   (requires Pillow and network access)
"""

import io
import urllib.request
from pathlib import Path

from PIL import Image

SOURCE = ("https://upload.wikimedia.org/wikipedia/commons/thumb/e/e7/"
          "DVD-Video_Logo.svg/960px-DVD-Video_Logo.svg.png")
WIDTH, HEIGHT = 320, 192  # SVG viewBox is 500 x 300


def main():
    request = urllib.request.Request(SOURCE, headers={"User-Agent": "opsdcs-texture-build/1.0"})
    with urllib.request.urlopen(request, timeout=30) as response:
        source = Image.open(io.BytesIO(response.read()))
    alpha = source.convert("RGBA").getchannel("A")
    alpha = alpha.resize((WIDTH, HEIGHT), Image.LANCZOS)
    logo = Image.new("RGBA", (WIDTH, HEIGHT), (255, 255, 255, 0))
    logo.putalpha(alpha)
    out = Path(__file__).resolve().parent / "tv_dvd_logo.png"
    logo.save(out)
    print(out)


if __name__ == "__main__":
    main()
