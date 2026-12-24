#!/usr/bin/env python3
"""Control the local DCS process and missions through opsdcs-api and dcs.log. Requires psutil.

Each command sends at most one request, then waits for its line in dcs.log.

start            launch DCS and wait for "[opsdcs-api] ready"; reuses a running DCS
stop             exit through opsdcs-api; kill DCS if it has not exited after 30 s
restart          stop, then start
kill             force-stop the process
mission start    stop the running mission, start PATH, wait for onSimulationStart
mission restart  restart the running mission (also paused), wait for onSimulationStart
mission stop     return to the main menu (Debriefing, editor, MP server list), wait for "mission stopped"
lua              run Lua (default env: sse) and print its first return value
api              send any opsdcs-api request and print the response
"""

import argparse
from collections import deque
from dataclasses import dataclass
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import time
import urllib.error
import urllib.request

import psutil

STOP_TIMEOUT_SECONDS = 30
LOG_POLL_SECONDS = 0.25
PROGRESS_SECONDS = 5
EXIT_LUA = 'DCS.exitProcess(); return "exit-called"'
HIDE_MESSAGE_LUA = 'require("MsgWindow").hideLastMsg(); return true'
ENVIRONMENTS = ("sse", "mission", "gui", "export", "server", "config", "scripting", "opsdcs")

API_READY = "[opsdcs-api] ready"
SIMULATION_STARTED = "[opsdcs-api] onSimulationStart"
MISSION_STOPPED = "[opsdcs-api] mission stopped at "
LOG_CLOSED = "=== Log closed."
CRASH = re.compile(r"\.crash\b")
LOAD_FAILURE = re.compile(r"MISSION LOAD FAILURE:(.+)$|\[opsdcs-api\] onMissionLoadFail: (.+)$")
STOP_FAILURE = re.compile(r"\[opsdcs-api\] mission stop failed at [\d.]+: (.+)$")
PROGRESS = re.compile(r"\[opsdcs-api\] (mission |onMissionLoad\w+|onSimulation(Start|Stop))")

# Local API calls must not go through a configured proxy.
HTTP = urllib.request.build_opener(urllib.request.ProxyHandler({}))


@dataclass(frozen=True)
class Instance:
    root_variable: str
    executable: str
    saved_games: str
    port: int
    launch_arguments: tuple = ()


INSTANCES = {
    "client": Instance("DCS_GAME_ROOT", "DCS.exe", "DCS", 31491, ("--no-launcher",)),
    "server": Instance("DCS_SERVER_ROOT", "DCS_server.exe", "DCS.dcs_serverrelease", 31492),
}


class LogTail:
    """Read complete lines appended to a log after its creation; follows a replaced log."""

    def __init__(self, path):
        self.path = path
        self.offset = self.size()
        self.partial = b""
        self.recent = deque(maxlen=15)

    def size(self):
        try:
            return self.path.stat().st_size
        except OSError:
            return 0

    def read(self):
        if self.size() < self.offset:
            self.offset = 0
            self.partial = b""
        try:
            with self.path.open("rb") as log:
                log.seek(self.offset)
                data = log.read()
        except OSError:
            return []
        self.offset += len(data)
        *lines, self.partial = (self.partial + data).split(b"\n")
        decoded = [line.decode("utf-8", errors="replace").rstrip() for line in lines]
        self.recent.extend(decoded)
        return decoded


