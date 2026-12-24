#!/usr/bin/env python3
"""Install DCS skills and reference resources. Requires only Python and, for checkouts, Git.

    python setup_dcs.py status [--fetch] [--saved-games DIR]
    python setup_dcs.py skills {agents|claude|all} [--dest DIR]
    python setup_dcs.py resource NAME [NAME ...] [--saved-games DIR]
    python setup_dcs.py hook [--update] [--saved-games DIR]
    python setup_dcs.py f22-build [--saved-games DIR]
    python setup_dcs.py f22-zip [--saved-games DIR]

Existing resources and hooks are skipped. `skills` replaces only skills present in this repository.
"""

import argparse
import importlib.util
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import urllib.request
import zipfile

SKILLS_ROOT = Path(__file__).resolve().parents[2]

SKILL_TARGETS = {"agents": Path(".agents/skills"), "claude": Path(".claude/skills")}

CHECKOUTS = {
    "f22": ("https://github.com/grinnellidesigns/f-22a", "Mods/aircraft/f-22a"),
    "modding-guide": ("https://github.com/DCS-OpenSource/dcs-opensource-modding-guide",
                      "Docs/dcs-opensource-modding-guide"),
    "mist": ("https://github.com/mrSkortch/MissionScriptingTools", "Scripts/MissionScriptingTools"),
    "moose": ("https://github.com/FlightControl-Master/MOOSE", "Scripts/MOOSE"),
    "moose-include": ("https://github.com/FlightControl-Master/MOOSE_INCLUDE", "Scripts/MOOSE_INCLUDE"),
}
A4E_URL = "https://github.com/Community-A-4E/community-a4e-c"
LANCASTER_URL = "https://www.tallboy-sims.com/latest/AI_Lancaster_RC16.zip"
F22_ZIP_URL = "https://github.com/grinnellidesigns/f-22a/releases/download/v2.1.0/f-22a.zip"
VS_CMAKE = Path("C:/Program Files/Microsoft Visual Studio/2022/Community/Common7/IDE/"
                "CommonExtensions/Microsoft/CMake/CMake/bin/cmake.exe")
RESOURCE_NAMES = sorted([*CHECKOUTS, "a4e", "lancaster"])


def default_saved_games():
    return Path(os.environ.get("USERPROFILE") or Path.home()) / "Saved Games" / "DCS"


def remove_tree(path):
    # Git marks its object files read-only, which blocks deletion on Windows.
    for root, _, files in os.walk(path):
        for name in files:
            os.chmod(Path(root) / name, stat.S_IWRITE | stat.S_IREAD)
    shutil.rmtree(path)


SKILL_IGNORE = ("__pycache__",)
SKILL_IGNORE_SUFFIXES = (".sqlite", ".sqlite-journal", ".sqlite-wal", ".sqlite-shm")


def skill_ignored(name):
    return name in SKILL_IGNORE or name.endswith(SKILL_IGNORE_SUFFIXES)


def sync_tree(source, target):
    """Make target match source in place: copy new or changed files, delete removed ones.
    The skill folders stay in place, so an agent watching them only sees file changes."""
    changed = 0
    target.mkdir(parents=True, exist_ok=True)
    for entry in sorted(target.iterdir()):
        if not (source / entry.name).exists() or skill_ignored(entry.name):
            changed += 1
            if entry.is_dir() and not entry.is_symlink():
                remove_tree(entry)
            else:
                entry.unlink()
    for entry in sorted(source.iterdir()):
        if skill_ignored(entry.name):
            continue
        destination = target / entry.name
        if entry.is_dir():
            if destination.exists() and not destination.is_dir():
                destination.unlink()
            changed += sync_tree(entry, destination)
            continue
        if destination.is_dir():
            remove_tree(destination)
        info = entry.stat()
        if destination.exists():
            current = destination.stat()
            if current.st_size == info.st_size and int(current.st_mtime) == int(info.st_mtime):
                continue
        shutil.copy2(entry, destination)
        changed += 1
    return changed


def run(command, cwd=None):
    print("running:", " ".join(str(part) for part in command), flush=True)
    subprocess.run([str(part) for part in command], cwd=cwd, check=True)


def clone(url, destination):
    if shutil.which("git") is None:
        raise SystemExit("git was not found; install it first")
    destination.parent.mkdir(parents=True, exist_ok=True)
    run(["git", "clone", url, destination])


