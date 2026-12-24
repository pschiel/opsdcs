# Flying Carpet

Flyable carpet that serves as a collection of native cockpit examples in C++. The carpet carries a TV whose
channels each show a different technique, in the cockpit and on the exterior model alike. The flight model
is simple and untuned: the carpet hovers, takes off vertically and flies.

## Examples

| Feature | Native code (`EFM/src/cockpit/`) | Lua and resources (`Cockpit/`) |
| --- | --- | --- |
| Moving map in a render target | `moving_map.cpp` | `Scripts/Displays/Moving_Map/` |
| Camera pictures (forward, fixed, FLIR) | `camera.cpp` | `Scripts/Sensors/Camera/` |
| Own pixels in a cockpit texture: Direct3D hooks swap a marked texture for one the DLL writes | `texture_replace.cpp` | marked texture: `Resources/IndicationTextures/build_tv_draw_signature.py` |
| Window capture as a pixel source for it (channels 8 and 9) | `window_capture.cpp` | `Scripts/Displays/TV/device/TV.lua`, `Scripts/Displays/TV/indicator/Pages/capture.lua` |
| Link 16 message receiver | `link16.cpp` | `Scripts/Radio/Link16.lua` |
| Mouse clicks on a display as cockpit parameters (desktop only, not VR) | `indicator_touch.cpp` | `Scripts/Systems/Atari.lua` prints each click on channel 1 |
| Lua page rendered into a render target | `bake_indicator.cpp` | `Scripts/Displays/TV/` |
| Picture effects: static noise, flicker, scan lines | | `Scripts/Displays/TV/indicator/Pages/static.lua`, `Scripts/Displays/TV/indicator/TV_pages.lua`, `Scripts/Displays/Common/text_screen.lua` |

Lua-only extras: a gun mount aimed through a connector and boresight angles (`flying-carpet.lua`), internal
cargo and paratroopers with a logical ramp, carrier launch bar with pilot salute, and a TV image on the
exterior through a livery render target (`Liveries/`).

## Use

Copy the folder to `Saved Games/DCS/Mods/aircraft/` and restart DCS; Instant Action has ready missions.
The upper TV dial selects the channel: 1 Atari, 2 moving map, 3-5 cameras, 6 test picture, 7 DVD logo,
8 browser window, 9 Discord window, 0 static.

## Notes

- Player only: the AI's SFM gets the carpet airborne, but not reliably back down.
- Window capture runs only while channel 8 or 9 is on screen and needs the browser or Discord window open.
- EFM build and the C++ parts in detail: `EFM/README.md`. Credits: `ATTRIBUTION.md`.
