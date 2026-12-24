"""Smooth the mouse view and zoom of a DCS track (.trk) in its recorded inputs.

A .trk is a zip. track/action and track/world are "BIN" + records
    <f64 model time> <u32 type> <u32 seq> <u32 len> <u32 unused> <len bytes payload>
seq is one counter over both files. Action payload (type 2, len 16, big endian): <u32 flag> <u32 command> <f64 value>.

Camera inputs (relative, summed by DCS):
    2007 iCommandPlaneViewHorizontal, 2008 iCommandPlaneViewVertical   mouse look deltas
    2009 iCommandPlaneZoomView                                          mouse wheel zoom steps
    2142/2143 iServiceInformAboutUserHAngle/VAngle                      resulting head angles (deg), absolute
The look deltas are replaced by the Gaussian-smoothed version of their running sum, sampled every --dt seconds,
so the total movement stays the same and the view follows the recorded one, without steps. Wheel notches less than
--zoom-gap apart are one scroll: its total zooms in one eased movement until --zoom-tail after its last notch.
The service angles are replaced by the smoothed angles. The smoothing restarts at each view switch (VIEW_SWITCHES),
so no movement moves into another view. Everything else is copied unchanged.

    uv run --no-project --with numpy python trk_smooth.py camtest1.trk [camtest1-smooth.trk] --sigma 0.25 --zoom-gap 2
    uv run --no-project --with numpy python trk_smooth.py camtest1.trk --dump     list the commands of the track
The output defaults to NAME-smooth.trk beside the input.
"""
import argparse
import collections
import struct
import zipfile

import numpy as np

LOOK_H, LOOK_V, ZOOM, ANGLE_H, ANGLE_V = 2007, 2008, 2009, 2142, 2143
# iCommandView* that change the view (F1..F12 and the like, center, free camera jump, next/previous object)
VIEW_SWITCHES = set(range(7, 22)) | {36, 49, 131, 132, 133, 134, 135, 149, 150, 158, 177, 180, 181, 185, 190, 237}


def parse(b):
    assert b[:3] == b"BIN", "not a BIN stream"
    o, out = 3, []
    while o < len(b):
        t, = struct.unpack_from("<d", b, o)
        typ, seq, n, pad = struct.unpack_from("<IIII", b, o + 8)
        out.append(dict(t=t, typ=typ, seq=seq, pad=pad, payload=b[o + 24:o + 24 + n]))
        o += 24 + n
    assert o == len(b), "trailing bytes"
    return out


def write(recs):
    parts = [b"BIN"]
    for r in recs:
        parts.append(struct.pack("<dIIII", r["t"], r["typ"], r["seq"], len(r["payload"]), r["pad"]))
        parts.append(r["payload"])
    return b"".join(parts)


def action(r):
    """(flag, command, value) of an action record, None for other records."""
    if r["typ"] != 2 or len(r["payload"]) != 16:
        return None
    return struct.unpack(">IId", r["payload"])


def make_action(t, cmd, val, flag=0):
    return dict(t=t, typ=2, seq=-1, pad=0, payload=struct.pack(">IId", flag, cmd, val))


def gauss_smooth(y, sigma, dt):
    """Gaussian smoothing on a uniform grid, ends padded with the end values (keeps start and end)."""
    if sigma <= 0:
        return y.copy()
    n = int(4 * sigma / dt) + 1
    k = np.exp(-0.5 * (np.arange(-n, n + 1) * dt / sigma) ** 2)
    k /= k.sum()
    return np.convolve(np.concatenate([np.full(n, y[0]), y, np.full(n, y[-1])]), k, mode="valid")


def step_on_grid(t_ev, cum_ev, grid, start=0.0):
    """Value of a step function (value cum_ev[i] from t_ev[i] on, start before) at the grid times."""
    i = np.searchsorted(t_ev, grid, side="right")
    return np.where(i > 0, cum_ev[np.maximum(i - 1, 0)], start)


