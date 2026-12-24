"""Camera area coverage sheets: one PNG per aircraft payload, side view and front view, like the coverage
diagrams in recon aircraft manuals. Reads the Goldeneye data files (aircraft/, sensors/) directly.

Each camera is drawn as the silhouette of its field of view out to maxDistance (slant range), from the mount
orientation (yaw/pitch/roll, as Goldeneye:transformPosition applies it) and the sensor's horizFOV/vertFOV;
the inner area below minDistance is left white. ELINT sensors (no view check) are listed, not drawn.

Usage: python Scripts/goldeneye/tools/coverage-sheets.py <output folder> [aircraft type ...]
Needs matplotlib (pip install matplotlib).
"""

import math
import os
import re
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import Polygon  # noqa: E402

GOLDENEYE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VIEW = {"Frame": "picture", "LOROP": "picture", "SLAR": "picture", "Panoramic": "sweep", "IR": "sweep", "ELINT": "none"}
COLORS = ["#1f4e9c", "#b03020", "#2e7d32", "#8e44ad"]


# --- minimal Lua table reader for the plain data files ------------------------------------------------------

TOKEN = re.compile(r'\s+|--\[\[.*?\]\]|--[^\n]*|"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)*\'|-?\d+\.?\d*(?:[eE][-+]?\d+)?'
                   r'|[A-Za-z_][A-Za-z0-9_.]*|\[|\]|\{|\}|=|,|;', re.S)


def tokens(text):
    out, pos = [], 0
    while pos < len(text):
        match = TOKEN.match(text, pos)
        if not match:
            raise ValueError(f"unexpected character at {pos}: {text[pos:pos + 20]!r}")
        pos = match.end()
        token = match.group(0)
        if token.isspace() or token.startswith("--"):
            continue
        out.append(token)
    return out


def value(toks, i):
    token = toks[i]
    if token == "{":
        return table(toks, i + 1)
    if token[0] in "\"'":
        return bytes(token[1:-1], "utf-8").decode("unicode_escape"), i + 1
    if token in ("true", "false"):
        return token == "true", i + 1
    if token == "nil":
        return None, i + 1
    try:
        return float(token), i + 1
    except ValueError:
        return ("ref", token), i + 1  # e.g. Goldeneye.aircraft (alias), resolved by the caller


def table(toks, i):
    result, index = {}, 1
    while toks[i] != "}":
        if toks[i] == "[":
            key, i = value(toks, i + 1)
            i += 2  # ] =
            result[key], i = value(toks, i)
        elif i + 1 < len(toks) and toks[i + 1] == "=" and re.match(r"[A-Za-z_]", toks[i]):
            key = toks[i]
            result[key], i = value(toks, i + 2)
        else:
            result[index], i = value(toks, i)
            index += 1
        if toks[i] in (",", ";"):
            i += 1
    return result, i + 1


def read_registry(folder, registry):
    """all Goldeneye.<registry>["name"] = {...} (or = another entry) in the .lua files of a folder"""
    entries, aliases = {}, {}
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".lua"):
            continue
        toks = tokens(open(os.path.join(folder, name), encoding="utf-8").read())
        i = 0
        while i < len(toks):
            if toks[i] == f"Goldeneye.{registry}" and toks[i + 1] == "[":
                key = toks[i + 2][1:-1]
                i += 5  # name [ "key" ] =
                if toks[i] == "{":
                    entries[key], i = table(toks, i + 1)
                else:  # alias: Goldeneye.<registry>["other"]
                    aliases[key] = toks[i + 2][1:-1]
                    i += 4
            else:
                i += 1
    return entries, aliases


def as_list(t):
    return [t[k] for k in sorted(k for k in t if isinstance(k, float) or isinstance(k, int))] if t else []


# --- geometry: aircraft frame x forward, y up, z right ------------------------------------------------------

def rotate(a, b, angle):
    c, s = math.cos(angle), math.sin(angle)
    return [c * a[k] + s * b[k] for k in range(3)], [c * b[k] - s * a[k] for k in range(3)]


def mount_axes(mount):
    """sensor axes in the aircraft frame, as Goldeneye:transformPosition (yaw, then pitch, then roll)"""
    x, y, z = [1.0, 0, 0], [0, 1.0, 0], [0, 0, 1.0]
    x, z = rotate(x, z, math.radians(mount.get("yaw", 0)))
    x, y = rotate(x, y, math.radians(mount.get("pitch", 0)))
    z, y = rotate(z, y, math.radians(mount.get("roll", 0)))
    return x, y, z


