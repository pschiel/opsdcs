"""Print the args and excludeDebugArgs tables for a new opsdcs-crew aircraft file (aircraft/<type>.lua).

Usage:
    python tools/cockpit_args.py A-10C_2             # module folder under $DCS_GAME_ROOT/Mods/aircraft or Saved Games/DCS/Mods/aircraft
    python tools/cockpit_args.py "<path>/Cockpit/Scripts"
    python tools/cockpit_args.py A-10C_2 --gauges    # also list the mainpanel gauges (name.arg_number = id)

The module folder name can differ from the type name (folder F-16C, type F-16C_50; folder CH-47F, type CH-47Fbl1;
folder OH-58D, type OH58D).

Output, to paste into the aircraft file:
- args: clickable element name = argument id, tooltip as comment, from clickabledata.lua (first element per id).
  Conditions and highlights use these names. Add controls that are not clickable (throttle, stick, rudder, brakes,
  canopy) by hand: their ids are the gauges' arg_number in mainpanel_init.lua (--gauges lists them).
- excludeDebugArgs: pilot body args from mainpanel_init.lua (CreateSimpleConnectedGauge(external_arg, cockpit_arg)).
  Keep the ones that move on their own (head, breath, body shift, shaking) so "Toggle Arguments Debug" shows only
  switch changes; delete controls the pilot moves (stick, throttle, rudder, brakes). Some modules animate more args
  directly, e.g. A-10C_2 BreathFlow.arg_number = 600: add them by hand.

Live values while a mission runs in the aircraft (opsdcs-api, Export environment):
    dcs_control.py lua --env export --code "return LoGetSelfData().Name"             # type name
    dcs_control.py lua --env export --code "return list_cockpit_params()"           # params
    dcs_control.py lua --env export --code "return list_indication(<device id>)"    # indications
    dcs_control.py lua --env export --code "local d,r=GetDevice(0),'';for i=1,1200 do r=r..i..':'..d:get_argument_value(i)..';' end;return r"
dcs_control.py is $OPSDCS_ROOT/skills/dcs/scripts/dcs_control.py.
"""

import argparse
import os
import re
import sys
from pathlib import Path


def find_cockpit_scripts(module: str) -> Path:
    path = Path(module)
    if path.is_dir():
        return path
    roots = []
    if os.environ.get("DCS_GAME_ROOT"):
        roots.append(Path(os.environ["DCS_GAME_ROOT"]) / "Mods" / "aircraft")
    roots.append(Path(os.environ.get("USERPROFILE", "~")).expanduser() / "Saved Games" / "DCS" / "Mods" / "aircraft")
    for root in roots:
        for candidate in (root / module / "Cockpit" / "Scripts", root / module / "Cockpit"):  # OH-58D, SA342: Cockpit/
            if (candidate / "clickabledata.lua").is_file():
                return candidate
    sys.exit(f"no Cockpit/Scripts/clickabledata.lua for '{module}' in: " + ", ".join(str(r) for r in roots))


def strip_comments(text: str) -> str:
    """Removes Lua comments, keeps strings."""
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if c in "\"'":
            j = i + 1
            while j < n and text[j] != c:
                j += 2 if text[j] == "\\" else 1
            out.append(text[i:j + 1])
            i = j + 1
        elif text.startswith("--[[", i) or text.startswith("--[=[", i):
            close = "]]" if text.startswith("--[[", i) else "]=]"
            j = text.find(close, i)
            i = n if j < 0 else j + len(close)
        elif text.startswith("--", i):
            j = text.find("\n", i)
            i = n if j < 0 else j
        else:
            out.append(c)
            i += 1
    return "".join(out)


def balanced(text: str, start: int) -> str:
    """Returns text[start:end] up to the bracket that closes text[start]."""
    pairs = {"(": ")", "{": "}", "[": "]"}
    depth, i, quote = 0, start, None
    while i < len(text):
        c = text[i]
        if quote:
            if c == "\\":
                i += 1
            elif c == quote:
                quote = None
        elif c in "\"'":
            quote = c
        elif c in pairs:
            depth += 1
        elif c in pairs.values():
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
        i += 1
    return text[start:]


def split_top(args: str) -> list:
    """Splits a call's argument list at top-level commas."""
    parts, depth, cur, quote = [], 0, [], None
    for c in args:
        if quote:
            cur.append(c)
            if c == quote:
                quote = None
        elif c in "\"'":
            quote = c
            cur.append(c)
        elif c in "({[":
            depth += 1
            cur.append(c)
        elif c in ")}]":
            depth -= 1
            cur.append(c)
        elif c == "," and depth == 0:
            parts.append("".join(cur).strip())
            cur = []
        else:
            cur.append(c)
    if cur:
        parts.append("".join(cur).strip())
    return parts


def hint_of(expr: str) -> str:
    m = re.search(r'"([^"]*)"', expr)
    return m.group(1) if m else ""


