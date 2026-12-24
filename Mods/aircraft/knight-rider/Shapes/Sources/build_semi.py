"""Build the two animated F.L.A.G. rig models in memory.

blender -b --python-exit-code 1 --python build_semi.py
Stage textures first, then build each scene, attach its controls and export.
Copy the EDMs and textures into the mod only after both exports succeed.
FLAG_PAINT_DDS=1 writes the paint textures as BC7 DDS instead of PNG: less video memory, more disk
(build_semi_textures.py).
"""
import shutil
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy

SOURCE = Path(__file__).resolve().parent
sys.path.insert(0, str(SOURCE))
import build_semi_geometry as geometry
import build_semi_ramp as ramp
import build_semi_export as exporter


def main():
    if not bpy.app.background:
        raise RuntimeError("Run in background Blender.")
    mod = SOURCE.parents[1]
    with TemporaryDirectory() as directory:
        stage = Path(directory)
        subprocess.run(["uv", "run", "--no-project", "--with", "pillow", "--with",
                        "numpy", "--with", "resvg-py", "python",
                        str(SOURCE / "build_semi_textures.py"), "--output", str(stage)],
                       check=True)
        exporter.TEXTURES = stage / "Shapes/Textures"
        for name in ("GMC General", "Dorsey Drop Van"):
            geometry.build(name, stage)
            if name == "Dorsey Drop Van":
                ramp.build_interior(geometry)
            rig = lambda group: ramp.controls(group, geometry.k, tractor=name == "GMC General")
            exporter.export_scene(exporter.ASSETS[name], stage, rig)
        for destination, files in ((mod / "Shapes", stage.glob("*.edm")),
                                   (mod / "Textures", exporter.TEXTURES.iterdir())):
            for path in files:
                # One file per texture name: drop the other format (FLAG_PAINT_DDS switches PNG and DDS).
                for old in destination.glob(path.stem + ".*"):
                    if old.suffix.lower() in (".png", ".dds") and old.name != path.name:
                        old.unlink()
                shutil.copyfile(path, destination / path.name)


if __name__ == "__main__":
    main()
