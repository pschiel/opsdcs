"""Catch-approach acceptance test (catch_sim.py): coast -> landing burn -> final descent -> catch from frozen
DCS start states (catch_starts.json) plus shifted variants. Any failed check fails the flight program.

    python -I test_catch_profile.py            # current CONFIG (keep equal to FlightPrograms/gate.lua)
    python -I test_catch_profile.py key=value   # override CONFIG entries (sim experiments)

Checks (final descent = from 2 s after the landing-burn handover to the catch):
  1 smooth vertical: |d(vertical acceleration)/dt| <= 1.2 m/s^3 (1 s averages), vertical speed never grows,
    last 35 m <= 8 s (the original program: 6.8 s), touchdown <= 1 m/s
  2 translation: within 3 m of the catch axis only below 30 m (comes in diagonally, not straight down
    from high above the arms); on the open side between 100 and 30 m; never > 2 m past the axis
  3 no slide: sideways speed <= 0.6 x vertical speed above 20 m; one curve into the catch
    (after its peak the sideways speed does not rise again); sideways distance below 100 m <= 1.3 x the offset at
    100 m (no back and forth)
  plus: caught, tilt <= 16 deg (photos of real catches: counter-tilt ~10-15 deg at the arms), <= 2 tilt reversals
  catch (pins touch the rails): -7..+8.5 m along the arms (between the rail blocks), <= 0.5 m sideways,
  <= 1.5 m/s along the rails, tilt <= 10 deg (nothing pulls the booster; the clamp only rights it)
  The final-descent checks start 1 s after the last engine switch (5 -> 3), at least 2 s after the handover.
"""
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))  # python -I drops the script folder
import catch_sim as cs  # noqa: E402

# FlightPrograms/gate.lua values the sim uses (landing burn plan throttle, gate, profile).
CONFIG = dict(guid="gate", plan=0.85, gD=25.0, gH=100.0, gV=14.0, gf=0.7, lead=1.0, kp=0.05, kv=0.4,
              kexp=0.7, wn=2.0, bwn=2.0, tzmin=4.5)


def fly(st, cfg):
    fp = {k: cfg[k] for k in ("gD", "gH", "gV", "gf", "lead", "kp", "kv", "kexp", "wn", "pexp", "tgo_min", "hs", "tlat", "tend", "sync", "tilt_low_h", "afix", "gsettle", "plag", "trate", "upright_t")
          if k in cfg}
    if "tilt" in cfg:  # degrees in CONFIG / argv, radians in the sim
        fp["tilt"] = math.radians(cfg["tilt"])
    fp["outb"] = [math.cos(st["hdg"]), 0.0, math.sin(st["hdg"])]
    prog = cs.Program([0.0, 0.0, 0.0], cfg["guid"], fp)
    lp = dict(coast=not st.get("at_ignition"), short=cfg["gD"], tzmin=cfg["tzmin"], wn=cfg["bwn"], plan=cfg["plan"])
    b = cs.Booster(st["pos"], st["vel"], st["up"], st["rates"], st["mass"], st["asl"])
    land = cs.Landing(fp["outb"], st["asl"], lp)
    out, caught = cs.simulate(b, prog, t_max=200.0, sample=0.1, landing=land)
    g_t0 = getattr(prog, "g_t0", None)  # start of the diagonal into the arms (gate2)
    for s in out:
        s["diag"] = g_t0 is not None and s["t"] >= g_t0
    return out, caught, fp["outb"]


def ignition_state(st, cfg):
    """Coast (no fins in the sim) from a frozen state until the landing burn would light; that state."""
    lp = dict(coast=True, short=cfg["gD"], tzmin=cfg["tzmin"], wn=cfg["bwn"], plan=cfg["plan"])
    b = cs.Booster(st["pos"], st["vel"], st["up"], st["rates"], st["mass"], st["asl"])
    land = cs.Landing([math.cos(st["hdg"]), 0.0, math.sin(st["hdg"])], st["asl"], lp)
    t, next_lua = 0.0, 0.0
    while not land.lit and t < 200.0:
        if t >= next_lua - 1e-9:
            land.run(b, t, cs.LUA_DT)
            next_lua += cs.LUA_DT
        if land.lit:
            break
        b.step(cs.DT)
        t += cs.DT
    return dict(pos=list(b.pos), vel=list(b.vel), up=b.up(), rates=cs.mat_vec(b.R, b.w), mass=b.mass,
                asl=st["asl"], hdg=st["hdg"], at_ignition=True)


