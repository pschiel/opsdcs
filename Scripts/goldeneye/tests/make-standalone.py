"""Builds a standalone copy of a Goldeneye test mission (install inside the mission, nothing on disk).

The source mission loads Goldeneye with a DO SCRIPT (lfs.writedir() + dofile). The copy gets:
- the aircraft, sensors, data and sounds folders inside the .miz (relative paths, as goldeneye-mission.lua loads them)
- goldeneye-mission.lua as a DO SCRIPT FILE resource (l10n/DEFAULT, mapResource key ResKey_Action_<n>)
- that DO SCRIPT replaced by DO SCRIPT FILE goldeneye-mission.lua (other lines of the DO SCRIPT, such as
  tests/spawn-targets.lua, are dropped)

Usage (from anywhere):
    python Scripts/goldeneye/tests/make-standalone.py [source.miz] [target.miz]
Defaults: source Scripts/goldeneye/Missions/Goldeneye - Caucasus - Recon Test.miz,
target Saved Games/DCS/Missions/<source name> Standalone.miz
"""

import os
import re
import sys
import zipfile

GOLDENEYE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FOLDERS = ["aircraft", "sensors", "data", "sounds"]
SCRIPT = "goldeneye-mission.lua"
LUA_STRING = r'"(?:[^"\\]|\\.)*"'


def main():
    source = sys.argv[1] if len(sys.argv) > 1 else os.path.join(GOLDENEYE, "Missions", "Goldeneye - Caucasus - Recon Test.miz")
    name = os.path.splitext(os.path.basename(source))[0] + " Standalone.miz"
    target = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.environ["USERPROFILE"], "Saved Games", "DCS", "Missions", name)

    with zipfile.ZipFile(source) as miz:
        entries = {item: miz.read(item) for item in miz.namelist()}
    mission = entries["mission"].decode("utf-8")

    # new resource key after the highest dictionary id
    max_id = int(re.search(r'\["maxDictId"\] = (\d+)', mission).group(1)) + 1
    key = f"ResKey_Action_{max_id}"
    mission = re.sub(r'\["maxDictId"\] = \d+', f'["maxDictId"] = {max_id}', mission, count=1)

    # compiled action (trig.actions): the DO SCRIPT string that loads goldeneye-mission.lua
    # (DOTALL: line breaks in mission strings are written as backslash + real line break)
    compiled = re.compile(r'"a_do_script\((?:[^"\\]|\\.)*"', re.DOTALL)
    # editor action (trigrules): text + predicate a_do_script -> file + predicate a_do_script_file
    editor = re.compile(r'\["text"\] = (' + LUA_STRING + r'),(\s*)\["predicate"\] = "a_do_script",', re.DOTALL)
    replaced = 0
    for pattern, new in (
        (compiled, lambda m: f'"a_do_script_file(getValueResourceByKey(\\"{key}\\"));"'),
        (editor, lambda m: f'["predicate"] = "a_do_script_file",{m.group(2)}["file"] = "{key}",'),
    ):
        match = next((m for m in pattern.finditer(mission) if SCRIPT in m.group(0)), None)
        if not match:
            sys.exit(f"no DO SCRIPT that loads {SCRIPT} found in {source}")
        mission = mission[:match.start()] + new(match) + mission[match.end():]
        replaced += 1

    entries["mission"] = mission.encode("utf-8")
    # add the key to the existing resources
    resources = entries["l10n/DEFAULT/mapResource"].decode("utf-8")
    entry = f'\n\t["{key}"] = "{SCRIPT}",\n'
    resources = re.sub(r"\{\s*\}", "{" + entry + "}", resources, count=1) if re.search(r"=\s*\{\s*\}", resources) \
        else resources.replace("{", "{" + entry, 1)
    entries["l10n/DEFAULT/mapResource"] = resources.encode("utf-8")
    with open(os.path.join(GOLDENEYE, SCRIPT), "rb") as file:
        entries[f"l10n/DEFAULT/{SCRIPT}"] = file.read()
    for folder in FOLDERS:
        for root, _, files in os.walk(os.path.join(GOLDENEYE, folder)):
            for filename in files:
                path = os.path.join(root, filename)
                with open(path, "rb") as file:
                    entries[os.path.relpath(path, GOLDENEYE).replace("\\", "/")] = file.read()

    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as miz:
        for item, data in entries.items():
            miz.writestr(item, data)
    print(target)


if __name__ == "__main__":
    main()
