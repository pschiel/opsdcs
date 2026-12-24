"""Local multiplayer test session: dedicated server + client profiles driven through the real DCS GUI.

Clients are Saved Games profiles with their own opsdcs-api port, given as PROFILE:PORT (e.g. DCS:31491,
DCS.multicrew:31485). Connected clients refuse net.dostring_in, so GUI steps go through the gui-state relay
(dcs-hooks/examples/gui-state-relay.lua), which `connect` installs while the client is still unconnected.

  mp_test_session.py mission PATH                         load a mission on the server (paused by pause_on_load)
  mp_test_session.py connect DCS:31491 DCS.multicrew:31485
  mp_test_session.py seat DCS:31491 1 [DCS.multicrew:31485 1_2] [--side blue] [--spawn] [--unpause]
  mp_test_session.py status DCS:31491 DCS.multicrew:31485
  mp_test_session.py unpause | pause
  mp_test_session.py stop DCS:31491 DCS.multicrew:31485   stop the clients first, then the server
"""
import argparse, json, os, re, subprocess, sys, time
from pathlib import Path

HERE = Path(__file__).resolve().parent  # dcs/scripts
DCS_CONTROL = HERE / "dcs_control.py"
RELAY_LUA = HERE.parent.parent / "dcs-hooks/examples/gui-state-relay.lua"
SAVED = Path(os.environ.get("USERPROFILE", Path.home())) / "Saved Games"
SERVER_PROFILE = "DCS.dcs_serverrelease"


def control(*args, check=True):
    """Run dcs_control.py; return parsed JSON output (or raw text)."""
    r = subprocess.run([sys.executable, str(DCS_CONTROL), *args], capture_output=True, text=True)
    out = r.stdout.strip()
    if check and r.returncode != 0:
        sys.exit(f"STOP: dcs_control {' '.join(args)}: {out} {r.stderr.strip()}")
    try:
        return json.loads(out)
    except ValueError:
        return out


def server_lua(code):
    return control("lua", "--instance", "server", "--env", "gui", "--code", code)


def hook_lua(port, code):
    return control("lua", "--port", str(port), "--env", "opsdcs", "--code", code)


def gui(profile, code, timeout=10.0):
    """Run Lua in a client's gui state through the relay; return its value."""
    d = SAVED / profile / "Temp"
    res = d / "opsdcs-gui-res.json"
    res.unlink(missing_ok=True)
    tmp = d / "opsdcs-gui-cmd.tmp"
    tmp.write_text(code, encoding="utf-8")
    os.replace(tmp, d / "opsdcs-gui-cmd.lua")
    end = time.time() + timeout
    while time.time() < end:
        time.sleep(0.1)
        if res.exists():
            time.sleep(0.05)
            out = json.loads(res.read_text(encoding="utf-8"))
            if not out.get("ok"):
                sys.exit(f"STOP: gui {profile}: {out.get('error')}")
            return out.get("value")
    sys.exit(f"STOP: no relay answer from {profile} (relay not installed, or GUI not updating)")


def client(spec):
    profile, port = spec.rsplit(":", 1)
    return profile, int(port)


def server_settings():
    cfg = (SAVED / SERVER_PROFILE / "Config/serverSettings.lua").read_text(encoding="utf-8")
    pw = re.search(r'\["password"\]\s*=\s*"((?:[^"\\]|\\.)*)"', cfg)
    port = re.search(r'\["port"\]\s*=\s*(\d+)', cfg)
    return (pw.group(1) if pw else ""), (port.group(1) if port else "10308")


def nickname(profile):
    """First entry of Saved Games/<profile>/Config/nicknames.lua (the multiplayer player name)."""
    for rel in ("Config/nicknames.lua", "MissionEditor/nicknames.lua"):
        path = SAVED / profile / rel
        if path.exists():
            m = re.search(r'\[1\]\s*=\s*"((?:[^"\\]|\\.)*)"', path.read_text(encoding="utf-8"))
            if m:
                return m.group(1)
    sys.exit(f"STOP: no nickname in Saved Games/{profile}/Config/nicknames.lua; set one in the multiplayer menu")


def players():
    return server_lua("local r={} for _,id in ipairs(net.get_player_list()) do local i=net.get_player_info(id) "
                      "r[#r+1]={id=id,name=i.name,side=i.side,slot=i.slot} end return r")


def show_players():
    for p in players():
        if p["id"] != 1:
            log(f"  player {p['id']} {p['name']}: side={p['side']} slot={p['slot'] or '-'}")


T0 = time.time()


def log(msg):
    print(f"{time.time() - T0:6.1f}s {msg}", flush=True)


