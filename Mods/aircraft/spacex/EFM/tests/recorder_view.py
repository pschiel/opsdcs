"""Look at an EFM flight recorder file (Saved Games/DCS/Logs/spacex/flight_*.csv, one line per DCS frame).

Usage: python recorder_view.py [file] [--around damage|pin|post|end] [--before S] [--after S] [--every N]
Without a file: the newest recording. --around picks the event: first damage (default if any), first pin
contact, first base-post contact, or the end of the file; prints the frames from --before s ahead of it to
--after s after it, every N-th frame.
"""
import csv
import math
import sys
from pathlib import Path


def arg(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


files = sorted((Path.home() / "Saved Games/DCS/Logs/spacex").glob("flight_*.csv"))
path = Path(sys.argv[1]) if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else files[-1]
rows = [r for r in csv.DictReader(path.open()) if None not in r.values() and r.get("dbg8") not in (None, "")]
f = lambda r, k: float(r[k])
print(f"{path.name}: {len(rows)} frames, t {f(rows[0], 't'):.2f}..{f(rows[-1], 't'):.2f} s, "
      f"dt median {sorted(f(r, 'dt') for r in rows)[len(rows) // 2] * 1000:.2f} ms")

events = {
    "damage": next((i for i, r in enumerate(rows) if int(r["damage"]) > 0), None),
    "pin": next((i for i, r in enumerate(rows) if f(r, "pin_l") > 0 or f(r, "pin_r") > 0), None),
    "post": next((i for i, r in enumerate(rows) if max(f(r, "post0"), f(r, "post1"), f(r, "post2")) > 0
                  and f(r, "t") > 5), None),
    "end": len(rows) - 1,
}
for k, v in events.items():
    if v is not None and k != "end":
        print(f"first {k}: frame {v} t={f(rows[v], 't'):.4f}")
which = arg("--around", "damage" if events["damage"] is not None else "end")
i0 = events[which]
if i0 is None:
    sys.exit(f"no {which} event")
t0 = f(rows[i0], "t")
before, after, every = float(arg("--before", "2")), float(arg("--after", "0.5")), int(arg("--every", "1"))
print(f"around {which} at t={t0:.4f}")
print("   t       ph  y        vx     vy     vz    tilt   thr  eng  Fy(MN)  post0..2(MN)        pin_l  pin_r(MN)  dmg")
for k, r in enumerate(rows):
    t = f(r, "t")
    if t < t0 - before or t > t0 + after or k % every:
        continue
    tilt = math.degrees(math.acos(max(-1.0, min(1.0, f(r, "up_y")))))
    eng = int(r["lit_c"]) + int(r["lit_i"]) + int(r["lit_o"])
    print(f"{t:9.4f} {r['phase']:>2} {f(r, 'y'):8.2f} {f(r, 'vx'):6.2f} {f(r, 'vy'):6.2f} {f(r, 'vz'):6.2f} "
          f"{tilt:5.2f} {f(r, 'throttle'):5.2f} {eng:3d} {f(r, 'Fy') / 1e6:6.2f}  "
          f"{f(r, 'post0') / 1e6:5.2f} {f(r, 'post1') / 1e6:5.2f} {f(r, 'post2') / 1e6:5.2f}   "
          f"{f(r, 'pin_l') / 1e6:5.2f} {f(r, 'pin_r') / 1e6:5.2f}   {r['damage']}")
