"""List keyboard combo conflicts for a mod's keyboard input profile.

Reads the given Input/<profile>/keyboard/default.lua, every file it loads with
external_profile("...") (followed recursively, resolved against $DCS_GAME_ROOT), the DCS
UI-layer and command-menu keyboard bindings, and the user's changes in
<saved-games>/Config/Input/<profile>/keyboard/*.lua (*.diff.lua is not parsed). Prints every
combo (key + sorted reformers) that a binding of the profile shares with a binding of another
command; the same command bound again (equal down/pressed/up/value_*/cockpit_device_id) is skipped.
With --free KEYS it prints which RCtrl/RAlt/RShift combinations of KEYS are unused.

    python check_keyboard_conflicts.py <mod>/Input/<profile>/keyboard/default.lua
    python check_keyboard_conflicts.py <...>/default.lua --free 1234567890
    python check_keyboard_conflicts.py <...>/default.lua --saved-games "C:/Users/me/Saved Games/DCS.other"

DCS also logs conflicts when the profile loads: dcs.log lines "contains combo [...] equal to combo in [...]".
"""

import argparse
import os
import re
from collections import defaultdict
from itertools import combinations
from pathlib import Path

GAME = Path(os.environ.get("DCS_GAME_ROOT", "C:/Program Files/Eagle Dynamics/DCS World"))
ALWAYS = ["Config/Input/UiLayer/keyboard/default.lua", "Config/Input/CommandMenu/keyboard/default.lua"]
EXTERNAL = re.compile(r"""external_profile\s*\(\s*['"]([^'"]+)['"]""")
COMBO = re.compile(r"""\{\s*key\s*=\s*['"]([^'"]+)['"]\s*(?:,\s*reformers\s*=\s*\{([^}]*)\})?\s*\}""")
NAME = re.compile(r"""name\s*=\s*_\(['"]([^'"]*)['"]\)""")
ACTION = re.compile(r"""\b(down|pressed|up|value_down|value_pressed|value_up|cockpit_device_id)\s*=\s*([^,}]+)""")


def strip_comment(line):
    return "" if line.lstrip().startswith("--") else line


def externals(path, seen):
    """Files loaded by external_profile from path, recursively, in load order."""
    found = []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        for rel in EXTERNAL.findall(strip_comment(line)):
            target = GAME / rel
            if target in seen or not target.is_file():
                continue
            seen.add(target)
            found += [target, *externals(target, seen)]
    return found


def combos(own, others):
    used = defaultdict(list)
    for path, is_own in [(p, True) for p in own] + [(p, False) for p in others]:
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            line = strip_comment(line)
            if "combos" not in line:
                continue
            name = NAME.search(line)
            action = tuple(sorted((k, v.strip()) for k, v in ACTION.findall(line)))
            for key, reformers in COMBO.findall(line):
                mods = tuple(sorted(r.strip().strip("'\"") for r in reformers.split(",") if r.strip()))
                used[(key, mods)].append((is_own, action, f"{path.name}: {name.group(1) if name else '?'}"))
    return used


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("profile", type=Path, help="<mod>/Input/<profile>/keyboard/default.lua")
    parser.add_argument("--free", metavar="KEYS", help="print unused RCtrl/RAlt/RShift combos of these keys")
    parser.add_argument("--saved-games", type=Path,
                        default=Path(os.environ.get("USERPROFILE", "~")) / "Saved Games/DCS")
    args = parser.parse_args()

    profile = args.profile.resolve()
    name = profile.parent.parent.name
    user = sorted((args.saved_games / "Config/Input" / name / "keyboard").glob("*.lua"))
    user = [p for p in user if not p.name.endswith(".diff.lua")]
    others = externals(profile, set()) + [GAME / rel for rel in ALWAYS if (GAME / rel).is_file()]
    print(f"profile {name}: {profile}")
    for path in others + user:
        print(f"  with {path}")
    used = combos([profile, *user], others)

    if args.free:
        for n in (2, 1):
            for pair in combinations(["RCtrl", "RAlt", "RShift"], n):
                free = [k for k in args.free if (k, tuple(sorted(pair))) not in used]
                print("+".join(pair), "free:", " ".join(free))
        return
    found = False
    for (key, mods), names in sorted(used.items()):
        # The same command bound again (equal down/up/pressed/device) is a redefinition, not a conflict.
        if len({a for _, a, _ in names}) > 1 and any(is_own for is_own, _, _ in names):
            found = True
            print("+".join(mods + (key,)), "->", "; ".join(n for _, _, n in names))
    if not found:
        print(f"no conflicts for {name} bindings")


if __name__ == "__main__":
    main()
