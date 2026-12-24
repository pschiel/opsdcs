# Kneeboard Overlay

An example of a DCS plugin system (`add_plugin_systems`): a second set of cockpit scripts that DCS loads on
top of another aircraft's cockpit, with its own devices and models. It needs no other mod.

The example places a 3D kneeboard in the host cockpit. The model's paper shows the host's stock kneeboard:
a cockpit livery maps the paper material to the kneeboard display (`mfd3`). The same model and livery
technique gives an aircraft a 3D kneeboard in its own cockpit as well.

`Cockpit/Scripts/host_defs.lua` sets per aircraft type whether the overlay loads, where the kneeboard sits,
and which model it uses. `Cockpit/Scripts/Systems/Host_Access.lua` is an optional example of device access
between overlay and host; it only writes log lines and its own parameter. To remove it, delete its entry in
`device_init.lua`.

## Install

Copy this folder to `Saved Games/DCS/Mods/tech/kneeboard-overlay/`.
Cockpit Lua changes apply on mission restart; `entry.lua` changes need a DCS restart.

## Add a module

`entry.lua` registers for every aircraft (`"*"`); `Cockpit/Scripts/host_defs.lua`
is the allow-list, keyed by `get_aircraft_type()`. Copy an existing entry and
adjust its position, for example the Apache:

```lua
["AH-64D_BLK_II"] = {
    yaw = math.rad(-80),
    pitch = math.rad(0),
    roll = math.rad(-2),
    x = 0.35,
    y = -0.385,
    z = -0.52,
},
```

The host must have a stock kneeboard; this mod adds no kneeboard device or bindings.

## Shape and placement

The optional `shape` field selects the EDM; the default is the clipboard.

| `shape` | Kneeboard material | Cockpit livery |
|---|---|---|
| `Kneeboard_Clipboard` (default) | `Overlay_Kneeboard_Page` | `Liveries/Kneeboard_Clipboard` |
| `Kneeboard_Toilet_Roll` | `ToiletHolder_Kneeboard_Page` | `Liveries/Kneeboard_Toilet_Roll` |

A `KneeboardOverlayConnector` connector on the host cockpit takes precedence over the
`host_defs.lua` position. To tune, edit the position and restart the mission.

A custom shape needs a cockpit livery named after the EDM that maps its paper
material to `mfd3`. Builder scripts are in `Shapes/Sources/`.

## Credits

See `ATTRIBUTION.md`.
