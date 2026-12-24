"""camcontrol command line (wraps the dcs skill's dcs_control.py).

User data: Saved Games/DCS/camcontrol/{scenes,keys,recordings} (CAMCONTROL_DATA overrides); scenes not found
there come from the repository's scenes/ folder.

    python cam.py scene NAME          fresh start of the scene's mission/track, then run scene NAME
    python cam.py run NAME            run scenes/NAME.scene in the running mission (no restart)
    python cam.py stop                stop the scene (the camera stays where it is)
    python cam.py status              current scene line, scene time, events
    python cam.py load                (re)load camcontrol.lua into the hook (after edits or a DCS restart)
    python cam.py rec [UNIT]          record the camera relative to UNIT (default: own aircraft)
    python cam.py save NAME           stop recording, save recordings/NAME.csv (in the data folder)
    python cam.py smooth NAME [...]   recordings/NAME.csv -> recordings/NAME.lua (extra args: smooth_path.py)
    python cam.py trk-smooth TRACK [OUT] [...]   smooth mouse look and zoom in a track's inputs -> TRACK-smooth.trk
                                      (TRACK: path or name in Saved Games/DCS/Tracks; extra args: trk_smooth.py)
"""
import os
import shlex
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]          # Scripts/camcontrol (code, example scenes)
DATA = Path(os.environ.get("CAMCONTROL_DATA", Path.home() / "Saved Games/DCS/camcontrol"))  # = lfs.writedir() .. "camcontrol/"
REPO = ROOT.parents[1]
DCS = Path.home() / ".agents/skills/dcs/scripts/dcs_control.py"


def p(path):
    return Path(path).as_posix()


def dcs(*args):
    r = subprocess.run([sys.executable, str(DCS), *args])
    if r.returncode:
        sys.exit(r.returncode)


def hook(code):
    dcs("lua", "--env", "opsdcs", "--code", code)


def load():
    hook(f"_G.CamcontrolBasedir = [[{p(ROOT)}/]] return dofile([[{p(ROOT / 'camcontrol.lua')}]])")


def header(name):
    """mission/track header lines of a scene: {'mission': [path, 'lua=...'], ...}"""
    out = {}
    path = DATA / "scenes" / f"{name}.scene"
    if not path.exists():
        path = ROOT / "scenes" / f"{name}.scene"
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        word, _, rest = line.partition(" ")
        if word in ("mission", "track"):
            out[word] = shlex.split(rest)
    return out


def resolve(path):
    q = Path(path)
    for base in (ROOT, REPO, Path.home() / "Saved Games/DCS/Tracks"):
        if (base / q).exists():
            return base / q
    return q


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return
    cmd, args = argv[0], argv[1:]
    if cmd == "scene":
        name = args[0]
        h = header(name)
        if "mission" in h:
            miz, opts = h["mission"][0], dict(o.split("=", 1) for o in h["mission"][1:])
            extra = ["--lua", p(resolve(opts["lua"]))] if "lua" in opts else []
            dcs("mission", "start", p(resolve(miz)), *extra, "--unpause")
        elif "track" in h:
            dcs("mission", "start", p(resolve(h["track"][0])), "--unpause")
        load()
        hook(f"return Cam.run('{name}')")
    elif cmd == "run":
        load()
        hook(f"return Cam.run('{args[0]}')")
    elif cmd == "stop":
        hook("return Cam.stop()")
    elif cmd == "status":
        hook("return CamScene.status()")
    elif cmd == "load":
        load()
    elif cmd == "rec":
        unit = args[0] if args else "self"
        hook(f"return CamRecord.start('{unit}')")
    elif cmd == "save":
        (DATA / "recordings").mkdir(parents=True, exist_ok=True)
        hook(f"return CamRecord.save([[{p(DATA / 'recordings' / (args[0] + '.csv'))}]])")
    elif cmd == "smooth":
        name, extra = args[0], args[1:]
        rec = DATA / "recordings"
        subprocess.run(["uv", "run", "--no-project", "--with", "numpy", "--with", "matplotlib", "python",
                        str(ROOT / "tools" / "smooth_path.py"), str(rec / f"{name}.csv"), str(rec / f"{name}.lua"),
                        *extra], check=True)
    elif cmd == "trk-smooth":
        trk = args[0] if args[0].lower().endswith(".trk") else args[0] + ".trk"
        subprocess.run(["uv", "run", "--no-project", "--with", "numpy", "python",
                        str(ROOT / "tools" / "trk_smooth.py"), str(resolve(trk)), *args[1:]], check=True)
    else:
        print(__doc__)
        sys.exit(1)


main(sys.argv[1:])