def extract_zip_url(url, destination):
    destination.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination, prefix="download-") as temp:
        archive = Path(temp) / "download.zip"
        print("downloading:", url, flush=True)
        with urllib.request.urlopen(url) as response, archive.open("wb") as output:
            shutil.copyfileobj(response, output)
        with zipfile.ZipFile(archive) as contents:
            contents.extractall(destination)


def install_a4e(destination):
    # The mod is nested at A-4E-C/A-4E-C; entry.lua must end up directly under Mods/aircraft/A-4E-C.
    missing = [name for name in ("requests", "setuptools") if importlib.util.find_spec(name) is None]
    if missing:
        raise SystemExit(f"A-4E-C's get_binaries.py needs these packages; run: "
                         f"python -m pip install {' '.join(missing)}")
    checkout = destination.with_name(destination.name + "-checkout")
    if checkout.exists():
        raise SystemExit(f"{checkout} already exists; remove it and retry")
    clone(A4E_URL, checkout)
    run([sys.executable, "get_binaries.py"], cwd=checkout)
    shutil.move(str(checkout / "A-4E-C"), str(destination))
    remove_tree(checkout)


def cmd_skills(args):
    if args.dest and args.target == "all":
        raise SystemExit("--dest needs a single target, not all")
    if args.target == "all":
        install_all_skills()
        return
    destination = (args.dest or Path.home() / SKILL_TARGETS[args.target]).resolve()
    if destination == SKILLS_ROOT:
        raise SystemExit("run this script from the repository, not from an installed skill copy")
    destination.mkdir(parents=True, exist_ok=True)
    sources = sorted(path for path in SKILLS_ROOT.iterdir()
                     if path.is_dir() and (path.name == "dcs" or path.name.startswith("dcs-")))
    changed = sum(sync_tree(source, destination / source.name) for source in sources)
    print(f"installed {len(sources)} skills to {destination} ({changed} files changed)", flush=True)


def install_all_skills():
    # Skill folders are updated in place (sync_tree); deleting a folder an agent watches can crash
    # the agent and kill its shell. Detached workers still finish every folder if this process dies.
    if os.name == "nt":
        detach = {"creationflags": subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP}
    else:
        detach = {"start_new_session": True}
    workers = [subprocess.Popen([sys.executable, __file__, "skills", target], stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, errors="replace", **detach)
               for target in sorted(SKILL_TARGETS)]
    failed = False
    for worker in workers:
        output, _ = worker.communicate()
        print(output, end="", flush=True)
        failed = failed or worker.returncode != 0
    if failed:
        raise SystemExit("installing skills failed")


def cmd_resource(args):
    for name in args.names:
        if name in CHECKOUTS:
            url, relative = CHECKOUTS[name]
            destination = args.saved_games / relative
        elif name == "a4e":
            destination = args.saved_games / "Mods/aircraft/A-4E-C"
        else:
            destination = args.saved_games / "Mods/aircraft/AI_Lancaster"
        if destination.exists():
            print(f"skipped {name}: {destination} already exists")
            continue
        if name in CHECKOUTS:
            clone(url, destination)
        elif name == "a4e":
            install_a4e(destination)
        else:
            extract_zip_url(LANCASTER_URL, destination.parent)
        print(f"installed {name}: {destination}")


TOOLS = [("pwsh", "--version"), ("python", "--version"), ("rg", "--version"), ("git", "--version"),
         ("jq", "--version"), ("7z", None), ("lua-language-server", "--version"), ("texconv", None)]
PACKAGES = ["psutil", "pypdfium2", "requests", "setuptools", "PIL"]
ENV_VARS = ["OPSDCS_ROOT", "DCS_GAME_ROOT", "DCS_SERVER_ROOT", "PYTHONUTF8"]
DEBUG_LOG_LINE = 'log.set_output("dcs", "", log.ALL, log.FULL)'


def tool_version(name, flag):
    path = shutil.which(name)
    if path is None:
        return "missing"
    if flag is None:
        return "installed"
    try:
        out = subprocess.run([path, flag], capture_output=True, text=True, errors="replace", timeout=15)
        lines = (out.stdout or out.stderr).strip().splitlines()
        return lines[0] if lines else "installed"
    except (OSError, subprocess.SubprocessError):
        return "installed"