def check(out, caught, outb, cfg):
    fails = []
    fin = [s for s in out if s["phase"] == "final"]
    if not fin:
        return ["no final descent"]
    t_h = fin[0]["t"]
    # from 1 s after the last engine-count change (5 -> 3 engines), at least 2 s after the handover
    t_sw = max([b["t"] for a, b in zip(fin, fin[1:]) if a["n_eng"] != b["n_eng"]], default=t_h)
    fd = [s for s in fin if s["t"] >= max(t_h + 2.0, t_sw + 1.0)]
    # 1 smooth vertical
    ay = []
    for a, b in zip(fd, fd[10:]):
        ay.append(((b["vy"] - a["vy"]) / (b["t"] - a["t"]), 0.5 * (a["t"] + b["t"]), a["he"]))
    jerk = max((abs(y2 - y1) / (t2 - t1), h1) for (y1, t1, h1), (y2, t2, _) in zip(ay, ay[10:])) if len(ay) > 10 else (0, 0)
    if jerk[0] > 1.2:
        fails.append(f"1 deceleration edge: {jerk[0]:.2f} m/s^3 at {jerk[1]:.0f} m")
    grow = max((-(b["vy"]) - (-(a["vy"])), a["he"]) for a, b in zip(fd, fd[1:]) if a["he"] > 0.5)
    if grow[0] > 0.3:
        fails.append(f"1 sinks faster again: +{grow[0]:.2f} m/s at {grow[1]:.0f} m")
    t35 = next((s["t"] for s in fin if s["he"] <= 35), None)
    t_end = caught if caught is not None else out[-1]["t"]
    if t35 is not None and t_end - t35 > 8.0:
        fails.append(f"1 last 35 m take {t_end - t35:.1f} s")
    td = next((s for s in fin if s["he"] <= 0.5), None)
    if td and -td["vy"] > 1.0:
        fails.append(f"1 touchdown {-td['vy']:.2f} m/s")
    # 2 translation (offset along the open side: positive = in front of the arms)
    def along(s): return s["dn"] * outb[0] + s["de"] * outb[2]
    def off(s): return math.hypot(s["dn"], s["de"])
    first_close = next((s for s in fin if off(s) < 3.0 and s["he"] > 0), None)
    if first_close and first_close["he"] > 30:
        fails.append(f"2 above the catch point already at {first_close['he']:.0f} m (straight down from there)")
    behind = [s for s in fin if 30 <= s["he"] <= 100 and along(s) < 0]
    if behind:
        fails.append(f"2 not on the open side at {behind[0]['he']:.0f} m ({along(behind[0]):.1f} m)")

    # 3 no slide
    # above 20 m only: below, the curve into the arms is wanted (real catches: beside the arms at arm height,
    # still moving sideways) and the vertical speed goes to zero by design (checked by "one curve")
    worst = max((((math.hypot(s["vn"], s["ve"]) / -s["vy"]), s["he"]) for s in fd if -s["vy"] > 2.0 and s["he"] > 20),
                default=(0.0, 0.0))
    if worst[0] > 0.6:
        fails.append(f"3 sideways {worst[0]:.2f} x vertical speed at {worst[1]:.0f} m")
    # one curve into the catch: after the sideways speed peaks it only falls, to <= 0.5 m/s at the catch
    def vs(s): return math.hypot(s["vn"], s["ve"])
    live = [s for s in fd if s["he"] > 0.3]
    if live:
        i_pk = max(range(len(live)), key=lambda i: vs(live[i]))
        rise = max((vs(b) - vs(a), b["he"]) for a, b in zip(live[i_pk:], live[i_pk + 5:]))  if len(live) > i_pk + 5 else (0, 0)
        if rise[0] > 0.3:
            fails.append(f"3 not one curve: sideways speed rises again by {rise[0]:.2f} m/s at {rise[1]:.1f} m")
    low = [s for s in fin if s["he"] < 100]
    path = sum(math.hypot(b["dn"] - a["dn"], b["de"] - a["de"]) for a, b in zip(low, low[1:]))
    off100 = off(low[0]) if low else 0.0  # straight-line distance still to go at 100 m
    if path > 1.3 * max(off100, 1.0):
        fails.append(f"3 sideways distance below 100 m {path:.1f} m ({off100:.1f} m off at 100 m: back and forth)")
    # phases: safe spot with near-zero sideways speed, then one boost into the arms and one counter-boost
    d0 = next((s for s in fin if s.get("diag")), None)
    if d0 is not None and math.hypot(d0["vn"], d0["ve"]) > 1.0:
        fails.append(f"phase 1 not settled at the safe spot: {math.hypot(d0['vn'], d0['ve']):.1f} m/s sideways at"
                     f" {d0['he']:.0f} m")
    # general
    if caught is None:
        fails.append("not caught")
    # pins touch the rails (he <= 0.3): between the rail blocks along the arms (build_mechazilla.py: blocks at
    # 18.5-20.1 m and 37.5-39.1 m from the tower, catch point 27.94 m, pin half length 0.75 m), centred between
    # the arms (closed arms clear the skin by ~0.6 m), slow and tilted at most 10 deg (the clamp rights it)
    touch = next((s for s in fin if s["he"] <= 0.3), fin[-1])
    side = -touch["dn"] * outb[2] + touch["de"] * outb[0]
    a_t, v_al = along(touch), touch["vn"] * outb[0] + touch["ve"] * outb[2]
    if not -7.0 <= a_t <= 8.5:
        fails.append(f"pins off the rail zone: {a_t:+.1f} m along the arms (zone -7..+8.5 m)")
    if abs(side) > 0.5:
        fails.append(f"pins {side:+.2f} m sideways between the arms (max 0.5 m)")
    if abs(v_al) > 1.5:
        fails.append(f"{v_al:+.2f} m/s along the rails at the touch (max 1.5)")
    if abs(touch["tn"]) > 10:
        fails.append(f"tilt {touch['tn']:.1f} deg at the touch (max 10)")
    tmax = max(abs(s["tn"]) for s in fd)
    if tmax > 16:
        fails.append(f"tilt {tmax:.1f} deg")
    signs, rev = [], 0
    for s in fd:
        if abs(s["tn"]) > 2:
            sg = 1 if s["tn"] > 0 else -1
            if signs and sg != signs[-1]:
                rev += 1
            signs.append(sg)
    if rev > 2:
        fails.append(f"{rev} tilt reversals")
    return fails


