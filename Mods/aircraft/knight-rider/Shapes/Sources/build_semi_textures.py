"""Rebuild FLAG paintwork, shield, front plate and headlight textures.

uv run --no-project --with pillow --with numpy --with resvg-py python build_semi_textures.py --output DIR
Reads semi_artwork and the shipped tire and ramp DDS maps; writes the paint and rivet maps as PNG.
The paint PNGs (coachwork, Dorsey front) are a few hundred KB on disk but take 4 bytes per pixel in video memory,
about 235 MB together. FLAG_PAINT_DDS=1 writes them as BC7 DDS instead: 59 MB on disk and in video memory, same look;
this needs DirectXTex texconv on PATH.
DIR holds intermediate Livery previews and finished Shapes/Textures. Blender generates
the 4x4 RoughMet maps from material parameters during EDM export.
"""
import argparse
import os
import shutil
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
import resvg_py


ARTWORK = Path(__file__).with_name("semi_artwork")


def paint_texture(png, target):
    """Write the paint as a PNG that looks like the BC7_UNORM_SRGB DDS in DCS: DCS decodes that DDS from sRGB twice,
    so the PNG carries the first decoding (values linearized once), and DCS adds the second. With FLAG_PAINT_DDS=1
    write that DDS itself."""
    if os.environ.get("FLAG_PAINT_DDS") == "1":
        subprocess.run(["texconv", "-nologo", "-y", "-f", "BC7_UNORM_SRGB", "-srgb", "-m", "0",
                        "-o", str(target.parent), str(png)], check=True)
        return
    with Image.open(png) as image:
        value = np.asarray(image.convert("RGB"), dtype=np.float64) / 255
    linear = np.where(value <= 0.04045, value / 12.92, ((value + 0.055) / 1.055) ** 2.4)
    Image.fromarray(np.uint8(np.rint(linear * 255))).save(target, optimize=True)


def paint_shield(png):
    source = ARTWORK / "logo__knight-shield__gold-black__transparent.png"
    with Image.open(source) as image:
        image = image.convert("RGBA")
        image = image.crop(image.getbbox())
    red = np.asarray(image.getchannel("R"), dtype=np.float32)
    mask = np.minimum(np.asarray(image.getchannel("A")), np.clip(red * 255 / 193, 0, 255))
    # Same elevation coordinates as the crest UVs in trailer_body().
    with Image.open(png) as sheet:
        paint = sheet.convert("RGB")
    left, right = (round((p - 89) * paint.width / 1324) for p in (395.5, 512.5))
    top, bottom = (round((h - 86) * paint.height / 356) for h in (203, 343))
    stencil = Image.fromarray(mask.astype("uint8")).resize(
        (right - left, bottom - top), Image.Resampling.LANCZOS)
    paint.paste("#d7b480", (left, top, right, bottom), stencil)
    paint.save(png)


def headlight(textures):
    y, x = np.mgrid[-1:1:512j, -1:1:512j]
    r = np.hypot(x, y)
    value = (.53 - .22*y - .12*r + .11*np.cos(40*x + 1.6*y*y)*(.5 + .5*r)
             + .045*np.cos(50*y)*(abs(x) > .54) + .055*np.cos(31*r)*(r > .77)
             + .12*np.exp(-((x+.32)**2 + (y+.36)**2)/.08))
    pixels = np.uint8(255 * np.clip(value[:, :, None] * [.90, .96, 1.0], 0, 1))
    Image.fromarray(pixels).save(textures / "flag_sealed_beam.png")
    ruby = np.uint8(255 * np.clip(value[:, :, None] * [1.0, .19, .12] + [.22, .015, .01], 0, 1))
    Image.fromarray(ruby).save(textures / "flag_stop_lens.png")
    orange = np.uint8(255 * np.clip(value[:, :, None] * [1.0, .60, .08] + [.22, .09, .005], 0, 1))
    Image.fromarray(orange).save(textures / "flag_amber_lens.png")


