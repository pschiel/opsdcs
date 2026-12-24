"""Inspect a four-stage RGBA damage-mask DDS after encoding; requires Pillow.

Usage: python audit_damage_mask.py path/to/mask.dds
Reports every mip level: the shader samples the mask at mip level
camera distance / 2000 m, so lower mips decide what distant viewers see.
This does not simulate GPU sampling or decode legacy 3D volume-mask DDS files.
"""

from __future__ import annotations

import json
import struct
import sys
from pathlib import Path

from PIL import Image


MIP_DISTANCE_M = 2000  # LOD_DIST_INV = 1/2000 in damage_constants.hlsl


def _channel_stats(image: Image.Image, cutoff: int) -> list[dict]:
    total = image.width * image.height
    stats = []
    for name in "RGBA":
        histogram = image.getchannel(name).histogram()
        stats.append({"stage": len(stats) + 1, "channel": name,
                      "minimum": next(value for value, count in enumerate(histogram) if count),
                      "maximum": next(value for value in range(255, -1, -1) if histogram[value]),
                      "nonzero_pixels": total - histogram[0],
                      "hole_candidate_pixels": sum(histogram[cutoff:]),
                      "white_pixels": histogram[255]})
    return stats


def decode_bc3_mips(path: str | Path) -> list[Image.Image]:
    """Decode every mip level of a 2D BC3 DDS into RGBA images."""
    data = Path(path).read_bytes()
    height, width = struct.unpack_from("<II", data, 12)
    count = max(1, struct.unpack_from("<I", data, 28)[0])
    offset = 148 if data[84:88] == b"DX10" else 128
    levels = []
    for _ in range(count):
        blocks_x, blocks_y = max(1, (width + 3) // 4), max(1, (height + 3) // 4)
        size = blocks_x * blocks_y * 16
        padded = Image.frombytes("RGBA", (blocks_x * 4, blocks_y * 4),
                                 data[offset:offset + size], "bcn", 3)
        levels.append(padded.crop((0, 0, width, height)))
        offset += size
        width, height = max(1, width // 2), max(1, height // 2)
    return levels


def audit_rgba_damage_mask(path: str | Path) -> dict:
    source = Path(path)
    with source.open("rb") as stream:
        header = stream.read(148)
    if len(header) < 128 or header[:4] != b"DDS ":
        raise ValueError(f"Not a DDS file: {source}")
    depth = struct.unpack_from("<I", header, 24)[0]
    if depth > 1 or struct.unpack_from("<I", header, 112)[0] & 0x200000:
        raise ValueError("Volume DDS: inspect its four slices separately, not as RGBA channels")
    fourcc = header[84:88]
    if fourcc == b"DX10":
        if len(header) < 148 or struct.unpack_from("<I", header, 128)[0] != 77:
            raise ValueError("RGBA damage-mask audit requires non-sRGB BC3 (DXGI 77)")
    elif fourcc != b"DXT5":
        raise ValueError(f"RGBA damage-mask audit requires BC3/DXT5, got {fourcc!r}")

    with Image.open(source) as decoded:
        image = decoded.convert("RGBA")
    # The installed EDM shader discards strictly above 0.85, not at 0.85.
    cutoff = int(0.85 * 255) + 1
    mips = []
    for level, mip in enumerate(decode_bc3_mips(source)):
        mips.append({"level": level, "dimensions": list(mip.size),
                     "approx_distance_m": level * MIP_DISTANCE_M,
                     "channels": [{key: stat[key] for key in ("channel", "maximum", "hole_candidate_pixels")}
                                  for stat in _channel_stats(mip, cutoff)]})
    return {"path": str(source.resolve()), "format": "BC3_RGBA", "dimensions": list(image.size),
            "hole_cutoff_byte": cutoff, "stages": _channel_stats(image, cutoff), "mips": mips,
            "note": "Decoded pixel counts; GPU filtering between texels and mip levels can change "
                    "sampled values. Mip level is chosen as camera distance / 2000 m."}


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python audit_damage_mask.py MASK.dds")
    print(json.dumps(audit_rgba_damage_mask(sys.argv[1]), indent=2))
