"""gunnery-stand: scripted Combined Arms gunnery against units in a running SP mission (opsdcs-api).

  python gunnery.py load                          load gunnery-hook.lua (hook state) and gunnery-sse.lua (SSE)
  python gunnery.py enter UNIT fwd,up,right [dist] [dx,dy,dz]  respawn the vehicle dist m from that body point along body direction (default 1,0,0 = ahead), jump in, gunner view
  python gunnery.py aim UNIT fwd,up,right         closed-loop aim at the body point
  python gunnery.py burst N                       fire exactly N rounds, print hits
  python gunnery.py shoot UNIT N p1 [p2 ...]      aim at each body point and fire N rounds, print hits per point
  python gunnery.py shot NAME                     screenshot to Saved Games/DCS/ScreenShots/NAME.jpg
  python gunnery.py state UNIT                    target draw args and life
  python gunnery.py mouse                         toggle clickable mouse (Alt+C); frees the cursor captured by the CA gunner view
  python gunnery.py lane RUN.lua fwd,up,right N [--vehicle GunneryStand-M2] [--dir 0,0,1] [--dist 40] [--hot [--watch S]] [--shot NAME]
                    [--delay 30] [--args 152,213]
      one X-ray lane test: restart the mission with RUN.lua (spawns GT1-1 parked), load, configure GUN, optionally
      start the target's engines (--hot), enter, fire N rounds 30 s after the spawn, print hits, events, life and
      args; without --hot, send Start afterwards, wait 45 s and print again. Exit 2: restart failed, 3: DCS crashed.
"""
import json
import pathlib
import subprocess
import sys
import time

CTRL = str(pathlib.Path.home() / ".agents/skills/dcs/scripts/dcs_control.py")
HERE = pathlib.Path(__file__).resolve().parent


LOG = pathlib.Path.home() / "Saved Games/DCS/Logs/dcs.log"


def crash_info():
    """Return the crash header from dcs.log when DCS crashed, else None."""
    try:
        tail = LOG.read_text(encoding="utf-8", errors="ignore").splitlines()[-400:]
    except OSError:
        return None
    for i, line in enumerate(tail):
        if "try to write dump information" in line:
            return "\n".join(l for l in tail[i:i + 12] if "EDCORE" in l)
    return None


def run(*args):
    p = subprocess.run([sys.executable, CTRL, *args], capture_output=True, text=True)
    if p.returncode:
        crash = crash_info()
        if crash:
            print("DCS CRASHED:\n" + crash, file=sys.stderr)
            raise SystemExit(3)
        raise SystemExit(f"dcs_control {' '.join(args)}: {p.stdout}{p.stderr}")
    return p.stdout.strip()


def lua(code, env="sse"):
    return json.loads(run("lua", "--env", env, "--code", code))


def vec(s):
    return [float(v) for v in s.split(",")]


def load():
    print(lua("return dofile('%s')" % (HERE / "gunnery-hook.lua").as_posix(), "opsdcs"))
    print(lua("return dofile('%s')" % (HERE / "gunnery-sse.lua").as_posix()))


def enter(unit, off, dist=60, direction=(1, 0, 0)):
    print(lua("return GUN.place('%s', {%f, %f, %f}, %f, {%f, %f, %f})" % (unit, *off, dist, *direction)))
    time.sleep(1)
    run("api", "POST", "/view/ground")
    time.sleep(1)
    lua("LoSetCommand(192) return 1", "export")  # iCommandPlaneJump: jump into the viewed unit
    time.sleep(2)
    lua("LoSetCommand(7) return 1", "export")  # iCommandViewCockpit: gunner
    time.sleep(1)
    print("player:", lua("local u = Unit.getByName('CA Gun-1') return u and tostring(u:getPlayerName()) or 'none'"))


def aim(unit, off):
    w = lua("return GUN.point('%s', {%f, %f, %f})" % (unit, *off))
    lua("return CAGUN.aim({ x = %f, y = %f, z = %f })" % (w["x"], w["y"], w["z"]), "opsdcs")
    t0 = time.time()
    while time.time() - t0 < 90:
        time.sleep(0.5)
        s = lua("return CAGUN.aimState", "opsdcs")
        if s != "aiming":
            return s
    return "aim wait timeout"



def wait_spawn(unit, seconds=30.0):
    """Units take no damage for ~27.6 s after spawning; wait until `seconds` after its S_EVENT_BIRTH (default: mission start)."""
    while True:
        left = lua("return %f - (timer.getTime() - ((GUN.spawnT or {})['%s'] or 0))" % (seconds, unit))
        if left <= 0:
            return
        time.sleep(min(left, 2.0))

def burst(n):
    lua("return GUN.burst(%d)" % n)
    s = {}
    for _ in range(400):
        time.sleep(0.25)
        s = lua("return GUN.burstState")
        if s.get("done"):
            break
    time.sleep(1.5)  # hit events arrive after the bullets' flight
    return s.get("fired"), lua("return GUN.take()") or []


def shot(name):
    name = name.replace(".", "_")  # DCS writes an empty file for basenames with dots
    run("api", "POST", "/screenshot", "--json", f"basename={name}")
    time.sleep(2)


def take():
    """Print and return the queued hit/event lines from gunnery-sse.lua."""
    lines = lua("return GUN.take()") or []
    for line in lines:
        print("  ", line)
    return lines


