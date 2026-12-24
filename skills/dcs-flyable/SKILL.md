---
name: dcs-flyable
description: |
  Load to make a registered aircraft player-flyable with make_flyable: cockpit script root, fm argument (EFM plugin and binary, nil = SFM), FC3 avionics profile (old, donor CWS binary, support_for_cws), comm.lua radio menu and ground crew, start state and seat index, and multicrew (seats, net_animation, control handover).
---

## Model

- `make_flyable(type, cockpit_path, fm, comm_path)` in `entry.lua` turns an `add_aircraft` type into a player slot; it comes after `add_aircraft` and before `plugin_done()`. The AI keeps flying the same descriptor (`dcs-aircraft`).
- `cockpit_path` is the cockpit script root: DCS builds the player's cockpit from its `device_init.lua` when the player spawns (`dcs-cockpit`).
- `fm` selects the flight model and carries `old`, the FC3 avionics profile; `comm_path` is `comm.lua`, the radio-dialog script.
- Layout: `Shapes/` exterior and world models, `Cockpit/Shapes/` the cockpit EDM, `Cockpit/Scripts/` the cockpit Lua, `comm.lua`, `FM/config.lua`, `bin/`.
- Each crew client runs its own complete cockpit and FM; cockpit state crosses only through `net_animation` arguments (from seat 1) and native sync, while DCS relays controls and crew events (`references/multicrew.md`).
- Reload: cockpit scripts and `comm.lua` at mission restart, `entry.lua` and DLLs at DCS restart (`dcs`).

## `make_flyable` arguments

- Signature: `make_flyable` in `../dcs-plugin/references/stubs/plugin.lua`. `type` is the `add_aircraft` `Name`.
- `fm[1]`: exact `declare_plugin(...)` ID of the plugin providing the FM binary, the current plugin or a donor. `fm[2]`: binary selector from that provider's `binaries` list, normally without `.dll`; it is not a global DLL name, and one provider can expose several binaries. Further fields such as `config_path` configure the selected FM (`dcs-fm`).
- `fm = nil` is valid: built-in SFM from `SFM_Data` (stock `$DCS_GAME_ROOT/Mods/aircraft/Su-25T/entry.lua:64`, `MAC_flyable('Su-25T', ..., nil, ...)`).
- `MAC_flyable(...)` calls `make_flyable(...)` with the same arguments and sets `_MAC_compatible = true` (stock F-15C and Su-25T).
- Minimal flyable with its own FM: `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/entry.lua` and `FM/config.lua`.

## FC3 avionics profile (`old`)

- `fm.old` selects the FC3 avionics profile (HUD, mode commands, voice warnings), independent of the FM from `[1]`/`[2]`. Values: `old` in `../dcs-fm/references/stubs/fm.lua`; FC/old flyable profile IDs and human-aircraft constants: `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/CustomHuman.lua`.
- A donor profile spawns only with the donor's CWS binary loaded (else `CWS initialization failed`). Loaders: `load_immediately = true` in the donor's installed `entry.lua`; the player flew the donor earlier in the session; `[1]` names the donor plugin (also selects its FM). Editing the stock donor's `entry.lua` taints the scripts integrity check (`DCS.getTaintedFiles()` lists `mods/aircraft/f-15c/entry.lua`): a server with `require_pure_scripts` rejects that client.
- A cockpit with `MainPanel` needs `attributes = { "support_for_cws" }` in `device_init.lua`.
- A flyable with `fm = nil` (built-in SFM, Su-25T profile) and a cockpit `MainPanel` crashes DCS when the player ejects; give it a `device_init.lua` without `MainPanel`, as in the stock Su-25T. With an EFM, a `MainPanel` cockpit ejects normally.
- `base_keyboard_binding.lua` binds only NAV, BVR, and air-to-ground; bind other mode commands from the donor's `Input`.
- Warning limits: "over-G" above `Ny_max_e`, "maximum speed" above `V_max_sea_level`, AoA beeps above about 0.9 × `Aldop`, "Fuel 1500" below 1500 kg fuel.

Reference: `$DCS_GAME_ROOT/Mods/aircraft/F-100D/Cockpit/Scripts/device_init.lua` (MainPanel + `support_for_cws`)

