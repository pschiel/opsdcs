# KITT

A drivable KITT for DCS: a Trans Am in an aircraft slot, with a detailed clickable cockpit and its own EFM. Single-player fun and demo mod.

**SP version:** made for single player. `kitt.edm` has the whole cockpit with the same arguments as `Cockpit_KITT.edm`, and the devices write them to both models. DCS draws only `kitt.edm` in the external views, in the mirrors and in the TV camera pictures, so the lit cockpit shows there too. In the cockpit view, argument 114 hides that interior copy, so a TV camera then shows the car without it. Other players in multiplayer would only see the arguments listed in `net_animation`.

**Player only:** an AI KITT cannot take off. Its SFM has no lift and no thrust, and the AI cannot open the wings. It still taxis and blocks the runway, so place AI KITTs as Uncontrolled.

**Immortal:** turbo boost jumps and hard landings break the suspension. Turn on Options → Gameplay → Immortal to
keep driving.

## Rules

- Everything can be rebuilt from the original downloads. Changes go into the scripts, hand-made images with their source into the repository. Sources and credits: `ATTRIBUTION.md`.

## F.L.A.G. Mobile Unit

Place **[ops] F.L.A.G. Semi (GMC General)** and **[ops] F.L.A.G. Trailer (Dorsey Drop Van)** separately under Static Objects → Structures. `Semi.lua` and `Trailer.lua` register parked statics. The trailer starts closed: argument **600** is latched at **0**, lowered with the wheel boards retracted at **0.65**, and fully deployed at **1**. On the ground-unit trailer, RED opens it and GREEN closes it. `Scripts/kitt-ramp.lua` opens it on approach inside 50 m, closes it on departure past 15 m, and rearms beyond 50 m; `KittRamp.open()`, `.close()` and `.auto()` control it by hand.

The ramp and cargo floor each have one upward-facing collision surface. The ramp spans both wheel boards and continues its slope to 0.40 m below level ground. The two surfaces meet at the hinge without a vertical face across the doorway. Loading uses normal tire contact and throttle. `Missions/QuickStart/KITT - Caucasus - Tow Test.miz` has a coupled ground-unit rig for moving drive-in tests.

For the automated single-player drive-in test, run the command at the top of `Scripts/kitt-ramp-test.lua`. It approaches at 2 m/s, caps gas at 15%, brakes inside and checks that KITT stays level at cargo-floor height for three seconds. Set `KittRampTest.reverseAfterParking=true` in mission Lua during the approach to test backing out as well.