def load_lua(path: Path) -> str:
    return strip_comments(path.read_text(encoding="utf-8", errors="ignore"))


def helper_arg_positions(texts: list) -> dict:
    """Function name -> zero-based position of its arg/arg_ parameter."""
    positions = {}
    for text in texts:
        for m in re.finditer(r"function\s+([\w.:]+)\s*\(([^)]*)\)", text):
            params = [p.strip() for p in m.group(2).split(",")]
            for i, p in enumerate(params):
                if p.rstrip("_") == "arg":
                    positions[m.group(1)] = i
                    break
    return positions


def dofiled_files(text: str, scripts: Path) -> list:
    files = []
    common = Path(os.environ.get("DCS_GAME_ROOT", "")) / "Scripts" / "Aircrafts" / "_Common" / "Cockpit"
    for m in re.finditer(r'dofile\s*\(\s*LockOn_Options\.(script_path|common_script_path)\s*\.\.\s*"([^"]+)"', text):
        path = (scripts if m.group(1) == "script_path" else common) / m.group(2)
        if path.is_file():
            files.append(path)
    return files


def named_numbers(texts: list) -> dict:
    """table.FIELD and plain NAME -> number from table fields and assignments (OH-58D, SA342: arg_int.X)."""
    numbers = {}
    for text in texts:
        for table in re.finditer(r"(\w+)\s*=\s*\{", text):
            body = balanced(text, table.end() - 1)
            for m in re.finditer(r"(\w+)\s*=\s*(\d+)\s*[,}\n]", body):
                numbers.setdefault(f"{table.group(1)}.{m.group(1)}", int(m.group(2)))
        for m in re.finditer(r"^\s*(?:local\s+)?(\w+)\s*=\s*(\d+)\s*$", text, re.M):
            numbers.setdefault(m.group(1), int(m.group(2)))
    return numbers


def number_of(expr: str, numbers: dict):
    if re.fullmatch(r"-?\d+", expr):
        return int(expr)
    return numbers.get(expr.replace(" ", ""))


def clickable_args(scripts: Path) -> list:
    """(element name, arg id, tooltip) per clickable element, first element per arg id."""
    text = load_lua(scripts / "clickabledata.lua")
    texts = [text] + [load_lua(p) for p in dofiled_files(text, scripts)]
    positions = helper_arg_positions(texts)
    numbers = named_numbers(texts)
    result, seen = [], set()
    for m in re.finditer(r'elements\s*\[\s*"([^"]+)"\s*\]\s*=\s*', text):
        name, rest = m.group(1), m.end()
        call = re.match(r"([\w.:]+)\s*\(", text[rest:])
        arg, hint = None, ""
        if call and call.group(1) in positions:
            args = split_top(balanced(text, rest + call.end() - 1)[1:-1])
            pos = positions[call.group(1)]
            if pos < len(args):
                arg, hint = number_of(args[pos], numbers), hint_of(args[0])
        elif text[rest:rest + 1] == "{":
            body = balanced(text, rest)
            a = re.search(r"\barg\s*=\s*\{\s*([\w.]+)", body)
            h = re.search(r"\bhint\s*=\s*([^,\n]+)", body)
            if a:
                arg, hint = number_of(a.group(1), numbers), hint_of(h.group(1)) if h else ""
        if arg is not None and arg not in seen:
            seen.add(arg)
            result.append((name, arg, hint))
    return result


def mainpanel_args(scripts: Path):
    path = scripts / "mainpanel_init.lua"
    if not path.is_file():
        return [], []
    text = load_lua(path)
    connected = [(m.group(1), int(m.group(2))) for m in re.finditer(
        r"(\w+)\s*=\s*CreateSimpleConnectedGauge\s*\(\s*-?\d+\s*,\s*(\d+)\s*\)", text)]
    gauges = [(m.group(1), int(m.group(2))) for m in re.finditer(r"(\w+)\.arg_number\s*=\s*(\d+)", text)]
    return connected, gauges


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("module", help="module folder name (A-10C_2) or path to its Cockpit/Scripts")
    parser.add_argument("--gauges", action="store_true", help="also list mainpanel gauge args (name.arg_number = id)")
    options = parser.parse_args()
    scripts = find_cockpit_scripts(options.module)
    connected, gauges = mainpanel_args(scripts)

    print("    args = {")
    for name, arg, hint in clickable_args(scripts):
        print(f'        ["{name}"] = {arg},' + (f" -- {hint}" if hint else ""))
    if options.gauges:
        print("        -- mainpanel_init.lua gauges (add controls by hand)")
        for name, arg in gauges:
            print(f'        -- ["{name}"] = {arg},')
    print("    },")
    print("    excludeDebugArgs = {")
    for name, arg in connected:
        print(f"        [{arg}] = true, -- {name}")
    print("    },")


if __name__ == "__main__":
    main()