def skill_drift(source, target):
    """Number of files that differ, are missing or are extra; read-only."""
    count = sum(1 for entry in target.iterdir()
                if not (source / entry.name).exists() or skill_ignored(entry.name))
    for entry in source.iterdir():
        if skill_ignored(entry.name):
            continue
        destination = target / entry.name
        if entry.is_dir():
            count += skill_drift(entry, destination) if destination.is_dir() else 1
        elif not destination.is_file():
            count += 1
        else:
            a, b = entry.stat(), destination.stat()
            count += a.st_size != b.st_size or (int(a.st_mtime) != int(b.st_mtime)
                                                and entry.read_bytes() != destination.read_bytes())
    return count


def user_env(name):
    if os.name != "nt":
        return None
    import winreg
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as key:
            return winreg.QueryValueEx(key, name)[0]
    except OSError:
        return None


def checkout_state(folder, fetch):
    if not (folder / ".git").exists():
        return "installed (no git checkout)"
    if not fetch:
        return "installed (run status --fetch to check for updates)"
    git = ["git", "-C", str(folder)]
    subprocess.run([*git, "fetch", "-q"], capture_output=True)
    behind = subprocess.run([*git, "rev-list", "--count", "HEAD..@{u}"], capture_output=True, text=True)
    changes = subprocess.run([*git, "status", "--short"], capture_output=True, text=True)
    state = f"{behind.stdout.strip() or '?'} commits behind"
    if changes.stdout.strip():
        state += ", local changes"
    return state


def cmd_status(args):
    """Read-only report of everything setup installs. --fetch only updates the checkouts' remote refs."""
    sg = args.saved_games
    print("Tools")
    for name, flag in TOOLS:
        print(f"  {name}: {tool_version(name, flag)}")
    print("Python packages")
    for name in PACKAGES:
        print(f"  {name}: {'installed' if importlib.util.find_spec(name) else 'missing'}")

    print("Skills")
    sources = sorted(path for path in SKILLS_ROOT.iterdir()
                     if path.is_dir() and (path.name == "dcs" or path.name.startswith("dcs-")))
    for target, relative in sorted(SKILL_TARGETS.items()):
        folder = Path.home() / relative
        missing = [s.name for s in sources if not (folder / s.name).is_dir()]
        drift = sum(skill_drift(s, folder / s.name) for s in sources if (folder / s.name).is_dir())
        if len(missing) == len(sources):
            state = "not installed"
        elif missing or drift:
            state = f"outdated ({len(missing)} skills missing, {drift} files differ)"
        else:
            state = "current"
        print(f"  {target} ({folder}): {state}")

    print("Environment variables (current process; user setting if different)")
    for name in ENV_VARS:
        value, stored = os.environ.get(name), user_env(name)
        line = f"  {name}: {value or 'not set'}"
        if stored is not None and stored != value:
            line += f" (user setting: {stored}; restart the agent)"
        if name == "OPSDCS_ROOT" and value and Path(value).resolve() != SKILLS_ROOT.parent:
            line += f" (differs from this repository: {SKILLS_ROOT.parent})"
        print(line)

    print("opsdcs-api hook")
    source = SKILLS_ROOT / "dcs-opsdcs-api/assets/opsdcs-api.lua"
    copy = sg / "Scripts/Hooks/opsdcs-api.lua"
    loaders = [p.name for p in sorted((sg / "Scripts/Hooks").glob("*.lua"))
               if p != copy and "opsdcs-api" in p.read_text(encoding="utf-8", errors="replace")]
    if copy.exists():
        print(f"  {'current' if copy.read_bytes() == source.read_bytes() else 'outdated'}: {copy}")
    elif loaders:
        print(f"  loaded by another hook: {', '.join(loaders)}")
    else:
        print("  not installed")

    autoexec = sg / "Config/autoexec.cfg"
    text = autoexec.read_text(encoding="utf-8", errors="replace") if autoexec.exists() else ""
    print(f"DEBUG/FULL logging (autoexec.cfg): {'on' if DEBUG_LOG_LINE in text else 'off'}")
    cache = Path(os.environ.get("LOCALAPPDATA") or os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    index = cache / "opsdcs/pdf_index.sqlite"  # DEFAULT_DB in pdf_index.py
    print(f"Manual search index: {'built' if index.exists() else 'not built'}")

    print("Resources")
    for name, (_, relative) in sorted(CHECKOUTS.items()):
        folder = sg / relative
        print(f"  {name}: {checkout_state(folder, args.fetch) if folder.exists() else 'not installed'}")
    a4e = sg / "Mods/aircraft/A-4E-C"
    print(f"  a4e: {'installed' if (a4e / 'entry.lua').exists() else 'not installed'}")
    lancaster = sg / "Mods/aircraft/AI_Lancaster"
    print(f"  lancaster: {'installed' if lancaster.exists() else 'not installed'}")
    f22 = sg / "Mods/aircraft/f-22a"
    if f22.exists():
        print(f"  f22 binary: {'present' if (f22 / 'bin/f22.dll').exists() else 'missing (f22-build or f22-zip)'}")
    for label, pattern in (("Currenthill packs", "CH Military Asset Pack*"), ("VWV modules", "[[]VWV[]]*")):
        found = sorted(p.name for p in (sg / "Mods/tech").glob(pattern))
        print(f"  {label}: {', '.join(found) if found else 'none'}")


def cmd_hook(args):
    source = SKILLS_ROOT / "dcs-opsdcs-api/assets/opsdcs-api.lua"
    hooks = args.saved_games / "Scripts/Hooks"
    destination = hooks / "opsdcs-api.lua"
    if destination.exists():
        if destination.read_bytes() == source.read_bytes():
            print(f"up to date: {destination}")
        elif args.update:
            shutil.copy2(source, destination)
            print(f"updated hook: {destination}")
        else:
            print(f"outdated: {destination} differs from the repository version; run with --update to replace it")
        return
    for existing in sorted(hooks.glob("*.lua")):
        if "opsdcs-api" in existing.read_text(encoding="utf-8", errors="replace"):
            print(f"skipped: {existing} already loads opsdcs-api")
            return
    hooks.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)
    print(f"installed hook: {destination}")


