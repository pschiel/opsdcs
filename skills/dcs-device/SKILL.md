---
name: dcs-device
description: |
  Load to write or fix cockpit devices: avLuaDevice scripts (post_initialize, update, SetCommand, CockpitEvent), commands, listeners, dispatch_action and programmatic clicks, cockpit parameters, get_base_data flight data, and built-in av* classes (radios, intercom, RWR, radar, weapons, electrics, compass, ADI, NVG, kneeboard, padlock, autostart). Stubs for the cockpit Lua API and each class.
---

# Skill: dcs-device

## Model

- A device is a `creators[id]` entry in `device_init.lua`: a class plus an optional Lua script (entry format, link slots, load order, Lua states: `dcs-cockpit`).
- `avLuaDevice`: the script is the device logic. Other built-in classes have native logic: their script sets configuration globals, calls the class methods on `GetSelf()` and, depending on the class, also has callbacks. Own native classes: `dcs-cpp`.
- Input: commands → `SetCommand(command, value)`, subscribed events → `CockpitEvent(event, payload)`, `update()` timer.
- Output: parameters (gauges, indicators, other devices, EFM), cockpit and exterior arguments, calls to other devices, commands to the aircraft.
- Stub: `references/stubs/device.lua`. `creators` entry: `../dcs-cockpit/references/stubs/device-init.lua`.

## Device script

- Examples in `$OPSDCS_ROOT/Mods/aircraft/`: clickable commands `debug-mod/Cockpit/Scripts/Systems/Front_Panel.lua` (with `device_init.lua`, `command_defs.lua`, `clickabledata.lua`); short periodic update `flying-carpet/Cockpit/Scripts/Systems/Carpet_Animation.lua`.
- `GetDevice(id)` can return `nil` while scripts load, also for a configured device. Look up other devices in `post_initialize()` and handle `nil` there too.
- `update()` timer:

| Class | Timer |
| --- | --- |
| `avLuaDevice`, `avSimpleRadar`, `avSimpleWeaponSystem` | `make_default_activity(dt)`; `avLuaDevice` ignores `device_timer_dt` |
| `avSimpleElectricSystem` | `make_default_activity(dt)` or `device_timer_dt`; with both, `make_default_activity` sets the interval |
| `avSimpleRWR` | `make_default_activity(dt)` or `device_timer_dt`; with both, `device_timer_dt` sets the interval |

- `need_to_be_closed` (device and mainpanel scripts only):

| Value | Use |
| --- | --- |
| `true` | Configuration only: `mainpanel_init.lua`, short init scripts, native classes without callbacks (`avMechCompass`, `avBaseIKP`, NVG). In a device, `update`, `SetCommand` and `CockpitEvent` never run after `post_initialize()`, without an error. |
| `false` | Scripts with runtime callbacks; also the radio and intercom examples (stock radio scripts use both values). |

- Cleanup at mission end: event `cockpit_release` (if subscribed), `release()`, `on_state_close()`. A state closed by `need_to_be_closed = true` only gets `on_state_close()`.

## Commands

| Command source | Delivered to |
| --- | --- |
| Clickable, or binding with `cockpit_device_id` | only that device; a `listen_command` of another device does not receive it |
| Input action or axis without `cockpit_device_id` (`iCommand*`, flight-control axes 2001-2003) | FM and every device with `dev:listen_command(command)` |
| Custom ID (e.g. 3140) without `cockpit_device_id` | only the EFM (`ed_fm_set_command`), no listeners |

- A binding with `cockpit_device_id` and the device and command of a clickable also moves that clickable. Give it `up` and `value_up` (the released value): without them, the clickable stays at its pressed value, and DCS ignores further presses, from the key and the mouse.

- Sending a command to a device from Lua:

| Call | Delivery | Clickable with this device and command |
| --- | --- | --- |
| `dev:SetCommand(command, value)` | inside the call | does not move |
| `dev:performClickableAction(command, value, echo)` | not animated: inside the call; animated: when the movement ends | moves |
| `dispatch_action(device_id, command, value)` | queued, then as `performClickableAction` | moves; without a clickable only `SetCommand` runs |