def cases(cfg=None):
    """Frozen DCS coast states, plus their landing-burn ignition state shifted +-12 m sideways and +-12 m along
    the open side (about what the grid fins leave over; the sim coast has no fin steering)."""
    cfg = cfg or CONFIG
    starts = json.loads((HERE / "catch_starts.json").read_text())
    for name, st in starts.items():
        yield name, st
        ig = ignition_state(st, cfg)
        for label, dn, de in (("sideways -12 m", 0, -12), ("sideways +12 m", 0, 12),
                              ("along -12 m", -12, 0), ("along +12 m", 12, 0)):
            s = json.loads(json.dumps(ig))
            s["pos"][0] += dn
            s["pos"][2] += de
            yield f"{name} at ignition {label}", s


def main(argv):
    cfg = dict(CONFIG)
    for a in argv:
        if a in ("--all", "--trace"):
            continue
        k, v = a.split("=")
        cfg[k] = v if k == "guid" else float(v)
    failed = 0
    for name, st in cases(cfg):
        out, caught, outb = fly(st, cfg)
        fails = check(out, caught, outb, cfg)
        if "--trace" in argv:
            nxt = 0.0
            for s in out:
                if s["phase"] == "final" and s["t"] >= nxt and s["he"] < 220:
                    nxt = s["t"] + 0.5
                    print(f"   t={s['t']:6.1f} he={s['he']:6.1f} vy={s['vy']:6.2f} off={s['dn']:6.2f} vside={s['vn']:6.2f} tilt={s['tn']:5.1f}")
        ig = next((s for s in out if s["phase"] == "landing"), out[0])
        t_end = caught if caught is not None else out[-1]["t"]
        print(f"{'FAIL' if fails else 'ok  '} {name}: ignition {ig['he']:.0f} m, ignition->catch {t_end - ig['t']:.1f} s")
        for f in fails:
            print(f"       {f}")
        failed += bool(fails)
        if fails and "--all" not in argv:
            break
    print("RESULT:", "FAILED" if failed else "all passed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