def cmd_f22_build(args):
    source = args.saved_games / "Mods/aircraft/f-22a"
    if not source.is_dir():
        raise SystemExit(f"{source} not found; install the f22 resource first")
    configured = os.environ.get("VS_CMAKE")
    cmake = Path(configured) if configured else VS_CMAKE
    if not cmake.is_file():
        found = shutil.which("cmake")
        if found is None:
            raise SystemExit("cmake was not found; use f22-zip instead")
        cmake = Path(found)
    build = source / "out/build/vs2022-x64-release"
    run([cmake, "-S", source, "-B", build, "-G", "Visual Studio 17 2022", "-A", "x64"])
    run([cmake, "--build", build, "--config", "Release"])


def cmd_f22_zip(args):
    extract_zip_url(F22_ZIP_URL, args.saved_games / "Mods/aircraft")
    print("extracted the F-22 release into Mods/aircraft")


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="backslashreplace")

    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)

    status = commands.add_parser("status", help="read-only report of everything setup installs")
    status.add_argument("--fetch", action="store_true", help="git fetch each checkout to report available updates")
    status.set_defaults(handler=cmd_status)

    skills = commands.add_parser("skills", help="copy repository skills to an agent's skill folder")
    skills.add_argument("target", choices=[*sorted(SKILL_TARGETS), "all"])
    skills.add_argument("--dest", type=Path, help="skill folder to use instead of the target's default")
    skills.set_defaults(handler=cmd_skills)

    resource = commands.add_parser("resource", help="install community reference resources")
    resource.add_argument("names", nargs="+", choices=RESOURCE_NAMES)
    resource.set_defaults(handler=cmd_resource)

    hook = commands.add_parser("hook", help="install the opsdcs-api hook, or report whether it is up to date")
    hook.add_argument("--update", action="store_true", help="replace an installed opsdcs-api.lua that differs")
    hook.set_defaults(handler=cmd_hook)

    f22_build = commands.add_parser("f22-build", help="build the F-22 EFM with Visual Studio CMake")
    f22_build.set_defaults(handler=cmd_f22_build)

    f22_zip = commands.add_parser("f22-zip", help="overlay the F-22 release zip")
    f22_zip.set_defaults(handler=cmd_f22_zip)

    for command in (status, resource, hook, f22_build, f22_zip):
        command.add_argument("--saved-games", type=Path, default=default_saved_games(),
                             help="DCS Saved Games folder (default: %(default)s)")

    args = parser.parse_args()
    try:
        args.handler(args)
    except subprocess.CalledProcessError as error:
        raise SystemExit(f"command failed with exit code {error.returncode}: {error.cmd}")


if __name__ == "__main__":
    main()
