"""Run with system Python, Pillow, and DirectXTex texconv in PATH."""

import sys
import tempfile
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from audit_damage_mask import audit_rgba_damage_mask
from pack_damage_mask import pack_damage_mask

with tempfile.TemporaryDirectory(prefix="edm_mask_test_") as directory:
    root = Path(directory)
    stages = []
    for index, level in enumerate((100, 180, 230, 255)):
        path = root / f"stage{index + 1}.png"
        image = Image.new("L", (8, 8), 0)
        image.putpixel((2, 2), level)
        image.save(path)
        stages.append(path)
    output = root / "packed.dds"
    result = pack_damage_mask(stages, output)
    assert result["format"] == "BC3_RGBA" and result["dimensions"] == [8, 8], result
    assert [stage["channel"] for stage in result["stages"]] == list("RGBA")
    assert result["stages"][0]["hole_candidate_pixels"] == 0
    assert result["stages"][3]["hole_candidate_pixels"] > 0
    audit = audit_rgba_damage_mask(output)
    assert audit["stages"] == result["stages"]
    assert [mip["dimensions"] for mip in audit["mips"]] == [[8, 8], [4, 4], [2, 2], [1, 1]], audit["mips"]
    assert [c["hole_candidate_pixels"] for c in audit["mips"][0]["channels"]] == \
        [stage["hole_candidate_pixels"] for stage in audit["stages"]]
    assert audit["mips"][1]["approx_distance_m"] == 2000
    try:
        pack_damage_mask(stages, output)
        raise AssertionError("existing file was overwritten without approval")
    except FileExistsError:
        pass
    assert pack_damage_mask(stages, output, overwrite=True)["stages"] == result["stages"]
    bad = root / "coloured.png"
    Image.new("RGB", (8, 8), (255, 0, 0)).save(bad)
    try:
        pack_damage_mask([bad] + stages[1:], root / "bad.dds")
        raise AssertionError("colour image was accepted as a mask stage")
    except ValueError:
        pass
    assert not (root / "bad.dds").exists()

print("DAMAGE_MASK_PACK_OK")