- `performClickableAction`:
  - Runs `SetCommand` with `echo` `true` and `false`. A `SetCommand` that moves its own clickable receives that command again: ignore a value that is already set. Example: `update_mechanisms()` in Debug Mod `Systems/Front_Panel.lua`.
  - Not animated (BTN, TUMB, LEV): sets the value as sent, ignoring `arg_value` and `arg_lim`.
  - Animated BTN/TUMB: rounds the movement to whole `arg_value` steps. Less than half a step: no movement, no command. With `arg_value = {2, -2}` and limits -1..1, value 1 from 0 moves to 2.
- `dispatch_action(nil, command, value)` sends an input action to the FM and listening devices. Listeners receive value 0 for on/off actions, the sent value for axes.

## Events

- `CockpitEvent` receives only events subscribed with `dev:listen_event("Name")`. There is no complete name list; names differ between modules and DCS versions. Known names and payloads: `device.lua`.
- `WeaponRearmSingleStepComplete` can repeat before `WeaponRearmComplete`.
- `refuel` repeats during fuel transfer; read the fuel state instead of its numeric payload.
- Subscribing without Lua calls: the fourth `creators` value is a file with `KeyCommands = {{command = id}}` and/or `Events = {"Name"}`. Commands and events still arrive in `SetCommand` and `CockpitEvent`. Stock: `$DCS_GAME_ROOT/Mods/aircraft/Uh-1H/Cockpit/Scripts/Devices_specs/weap_commands.lua`.

## Parameters

- `get_param_handle("NAME")` in each script that uses the parameter; the writer calls `:set(value)`, readers call `:get()`. Names are shared by devices, indicators, gauges and the EFM.
- DCS itself reads `WINDSHIELD_WIPER_0` and `WINDSHIELD_WIPER_1`: above 0, they remove raindrops from the cockpit glass (`../dcs-edm/references/number-type-glass.md`).
- Text that reads as a number comes back as a number: `"1234"` → 1234, `"001"` → 1, `"1e3"` → 1000, `"0x10"` → 16, `" 12"` → 12. To keep it as text, add a non-numeric character (`"12a"`).
- Power bus: the `avSimpleElectricSystem` script writes the DC bus 1 voltage to `DEBUG_MOD_POWER_BUS`; the `avSimpleRWR` and `avSimpleRadar` scripts name that parameter in `power_bus_handle` (0 = off). Only these two classes read `power_bus_handle`. All three in `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/`: `Systems/Electrics.lua`, `Sensors/RWR.lua`, `Sensors/Radar.lua`.

## Built-in classes

Stubs in `references/stubs/devices/`: methods, script globals, published parameters, creator. Globals without a confirmed effect are listed separately as such. Debug Mod has an example of each class in `Cockpit/Scripts/` (`Systems/`, `Radio/`, `Sensors/`, named by role; first line `-- Class: <class>`), unless noted.

Lua only:

