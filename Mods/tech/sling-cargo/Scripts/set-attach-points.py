"""Insert a default sling AttachPoint into cargo descriptors that lack one.

Default: model box x/z centre, TOP_OFFSET below the box top (DCS model axes,
x forward, y up, z lateral). Descriptors that already set AttachPoint keep
their value unless --force is given.

Without AttachPoint, DCS puts the hook 2 m above the model's bounding box. An
AttachPoint connector in the model (M1 37mm, QF 3.7) overrides the descriptor
value.

Usage: python set-attach-points.py [--force] [typeName ...]
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

MOD_ROOT = Path(__file__).resolve().parents[1]
BOUNDS = MOD_ROOT / "Shapes" / "Sources" / "cargo_collision_bounds.json"
DATABASE = MOD_ROOT / "Database"
TOP_OFFSET = 0.15
SKIPPED = {"oc_arleigh_burke_iia"}
ATTACH_LINE = re.compile(r"^\s*AttachPoint\s*=.*\n", re.MULTILINE)
CLOSE = re.compile(r"^\}\)\s*$", re.MULTILINE)


def default_point(box):
    lo, hi = box["min"], box["max"]
    return ((lo["x"] + hi["x"]) / 2, hi["y"] - TOP_OFFSET, (lo["z"] + hi["z"]) / 2)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("types", nargs="*")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()

    cargos = {c["typeName"]: c for c in json.loads(BOUNDS.read_text(encoding="utf-8"))["results"]}
    selected = set(args.types)
    files = {path.stem: path for path in DATABASE.glob("*/*.lua")}
    for name, cargo in sorted(cargos.items()):
        if name in SKIPPED or not cargo.get("boundsValid") or (selected and name not in selected):
            continue
        path = files.get(name)
        if not path:
            print(f"no descriptor: {name}")
            continue
        text = path.read_text(encoding="utf-8")
        if ATTACH_LINE.search(text):
            if not args.force:
                continue
            text = ATTACH_LINE.sub("", text)
        x, y, z = default_point(cargo["box"])
        line = f"    AttachPoint = {{{x:.2f}, {y:.2f}, {z:.2f}}}, -- model-local x, y (up), z\n"
        match = CLOSE.search(text)
        if not match:
            raise ValueError(f"no closing '}})' in {path}")
        text = text[: match.start()] + line + text[match.start():]
        path.write_text(text, encoding="utf-8", newline="\n")
        print(f"{name}: {x:.2f}, {y:.2f}, {z:.2f}")


if __name__ == "__main__":
    main()
