---
name: dcs-plugin-system
description: |
  Load to add a cockpit overlay to existing aircraft with add_plugin_systems (like the NS430): choosing which aircraft get it (match, per-aircraft options, Special Options, allow-list), placing its panel in the host cockpit, and access between host and overlay (devices, commands, parameters, arguments, key bindings). Also for overlays that do not load or do not receive commands.
---

# Skill: dcs-plugin-system

## Model

- `add_plugin_systems` adds a second cockpit (overlay) to the player's aircraft (host) without changing the host's files: shared avionics, props, extra lamps or logic.
- The overlay has its own script root with the normal cockpit files (`device_init.lua`, `mainpanel_init.lua`, devices, indicators, clickables; `dcs-cockpit`). All parts are optional: an overlay can be a single device without a `MainPanel`.
- Host and overlays run in the same cockpit. Each has its own devices, `MainPanel` and clickables; they share parameters and `iCommand` listeners.
- Examples: `$OPSDCS_ROOT/Mods/tech/kneeboard-overlay/` (panel, allow-list, placement, access), `$OPSDCS_ROOT/Mods/tech/l39-smoke-light/` (device only, lights host lamps), `$DCS_GAME_ROOT/Mods/aircraft/NS430/` (native devices, clickables, bindings, Special Options).
- With `match = "*"`, overlays load the same from `Mods/tech/` and `Mods/aircraft/`; use `tech` when the plugin registers no aircraft.

## Registration

- `entry.lua`: `declare_plugin`, `mount_vfs_*`, `add_plugin_systems(name, match, cockpit_path, per_unit_data)`, `plugin_done()`. Parameters: `../dcs-plugin/references/stubs/plugin.lua`.
- `name` must be unique: a second overlay with the same name does not load.

## Which aircraft get the overlay

`match` is an exact key, not a pattern:

| `match` | Result |
| --- | --- |
| `"*"` | every flyable aircraft |
| type name of a mod aircraft | only that aircraft, if the overlay's plugin loads after the aircraft's plugin; otherwise nothing, without an error. Saved Games `Mods/tech` loads before `Mods/aircraft`: use `"*"` with the allow-list there |
| type name of an official aircraft (e.g. `"F-16C_50"`) | `dcs.log`: `unit modification ... not allowed`, then `SKIPPED ... not authorized`: the whole plugin does not load |

With `"*"`, an overlay loads unless one of these blocks it:

| Gate | Blocks when |
| --- | --- |
| `per_unit_data[type].enable_options_key_for_unit = "disabled"` | always |
| `per_unit_data[type].enable_options_key_for_unit = "<key>"` | Special Option `<key>` is off; read from the first `Options` entry (its `nameId`) of the plugin that registers the overlay. A missing key does not block. |
| Host property `<name>allow` in `AddPropAircraft` (e.g. `NS430allow`) | off in the mission; lets mission makers remove the overlay. Example: `$DCS_GAME_ROOT/CoreMods/aircraft/L-39/L-39C.lua` |

- Allow-list in the overlay's `device_init.lua`: if `get_aircraft_type()` is not listed, define no `MainPanel`, `creators` or `indicators`. The overlay still loads but creates nothing.
- `per_unit_data` is not an allow-list: aircraft without an entry get the overlay. A duplicate key in the table replaces the earlier one.
- For one or a few official aircraft, use `"*"` with the allow-list. Example: `device_init.lua` and `host_defs.lua` in `kneeboard-overlay/Cockpit/Scripts/`.
- Own option checks in cockpit scripts: `get_plugin_option_value("<nameId>", "<key>", "local")`, in a track `"track"`. Example: `$DCS_GAME_ROOT/Mods/aircraft/NS430/Cockpit/Scripts/mainpanel_init.lua`.
- DCS sets the parameter `<name>` (e.g. `NS430`) to `"enabled"` after the overlay's `device_init.lua` ran, also when the allow-list creates nothing; it is empty when a gate above blocks the overlay. To tell other scripts that the overlay is active, set an own parameter.

## Panel placement

- `mainpanel_init.lua`: `shape_name` is the overlay's EDM. `attachment_point_connector` names a connector in the host cockpit EDM; if the host does not have it, `attachment_position` places the panel. Fields, axes and units: `../dcs-cockpit/references/stubs/mainpanel-init.lua`.
- Choose `attachment_position` per host with `get_aircraft_type()`. Examples: `host_defs.lua` with `mainpanel_init.lua` in `kneeboard-overlay/Cockpit/Scripts/`; NS430 `mainpanel_init.lua` (L-39 branch).
- An overlay can use `ccMainPanel` with native devices and indicators; the panel class does not replace them.
- `restricted_to.viewport` (NS430 `mainpanel_init.lua`): `true` when the host's 3D option is off; general effect unknown.