| Class | Use | Stub |
| --- | --- | --- |
| `avLuaDevice` | own device logic ([Device script](#device-script)) | `../device.lua` |
| `avSimpleElectricSystem` | battery, two generators, DC and AC buses | `avSimpleElectricSystem.lua` |
| `avSimpleRWR`, `avSimpleRadar` | RWR and radar contacts as parameters; also need the aircraft's `Sensors` entry (`$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua`) | `avSimpleRWR.lua`, `avSimpleRadar.lua` |
| `avSimpleWeaponSystem` | stations, release, jettison, countermeasures, ECM, gun/rocket/IR aiming data; guided missiles: `dcs-weapons` | `avSimpleWeaponSystem.lua` |
| `avDefaultLuaRadio` (no example) | radio switched on and off from Lua | `avRadios.lua` |
| `avMechCompass` | standby compass, writes cockpit arguments | `avMechCompass.lua` |
| `avBaseIKP` | attitude indicator, writes cockpit arguments | `avBaseIKP.lua` |
| `avBasicHearingSensitivityInterface` | pilot G-load sounds; no script, example in `device_init.lua` | `avBasicHearingSensitivityInterface.lua` |
| `avNightVisionGoggles`, `avNightVisionGogglesV2` | NVG; V2 has a switch-on warm-up and uses the same script | `avNightVisionGoggles.lua` |
| `avKneeboard`, `avPadlock` | stock kneeboard and padlock ([Stock devices](#stock-devices)) | `avKneeboard.lua`, none |
| `avAutostartDevice` (no example) | autostart with condition checks | `avAutostartDevice.lua` |

Lua, some functions need C++ (`dcs-cpp` "Without an official API"):

| Class | Use | Needs C++ | Stub |
| --- | --- | --- | --- |
| `avIntercom`, `avIntercomWWII` (no example) | intercom, radio selection | push-to-talk; `avIntercom` also transmit selection and ground-crew wire | `avIntercom.lua` |
| `avUHF_ARC_164`, `avVHF_ARC_186` | UHF and VHF radios | power, transmit selection | `avRadios.lua` |

Own C++ (`dcs-cpp`), in `$OPSDCS_ROOT/Mods/aircraft/`; Lua scripts configure or use it:

| Use | Example |
| --- | --- |
| multicrew sync device | `debug-mod/EFM/src/cockpit/sync_device.cpp` |
| camera image: device and indicator | `flying-carpet/EFM/src/cockpit/camera.cpp` |
| moving map: device and indicator | `flying-carpet/EFM/src/cockpit/moving_map.cpp` |
| Link 16 receiver in the EFM, read by an `avLuaDevice` | `flying-carpet/EFM/src/cockpit/link16.cpp` |

- Radio and intercom creators: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/device_init.lua`. Communicators, radio menu and replies: `dcs-flyable`.
- RWR symbols: map the `RWR_CONTACT_%02d_UNIT_TYPE` strings to display symbols, with a fallback symbol for unknown types.
- Threat classification by `Type_Level1..4` (`wsType`) is optional: `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/Cockpit/wsTypes_*.lua` has shared tables. Type definitions: `dcs-plugin`.

## Stock devices

Example for all three: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/device_init.lua`. `dofile` kneeboard and padlock after `indicators = {...}`.

- **Kneeboard**: `dofile(LockOn_Options.common_script_path .. "KNEEBOARD/declare_kneeboard_device.lua")` adds `avKneeboard` and its indicator; device ID `devices.KNEEBOARD`, else 100.
  - Input profiles: load the cockpit's `devices.lua` before `external_profile(...)`; otherwise the common next/previous page commands `3001`/`3002` go to device 100.
  - With Show Pilot Body on (`iCommandCockpitShowPilotOnOff`), Debug Mod's 3D kneeboard stays visible while the 2D window is closed.
- **Padlock**: `dofile(LockOn_Options.common_script_path .. "PADLOCK/PADLOCK_declare.lua")` adds the padlock view and its target marker, only with Options > Gameplay > Padlock on; device ID `devices.PADLOCK`, else 101.
- **Autostart**: `creators[id] = {"avLuaDevice", LockOn_Options.common_script_path .. "Macro_handler.lua"}`. Engines Start/Stop (309/310, RShift+Home/End) run `start_sequence_full`/`stop_sequence_full` from the aircraft's `Cockpit/Scripts/Macro_sequencies.lua`. `base_keyboard_binding.lua` has the key bindings, `common_keyboard_binding.lua` does not.
  - Entry: `{time, device, action, value, message, message_timeout}`, sent with `dispatch_action`. `device` + `action` act like a cockpit click; `device = nil` sends an input action as `dispatch_action(nil, ...)` does ([Commands](#commands)). `check_condition` needs a class with `check_autostart_condition` (not `avLuaDevice`).
  - Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/Macro_sequencies.lua`.

## Where

- `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/Cockpit/`: `devices_defs.lua` (shared device and indicator constants), `tools.lua` (helpers, safe environments, mission files), `Radio.lua` (radio noise and sensitivity helpers).

## Routing

- `device_init.lua`, gauges, arguments, clickables: `dcs-cockpit`. Symbology: `dcs-indicator`. Radio menu, multicrew: `dcs-flyable`. Input profiles, plugin registration: `dcs-plugin`. EFM commands and parameters: `dcs-fm`. Native classes: `dcs-cpp`. Device sounds: `dcs-sound`. Devices in overlays on another aircraft: `dcs-plugin-system`. `iCommand*` IDs: `dcs-lua`.
