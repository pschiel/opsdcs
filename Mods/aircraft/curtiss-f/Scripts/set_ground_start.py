"""Set a cold (or hot) ground start for one aircraft group in a .miz, also on water.

The Mission Editor does not place aircraft on water and resets a ground start when the group is moved. This sets
the group's first route point to "From Ground Area" (TakeOffGround, or TakeOffGroundHot with --hot) at the given
altitude, speed 0, and puts its units at that altitude. Position, heading and the other waypoints stay. The
mission Lua is read as a table and written back in the Mission Editor's layout.

    python set_ground_start.py MISSION.miz --list
    python set_ground_start.py MISSION.miz                       # the group with the Player/Client unit, alt 0 (sea)
    python set_ground_start.py MISSION.miz --group Aerial-1 --alt 23.23 --hot

--alt is the surface height in metres at the group (sea: 0). For inland water or land, read it in a running
mission: land.getHeight({x = <x>, y = <y>}) (SSE). Writes a .bak copy of the .miz first.
"""

import argparse
import re
import shutil
import sys
import zipfile

# --- Lua table reader and writer (the subset DCS writes: tables, strings, numbers, booleans, nil) ---------------


class Raw(str):
    """A Lua string literal kept as written (escapes untouched)."""


def parse(text):
    pos = 0

    def skip():
        nonlocal pos
        while pos < len(text):
            if text[pos].isspace():
                pos += 1
            elif text.startswith("--", pos):
                end = text.find("\n", pos)
                pos = len(text) if end < 0 else end + 1
            else:
                break

    def string():
        nonlocal pos
        quote = text[pos]
        i = pos + 1
        while text[i] != quote:
            i += 2 if text[i] == "\\" else 1
        s = Raw(text[pos + 1:i])
        pos = i + 1
        return s

    def value():
        nonlocal pos
        skip()
        c = text[pos]
        if c == "{":
            return table()
        if c in "\"'":
            return string()
        m = re.compile(r"-?(?:\d+\.?\d*(?:[eE][-+]?\d+)?|\.\d+)|true|false|nil").match(text, pos)
        if not m:
            raise ValueError(f"unexpected {text[pos:pos + 30]!r} at {pos}")
        pos = m.end()
        tok = m.group()
        if tok in ("true", "false"):
            return tok == "true"
        if tok == "nil":
            return None
        return float(tok) if any(ch in tok for ch in ".eE") else int(tok)

    def table():
        nonlocal pos
        pos += 1  # {
        result, index = {}, 1
        while True:
            skip()
            if text[pos] == "}":
                pos += 1
                return result
            if text[pos] == "[":
                pos += 1
                key = value()
                skip()
                pos += 1  # ]
                skip()
                pos += 1  # =
                result[key] = value()
            else:
                m = re.compile(r"[A-Za-z_]\w*\s*=").match(text, pos)
                if m:
                    pos = m.end()
                    result[Raw(m.group()[:-1].strip())] = value()
                else:
                    result[index] = value()
                    index += 1
            skip()
            if text[pos] in ",;":
                pos += 1

    skip()
    m = re.compile(r"([A-Za-z_]\w*)\s*=").match(text, pos)
    if not m:
        raise ValueError("expected '<name> = {' at the start")
    pos = m.end()
    return m.group(1), value()


def write(name, tbl):
    out = [f"{name} = \n"]

    def key(k):
        return f'["{k}"]' if isinstance(k, str) else f"[{k}]"

    def scalar(v):
        if isinstance(v, bool):
            return "true" if v else "false"
        if isinstance(v, str):
            return f'"{v}"'
        if v is None:
            return "nil"
        return repr(v)

    def emit(t, depth, label):
        tabs = "\t" * depth
        out.append(f"{tabs}{{\n")
        for k, v in t.items():
            if isinstance(v, dict):
                out.append(f"{tabs}\t{key(k)} = \n")
                emit(v, depth + 1, key(k))
            else:
                out.append(f"{tabs}\t{key(k)} = {scalar(v)},\n")
        out.append(f"{tabs}}}" + (f", -- end of {label}\n" if depth else f" -- end of {name}\n"))

    emit(tbl, 0, name)
    return "".join(out)


# --- groups -----------------------------------------------------------------------------------------------------


def groups(mission):
    for side, coalition in (mission.get("coalition") or {}).items():
        for country in (coalition.get("country") or {}).values():
            for category in ("plane", "helicopter"):
                for group in ((country.get(category) or {}).get("group") or {}).values():
                    yield side, category, group


def pick(mission, group_name, unit_name):
    found = list(groups(mission))
    for side, category, g in found:
        units = (g.get("units") or {}).values()
        if group_name and g.get("name") == group_name:
            return g
        if unit_name and any(u.get("name") == unit_name for u in units):
            return g
        if not group_name and not unit_name and any(u.get("skill") in ("Player", "Client") for u in units):
            return g
    names = ", ".join(f'{g.get("name")} ({side} {c})' for side, c, g in found)
    sys.exit(f"no matching group; groups: {names}")


def set_ground_start(group, alt, hot):
    point = group["route"]["points"][1]
    point["type"] = Raw("TakeOffGroundHot" if hot else "TakeOffGround")
    point["action"] = Raw("From Ground Area Hot" if hot else "From Ground Area")
    point["alt"], point["alt_type"], point["speed"] = alt, Raw("BARO"), 0
    for k in ("airdromeId", "helipadId", "linkUnit"):
        point.pop(k, None)
    for unit in group["units"].values():
        unit["alt"], unit["alt_type"], unit["speed"] = alt, Raw("BARO"), 0
        unit.pop("parking", None)
        unit.pop("parking_id", None)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("miz")
    ap.add_argument("--group", help="group name (default: the group with a Player or Client unit)")
    ap.add_argument("--unit", help="or a unit name of the group")
    ap.add_argument("--alt", type=float, default=0.0, help="surface height in m (default 0: sea)")
    ap.add_argument("--hot", action="store_true", help="hot start (engines running)")
    ap.add_argument("--list", action="store_true", help="list the aircraft groups and their start")
    args = ap.parse_args()

    with zipfile.ZipFile(args.miz) as z:
        items = [(i, z.read(i.filename)) for i in z.infolist()]
    name, mission = parse(dict((i.filename, d) for i, d in items)["mission"].decode("utf-8"))

    if args.list:
        for side, category, g in groups(mission):
            p = g["route"]["points"][1]
            units = ", ".join(f'{u.get("name")} ({u.get("type")}, {u.get("skill")})' for u in g["units"].values())
            print(f'{g.get("name")}: {side} {category}, start {p.get("type")} alt {p.get("alt")} '
                  f'at x {g.get("x")} y {g.get("y")}; units: {units}')
        return

    group = pick(mission, args.group, args.unit)
    set_ground_start(group, args.alt, args.hot)
    shutil.copyfile(args.miz, args.miz + ".bak")
    text = write(name, mission).encode("utf-8")
    with zipfile.ZipFile(args.miz, "w", zipfile.ZIP_DEFLATED) as z:
        for info, data in items:
            z.writestr(info, text if info.filename == "mission" else data)
    print(f'{group.get("name")}: {"hot" if args.hot else "cold"} ground start at {args.alt} m -> {args.miz}')


if __name__ == "__main__":
    main()