def wait_until(what, check, timeout=60.0, every=0.5):
    """Poll check() until it returns a truthy value; log the wait and the result."""
    log(f"waiting: {what}")
    end = time.time() + timeout
    while time.time() < end:
        value = check()
        if value:
            log(f"  done: {what}")
            return value
        time.sleep(every)
    sys.exit(f"STOP: timeout after {timeout:.0f} s: {what}")


def slot_of(name):
    for p in players():
        if p["name"] == name:
            return p
    return None


def cmd_mission(a):
    log(f"server: load {a.path}")
    server_lua(f"return net.load_mission({json.dumps(a.path)})")
    # DCS reports the path with mixed slashes (e.g. "C:\Users\x/Saved Games/..."): compare both normalized
    wanted = a.path.replace("\\", "/").lower()
    wait_until("mission loaded on server",
               lambda: (server_lua("return DCS.getMissionFilename()") or "").replace("\\", "/").lower() == wanted,
               timeout=120)
    log(f"server: {server_lua('return {mission=DCS.getMissionFilename(), paused=DCS.getPause()}')}")


def cmd_connect(a):
    pw, port = server_settings()
    for spec in a.clients:
        profile, api = client(spec)
        log(f"{spec}: relay {control('lua', '--port', str(api), '--env', 'gui', '--file', str(RELAY_LUA))}")
        # startClient sends net.set_name(playerName); the browser fills playerName only when its screen
        # opens, so set it from the profile's nickname list (else two clients share a default name).
        name = nickname(profile)
        code = (f"local m=require('mul_server_list') m.playerName={json.dumps(name)} "
                f"return m.startClient('127.0.0.1:{port}', {json.dumps(pw)}, 'local test')")
        log(f"{spec}: connect as {name}: {control('lua', '--port', str(api), '--env', 'gui', '--code', code)}")
        wait_until(f"{name} on the server", lambda: slot_of(name), timeout=90)
        # The client is usable once its mission load finished and the coalition screen is up.
        wait_until(f"{name} coalition screen", lambda: gui(profile, "local d=package.loaded['MultiplayerSelectCoalitionDialog'] "
                                                                  "return d and d.window and d.window:getVisible() or false"), timeout=90)
    show_players()


def cmd_seat(a):
    side = {"red": 1, "blue": 2}[a.side]
    pairs = [(client(a.args[i]), a.args[i + 1]) for i in range(0, len(a.args), 2)]
    w = "package.loaded['MultiplayerSelectCoalitionDialog'].window.main_panel"
    button = "redPanel.buttonRed" if side == 1 else "bluePanel.buttonBlue"
    role_visible = "return package.loaded['MultiplayerSelectRoleDialog'].getVisible()"
    for (profile, _), _slot in pairs:
        if gui(profile, "return package.loaded['MultiplayerSelectRole'].getSelectedCoalition()") != a.side:
            log(f"{profile}: join {a.side}")
            gui(profile, f"{w}.{button}:onChange() return true")
            wait_until(f"{profile} in {a.side}",
                       lambda: gui(profile, "return package.loaded['MultiplayerSelectRole'].getSelectedCoalition()") == a.side)
        if not gui(profile, role_visible):
            log(f"{profile}: open slot list")
            gui(profile, f"{w}.btnSpectate:onChange() return true")
            wait_until(f"{profile} slot list", lambda: gui(profile, role_visible))
    pilot = pairs[0][0][0]
    names = {profile: nickname(profile) for (profile, _), _ in pairs}
    select = "package.loaded['MultiplayerSelectRoleDialog'].onSlotSelected({}) return true"
    for (profile, _), slot in pairs:
        if "_" not in slot:
            log(f"{profile}: select slot {slot}")
            gui(profile, select.format(json.dumps(slot)))
            wait_until(f"{names[profile]} in slot {slot}", lambda: (slot_of(names[profile]) or {}).get("slot") == slot)
            continue
        # Crew seat: the slot list ignores the click until its grid (refreshed at most every 2 s) knows the
        # aircraft is manned; busyLA(slot) is true from then on.
        wait_until(f"{profile} slot list sees the crew of {slot}",
                   lambda: gui(profile, f"return package.loaded['MultiplayerSelectRoleDialog'].busyLA({json.dumps(slot)})"))
        # Then either the server seats directly, or the pilot gets a join request to accept.
        requests = "local q=package.loaded['mul_query'] local lb=q and q.lbPlayers if not lb then return {} end local r={} for i=0,lb:getItemCount()-1 do r[#r+1]=lb:getItem(i).slot_id end return r"
        last = [0.0]

        def crew_state():
            if (slot_of(names[profile]) or {}).get("slot") == slot:
                return "seated"
            if slot in (gui(pilot, requests) or []):
                return "request"
            if time.time() - last[0] > 3:  # (re)select until the request shows up
                log(f"{profile}: select slot {slot}")
                gui(profile, select.format(json.dumps(slot)))
                last[0] = time.time()
            return None
        state = wait_until(f"{slot}: seated or join request on {pilot}", crew_state)
        log(f"  {slot}: {state}")
        if state == "request":
            log(f"{pilot}: accept join request for {slot}")
            gui(pilot, "local q=package.loaded['mul_query'] local lb=q.lbPlayers for i=0,lb:getItemCount()-1 do "
                       f"local it=lb:getItem(i) if it.slot_id=={json.dumps(slot)} then lb:selectItem(it) end end "
                       "q.onChange_bAllowSelected() return true")
            wait_until(f"{names[profile]} in slot {slot}", lambda: (slot_of(names[profile]) or {}).get("slot") == slot)
    show_players()
    if a.unpause:
        cmd_unpause(a)
    if a.spawn:
        # Same path as the slot list's Briefing button and the briefing's Fly button. Spawning with
        # MultiplayerSelectRole.onEsc() instead moves a crew seat to the F11 camera a few seconds after spawning.
        in_aircraft = "local s=Export.LoGetSelfData() return s and s.Name or false"
        fly = ("package.loaded['MultiplayerSelectRoleDialog'].onChange_btnBriefing() "
               "package.loaded['BriefingDialog'].Fly_onChange() return true")
        for (profile, api), slot in pairs:
            if "_" in slot:
                try:  # a crew seat usually enters by itself once the pilot is in the aircraft
                    wait_until(f"{profile} in aircraft", lambda: hook_lua(api, in_aircraft), timeout=15)
                    continue
                except SystemExit:
                    pass
            log(f"{profile}: briefing, fly")
            gui(profile, fly)
            wait_until(f"{profile} in aircraft", lambda: hook_lua(api, in_aircraft))
        cmd_status(argparse.Namespace(clients=[f"{p}:{port}" for (p, port), _ in pairs]))


