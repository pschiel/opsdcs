# `dcs_control.py`: process, profiles, and multiplayer test sessions

Mission, Lua, and API commands (`mission`, `lua`, `api`) and the endpoint map: `../dcs-opsdcs-api/SKILL.md`.

## Process commands

```text
python "scripts/dcs_control.py" {start|restart|stop|kill} [--instance server]
```

- `start`: reuse a healthy DCS or launch it; `stop`: exit through the API, or kill if that is unavailable or does not work; `restart`: stop then launch; `kill`: force-stop.
- `start|restart` waits for `[opsdcs-api] ready` in the new `dcs.log` and fails on a crash or exit. It does not load a mission. Main menu ready (`gui` env reachable) takes ~40 s in this setup.
- Do not probe first or invoke `DCS.exe` directly; the script performs required process/API checks and waits. Direct executable commands elsewhere in documentation are human/reference information only.
- Options: `--timeout` (default 300 seconds), `--exe`, `--profile`, `--log`, `--port`, `--launch`. Requires `psutil`.
- `--instance server` targets `$DCS_SERVER_ROOT/bin/DCS_server.exe`, API port `31492`, and the `DCS.dcs_serverrelease` profile; see `../dcs-server/SKILL.md`.
- `start` launches DCS through WMI, so DCS gets the user environment, not the calling shell's: set a variable a mod reads at startup with `[Environment]::SetEnvironmentVariable("NAME", "value", "User")` before `start`, and clear it afterwards.
- Linux/Wine: pass `--launch "<command>"` with the Wine or Lutris command, plus `--exe` and `--log` with native paths.

## Profiles and a second client

- `--profile <name>` launches with `-w <name>` and targets only that profile's processes and `dcs.log`.
- Second client next to the main one (e.g. local multiplayer tests): `start --profile <name> --port <port>` runs `DCS.exe -w <name>` with `Saved Games/<name>/` as its own root. Give that profile its own opsdcs-api loader in `Scripts/Hooks/` (`_G.OpsdcsApiPort = <port>` before loading the API), the mods under test, and its own ED account. Example in this setup: `DCS.multicrew`, port 31485.

## Local multiplayer test session

```text
python "scripts/mp_test_session.py" {mission|connect|seat|status|unpause|pause|stop}
```

- Dedicated server plus client profiles. `connect` installs `../dcs-hooks/examples/gui-state-relay.lua` before connecting; `seat` joins the coalition, takes slots (`unitId`, crew seat `unitId_2`) and accepts crew join requests through the real GUI; `--spawn` enters the aircraft.
- End a session with `stop <clients>`: it stops the clients before the server, because a client that loses the server shows a "connection lost" popup that blocks its exit.
