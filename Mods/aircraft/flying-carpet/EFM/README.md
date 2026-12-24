# Flying Carpet EFM

`bin/flying_carpet_efm.dll` is the carpet's flight model and native cockpit module:

- `src/exports.cpp`: the `ed_fm_*` / `ed_module_*` exports; they store DCS inputs in
  `aircraft::state` or forward to `aircraft::`.
- `src/aircraft.cpp`: placeholder EFM based on the Debug Mod EFM (thrust,
  simple lift/drag, rate damping, fixed-down gear), vertical lift, Supercarrier
  catapult handshake. Flight properties are untuned. `module_initialize` registers
  the native cockpit classes; `simulate` updates `texture_replace` and `link16`.
- `src/cockpit/bake_indicator.cpp`: `FlyingCarpet::ccBakeIndicator`. It renders the
  Lua page `Cockpit/Scripts/Displays/TV/indicator/` into render target 1 (runtime
  texture `mfd0`), which the cockpit livery maps onto the TV screen.
- `src/cockpit/indicator_touch.cpp`: desktop mouse clicks on the TV screen, published
  as `TOUCH_X`, `TOUCH_Y` (-1..1), `TOUCH_BUTTON` and `TOUCH_COUNT`.
- `src/cockpit/texture_replace.cpp`: channels 8/9 replace a signed 512×512 texture
  with a CPU-updated D3D11 texture fed by `src/cockpit/window_capture.cpp`.
- `src/cockpit/camera.cpp`: `FlyingCarpet::avCamera` / `ccCamera`, an
  `avTVSensor` camera rendered into render target 3 (channels 3-5, `CAM_*`).
- `src/cockpit/moving_map.cpp`: `FlyingCarpet::avMap` / `ccMap`, the moving map in
  render target 2 (channel 2, `MAP_*`).
- `src/cockpit/link16.cpp`: receive-only datalink terminals; passes received messages
  to `LINK16_MSG_*` for `Cockpit/Scripts/Radio/Link16.lua`. Needs only
  `dcs/dcs.h`; `aircraft.cpp` calls `link16::update` from `simulate` and
  `link16::release` on FM and module release.
- `src/cockpit/cockpit.h`: entry points of every cockpit part.
- `src/dcs/dcs.h`: DCS bridge shared by all mods (`import`/`resolve`, `at`,
  `vcall`, `log`, cockpit parameters, `Param`).
- `src/dcs/cockpit_classes.h`: native cockpit class layouts (sizes, vtable slots,
  field offsets, factory records). Recheck after DCS updates.
`entry.lua` lists `flying_carpet_efm` in `binaries`; `FM/config.lua` selects it
through `FLYING_CARPET_FM`.

## Build

Visual Studio 2022 C++ tools and CMake; no Lua headers are needed. CMake fetches
MinHook v1.3.4; for an offline build, set `FETCHCONTENT_SOURCE_DIR_MINHOOK` to an
existing MinHook source checkout.

```text
cmake -S Mods/aircraft/flying-carpet/EFM -B Mods/aircraft/flying-carpet/EFM/build -G "Visual Studio 17 2022" -A x64 -DDCS_GAME_ROOT="$DCS_GAME_ROOT"
cmake --build Mods/aircraft/flying-carpet/EFM/build --config Release
cmake --install Mods/aircraft/flying-carpet/EFM/build --config Release --prefix "$OPSDCS_ROOT/Mods/aircraft/flying-carpet"
```

Deploy `bin/flying_carpet_efm.dll` with the mod to Saved Games; DLL changes require
a full DCS restart.

## Channel 8/9 window capture

Channel 9 selects Discord (`CAPTURE_SOURCE=1`), channel 8 selects Browser
(`CAPTURE_SOURCE=2`, currently Firefox).

`src/cockpit/window_capture.cpp` captures the selected window with Windows Graphics
Capture on a worker thread with its own D3D11 device. It captures only while
channel 8/9 is drawn, picks the largest visible, unminimized, uncloaked window
of `discord.exe` / `firefox.exe`, and retries every 2 s. Without a frame, the
DLL reports `CAPTURE_LIVE=0` and the channel shows static with hiss.

Frames stay in process memory; nothing is saved or sent over a network. The TV
picture can be visible to others in the simulation.