def cmd_status(a):
    show_players()
    for spec in a.clients:
        _, api = client(spec)
        log(f"{spec}: " + str(hook_lua(api, "local E=Export local f=E.LoGetFMData() local s=E.LoGetSelfData() "
                                            "return {seat=E.LoGetPlayerSeat(), master=f and f.master, type=s and s.Name, "
                                            "unit=DCS.getPlayerUnit()}")))


def cmd_unpause(a):
    log("server: unpause")
    server_lua("DCS.setPause(false) return true")
    wait_until("server running", lambda: server_lua("return not DCS.getPause()") is True, timeout=15)


def cmd_pause(a):
    log("server: pause")
    server_lua("DCS.setPause(true) return true")
    wait_until("server paused", lambda: server_lua("return DCS.getPause()") is True, timeout=15)


def cmd_stop(a):
    # Clients first: a client that loses the server shows a "connection lost" popup that blocks its exit.
    for spec in a.clients:
        profile, port = client(spec)
        log(f"{spec}: stop")
        extra = [] if profile == "DCS" else ["--profile", profile]
        control("stop", *extra, "--port", str(port), check=False)
    log("server: stop")
    control("stop", "--instance", "server", check=False)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest="cmd", required=True)
    p = sp.add_parser("mission"); p.add_argument("path"); p.set_defaults(fn=cmd_mission)
    p = sp.add_parser("connect"); p.add_argument("clients", nargs="+"); p.set_defaults(fn=cmd_connect)
    p = sp.add_parser("seat", help="PROFILE:PORT SLOT pairs; first pair is the pilot")
    p.add_argument("args", nargs="+"); p.add_argument("--side", default="blue", choices=["red", "blue"])
    p.add_argument("--spawn", action="store_true"); p.add_argument("--unpause", action="store_true")
    p.set_defaults(fn=cmd_seat)
    p = sp.add_parser("status"); p.add_argument("clients", nargs="*"); p.set_defaults(fn=cmd_status)
    sp.add_parser("unpause").set_defaults(fn=cmd_unpause)
    sp.add_parser("pause").set_defaults(fn=cmd_pause)
    p = sp.add_parser("stop", help="stop the client profiles, then the server")
    p.add_argument("clients", nargs="*"); p.set_defaults(fn=cmd_stop)
    a = ap.parse_args()
    if a.cmd == "seat" and len(a.args) % 2:
        ap.error("seat takes PROFILE:PORT SLOT pairs")
    a.fn(a)


if __name__ == "__main__":
    main()
