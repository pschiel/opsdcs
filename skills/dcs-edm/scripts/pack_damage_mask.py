"""Pack four supplied greyscale PNG stages into a BC3 RGBA damage mask.

Requires Pillow and DirectXTex texconv. Never changes the source images.
Usage: python pack_damage_mask.py R.png G.png B.png A.png OUTPUT.dds
       python pack_damage_mask.py R.png G.png B.png A.png OUTPUT.dds --overwrite
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageChops

from audit_damage_mask import audit_rgba_damage_mask


def pack_damage_mask(
    stages: list[str | Path] | tuple[str | Path, ...],
    output: str | Path,
    *,
    overwrite: bool = False,
    texconv: str = "texconv",
) -> dict:
    """Pack caller-authored stages; refuse ambiguous colour inputs or overwrites."""
    if len(stages) != 4:
        raise ValueError("Supply exactly four stage images in R, G, B, A order")
    target = Path(output)
    if target.suffix.lower() != ".dds" or not target.parent.is_dir():
        raise ValueError("Output must be a .dds in an existing directory")
    if target.exists() and not overwrite:
        raise FileExistsError(target)
    images = []
    for stage in stages:
        source = Path(stage)
        if source.suffix.lower() != ".png":
            raise ValueError(f"Use a greyscale PNG stage: {source}")
        with Image.open(source) as loaded:
            if loaded.mode == "L":
                images.append(loaded.copy())
            elif loaded.mode == "RGB":
                r, g, b = loaded.split()
                if ImageChops.difference(r, g).getbbox() or ImageChops.difference(r, b).getbbox():
                    raise ValueError(f"Stage is coloured, not greyscale: {source}")
                images.append(r)
            else:
                raise ValueError(f"Stage must have L or greyscale RGB pixels: {source} ({loaded.mode})")
    if len({image.size for image in images}) != 1:
        raise ValueError("All stage images must have identical dimensions")

    approved_temp = Path(tempfile.gettempdir()) / "opencode"
    with tempfile.TemporaryDirectory(prefix="edm_damage_mask_",
                                     dir=approved_temp if approved_temp.is_dir() else None) as temporary:
        staging = Path(temporary)
        png = staging / (target.stem + ".png")
        Image.merge("RGBA", images).save(png)
        subprocess.run([texconv, "-nologo", "-f", "BC3_UNORM", "-m", "0",
                        "-o", str(staging), str(png)], check=True)
        encoded = staging / (target.stem + ".dds")
        if not encoded.is_file():
            raise RuntimeError(f"texconv did not create {encoded}")
        # Decode and verify the staged file before touching an existing target.
        report = audit_rgba_damage_mask(encoded)
        with tempfile.NamedTemporaryFile(dir=target.parent, prefix=f".{target.stem}_",
                                         suffix=".dds", delete=False) as staged:
            with encoded.open("rb") as source:
                shutil.copyfileobj(source, staged)
        try:
            if target.exists() and not overwrite:
                raise FileExistsError(target)
            os.replace(staged.name, target)
        finally:
            Path(staged.name).unlink(missing_ok=True)
    report["path"] = str(target.resolve())
    report["source_stages"] = [str(Path(source).resolve()) for source in stages]
    return report


if __name__ == "__main__":
    if len(sys.argv) not in (6, 7) or (len(sys.argv) == 7 and sys.argv[6] != "--overwrite"):
        raise SystemExit("Usage: python pack_damage_mask.py R.png G.png B.png A.png OUTPUT.dds [--overwrite]")
    result = pack_damage_mask(sys.argv[1:5], sys.argv[5], overwrite=len(sys.argv) == 7)
    print(f"Wrote {result['path']}: {result['dimensions'][0]}x{result['dimensions'][1]} BC3, "
          f"hole candidates {[stage['hole_candidate_pixels'] for stage in result['stages']]}")