def panel_rivets(previews, textures):
    # Counting from the nose, the fifth paired seam is the vertical sill step.
    step = 155 + 14 * 66
    side = [(p, h) for seam in range(155, 1390, 66)
            for h in range(106, 418 if seam < step else 354, 9) for p in (seam, seam + 7)]
    side.extend((p, h) for p in (step, step + 7) for h in range(354, 419, 4))
    side.extend((p, 354) for p in range(step + 11, 1412, 4))
    side.extend((p, 418) for p in range(155, step, 4))
    side.append((step + 3.5, 418))
    side.extend((98, h) for h in range(408, 429, 4))
    rivet_map(previews, textures, "flag_van_rivets", (8192, 2048), (89, 86, 1324, 356), side)
    columns = (-111, -68, -29, 29, 68, 111)
    front = [(p, h) for p in columns for h in range(112, 346, 9)]
    front.extend((p, 103) for p in range(-111, 112, 4))
    # Join the columns at their last head, clear of the folded bumper.
    for left, right in zip(columns, columns[1:]):
        front.extend((p, 346) for p in np.linspace(left, right, round((right-left)/4), endpoint=False))
    front.append((columns[-1], 346))
    rivet_map(previews, textures, "flag_dorsey_front_rivets", (2048, 2048), (-115, 88, 230, 271), front)
    # Sleeper box sides, in the cab paint's UVs (bounds 1470..1910 x 180..405 of flag_cab_coachwork).
    rivet_map(previews, textures, "flag_cab_rivets", (4096, 2048), (1470, 180, 440, 225), sleeper_rivets())


# Sleeper cabinet and locker boxes (p0, p1, h0, h1) as in build_semi_geometry.py: their painted faces share the cab
# paint's UVs, so rivet heads behind them are left out.
SLEEPER_DOORS = ((1483, 1550, 226, 311), (1483, 1550, 313, 386))


def sleeper_rivets():
    """Rivet heads of the sleeper sides as (p, h, radius, narrowing): columns beside the doors and on the panel
    seams, below the roof of tractor_fittings() (lowered from the first sleeper's roof), and rows at a fixed distance
    below the roof and above the floor. Behind p 1583 the side slopes inward (28 over 37 units), so its UVs compress
    the heads along p; the narrowing keeps them round on the panel."""
    def roof(p):
        return 183 + 49 * max(0, p - 1583) / 37

    def old_roof(p):
        return 192 + 47 * max(0, p - 1587) / 33 + 3 * max(0, 1555 - p) / 78

    def lowered(p, h):
        return 394 - (394 - h) * (394 - roof(p)) / (394 - old_roof(p))

    slope = np.hypot(1, 28 / 37)
    below_roof = lowered(1483, 198) - roof(1483)  # 3.4 units: the rows run straight along the roof and the floor
    floor_row = lowered(1483, 389)
    heads = [(p, lowered(p, h), 0.8) for p in (1481, 1555, 1587, 1615)
             for h in range(204 if p <= 1587 else 242, 392, 9)]
    heads += [(p, h, 0.7) for p in range(1483, 1617, 8) for h in (floor_row, roof(p) + below_roof)]
    return [(p, h, radius, slope if p > 1583 else 1) for p, h, radius in heads
            if not any(p0 - radius < p < p1 + radius and h0 - radius < h < h1 + radius
                       for p0, p1, h0, h1 in SLEEPER_DOORS)]


def rivet_map(previews, textures, name, resolution, bounds, centers):
    """centers: (p, h) with the default 0.75 unit radius, or (p, h, radius, narrowing along p)."""
    width, height = resolution
    left, top, span, rise = bounds
    normal = np.empty((height, width, 3), dtype=np.uint8)
    normal[:] = (128, 128, 255)
    # 0.75 elevation units = 6.9 mm radius. Sample the rounded head and
    # its shoulder at 4x resolution before reducing to the paint atlas.
    largest = max(center[2] if len(center) > 2 else 0.75 for center in centers)
    pad = int(np.ceil(largest * max(width / span, height / rise)))
    size = 2 * pad + 1
    samples = (np.arange(size * 4) + 0.5) / 4 - pad
    for center in centers:
        p, h = center[:2]
        head, narrowing = center[2:] if len(center) > 2 else (0.75, 1)
        rx, ry = head * width / span / narrowing, head * height / rise
        cx, cy = (p - left) * width / span, (h - top) * height / rise
        dx, dy = np.meshgrid((samples + int(cx) - cx) / rx, (samples + int(cy) - cy) / ry)
        radius = np.hypot(dx, dy)
        # Spherical cap through the crown; blend the outer shoulder back to the sheet.
        shoulder = np.clip((1 - radius) / 0.15, 0, 1)
        tilt = 0.85 * shoulder**2 * (3 - 2 * shoulder)
        nx, ny = dx * tilt, dy * tilt  # DirectX: positive green points down.
        vectors = np.stack((nx, ny, np.sqrt(1 - nx*nx - ny*ny)), axis=-1)
        pixel = vectors.reshape(size, 4, size, 4, 3).mean(axis=(1, 3))
        pixel /= np.linalg.norm(pixel, axis=-1, keepdims=True)
        x, y = int(cx) - pad, int(cy) - pad
        normal[y:y+size, x:x+size] = np.rint((pixel + 1) * 127.5).astype(np.uint8)
    png = previews / (name + ".png")
    Image.fromarray(normal).save(png)
    # Block compression shifts flat normals next to these few-texel heads, making square highlights on the
    # glossy paint. A PNG keeps the exact normals; the flat sheet around the heads makes it a few hundred KB.
    Image.fromarray(normal).save(textures / (name + ".png"), optimize=True)