def lane(argv):
    """One X-ray lane test on a fresh mission; see the module docstring for options."""
    import argparse
    p = argparse.ArgumentParser(prog="gunnery.py lane")
    p.add_argument("run", help="SSE spawn script for the mission restart (spawns GT1-1 parked)")
    p.add_argument("point", help="body point fwd,up,right")
    p.add_argument("rounds", type=int)
    p.add_argument("--vehicle", default="GunneryStand-M2")
    p.add_argument("--dir", default="0,0,1", help="firing side as body direction (default 0,0,1 = from the right)")
    p.add_argument("--dist", type=float, default=40)
    p.add_argument("--hot", action="store_true", help="start the target's engines before firing")
    p.add_argument("--shot", help="screenshot basename (NAME-a after firing, NAME-b after the cold Start)")
    p.add_argument("--watch", type=float, default=0, help="with --hot: wait this many seconds after firing, then "
                   "print events, life and args again")
    p.add_argument("--delay", type=float, default=30, help="fire this many seconds after the target spawned "
                   "(default 30: AI ground spawns take no damage for ~27.6 s; slow engine starts need more)")
    p.add_argument("--args", default="152,213", help="target damage args logged per hit and after firing "
                   "(default 152,213 = debug-mod body and right outer wing)")
    # argparse reads "-1.0,1.6,0.6" as an option; a leading space keeps negative vectors positional
    o = p.parse_args([" " + a if a[:1] == "-" and a[1:2].isdigit() else a for a in argv])
    args = "{ %s }" % ", ".join(str(int(x)) for x in o.args.split(","))

    def life(label):
        """Lua: label, unit life and the logged damage args of GT1-1."""
        return ("local u = Unit.getByName('GT1-1') if not u then return 'gone' end "
                "local o = { '" + label + " life ' .. string.format('%.1f', u:getLife()) } "
                "for _, a in ipairs(" + args + ") do o[#o + 1] = string.format('%d=%.2f', a, "
                "u:getDrawArgumentValue(a)) end return table.concat(o, ' ')")
    try:
        run("mission", "restart", "--lua", o.run, "--unpause")
    except SystemExit as e:
        if e.code == 3:
            raise
        print("ABORT: mission restart failed (DCS down or crashed)")
        raise SystemExit(2)
    time.sleep(3)
    load()
    lua("GUN.vehicle = '%s' GUN.burstTimeout = 30 GUN.args = %s GUN.watch = { ['GT1-1'] = true } return 1"
        % (o.vehicle, args))
    if o.hot:
        lua("Group.getByName('GT1'):getController():setCommand({ id = 'Start', params = {} }) return 1")
    enter("GT1-1", vec(o.point), o.dist, vec(o.dir))
    wait_spawn("GT1-1", o.delay)
    s = aim("GT1-1", vec(o.point))
    fired, hits = burst(o.rounds)
    print(f"{o.point}: {s}; fired {fired}, hits {len(hits)}")
    for h in hits:
        print("  ", h)
    time.sleep(3)
    if o.shot:
        shot(o.shot + "-a")
    take()
    if o.hot:
        print(lua(life("after firing:")))
        if o.watch:
            time.sleep(o.watch)
            take()
            print(lua(life("after %g s watch:" % o.watch)))
        return
    print(lua("local g = Group.getByName('GT1') if not g then return 'gone' end "
              "g:getController():setCommand({ id = 'Start', params = {} }) return 'start sent'"))
    time.sleep(45)
    if o.shot:
        shot(o.shot + "-b")
    print(lua(life("after Start:")))
    take()


def main():
    a = sys.argv[1:]
    if not a:
        print(__doc__)
    elif a[0] == "lane":
        lane(a[1:])
    elif a[0] == "load":
        load()
    elif a[0] == "enter":
        enter(a[1], vec(a[2]), float(a[3]) if len(a) > 3 else 60, vec(a[4]) if len(a) > 4 else (1, 0, 0))
    elif a[0] == "aim":
        print(aim(a[1], vec(a[2])))
    elif a[0] == "burst":
        fired, hits = burst(int(a[1]))
        print("fired", fired)
        for h in hits:
            print("  ", h)
    elif a[0] == "shoot":
        wait_spawn(a[1])
        for p in a[3:]:
            s = aim(a[1], vec(p))
            fired, hits = burst(int(a[2]))
            print(f"{p}: {s}; fired {fired}, hits {len(hits)}")
            for h in hits:
                print("  ", h)
    elif a[0] == "break":
        # break UNIT fwd,up,right ARG [max_rounds] [burst]: bursts until draw arg ARG >= 0.999 or max rounds
        unit, p, arg = a[1], vec(a[2]), int(a[3])
        max_rounds, size = int(a[4]) if len(a) > 4 else 200, int(a[5]) if len(a) > 5 else 5
        fired_total, hits_total = 0, 0
        print(aim(unit, p))
        wait_spawn(unit)
        while fired_total < max_rounds:
            fired, hits = burst(size)
            fired_total += fired or 0
            hits_total += len(hits)
            v = lua("local u = Unit.getByName('%s') return u and u:getDrawArgumentValue(%d) or -1" % (unit, arg))
            print(f"rounds {fired_total:3d} hits {hits_total:3d} arg{arg}={v:.3f} {lua('return GUN.state(%r)' % unit)}")
            if v >= 0.999 or v < 0:
                break
            if not fired:
                print("no rounds fired (ammo?)")
                break
    elif a[0] == "mouse":
        lua("LoSetCommand(363) return 1", "export")  # iCommandCockpitClickModeOnOff (Alt+C): frees/captures the cursor
    elif a[0] == "shot":
        shot(a[1])
    elif a[0] == "state":
        print(lua("return GUN.state('%s')" % a[1]))


if __name__ == "__main__":
    main()
