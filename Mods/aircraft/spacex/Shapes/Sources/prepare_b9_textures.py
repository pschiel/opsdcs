"""Bake the S25/B9 source's weathering image into EDM-compatible metal maps.

Run with the system Python/Pillow before build_booster_9.py in Blender.
"""
from pathlib import Path
from PIL import Image

TARGET = Path(__file__).resolve().parents[2] / "Textures"
SOURCE = TARGET
TARGET.mkdir(parents=True, exist_ok=True)

roughness = Image.open(SOURCE / "roughness1.png").convert("L")
# The original graph mixes this grayscale into stainless steel. Preserve its
# weathering without turning the booster into matte, mid-gray concrete.
base = roughness.point(lambda value: round(135 + value * 0.22))
Image.merge("RGB", (base, base, base)).save(TARGET / "B9_Steel_Base.png")
# RoughMet maps are baked per material recipe by edm_convert.rmo_path().

# Glyph decals for the EDM Decal layer: black glyph, alpha from darkness
# relative to the source image's flat grey background (~184).
for source, target in (("starshipxlogov2.png", "SpaceX_Logo_Decal.png"),
                       ("sn25logov2.png", "S25_Serial_Decal.png")):
    gray = Image.open(SOURCE / source).convert("L")
    background = gray.getextrema()[1]
    alpha = gray.point(lambda v: round(max(0, background - v) * 255 / background))
    black = Image.new("L", gray.size, 12)
    Image.merge("RGBA", (black, black, black, alpha)).save(TARGET / target)

# Keep the original source images here alongside the generated maps; this
# script never overwrites the source images or the copied source .blend.
print("Prepared B9 texture assets in", TARGET)