## Start state and seat

- `LockOn_Options.init_conditions.birth_place` is `"GROUND_HOT"` or `"AIR_HOT"` for a hot start; any other value is a cold start.
- `get_player_crew_index()` returns the zero-based seat of the local player, while descriptor seats and views are 1-based.

## `comm.lua`

- `comm.lua` runs in the radio-dialog `data`/`data.base` context (`references/stubs/comm.lua`), not a cockpit device script. Debug Mod shows stock/custom menus and passes `data.pUnit` state to a cockpit device through `data.base.GetDevice(id):SetCommand(...)`; see `$OPSDCS_ROOT/Mods/aircraft/debug-mod/comm.lua`, `Cockpit/Scripts/Systems/Lua_Dump.lua`, and `Radio/Intercom.lua`. Intercom and radio device wiring: `dcs-cockpit`, `dcs-device`.
- A recipient replies only to a powered, current communicator tuned to its frequency and modulation. The radio menu lists a radio only when its device script defines `GUI` (`../dcs-device/references/stubs/devices/avRadios.lua`); plain `avIntercom` adds the interphone "INTERCOM" for Ground Crew.
- Lua-only radio: `avDefaultLuaRadio` + `avIntercomWWII` (`{{"VHF_Radio", id}}`), power through `set_on_off`. One radio; the ground-crew wire is always on; the menu key (`iCommandToggleCommandMenu`) transmits only on the ground, so airborne with Easy Comms off needs native push-to-talk.
- Native only (`dcs-cpp`): power for `avUHF_ARC_164`/`avVHF_ARC_186`, transmit selection among several radios, push-to-talk, the `avIntercom` ground-crew wire. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/cockpit/radio.cpp`.
- Static custom root menus run without recipient tuning flow.
- Wheel chocks: `comm.lua` adds the Ground Crew item with `sendMessage.new(Message.wMsgLeaderGroundToggleWheelChocks, true)` (place) / `false` (remove). When the crew complies, cockpit devices registered with `listen_event` receive `WheelChocksOn` / `WheelChocksOff`; the mod draws the chocks (stock exterior arg 23) and holds the brakes itself. The crew refuses without weight on the left main wheel: `dcs-suspension`.
- Airfield ATC frequencies: `Mods/terrains/<map>/Radio.lua`, `frequency = {[HF] = ..., [UHF] = ..., [VHF_HI] = ..., [VHF_LOW] = ...}` as `{modulation, Hz}`. Caucasus airfields use AM on all four, also VHF_LOW (30-88 MHz): an FM-band radio reaches them only when set to AM.
- Scripted radio-menu tests: in the mission environment, `a_set_command(179)` opens the menu (`iCommandToggleCommandMenu`, ground only) and `a_set_command(966 + n - 1)` presses F<n> (F1 966 ... F12 977); `F11 F11` returns to the root menu. Caucasus ATC request startup: `F11 F11 F5 F1 F3`. Each transmitted request and each reply is one GUI `onRadioMessage` callback. A granted request advances the ATC dialog (e.g. "Request Taxi"); restart the mission before repeating it. Send keys only while the mission is unpaused.

## Multicrew

- `net_animation` arguments reach the other crew clients only from seat 1; device state, param handles and indicator pages stay on their client; control handover runs through `iCommandNetCrewRequestControl` and `NetCrewControlPriority`.
- Read `references/multicrew.md` for a multicrew aircraft: seats and input profiles, what crosses between crew clients and how fast, crew events, control requests and handover, relayed stick input.

## Where

- Mission Editor plugin lists: GUI globals `aircraftFlyableInPlugins`, `aircraftsFlyableByPluginId`, `pluginsById`, built from the applied plugin descriptors in `$DCS_GAME_ROOT/MissionEditor/MissionEditor.lua` `createListsUnitsPlugins()` (`../dcs-hooks/references/stubs/gui.lua`).

## Routing

- Descriptor: `dcs-aircraft`. Cockpit composition and clickables: `dcs-cockpit`; devices and radios: `dcs-device`; indicators: `dcs-indicator`. FM and EFM: `dcs-fm`. Native code: `dcs-cpp`. Plugin declaration: `dcs-plugin`.