def rays(mount, sensor, steps=24):
    """unit directions over the field of view (as Goldeneye:inFieldOfView: horizFOV across sensor z, vertFOV
    across sensor y; picture = flat frame, sweep = scan angle across z, slit thickness along y)"""
    x, y, z = mount_axes(mount)
    half_h = math.radians(min(sensor["horizFOV"], 179.9) / 2)
    half_v = math.radians(min(sensor["vertFOV"], 179.9) / 2)
    out = []
    for i in range(steps + 1):
        for j in range(steps + 1):
            a = -half_h + 2 * half_h * i / steps
            b = -half_v + 2 * half_v * j / steps
            if VIEW[sensor["type"]] == "sweep":
                d = [math.cos(b) * (math.cos(a) * x[k] + math.sin(a) * z[k]) + math.sin(b) * y[k] for k in range(3)]
            else:
                d = [x[k] + math.tan(a) * z[k] + math.tan(b) * y[k] for k in range(3)]
            n = math.sqrt(sum(c * c for c in d))
            out.append([c / n for c in d])
    return out


def hull(points):
    points = sorted(set(points))
    if len(points) < 3:
        return points

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in points:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(points):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def silhouette(directions, distance, axis):
    """2D outline of the field of view out to a slant range: axis 0 = side view (forward), 2 = front view (right);
    the vertical coordinate is the height below the aircraft"""
    points = [(0.0, 0.0)] + [(round(d[axis] * distance, 3), round(-d[1] * distance, 3)) for d in directions]
    return hull(points)


# --- sheet -----------------------------------------------------------------------------------------------------

VIEWS = ((0, "side view (aircraft flying left)", "ground range forward - km"),
         (2, "front view (looking forward)", "ground range left / right - km"))


def draw_view(ax, axis, entries, reach, title, xlabel):
    """one view of the cameras out to reach (km); cameras reaching farther are cut at the frame"""
    flip = -1 if axis == 0 else 1  # side view: forward drawn to the left, as in the manuals
    # cameras with the same outline in this view (e.g. left and right in the side view) share one label
    shapes = {}
    for index, station, name, mount, sensor in entries:
        directions = rays(mount, sensor)
        outer = tuple(silhouette(directions, sensor["maxDistance"] / 1000, axis))
        shape = shapes.setdefault(outer, {"labels": [], "first": (index, mount, sensor, directions)})
        shape["labels"].append(f"{station}: {name}")
    # outlines first, then the frame, then the labels (their size on the image is known only with the frame set)
    depth = 0.0
    for outer, shape in shapes.items():
        index, mount, sensor, directions = shape["first"]
        color = COLORS[index % len(COLORS)]
        ax.add_patch(Polygon([(flip * x, y) for x, y in outer], closed=True, facecolor=color, alpha=0.18,
                             edgecolor=color, linewidth=1.2))
        depth = max(depth, max(y for _, y in outer))
        if sensor.get("minDistance", 0) > 0:
            inner = silhouette(directions, sensor["minDistance"] / 1000, axis)
            ax.add_patch(Polygon([(flip * x, y) for x, y in inner], closed=True, facecolor="white", alpha=0.9,
                                 edgecolor=color, linewidth=0.6, linestyle="--"))
    bottom = min(max(depth, reach * 0.25), reach) * 1.05
    ax.set_xlim(-reach * 1.05, reach * 1.05)
    ax.set_ylim(bottom, -reach * 0.06)
    ax.set_aspect("equal")
    ax.apply_aspect()

    # labels along the boresight; a label that overlaps one already placed moves down (then up) by its height
    renderer = ax.figure.canvas.get_renderer()
    placed = []
    for outer, shape in shapes.items():
        index, mount, sensor, _ = shape["first"]
        color = COLORS[index % len(COLORS)]
        boresight = mount_axes(mount)[0]
        r = min(sensor["maxDistance"] / 1000, reach) * 0.7
        anchor = (flip * boresight[axis] * r, -boresight[1] * r)
        label = ax.annotate("\n".join(shape["labels"]), anchor, fontsize=7, ha="center", va="center", color=color,
                            bbox=dict(boxstyle="round,pad=0.2", fc="white", ec=color, lw=0.5, alpha=0.9))
        box = label.get_window_extent(renderer)
        frame = ax.get_window_extent(renderer)
        to_data = ax.transData.inverted()
        x0, y0 = ax.transData.transform(anchor)
        for step in [0] + [k for n in range(1, 40) for k in (-n, n)]:  # pixels: 0, down, up, further down, ...
            y = y0 + step * (box.height + 2) / 2
            moved = box.translated(0, y - y0)
            inside = moved.y0 >= frame.y0 and moved.y1 <= frame.y1
            if inside and not any(moved.overlaps(other) for other in placed):
                break
        label.set_position(to_data.transform((x0, y)))
        placed.append(box.translated(0, y - y0))
    ax.grid(True, color="#888", linewidth=0.4)
    ax.axhline(0, color="black", linewidth=1)
    ax.plot([0], [0], marker="^" if axis == 0 else "o", color="black", markersize=8)
    ax.set_title(title, fontsize=10, loc="left")
    ax.set_xlabel(xlabel)
    ax.set_ylabel("height above terrain - km")
    ax.set_xticks(ax.get_xticks())
    ax.set_xticklabels([f"{abs(t):g}" for t in ax.get_xticks()])