def front_paint(previews, textures):
    with Image.open(ARTWORK / "dorsey.png") as original:
        red = np.asarray(original.convert("RGB"), dtype=float)[:, :, 0]
    # Extract the supplied red ink, including antialiased edges and letter cutouts.
    ink = Image.new("RGBA", (red.shape[1], red.shape[0]), (187, 13, 36, 255))
    ink.putalpha(Image.fromarray(np.uint8(np.clip((red - 6) / 181, 0, 1) * 255)))
    ink.save(previews / "dorsey-transparent.png")
    sheet = Image.new("RGB", (2048, 2048), "#1f2328")
    # Front elevation is 230 by 271 units; preserve the oval's physical aspect ratio.
    badge = ink.resize((265, round(265 * ink.height / ink.width * 230 / 271)), Image.Resampling.LANCZOS)
    # Top rivet row is at elevation 103; start the badge at 106, just below it.
    badge_top = round((106 - 88) * sheet.height / 271)
    sheet.paste(badge, ((sheet.width - badge.width) // 2, badge_top), badge)
    png = previews / "flag_dorsey_front.png"
    sheet.save(png)
    paint_texture(png, textures / "flag_dorsey_front.png")


def plate(textures):
    image = Image.new("RGB", (512, 270), "#18354b")
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((7, 7, 504, 262), 12, outline="#c6ad62", width=3)
    for text, y, size in [("CALIFORNIA", 46, 33), ("2J01192", 142, 88)]:
        font = ImageFont.truetype(str(Path(os.environ["WINDIR"]) / "Fonts/arialbd.ttf"), size)
        draw.text((256, y), text, font=font, anchor="mm", fill="#dbbd67", stroke_width=1)
    for x in (74, 438):
        for y in (18, 252):
            draw.ellipse((x-6, y-4, x+6, y+4), fill="#172027")
    image.save(textures / "flag_front_tag.png")


def build(output):
    textures = output / "Shapes/Textures"
    previews = output / "Livery"
    for directory in (textures, previews):
        directory.mkdir(parents=True, exist_ok=True)
    # Converted tire and ramp-plate maps are kept in Textures/: the tire from the fab.com "Used tire / tyre" model
    # (D:/Blender/Objects/used-tire-tyre), the plate from Megascans metal_tread_plate_ukukfgmew (D:/Textures/Megascans).
    # Links: ../../ATTRIBUTION.md.
    for name in ("flag_road_tire.dds", "flag_road_tire_normal.dds", "flag_road_tire_rm.dds",
                 "flag_ramp_plate.dds", "flag_ramp_plate_normal.dds", "flag_ramp_plate_rm.dds"):
        source = Path(__file__).resolve().parents[2] / "Textures" / name
        if source != (textures / name).resolve():
            shutil.copyfile(source, textures / name)
    headlight(textures)
    for name in ("flag_cabin_panel.png", "flag_gmc_letters.png", "flag_general_crest.png"):
        shutil.copyfile(ARTWORK / name, textures / name)
    # Mean RGB of the clear carpet ahead of the stool in r043 (128 px square at 885,858).
    # Wrap the short pile filter at the tile boundaries instead of mirroring patches.
    color = np.array([126.7991943359375, 31.51507568359375, 20.86029052734375])
    grain = np.random.default_rng(43).standard_normal((128, 128))
    pile = (2*grain + np.roll(grain, 1, axis=0) + np.roll(grain, 1, axis=1)) / np.sqrt(6)
    carpet = color * (1 + .022 * pile[:, :, None])
    Image.fromarray(np.uint8(np.clip(np.rint(carpet), 0, 255))).save(textures / "flag_cabin_carpet.png")
    panel_rivets(previews, textures)
    front_paint(previews, textures)
    plate(textures)
    for part in ("cab", "hood", "van"):
        stem = f"flag_{part}_coachwork"
        svg = ARTWORK / (stem + ".svg")
        png = previews / (stem + ".png")
        png.write_bytes(resvg_py.svg_to_bytes(svg_path=str(svg)))
        if part == "van":
            paint_shield(png)
        paint_texture(png, textures / (stem + ".png"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    build(parser.parse_args().output)
