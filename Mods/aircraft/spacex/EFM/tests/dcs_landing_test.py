"""Deploy the built EFM, restart DCS, fly the full program and report the landing.

Time runs 10x until the descent passes 20 km, then real time; the test ends
22 s after touchdown. Run from the repository root:
    python Mods/aircraft/spacex/EFM/tests/dcs_landing_test.py
"""
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
MOD = ROOT / "Mods/aircraft/spacex"
DST = Path(os.environ["USERPROFILE"]) / "Saved Games/DCS/Mods/aircraft/spacex"
LOG = Path(os.environ["USERPROFILE"]) / "Saved Games/DCS/Logs/dcs.log"
CTL = [sys.executable, str(ROOT / "skills/dcs/scripts/dcs_control.py")]


def ctl(*args):
    subprocess.run(CTL + list(args), cwd=ROOT, check=True, capture_output=True)


def log_tail(lines=300):
    with open(LOG, encoding="utf-8", errors="replace") as f:
        return f.readlines()[-lines:]


def main():
    ctl("stop")
    subprocess.run(["cmake", "--install", str(MOD / "EFM/build"), "--prefix", str(MOD)],
                   check=True, capture_output=True)
    shutil.copy2(MOD / "bin/superheavy_efm.dll", DST / "bin")
    shutil.copy2(MOD / "FM/config.lua", DST / "FM")
    ctl("start")
    ctl("mission", "start", "Mods/aircraft/spacex/Missions/QuickStart/SpaceX - Caucasus - Booster 9 + Ship 25 - Manual.miz",
        "--lua", "Mods/aircraft/spacex/Scripts/mechazilla.lua", "--unpause", "--view", "aircraft")
    time.sleep(3)
    ctl("lua", "--env", "export", "--code", "LoSetCommand(62) return true")
    time.sleep(2)
    ctl("api", "POST", "/time/faster", "--json", "steps=9")

    start, normal, landed = time.time(), False, None
    while time.time() - start < 480:
        time.sleep(1)
        tail = "".join(log_tail())
        if not normal:
            heights = re.findall(r"guide coast h=(\d+)", tail)
            if heights and int(heights[-1]) < 20000:
                ctl("api", "POST", "/time/normal")
                normal = True
        if landed is None and re.search(r"program (touchdown|manual)", tail):
            landed = time.time()
        if landed and time.time() - landed > 22:
            break

    lines = log_tail(20000)
    for line in [l for l in lines if re.search(r"program (landing|final|touchdown|done)", l)][-4:]:
        print(line[53:].rstrip())
    tilts = [float(m.group(1)) for l in lines
             if (m := re.search(r"touch t=\S+ done .*?tilt=([-0-9.]+)deg", l))]
    if tilts:
        print(f"after touchdown: samples={len(tilts)} max tilt={max(tilts):.2f} deg last tilt={tilts[-1]:.2f} deg")


if __name__ == "__main__":
    main()