def blend_in(grid, raw, smooth, sigma):
    """Recorded values at the first input, smoothly into the smoothed ones over 4 sigma: the smoothing would otherwise
    move part of the first movement before it, where a replay drops it (the view is set up at its start)."""
    x = np.clip((grid - grid[0]) / (4 * sigma), 0, 1) if sigma > 0 else np.ones_like(grid)
    w = x * x * (3 - 2 * x)
    return raw + w * (smooth - raw)


def smooth_deltas(events, sigma, grid):
    """events: [(t, delta)] -> [(t, delta)] on the grid: differences of the smoothed running sum."""
    t = np.array([e[0] for e in events])
    cum = np.cumsum([e[1] for e in events])
    raw = step_on_grid(t, cum, grid)
    s = blend_in(grid, raw, gauss_smooth(raw, sigma, grid[1] - grid[0]), sigma)
    s[-1] = cum[-1]  # the kernel is cut at 4 sigma: end exactly on the recorded total
    return curve_to_deltas(grid, s)


def zoom_scrolls(events, gap, tail, grid):
    """Mouse wheel: notches less than gap apart are one scroll. Each scroll becomes one eased movement (smoothstep)
    of its total, from its first notch to tail after its last one. Returns [(t, delta)] on the grid."""
    groups, cur = [], [events[0]]
    for e in events[1:]:
        if e[0] - cur[-1][0] <= gap:
            cur.append(e)
        else:
            groups.append(cur)
            cur = [e]
    groups.append(cur)
    s = np.zeros_like(grid)
    for g in groups:
        t0 = g[0][0]
        t1 = max(t0 + 1e-3, min(g[-1][0] + tail, grid[-1]))  # ends within the grid (before a view switch)
        x = np.clip((grid - t0) / (t1 - t0), 0, 1)
        s += sum(e[1] for e in g) * x * x * (3 - 2 * x)
    s[-1] = sum(e[1] for e in events)
    return curve_to_deltas(grid, s), len(groups)


def curve_to_deltas(grid, s):
    """Running sum on the grid -> [(t, delta)]; changes below 1e-9 are carried on, so the total stays exact."""
    d = np.diff(np.concatenate([[0.0], s]))
    # pass on what is below the threshold, so the total stays exact
    out, carry, eps = [], 0.0, 1e-9
    for ti, di in zip(grid, d):
        carry += di
        if abs(carry) > eps:
            out.append((ti, carry))
            carry = 0.0
    if out and abs(carry) > 0:
        out[-1] = (out[-1][0], out[-1][1] + carry)
    return out


