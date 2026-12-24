"""Spawn one cargo next to the test CH-47 and keep it hooked for inspection.

Usage:
  python review-attach-point.py --start TYPE   start the test mission first
  python review-attach-point.py TYPE           reuse the running mission
  python review-attach-point.py --list         print cargo types in inventory order

The cargo stays hooked; the next call replaces it.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import subprocess
import sys
import time

import importlib.util

SCRIPT_DIR = Path(__file__).resolve().parent
_spec = importlib.util.spec_from_file_location("validation", SCRIPT_DIR / "run-cargo-validation.py")
validation = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(validation)

BOUNDS = SCRIPT_DIR.parent / "Shapes" / "Sources" / "cargo_collision_bounds.json"
MISSION = SCRIPT_DIR.parent / "Missions" / "Single" / "Sling Cargo - Caucasus - Test Harness.miz"
HARNESS = SCRIPT_DIR / "cargo-test-harness.lua"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("type", nargs="?")
    parser.add_argument("--start", action="store_true")
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args()

    cargos = {c["typeName"]: c for c in json.loads(BOUNDS.read_text(encoding="utf-8"))["results"]}
    if args.list:
        print("\n".join(sorted(cargos, key=lambda name: cargos[name]["index"])))
        return
    cargo = cargos[args.type]

    if args.start:
        subprocess.run([sys.executable, str(validation.DCS_CONTROL), "mission", "start", str(MISSION)], check=True)
        validation.request("POST", "/mission/unpause")
    loaded = validation.lua("return SlingCargoTest ~= nil and SlingCargoTest.spawnAndHook ~= nil")
    if not loaded:
        validation.load_harness(HARNESS)

    box = cargo["box"]
    reach_x = max(abs(box["min"]["x"]), abs(box["max"]["x"]))
    reach_z = max(abs(box["min"]["z"]), abs(box["max"]["z"]))
    name = validation.lua(
        f'return SlingCargoTest.spawnAndHook("{args.type}", {cargo["mass"]}, {reach_x:.3f}, {reach_z:.3f})'
    )
    time.sleep(5)
    print(f"{args.type}: spawned {name} and hooked")


if __name__ == "__main__":
    main()