## Access between host and overlay

Device IDs are separate per cockpit. Combined ID = `256 * overlay number + device ID`; the host is number 0.

- Overlay numbers count from 1 in the loading order on the current aircraft; overlays blocked by a gate above are not counted, overlays whose allow-list creates nothing are. So the same overlay can have different numbers on different aircraft, e.g. where the NS430 is disabled. Find it by searching `GetDevice(256 * number + id)`, with a device ID that no other overlay uses. Example: `find_overlay_device` in `$OPSDCS_ROOT/Mods/tech/kneeboard-overlay/Cockpit/Scripts/Systems/Host_Access.lua`.

| `GetDevice(id)` in an overlay script | Returns |
| --- | --- |
| while the scripts load | the overlay's devices (those already created); 0 = the overlay's `MainPanel` |
| from `post_initialize()` on | the host's devices; 0 = the host's `MainPanel` |
| combined ID, also in host scripts and Export | the device of that overlay |

- A handle saved while the scripts load stays valid. `GetSelf()` always returns the own device.

| To reach | Use |
| --- | --- |
| Host device | `GetDevice(id)` from `post_initialize()` on, then `SetCommand` or `performClickableAction`; or `dispatch_action(id, command, value)` (differences: `dcs-device`) |
| Overlay device | `GetDevice(256 * number + id)`, then `SetCommand` or `performClickableAction`; from its own overlay, a handle saved while loading |
| State in both directions | parameters (`get_param_handle`, shared by all cockpits); also for the overlay's gauges and indicators |
| Host arguments (lamps, needles) | `GetDevice(0)` from `post_initialize()` on; `get_cockpit_draw_argument_value(arg)` reads them |
| Overlay arguments | `GetDevice(0)` saved while loading, gauges, or the overlay's clickables |
| Several cockpits at once | `iCommand` actions: every device with `listen_command` in the host and all overlays receives them |

- `dispatch_action` with commands 3000-3999 reaches only the host device with that ID, also when an overlay calls it, and needs no listener. It does not reach overlay devices, not even with a combined ID. With command IDs outside the cockpit range (e.g. 45001) the device ID is ignored, and all listeners in the host and all overlays receive the command.
- Overlay clickables send their command to the overlay's own device. Use command IDs 3000-3999 (`dcs-cockpit`). To control the host, that device forwards the action to a host device or sends an `iCommand`.
- Key bindings: DCS does not activate an overlay's `InputProfiles` profile, whatever its key (overlay name, plugin ID or other).
  - Native overlay: `cockpit::c_set_top_input_layer("<InputProfiles key>")` activates the profile, `cockpit::c_remove_input_layer("<InputProfiles key>")` removes it. Bindings use `cockpit_device_id` = combined ID. Example: `$DCS_GAME_ROOT/Mods/aircraft/NS430/` (`InputProfiles` in `entry.lua`; `Input/keyboard/default.lua` with `plugin_index = 1`: the number must match the aircraft).
  - Lua overlay: use `listen_command` for an `iCommand` that the host's profile binds. The host's own reaction to it remains.
- The last parameter of `a_cockpit_perform_clickable_action`, `c_argument_in_range`, `a_cockpit_highlight` and `a_cockpit_highlight_indication` is the overlay name (Mission Editor: "AVIONICS PLUGIN"); empty = host. `c_argument_in_range` reads the overlay's panel arguments this way. `a_cockpit_perform_clickable_action` with a name reaches the overlay on Debug Mod but not on the F-16C, without an error, and never right at mission start. In cockpit scripts and Export, use `GetDevice` with the combined ID instead; Mission Editor device fields only take 0-255.

## Overlay does not work

| Symptom | Check |
| --- | --- |
| Plugin missing | `dcs.log`: `SKIPPED ... not authorized` (official type name as `match`) |
| `device_init.lua` does not run | `match` and plugin load order, gates above, duplicate `name`, parameter `<name>` |
| Runs, but nothing appears | allow-list type name, `shape_name`, connector or `attachment_position` |
| Device gets no command | combined ID and overlay number, `dispatch_action` limits, clickable command ID 3000-3999 |
| Key binding does nothing | profile not active (key bindings above), overlay number |
| Wrong device reacts | `GetDevice(id)` returned a host device with the same ID |

## Routing

- Plugin and mounts: `dcs-plugin`. Cockpit files, clickables, arguments: `dcs-cockpit`. Device scripts, commands, parameters: `dcs-device`. Displays: `dcs-indicator`. Panel EDM and connectors: `dcs-edm`. `AddPropAircraft`: `dcs-aircraft`. Native devices: `dcs-cpp`. Mission triggers: `dcs-mission`.
