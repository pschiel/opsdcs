"""Deploy changed mod files, fly the full program with the Mechazilla helper
injected and report the catch.

DCS restarts only when a startup-loaded file changed (EFM DLL, FM config,
plugin Lua); cockpit Lua and the helper reload with the mission, so then the
running mission restarts (or the mission starts). --restart forces a DCS
restart. Time runs 10x until the descent passes 20 km, then real time; the
test ends 15 s after "program caught" (or touchdown, if no catch was planned).
Run from the repository root:
    python Mods/aircraft/spacex/EFM/tests/dcs_catch_test.py [--restart]
"""
import filecmp
import json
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
MISSION = ROOT / "Mods/aircraft/spacex/Missions/QuickStart/SpaceX - Caucasus - Booster 9 + Ship 25 - Manual.miz"
# Loaded at DCS startup: a change needs a DCS restart.
STARTUP = ["bin/superheavy_efm.dll", "FM/config.lua", "entry.lua", "SuperHeavy.lua",
           "Mechazilla.lua", "Stores/Starship25.lua", "Views.lua"]
# Reloaded with the mission.
MISSION_LOADED = ["Scripts/mechazilla.lua", "Cockpit/Scripts/devices.lua", "Cockpit/Scripts/command_defs.lua",
                  "Cockpit/Scripts/argument_defs.lua",
                  "Cockpit/Scripts/device_init.lua", "Cockpit/Scripts/Systems/FlightPrograms/original.lua",
                  "Cockpit/Scripts/Systems/FlightPrograms/gate.lua", "Scripts/superheavy.lua",
                  "Cockpit/Scripts/Systems/Staging.lua", "Cockpit/Scripts/Displays/Telemetry/device/Telemetry.lua"]


def ctl(*args):
    return subprocess.run(CTL + list(args), cwd=ROOT, check=True, capture_output=True, text=True).stdout


def changed(rel):
    src, dst = MOD / rel, DST / rel
    return not dst.exists() or not filecmp.cmp(src, dst, shallow=False)


def copy(rels):
    for rel in rels:
        (DST / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(MOD / rel, DST / rel)
        print("deployed", rel)


def running_mission():
    """Path of the running mission, or None."""
    try:
        return json.loads(ctl("api", "GET", "/mission")).get("path")
    except (subprocess.CalledProcessError, ValueError):
        return None


LOG_START = 0  # byte offset of this run in dcs.log (DCS may keep running between runs)


def log_tail(lines=300):
    with open(LOG, "rb") as f:
        f.seek(LOG_START)
        text = f.read().decode("utf-8", errors="replace")
    return text.splitlines(keepends=True)[-lines:]


def main():
    subprocess.run(["cmake", "--install", str(MOD / "EFM/build"), "--prefix", str(MOD)],
                   check=True, capture_output=True)
    startup = [rel for rel in STARTUP if changed(rel)]
    helper = str(MOD / "Scripts/mechazilla.lua")
    if startup or "--restart" in sys.argv:
        print("DCS restart for:", ", ".join(startup) or "--restart")
        ctl("stop")
        copy(startup)
    copy([rel for rel in MISSION_LOADED if changed(rel)])
    ctl("start")  # reuses a running, healthy DCS
    global LOG_START
    LOG_START = LOG.stat().st_size
    path = running_mission()
    if path and Path(path).resolve() == MISSION.resolve():
        print("mission restart")
        ctl("mission", "restart", "--lua", helper, "--unpause")
    else:
        print("mission start")
        ctl("mission", "start", str(MISSION), "--lua", helper, "--unpause", "--view", "aircraft")
    time.sleep(3)
    # Catch target at the nearest tower (as Scripts/demo.lua); without it the program lands on the pad.
    ctl("lua", "--env", "sse", "--code",
        "local t = Mechazilla.nearest() SuperHeavy.setTarget(t and Mechazilla.catch(t) or nil) return t and t:getName()")
    ctl("lua", "--env", "export", "--code", "LoSetCommand(62) return true")
    time.sleep(2)
    ctl("api", "POST", "/time/faster", "--json", "steps=9")

    start, normal, ended = time.time(), False, None
    while time.time() - start < 600:
        time.sleep(1)
        tail = "".join(log_tail())
        if not normal:
            heights = re.findall(r"guide coast h=(\d+)", tail)
            if heights and int(heights[-1]) < 20000:
                ctl("api", "POST", "/time/normal")
                normal = True
        if ended is None and re.search(r"program (caught|touchdown|manual)", tail):
            ended = time.time()
        if ended and time.time() - ended > 15:
            break

    lines = log_tail(30000)
    keep = r"program (final|catch|caught|touchdown|done)|guide catch|\[mechazilla\]"
    for line in [l for l in lines if re.search(keep, l)][-30:]:
        print(re.sub(r"^.*?\((Main)\): ", "", line.rstrip()))
    holds = [l for l in lines if "hold=1" in l and "sample t=" in l]
    for line in holds[-3:]:
        m = re.search(r"sample t=(\S+) (\S+) .*?hdg=(\S+) hold=1 hold_err=(\S+)", line)
        if m:
            print(f"sample t={m.group(1)} {m.group(2)} hdg={m.group(3)} hold_err={m.group(4)} m")


if __name__ == "__main__":
    main()