def smooth_absolute(events, sigma, grid, min_change):
    t = np.array([e[0] for e in events])
    v = np.array([e[1] for e in events])
    raw = step_on_grid(t, v, grid, start=v[0])
    s = blend_in(grid, raw, gauss_smooth(raw, sigma, grid[1] - grid[0]), sigma)
    out, last = [], None
    for ti, si in zip(grid, s):
        if last is None or abs(si - last) >= min_change:
            out.append((ti, si))
            last = si
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("trk")
    ap.add_argument("out", nargs="?")
    ap.add_argument("--sigma", type=float, default=0.25, help="s, mouse look smoothing (Gaussian sigma)")
    ap.add_argument("--zoom-gap", type=float, default=2.0, help="s, wheel notches closer than this are one scroll")
    ap.add_argument("--zoom-tail", type=float, default=0.4, help="s, a scroll's zoom ends this long after its last notch")
    ap.add_argument("--dt", type=float, default=0.01, help="s, spacing of the generated inputs")
    ap.add_argument("--no-look", action="store_true", help="keep the mouse look as recorded")
    ap.add_argument("--no-zoom", action="store_true", help="keep the zoom as recorded")
    ap.add_argument("--dump", action="store_true", help="list the action commands and exit")
    a = ap.parse_args()

    zin = zipfile.ZipFile(a.trk)
    act = parse(zin.read("track/action"))
    world = parse(zin.read("track/world"))

    if a.dump:
        by = collections.defaultdict(list)
        for r in act:
            f = action(r)
            if f:
                by[f[1]].append((r["t"], f[2]))
        for cmd, ev in sorted(by.items(), key=lambda kv: -len(kv[1])):
            v = [e[1] for e in ev]
            print(f"{cmd:6d} n={len(ev):6d} t={ev[0][0]:8.2f}..{ev[-1][0]:8.2f} value={min(v):.5g}..{max(v):.5g}")
        return
    if not a.out:
        a.out = a.trk[:-4] + "-smooth.trk" if a.trk.lower().endswith(".trk") else a.trk + "-smooth.trk"

    smoothed = set()
    if not a.no_look:
        smoothed |= {LOOK_H, LOOK_V, ANGLE_H, ANGLE_V}
    if not a.no_zoom:
        smoothed.add(ZOOM)
    ev = collections.defaultdict(list)
    keep = []
    for r in act:
        f = action(r)
        if f and f[1] in smoothed and f[0] == 0:
            ev[f[1]].append((r["t"], f[2]))
        else:
            keep.append(r)

    t_end = max(act[-1]["t"], world[-1]["t"])
    # View switches: the smoothing restarts at each, so no movement moves into another view
    breaks = sorted({r["t"] for r in keep if action(r) and action(r)[1] in VIEW_SWITCHES})
    print(f"view switches: {len(breaks)}")
    # the grid sits on the 5 ms model time steps of the recording
    step = 0.005
    dt = max(step, round(a.dt / step) * step)
    new = []
    for cmd, events in ev.items():
        sigma = a.sigma
        out, scrolls = [], 0
        bounds = [-1.0] + breaks + [t_end + 1.0]
        for b0, b1 in zip(bounds[:-1], bounds[1:]):
            seg = [e for e in events if b0 <= e[0] < b1]
            if not seg:
                continue
            t0 = seg[0][0]  # nothing before the first recorded input (blend_in)
            cap = min(t_end, b1 - step)  # done before the next view switch
            t1 = max(t0, min(cap, seg[-1][0] + (a.zoom_tail if cmd == ZOOM else 4 * sigma)))
            grid = np.round(np.arange(np.floor(t0 / step) * step, t1 + dt / 2, dt) / step) * step
            if len(grid) < 2:
                grid = np.array([grid[0], grid[0] + step])
            if cmd == ZOOM:
                part, n = zoom_scrolls(seg, a.zoom_gap, a.zoom_tail, grid)
                scrolls += n
            elif cmd in (ANGLE_H, ANGLE_V):
                part = smooth_absolute(seg, sigma, grid, 0.01)
            else:
                part = smooth_deltas(seg, sigma, grid)
            out += part
        before = sum(e[1] for e in events) if cmd not in (ANGLE_H, ANGLE_V) else None
        after = sum(e[1] for e in out) if before is not None else None
        print(f"{cmd}: {len(events)} -> {len(out)} inputs" + (f" ({scrolls} scrolls)" if cmd == ZOOM else "")
              + (f", sum {before:.6g} -> {after:.6g}" if before is not None else ""))
        new += [make_action(float(t), cmd, float(v)) for t, v in out]

    # merge by time, recorded records first at equal times, then renumber seq over action and world together
    for r in keep:
        r["key"] = (r["t"], 0, r["seq"])
    for r in world:
        r["key"] = (r["t"], 0, r["seq"])
    for i, r in enumerate(new):
        r["key"] = (r["t"], 1, i)
    allrecs = sorted(keep + world + new, key=lambda r: r["key"])
    for i, r in enumerate(allrecs):
        r["seq"] = i
    act_out = [r for r in allrecs if r["typ"] != 3]
    world_out = [r for r in allrecs if r["typ"] == 3]
    assert len(world_out) == len(world)

    with zipfile.ZipFile(a.out, "w") as zout:
        for info in zin.infolist():
            data = zin.read(info.filename)
            if info.filename == "track/action":
                data = write(act_out)
            elif info.filename == "track/world":
                data = write(world_out)
            zout.writestr(info, data, compress_type=info.compress_type)
    print(f"action records {len(act)} -> {len(act_out)}, written {a.out}")


if __name__ == "__main__":
    main()