Build: [F.L.A.G. semi and trailer](#flag-semi-and-trailer).

## Try it

Keys: `Input/KITT/keyboard/default.lua`, or the categories "KITT Systems", "KITT Lights", "KITT Doors and Windows" and "KITT Driving" in the controls. The EFM gets the steering and pedal axes (bound without `cockpit_device_id`), moves the steering wheel and the pedals, writes `KITT_STEERING`, `KITT_GAS`, `KITT_BRAKE`, and drives the car: engine RPM (`KITT_ENGINE_RPM`), drive force, brakes, steering and stability help (`EFM/README.md`). Horn: `KITT_HORN` (`Systems/Wheel.lua`); gear: `KITT_GEAR` (`Systems/Gear_Selector.lua`). The buttons do nothing yet: with power, their lights glow dim.

Cockpit Lua (`Cockpit/Scripts/`): `devices.lua` and `command_defs.lua` (IDs), `argument_defs.lua` (all arguments, written by the build), `light_defs.lua` (brightness of the lights), `clickable_defs.lua` (helpers for `clickabledata.lua`), helpers in `Common/`, the LCD and TV pages in `Displays/LCD/` and `Displays/TV/`. The devices are in `Systems/` (`Sensors` in `Sensors/`), one per part of the car, connected by parameters:

| Device | What |
| --- | --- |
| `Electrics` | POWER, the battery and the bus (`avSimpleElectricSystem`), power-up sequence and light test, glow of the bars |
| `Drive` | AUTO, NORM, PURSUIT and the cruise lamps |
| `Gear_Selector` | the gear lever: step keys, `KITT_GEAR`, the same position in the exterior model |
| `Sensors` | speed and heading (`get_base_data`); later the bars of the readings |
| `Speedometer`, `Tachometer` | MPH and kRPM displays with label and lamps |
| `Navigation` | the left side: number and text display, GUIDANCE, SYST. RDY |
| `Wheel` | steering wheel: horn, its buttons and lamps, logo (the EFM turns it) |
| `Center_Console`, `Roof_Console` | their buttons and lamps; the center console also the TV pages |
| `Voice`, `Scanner`, `Lights`, `Doors`, `Wipers`, `Wings`, `Mirrors` | as the names say |

The definitions are grouped: `arguments.WHEEL.BUTTON_LIGHTS`, `device_commands.EFM.STEERING_AXIS`, `lights.WHEEL.LOGO`. The car starts cold: POWER switches the battery, and `Electrics` sends `device_commands.POWER` to each device a moment later (`POWER_UP` in `Electrics.lua`). The light test is only in `Electrics` (`TEST`): it sets the lights to their test values and puts the old values back. Each device writes its lights once with the brightness from `light_defs.lua` (`tools.set` with a whole group), so you can overwrite any light argument yourself until the next power change. `Common/lcd.lua` helps with the displays. Bars and lamps wait for their logic; the displays come on and show 000, 00, 000.0 and an empty text.

All parameters are set in the Export environment and are reset by a mission restart. More are at the top of every device script:

```lua
get_param_handle("KITT_DRIVE_MODE"):set(1)            -- 0 none, 1 AUTO, 2 NORM, 3 PURSUIT (needs power)
get_param_handle("KITT_DISPLAY_MPH_ON"):set(0)        -- display off, also _RPM_ON, _NUMBER_ON, _TEXT_ON (start: on)
get_param_handle("KITT_DISPLAY_MPH_SOURCE"):set(1)    -- 0 sensor, 1 manual: shows KITT_DISPLAY_MPH; also RPM, NUMBER, TEXT
get_param_handle("KITT_DISPLAY_MPH"):set(88)          -- manual value; KITT_DISPLAY_RPM in hundreds, _NUMBER, _TEXT
get_param_handle("KITT_TV_LEFT"):set(3)               -- subpage of the TV (also KITT_TV_RIGHT), shown while there is power
get_param_handle("KITT_TRAJECTORY_ANGLE"):get()       -- Trajectory Guide angle in degrees: 0, 10, 20 (start), 30, 45, 60, 75, 80
get_param_handle("KITT_TURBO_BOOST_STATE"):get()      -- turbo boost (EFM): 0 idle, 1 nose up, 2 thrust, 3 in the air
get_param_handle("KITT_WIPERS"):set(1)                -- 0 off, 1 continuous, 2 interval
get_param_handle("KITT_MIRROR_LEFT_UP_DOWN"):set(0.5) -- -1..1, also LEFT_LEFT_RIGHT, RIGHT_UP_DOWN, RIGHT_LEFT_RIGHT
get_param_handle("KITT_WINGS"):set(1)                 -- 0 close, 1 open; the doors must be closed
get_param_handle("KITT_WING_BEND_LEFT"):set(0.5)      -- -1 down..1 up, also RIGHT; only when fully open
get_param_handle("KITT_SCANNER"):set(1)               -- 0 off, 1 on, 2 test of single cells, 3 view of the brightness steps
get_param_handle("KITT_SCANNER_SWEEP"):set(0.8)       -- seconds from side to side, also DECAY, SUSTAIN, START_ALL, ...
get_param_handle("KITT_HEADLIGHTS"):set(1)            -- 1 on, with power (also KITT_FRONT_LIGHTS, KITT_UNDERGLOW); parking lights come with power
get_param_handle("KITT_LEVEL_TAIL"):set(0.02)         -- brightness of one kind of exterior lamp, see Lights.lua
get_param_handle("KITT_DOME_SWITCH"):set(2)            -- 0 off, 1 auto (doors), 2 on; KITT_FOOTWELL_LIGHTS 1 = on; KITT_LEVEL_DOME, KITT_LEVEL_FOOTWELL: 0..1
get_param_handle("KITT_DOOR_LEFT"):set(1)             -- 0 close, 1 open, also RIGHT; KITT_WINDOW_LEFT: 0 closed..1 lowered
get_param_handle("KITT_VOICE_PLAY"):set("1 1, 0.3 0.3, 0.5 0.3") -- voice box: spikes as level and seconds until the next one, "demo" or "stop"
get_param_handle("KITT_VOICE"):set(0.5)               -- voice box level while no sequence plays; settings: Voice.lua
get_param_handle("KITT_LIGHT_TEST"):set(1)            -- everything on (bars, lamps, labels, LCD segments, voice box); also a key
GetDevice(0):set_argument_value(<argument>, 0.13)     -- set a light yourself (argument_defs.lua); bars: n / number of cells,
                                                      -- lamp groups: (1 = left + 2 = middle + 4 = right) / 7
get_param_handle("KITT_VOICE_MANUAL"):set(1)          -- the voice box stops writing its cells (they change every frame)
```

Arguments: all numbers in `build_kitt_args.py`, the same in both models; the build writes them to `Cockpit/Scripts/argument_defs.lua`. Our own ones are 600-1023: DCS has only 1024 exterior arguments, and a write above 1023 crashes DCS later. Test missions: Instant Action in DCS, files in `Missions/QuickStart/` (Day, Evening, Night, Rain), listed in its `quickstart.lua`.

## Build

### KITT car

[Source model](https://www.artstation.com/marketplace/p/Apdzx/knight-rider). Unzip `Knight_Rider_FBX.zip` and `Knight_Rider_Vray.zip` into `D:/Blender/Vehicles/KITT` (`KITT_WORK`), each into the folder with its name, then run in `Shapes/Sources/`:

```text
blender -b --python-exit-code 1 --python build_kitt.py
```

This writes `Textures/kitt_*`, `kitt.edm`, `Cockpit_KITT.edm` and `<KITT_WORK>/kitt.blend`. **Every build overwrites `kitt.blend`.** Each script explains its part at the top. Not part of this build:

- `Cockpit_KITT.edm.ilv`: baked in ModelViewer, settings in `Cockpit_KITT.edm.lua`. Bake it again after larger changes to the cabin's shape, materials or origin
- `build_kitt_dashboard.py` alone: the first test model of the bars, with a darker unlit image. The build only uses its positions
- `Cockpit/Resources/Fonts/build_segment_fonts.py`: display fonts, and the shapes of the painted segments
- `build_kitt_keypad.py` alone (with Pillow): keypad labels and gear letters
- `Cockpit/Resources/Fonts/build_tv_font.py` (with Pillow and texconv): DS-Digital atlas of the TV pages, from `<KITT_WORK>/Fonts/Dashboard/DS-DIGI.TTF`
- `read_vray_materials.py`: only if the V-Ray file changes
- `build_kitt_wireframe.py` (plain Python): the line model of the rotating wireframe TV page, `Cockpit/Scripts/Displays/TV/Wireframe/model.lua`
- `Sounds/Sources/split_voice_list.py` (with NumPy, SoundFile and ffmpeg): splits a recording of a spoken list (e.g. the airbases of a map) into one trimmed `.ogg` per name, named after it, e.g. into `Sounds/Effects/KITT/Voice/airbases/caucasus/`; `--trim` trims a single recording
- `Sounds/Sources/make_voice_lines.py` (with NumPy, SciPy and SoundFile): for every `Sounds/Effects/KITT/Voice/**/*.ogg` its `.sdef` and the voice box animation, in `Cockpit/Scripts/voice_lines.lua` (`Systems/Voice.lua` plays both together)
- `Cockpit/Resources/IndicationTextures/build_trajectory_guide.py` (with Pillow and NumPy): chart and KITT silhouette of the Trajectory Guide TV page, from `<KITT_WORK>/TV Content/`
- EFM and its logs: `EFM/README.md`

Earlier tests and scanner pictures are in `<KITT_WORK>/previous/`: the scanner is simulated in `kitt-scanner/index.html`, the voice box in `kitt-voicebox/index.html`. Dashboard pictures: `Images/`.

### FLAG semi and trailer

From `Shapes/Sources/` in this checkout, run on Windows with Blender 4.5, the enabled ED exporter and `uv` on `PATH`:

```text
blender -b --python-exit-code 1 --python build_semi.py
```

[`build_semi.py`](Shapes/Sources/build_semi.py) writes `Shapes/FLAG_GMC_General.edm`, `Shapes/FLAG_Dorsey.edm` and their textures to `Textures/`. All model inputs are in the repository; the KITT car downloads and reference-photo folder are not needed. `FLAG_PAINT_DDS=1` writes the paint as BC7 DDS instead of PNG (less video memory, more disk; needs DirectXTex `texconv`). The tire and ramp-plate textures are converted ones, kept in `Textures/`: the tire from ["Used tire / tyre"](https://www.fab.com/listings/c82352d1-1a9b-499c-8ec1-ceb4723fc234) (`D:/Blender/Objects/used-tire-tyre`), the plate from the Megascans ["Metal Tread Plate"](https://www.fab.com/listings/9f24e5bf-1c01-40d6-93a5-36bec4209645) (`metal_tread_plate_ukukfgmew`, `D:/Textures/Megascans`).