def sheet(aircraft_type, aircraft, payload, sensors, out_folder):
    stations = as_list(aircraft.get("stations", {}))
    mounts = aircraft.get("mounts", {})
    drawn, listed, unused = [], [], []
    for index, station in enumerate(stations):
        names = as_list(payload.get(station, {}))
        if not names:
            unused.append(station)
        for name in names:
            mount = mounts[name]
            sensor = sensors[mount["sensor"]]
            entry = (index, station, name, mount, sensor)
            (listed if VIEW[sensor["type"]] == "none" else drawn).append(entry)

    # ranges far apart (e.g. cameras and SLAR): a near pair of views for the short ones, a far pair for all
    ranges = sorted(e[4]["maxDistance"] / 1000 for e in drawn) or [1.0]
    near = max(r for r in ranges if r <= ranges[0] * 4)
    scales = [(near, "")] + ([(ranges[-1], " - long range")] if ranges[-1] > near * 1.5 else [])

    fig, axes = plt.subplots(2 * len(scales), 1, figsize=(8.27, 11.69))
    fig.subplots_adjust(top=0.88, bottom=0.06, left=0.12, right=0.95, hspace=0.45)
    fig.text(0.12, 0.95, "CAMERA AREA COVERAGE", fontsize=20, fontweight="bold")
    fig.text(0.12, 0.92, f"{aircraft_type}  ·  {payload['name']}", fontsize=12)
    notes = [f"STATION {s.upper()}: NO CAMERA" for s in unused]
    notes += [f"{e[1].upper()}: {e[2]} (ELINT, all around, {e[4]['maxDistance'] / 1000:.0f} km)" for e in listed]
    for k, note in enumerate(notes):
        fig.text(0.95, 0.95 - k * 0.02, note, fontsize=8, ha="right")

    for row, (reach, suffix) in enumerate(scales):
        # each sensor in one pair: up to the near scale in the first, the farther ones in the long-range pair
        entries = [e for e in drawn if (e[4]["maxDistance"] / 1000 > near) == (row == 1)]
        for k, (axis, title, xlabel) in enumerate(VIEWS):
            draw_view(axes[row * 2 + k], axis, entries, reach, title + suffix, xlabel)

    folder = os.path.join(out_folder, aircraft_type)
    os.makedirs(folder, exist_ok=True)
    filename = re.sub(r'[<>:"/\\|?*]', "_", payload["name"]) + ".png"
    fig.savefig(os.path.join(folder, filename), dpi=110)
    plt.close(fig)
    return os.path.join(folder, filename)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    out_folder = sys.argv[1]
    wanted = set(sys.argv[2:])
    aircraft, _ = read_registry(os.path.join(GOLDENEYE, "aircraft"), "aircraft")
    sensors, sensor_aliases = read_registry(os.path.join(GOLDENEYE, "sensors"), "sensors")
    for alias, original in sensor_aliases.items():
        sensors[alias] = sensors[original]
    count = 0
    for aircraft_type, data in sorted(aircraft.items()):
        if wanted and aircraft_type not in wanted:
            continue
        for payload in as_list(data.get("payloads", {})):
            sheet(aircraft_type, data, payload, sensors, out_folder)
            count += 1
    print(f"{count} sheets in {out_folder}")


if __name__ == "__main__":
    main()