class Dcs:
    def __init__(self, args):
        instance = INSTANCES[args.instance]
        self.name = args.instance
        self.timeout = args.timeout
        self.port = args.port or instance.port
        self.url = f"http://127.0.0.1:{self.port}"

        root = os.environ.get(instance.root_variable)
        if args.exe is None and root is None:
            raise SystemExit(f"{instance.root_variable} must be set, or pass --exe")
        self.exe = args.exe or Path(root) / "bin" / instance.executable
        # The executable's bin folder sits directly under the install root.
        self.install_root = Path(root) if root else self.exe.parent.parent
        # -w <name> selects Saved Games/<name>/; without it the executable uses its default folder.
        self.default_profile = instance.saved_games
        self.profile = args.profile or instance.saved_games
        home = Path(os.environ.get("USERPROFILE") or Path.home())
        self.log = args.log or home / "Saved Games" / self.profile / "Logs" / "dcs.log"
        profile_arguments = ["-w", self.profile] if args.profile else []
        self.launch_command = (shlex.split(args.launch) if args.launch
                               else [str(self.exe), *instance.launch_arguments, *profile_arguments])

    def process_profile(self, cmdline):
        """Return the Saved Games folder name a process was started with."""
        for index, argument in enumerate(cmdline[:-1]):
            if argument.lower() == "-w":
                return cmdline[index + 1]
        return self.default_profile

    def pids(self):
        """Return processes of this executable that use this Saved Games profile."""
        target = os.path.normcase(os.path.abspath(self.exe))
        pids = set()
        for process in psutil.process_iter(["exe", "cmdline"]):
            if not process.info["exe"] or os.path.normcase(process.info["exe"]) != target:
                continue
            profile = self.process_profile(process.info["cmdline"] or [])
            if profile.lower() == self.profile.lower():
                pids.add(process.pid)
        return pids

    def port_owner(self):
        for connection in psutil.net_connections(kind="tcp"):
            if connection.status == psutil.CONN_LISTEN and connection.laddr.port == self.port:
                return connection.pid
        return None

    def request(self, path, data=None, timeout=3, method=None):
        request = urllib.request.Request(self.url + path, data=data, method=method,
                                         headers={"Content-Type": "application/json"} if data else {})
        with HTTP.open(request, timeout=timeout) as response:
            return response.read().decode("utf-8", errors="replace")

    def call(self, path, data=None, timeout=30, method=None):
        """Request a route whose failure ends the command; return the response body."""
        try:
            return self.request(path, data, timeout, method).strip()
        except urllib.error.HTTPError as error:
            body = error.read().decode("utf-8", errors="replace").strip()
            raise SystemExit(f"{path} failed with HTTP {error.code}: {body}")
        except OSError as error:
            raise SystemExit(f"{path} failed: {error}. Inspect {self.log} before sending another command")

    def run_lua(self, code, environment):
        payload = {"code": code}
        if environment != "opsdcs":  # no env = the opsdcs env, also for hooks older than env "opsdcs"
            payload["env"] = environment
        return self.call("/lua", json.dumps(payload).encode("utf-8"))

    def wait_until_stopped(self):
        deadline = time.monotonic() + STOP_TIMEOUT_SECONDS
        while self.pids():
            if time.monotonic() >= deadline:
                return False
            time.sleep(1)
        return True

    def fail(self, tail, message):
        recent = "\n".join(f"  {line}" for line in tail.recent)
        raise SystemExit(f"{message}\nLast lines of {self.log}:\n{recent}")

    def check_log(self, tail, description, handle_line=None):
        """Fail on a crash or exit; return whether handle_line accepted a new log line."""
        running = bool(self.pids())
        for line in tail.read():
            if CRASH.search(line):
                self.fail(tail, f"DCS crashed during {description}")
            if LOG_CLOSED in line:
                self.fail(tail, f"DCS closed its log during {description}")
            if handle_line and handle_line(line):
                return True
        if not running:
            self.fail(tail, f"{self.exe.name} exited during {description}")
        return False

    def watch(self, tail, description, handle_line):
        """Pass new log lines to handle_line until it returns a true value or DCS fails."""
        started = time.monotonic()
        deadline = started + self.timeout
        next_report = started + PROGRESS_SECONDS
        while not self.check_log(tail, description, handle_line):
            now = time.monotonic()
            if now > deadline:
                self.fail(tail, f"{description} not finished within {self.timeout} s")
            if now >= next_report:
                print(f"{now - started:6.1f}s waiting for {description}; dcs.log {tail.offset // 1024} KB", flush=True)
                next_report = now + PROGRESS_SECONDS
            time.sleep(LOG_POLL_SECONDS)

    def launch_outside_job(self):
        """Let the WMI service create the DCS process. Agent shells can run commands inside a
        kill-on-close job object that every descendant inherits; a process created by WMI is
        outside it and survives when the agent closes the job."""
        script = ("$r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create "
                  "-Arguments @{CommandLine = $env:DCS_LAUNCH_COMMAND; CurrentDirectory = $env:DCS_LAUNCH_DIR}; "
                  "exit $r.ReturnValue")
        env = {**os.environ, "DCS_LAUNCH_COMMAND": subprocess.list2cmdline(self.launch_command),
               "DCS_LAUNCH_DIR": str(self.install_root)}
        result = subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", script],
                                env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True)
        if result.returncode != 0:
            raise SystemExit(f"WMI Win32_Process.Create failed (return value {result.returncode}): "
                             f"{result.stderr.strip() or result.stdout.strip()}")

    def launch(self):
        owner = self.port_owner()
        if owner is not None:
            raise SystemExit(f"API port {self.port} belongs to process {owner}; refusing to launch")
        tail = LogTail(self.log)
        started = time.monotonic()
        if sys.platform == "win32":
            self.launch_outside_job()
        else:
            subprocess.Popen(self.launch_command, cwd=self.install_root, stdin=subprocess.DEVNULL,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        while not self.pids():
            if time.monotonic() - started > 30:
                self.fail(tail, f"{self.exe.name} did not start within 30 s")
            time.sleep(LOG_POLL_SECONDS)

        # The hook logs "ready" in its first frame, from which on it answers requests.
        self.watch(tail, "startup", lambda line: API_READY in line)
        print(f"{time.monotonic() - started:6.1f}s opsdcs-api ready", flush=True)

    def start(self):
        if self.pids():
            print("DCS is running")
        else:
            self.launch()

    def stop(self):
        if not self.pids():
            print("DCS is stopped")
            return
        try:
            # opsdcs env: a connected MP client refuses net.dostring_in, so env "gui" would not exit it.
            print(self.request("/lua", json.dumps({"code": EXIT_LUA}).encode("utf-8"), 10))
        except OSError as error:
            print(f"exit request: {error}")  # DCS may exit before it answers.
        if self.wait_until_stopped():
            return
        print(f"{self.exe.name} did not exit; killing it")
        self.kill()

    def restart(self):
        self.stop()
        self.launch()

    def kill(self):
        pids = self.pids()
        if not pids:
            print("DCS is stopped")
            return
        for pid in pids:
            try:
                psutil.Process(pid).kill()
            except psutil.NoSuchProcess:
                pass
        if not self.wait_until_stopped():
            raise SystemExit(f"{self.exe.name} did not stop")

    def mission(self, route, body, done):
        """Send one mission route, then read dcs.log until the line `done`; no requests meanwhile."""
        if not self.pids():
            raise SystemExit(f"{self.exe.name} is not running; run: dcs_control.py start")
        tail = LogTail(self.log)
        started = time.monotonic()
        response = self.call(route, body)
        print(f"{route}: {response}", flush=True)
        if json.loads(response).get("stopped"):
            return  # already on the main menu without a mission

        def handle_line(line):
            if PROGRESS.search(line):
                print(f"{time.monotonic() - started:6.1f}s {line}", flush=True)
            failure = LOAD_FAILURE.search(line)
            if failure:
                # The load is over; the failure popup would block the next mission start.
                self.run_lua(HIDE_MESSAGE_LUA, "gui")
                raise SystemExit(f"mission load failed: {failure.group(1) or failure.group(2)}")
            failure = STOP_FAILURE.search(line)
            if failure:
                raise SystemExit(f"mission stop failed: {failure.group(1)}")
            return done in line

        self.watch(tail, route, handle_line)

    def after_start(self, args):
        if args.lua:
            print(f"lua: {self.run_lua(args.lua.read_text(encoding='utf-8'), 'sse')}", flush=True)
        if args.unpause:
            print(f"unpause: {self.call('/mission/unpause', b'')}", flush=True)
        if args.view:
            print(f"view: {self.call('/view/' + args.view, b'')}", flush=True)


def run_mission(dcs, args):
    if args.mission_action == "stop":
        dcs.mission("/mission/stop", b"", MISSION_STOPPED)
    elif args.mission_action == "restart":
        dcs.mission("/mission/restart", b"", SIMULATION_STARTED)
        dcs.after_start(args)
    else:
        path = args.path.resolve()
        if not path.is_file():
            raise SystemExit(f"mission file not found: {path}")
        dcs.mission("/mission/stop", b"", MISSION_STOPPED)
        dcs.mission("/mission/start", json.dumps({"path": path.as_posix()}).encode("utf-8"), SIMULATION_STARTED)
        dcs.after_start(args)


def run_lua(dcs, args):
    code = args.code if args.code is not None else args.file.read_text(encoding="utf-8")
    print(dcs.run_lua(code, args.env))


def json_value(text):
    """Read a --json value as JSON, or as a plain string if it is not valid JSON."""
    try:
        return json.loads(text)
    except ValueError:
        return text


def run_api(dcs, args):
    if not args.route.startswith("/"):
        raise SystemExit(f"route must start with /: {args.route}")
    if args.body_file:
        body = args.body_file.read_bytes()
    elif args.json:
        fields = {}
        for field in args.json:
            key, separator, value = field.partition("=")
            if not separator:
                raise SystemExit(f"--json needs key=value: {field}")
            fields[key] = json_value(value)
        body = json.dumps(fields).encode("utf-8")
    else:
        body = None
    if body is None and args.method == "POST":
        body = b""
    print(dcs.call(args.route, body, args.max_time, args.method))


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="backslashreplace")

    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--instance", choices=sorted(INSTANCES), default="client", help="default: %(default)s")
    common.add_argument("--timeout", type=float, default=300, metavar="SECONDS",
                        help="wait for startup or a mission load; default: %(default)s")
    common.add_argument("--exe", type=Path, help="executable path; default: bin/ under the install root")
    common.add_argument("--profile", metavar="NAME",
                        help="Saved Games folder name passed as -w NAME; default: DCS client, "
                             "DCS.dcs_serverrelease server")
    common.add_argument("--log", type=Path, help="dcs.log path; default: Logs/dcs.log in the profile")
    common.add_argument("--port", type=int, help="API port; default: 31491 client, 31492 server")
    common.add_argument("--launch", help="launch command replacing the executable, such as a Wine or "
                                         "Lutris command; pair it with --exe for process matching")

    follow_up = argparse.ArgumentParser(add_help=False)
    follow_up.add_argument("--lua", type=Path, metavar="FILE", help="SSE file to run once the simulation has started")
    follow_up.add_argument("--unpause", action="store_true", help="unpause after --lua")
    follow_up.add_argument("--view", help="view for POST /view/<name> (cockpit, ground, map, free, ...), applied last")

    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    for name, text in (("start", "launch DCS and wait for the API, or reuse a running DCS"),
                       ("stop", "exit DCS through the API; kill it after 30 s"),
                       ("restart", "stop, then start"),
                       ("kill", "force-stop DCS")):
        commands.add_parser(name, parents=[common], help=text, description=text)

    mission = commands.add_parser("mission", help="start, restart, or stop a mission and wait for it in dcs.log",
                                  description="Start, restart, or stop a mission and wait for it in dcs.log.")
    mission = mission.add_subparsers(dest="mission_action", required=True)
    mission_start = mission.add_parser("start", parents=[common, follow_up], help="stop the running mission, start PATH",
                                       description="Stop the running mission (mission stop), start PATH, and wait for "
                                                   "onSimulationStart.")
    mission_start.add_argument("path", type=Path, help=".miz file")
    mission.add_parser("restart", parents=[common, follow_up], help="restart the running mission, wait for onSimulationStart",
                       description="Restart the running mission (also while paused) and wait for onSimulationStart.")
    mission.add_parser("stop", parents=[common], help="return to the main menu",
                       description="Leave the running mission, Debriefing, Mission Editor, or MP server list to the main "
                                   "menu and wait for \"mission stopped\". Fails on unsaved Mission Editor changes.")

    lua = commands.add_parser("lua", parents=[common], help="run Lua and print its first return value",
                              description="Run Lua in a DCS env and print its first return value.")
    lua.add_argument("--env", choices=ENVIRONMENTS, default="sse", help="default: %(default)s; opsdcs is the opsdcs-api hook's own env")
    source = lua.add_mutually_exclusive_group(required=True)
    source.add_argument("--file", type=Path, help="Lua file; prefer it for code with quotes")
    source.add_argument("--code", help="Lua chunk")

    api = commands.add_parser("api", parents=[common], help="send any opsdcs-api request and print the response",
                              description="Send any opsdcs-api request and print the response body.")
    api.add_argument("method", choices=("GET", "POST", "DELETE"))
    api.add_argument("route", help="such as /ui/state")
    body = api.add_mutually_exclusive_group()
    body.add_argument("--json", action="append", metavar="KEY=VALUE",
                      help="JSON body field (repeatable); the value is read as JSON, else as a string")
    body.add_argument("--body-file", type=Path, help="send this file as the body, for nested JSON")
    api.add_argument("--max-time", type=float, default=60, metavar="SECONDS", help="default: %(default)s")

    args = parser.parse_args()
    dcs = Dcs(args)
    if args.command == "mission":
        run_mission(dcs, args)
    elif args.command == "lua":
        run_lua(dcs, args)
    elif args.command == "api":
        run_api(dcs, args)
    else:
        getattr(dcs, args.command)()


if __name__ == "__main__":
    main()
