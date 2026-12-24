"""Generate per-cargo aerodynamic CSVs from live cargo bounds.

The coefficient tables come from the template (stock fuel-tank data). The
physical tail sections are derived from each cargo's model box (DCS axes:
x forward, y up, z lateral):

- AERODYNAMIC AREAS      W*H; L*W; L*H
- REFERENCE LENGTHS      max(W, H); L; L
- MOMENTS OF INERTIA     mass-normalised box: (W²+H²)/12, (L²+W²)/12, (L²+H²)/12
- GEOMETRIC CENTER       box centre
- CENTER OF MASS         box x/z centre, CG_HEIGHT_FRACTION of the box height

Stock cargo CSVs follow the same size²/12 inertia scale (pipes 15 m -> 18.75).

Usage: python build-cargo-csv.py [--deploy] [typeName ...]
--deploy also copies the files to $DCS_GAME_ROOT/Data (full DCS restart needed).
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil

MOD_ROOT = Path(__file__).resolve().parents[1]
BOUNDS = MOD_ROOT / "Shapes" / "Sources" / "cargo_collision_bounds.json"
TEMPLATE = MOD_ROOT / "Data" / "cargo_test.csv"
DATA = MOD_ROOT / "Data"
CG_HEIGHT_FRACTION = 0.4
SKIPPED = {"oc_arleigh_burke_iia"}
TAIL_START = "AERODYNAMIC AREAS"


def fmt(*values):
    return ";".join(f"{value:.4g}" for value in values)


def tail(box):
    lo, hi = box["min"], box["max"]
    length = hi["x"] - lo["x"]
    height = hi["y"] - lo["y"]
    width = hi["z"] - lo["z"]
    cx = (lo["x"] + hi["x"]) / 2
    cy = (lo["y"] + hi["y"]) / 2
    cz = (lo["z"] + hi["z"]) / 2
    return [
        "AERODYNAMIC AREAS",
        fmt(width * height, length * width, length * height),
        "REFERENCE LENGTHS",
        fmt(max(width, height), length, length),
        "MOMENTS OF INERTIA",
        fmt((width**2 + height**2) / 12, 0, 0),
        fmt(0, (length**2 + width**2) / 12, 0),
        fmt(0, 0, (length**2 + height**2) / 12),
        "GEOMETRIC CENTER",
        fmt(cx, cy, cz),
        "CENTER OF MASS",
        fmt(cx, lo["y"] + CG_HEIGHT_FRACTION * height, cz),
    ]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("types", nargs="*")
    parser.add_argument("--deploy", action="store_true")
    args = parser.parse_args()

    lines = TEMPLATE.read_text(encoding="utf-8").splitlines()
    head = lines[: lines.index(TAIL_START)]
    cargos = json.loads(BOUNDS.read_text(encoding="utf-8"))["results"]
    selected = set(args.types)
    game_data = Path(os.environ["DCS_GAME_ROOT"]) / "Data" if args.deploy else None

    for cargo in cargos:
        name = cargo["shapeName"]
        if name in SKIPPED or not cargo.get("boundsValid") or (selected and name not in selected):
            continue
        path = DATA / f"{name}.csv"
        path.write_text("\n".join(head + tail(cargo["box"])) + "\n", encoding="utf-8", newline="\n")
        if game_data:
            shutil.copy2(path, game_data / path.name)
        print(path.name)


if __name__ == "__main__":
    main()
