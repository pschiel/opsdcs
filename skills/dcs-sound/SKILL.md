---
name: dcs-sound
description: |
  Load to add, replace, silence or fix DCS sounds: .sdef files and waves, Lua sounders (ED_AudioAPI, onUpdate, onEvent_*, sounderName), aircraft engine, rotor, afterburner and gun sounds (sound_name, per-type keys), vehicle, weapon-station and infantry sounders (GT.snd), bomb sounders, cockpit clicks (sounds_init.lua) and device sounds (create_sound_host), mission and GUI audio, stock sound overrides, sound extraction. Has stubs for sounders, .sdef and sounds_init.lua, and scripts that record and measure what DCS plays.
---

## Model

A DCS sound has up to three parts:

- **Wave:** the audio file (`.wav` or `.ogg`) under `Sounds/Effects/`.
- **`.sdef`:** a small text file under `Sounds/sdef/` that names the wave and sets its volume, pitch, position and range. Its path without `.sdef` is the sound's key, such as `GndTech/TruckEngine`.
- **Player:** whatever starts the sound and changes it while it plays. Players use the `.sdef` key, except mission and GUI audio, which play an audio file or a wave key directly.

No single setting controls all sounds. Each kind of sound has its own player, and several can play for one unit:

| Sound | Player | Section |
| --- | --- | --- |
| Aircraft engine, rotor, afterburner, gun; shared wind, gear, landing and damage sounds | built into DCS, set with `sound_name`, per-type `.sdef` files and `has_afteburner` | `references/aircraft-builtin-sounds.md` |
| An aircraft's own sounds (engine, wind, mechanisms), on top of the built-in ones | Lua sounder, named by `sounderName` | [Sounders](#sounders), [Aircraft sounder](#aircraft-sounder) |
| Vehicle engine and movement | `GT.snd`, or a Lua sounder that replaces it | `references/ground-unit-sounds.md` |
| Vehicle, ship and infantry weapons, turret, reload; infantry steps | Lua sounders found by unit type name | `references/ground-unit-sounds.md` |
| Falling bomb, missile | Lua sounder | [Weapon sounders](#weapon-sounders) |
| Cockpit clicks | `sounds_init.lua` and `clickabledata.lua` | [Cockpit](#cockpit) |
| Other cockpit sounds (warnings, loops) | cockpit device Lua | [Cockpit](#cockpit) |
| Mission messages and music, GUI sounds | SSE functions, GUI `sound` module | [Mission and GUI](#mission-and-gui) |

A **sounder** is a Lua script under `Sounds/Sounders/`. DCS runs one instance for each object and sends it values (`onUpdate(params)`) and events (`onEvent_<name>(...)`). The script decides which sounds play and how loud. Its `ED_AudioAPI` is separate from the cockpit device functions (`create_sound_host`, `GetSelf()`).

- Stubs: `references/stubs/sounder.lua` (API, globals, values and events), `references/stubs/sdef.lua`, `references/stubs/sounds-init.lua`.
- Changed `.sdef` files (also only their `gain`) and sounder scripts need a full DCS restart. A new mission keeps the old ones. Cockpit Lua reloads with the mission (`dcs`).

## Files and keys

Put everything in the mod's `Sounds/` folder. DCS finds it without a mount; `mount_vfs_sound_path()` is logged as `OBSOLETE`. Example from the A-4E-C:

| Written in | Key | File |
| --- | --- | --- |
| Aircraft descriptor: `sounderName` | `Aircraft/Planes/A-4E-C` | `Sounds/Sounders/Aircraft/Planes/A-4E-C.lua` |
| Sounder: `createSource(host, key)` | `Aircrafts/Engines/A-4E-C/a-4e_engine_ext_front_lo` | `Sounds/sdef/<key>.sdef` |
| `.sdef`: `wave` | `Effects/Aircrafts/Engines/A-4E-C/a-4e_engine_ext_front_lo` | `Sounds/<key>.ogg` or `.wav` |

```lua
-- Sounds/sdef/MyMod/Hum.sdef
wave = "Effects/MyMod/hum"   -- Sounds/Effects/MyMod/hum.ogg or .wav
gain = 0.8
inner_radius = 10            -- m, normal volume
outer_radius = 500           -- m, silent beyond
```

- Fields, units and the volume curve by distance: `references/stubs/sdef.lua`; installed source: `$DCS_GAME_ROOT/Doc/Sounds/example.sdef`.
- A list in `wave = {...}` holds samples for that one sound (`listmode`). It does not create several sounds.
- `inherit = "<.sdef key>"` takes over all settings of another sound, also of a stock one.
- Silence a sound: an `.sdef` with the same key, `wave = "Effects/empty"` and `gain = 0.0`.

### Stock sounds and overrides

- `$DCS_GAME_ROOT/Doc/Sounds/sdef_and_wave_list.txt` lists the core `.sdef` keys and those of some modules, each followed by its `wave:` entries, if it has any. Search for a wave to find the listed `.sdef` files that play it: `Effects/Aircrafts/OH58D/OH58DLied` is under `Aircrafts/OH58D/OH58DLied.sdef`.
- In the list, `Aircrafts/<Module>/` (`Aircrafts/F-16/`, `Aircrafts/Mi-24P/`) and `Aircrafts/Engines/<EngineName>/` (`J79/`, `PackardMerlinProp/`) belong to one module or engine set. The generic sounds that every aircraft shares are directly under `Aircrafts/` (gear, flaps, brakes, wind, landing, carrier, canopy, ejection), directly under `Aircrafts/Engines/` (default engine sets, distant sounds, afterburner, rotors, APU), and under `Aircrafts/Cockpits/` (tones, RWR, gear locks, brakes), `Damage/`, `Weapons/` and `Warnings/`.
- The list leaves out the plaintext sounds of many modules (F-4E, F-14, JF-17, AJS37, ...). Search these too: `rg --files "$DCS_GAME_ROOT/Mods" "$DCS_GAME_ROOT/CoreMods" -g "*.sdef"`. A key that is in neither can still exist in a module's encrypted container.
- Most stock sounds are in encrypted containers (root `Sounds.edce` and `Sounds.edce` in modules). Their keys work although no plaintext file exists.
- A mod replaces a stock sound with a file of the same path under its `Sounds/`. The `Sounds/` folders of all mods, aircraft mods included, share one set of keys: a file at a stock key changes that sound for every aircraft that uses it, such as `Sounds/sdef/Aircrafts/Engines/CockpitAfterburner.sdef` in one mod for the cockpit afterburner of every jet that uses the generic sound. Change built-in sounds for one type only through the per-type keys (`references/aircraft-builtin-sounds.md`), and put the mod's own sounds under its own keys. A minimal sound mod is `entry.lua` (`declare_plugin`, `plugin_done`) plus `Sounds/`: `$DCS_GAME_ROOT/Doc/Sounds/SoundModExample/`, installed under `Saved Games/DCS*/Mods/resource/` (`Doc/Sounds/readme.txt`). More examples: `dcs-plugin` "Resource-only plugins".
- Without a mod, DCS also finds waves in `Saved Games/DCS/Sounds/Effects/` and `.sdef` files in `Saved Games/DCS/Sounds/sdef/`. A wave there can replace a stock wave with the same key. If an aircraft mod has the same `.sdef` key, the mod's file can win over the one in Saved Games.
- Record stock waves to files with the same keys for a sound mod: `scripts/record.py`.

## Sounders

A sounder creates its outside (`ContextWorld`) hosts and sources once when it loads, and controls them in its callbacks. An aircraft's cockpit sounds are created with its cockpit ([Aircraft sounder](#aircraft-sounder)):

```lua
-- Sounds/Sounders/Aircraft/Planes/MyPlane.lua; descriptor: sounderName = "Aircraft/Planes/MyPlane"
dofile("Tools.lua")                                                  -- stock script: updateHost

local host = ED_AudioAPI.createHost(ED_AudioAPI.ContextWorld, "main") -- place and kind of sound
local hum = ED_AudioAPI.createSource(host, "MyMod/Hum")               -- Sounds/sdef/MyMod/Hum.sdef

function onInit(params) end                                           -- aircraft: required, also empty

function onUpdate(params)
    updateHost(host, params)                                          -- follow the object
    local rpm = params.coreRPM_1 or 0
    if rpm < 0.01 then
        ED_AudioAPI.stopSource(hum)
    else
        ED_AudioAPI.setSourceGain(hum, rpm)
        ED_AudioAPI.setSourcePitch(hum, 0.5 + rpm)
        ED_AudioAPI.playSourceLooped(hum)
    end
end
```

- **Hosts:** the context is the kind of sound: `ContextWorld` (outside, 3D), `ContextCockpit` (3D), `ContextCockpit2D`, `ContextHeadphones`; all contexts: stub. Use separate hosts for outside and cockpit sounds.
- **Position:** a `ContextWorld` host does not follow its object by itself. `updateHost(host, params)` from `Tools.lua` does this, or set the parts yourself in `onUpdate`:
  - `setHostPosition(host, params.posx, params.posy, params.posz)`: keeps it with a moving object.
  - `setHostVelocity(host, params.velx, params.vely, params.velz)`: Doppler, independent of the position.
  - `setHostOrientation(host, params.orienta, params.orientb, params.orientc, params.orientd)`: turns an offset `.sdef` `position` with the object.
  - `setHostTimestamp` is not required for basic position updates.
- **Callbacks:** `onInit(params)`, `onUpdate(params)` for values that change, `onEvent_<name>(...)` for events. Each kind of object sends other values and events (stub). Old scripts with `onEvent(params)` get no events; `process(changes)` is the deprecated name of `onUpdate`.
- Event names are free: a native module can send its own event `<name>` and values to its sounder. Example handlers: `$DCS_GAME_ROOT/Mods/aircraft/SA342/Sounds/Sounders/SA342Sounders.lua` (`onEvent_M134`, `onEvent_M134Start`/`onEvent_M134Stop`, `onEvent_TurbineBreak`, `onEvent_Rotor(param, param2, param3)`, `onEvent_Blade1Hit`, `onEvent_FMAG_On`).
- **Loops and one-shots:** use separate sources for loops and for one-shots (start, stop, click). Stop a loop when its gain is very low. Use `isSourcePlaying` or your own state variables so that a one-shot does not start again on every update.
- **One-shot into a loop** (a start sound, then the running loop): the one-shot ends at its start `params.timestamp` plus its wave length. Start the loop about 0.02 s before that and give the loop `attack = 0.02` in its `.sdef`, so the loop fades in under the end of the one-shot. Started at the one-shot's end, the loop leaves an audible gap.
- **`dofile`** starts at `Sounds/Sounders/`, also inside subfolders: `dofile("Aircraft/Planes/Helper.lua")`. A bare name is not searched beside the calling script, and absolute Windows paths do not work. It also loads stock scripts that have no plaintext file (`Tools.lua`, `GroundUnits/...`).
- **Log text from a sounder:** `print` does not write to `dcs.log`, and there is no `log`, `io` or `_G`. Create a source with a key that does not exist; the key appears in the log as `source_add(host:..., proto:DEBUG/rpm=0.5, ...): can't find proto`:

```lua
ED_AudioAPI.createSource(host, "DEBUG/rpm=" .. tostring(params.coreRPM_1))
```

- Use this for a few single messages, not on every update. An uncaught `dofile("NONEXISTENT_KEY")` while the sounder loads also writes a `Sounder_create:dofile` error, but stops loading that sounder.

## Aircraft sounder

- `sounderName` in the aircraft descriptor selects `Sounds/Sounders/<sounderName>.lua`. The sounder plays in addition to the built-in sounds. Silence or replace those separately (`references/aircraft-builtin-sounds.md`).
- Define `onInit(params)`, `onEvent_cockpitCreate()` and `onEvent_cockpitDestroy()`, also as empty functions: without them, DCS logs `Sounder_process:?:0: attempt to concatenate a nil value` at the mission start.
- An AI plane can play its world sources without a player cockpit or a descriptor engine `sound_name`.
- Besides engines, it can control wind, cockpit, rotor and other sounds.
- Cockpit sounds: create the host and sources in `onEvent_cockpitCreate`, use them only while they exist, and destroy the host in `onEvent_cockpitDestroy` (AI_Lancaster). Do not use `updateHost` for cockpit hosts. A `ContextCockpit` host gets a fixed position in the cockpit with `setHostPosition`; `ContextCockpit2D` needs none. Add to the script above:

```lua
local cockpit, wind

function onEvent_cockpitCreate()
    cockpit = ED_AudioAPI.createHost(ED_AudioAPI.ContextCockpit2D, "cockpit")
    wind = ED_AudioAPI.createSource(cockpit, "MyMod/WindIn")
end

function onEvent_cockpitDestroy()
    if cockpit then ED_AudioAPI.destroyHost(cockpit) end
    cockpit, wind = nil, nil
end

local function updateCockpit(params) -- call it in onUpdate(params)
    if not wind then return end
    ED_AudioAPI.setSourceGain(wind, math.min((params.vTrue or 0) / 250, 1))
    ED_AudioAPI.playSourceLooped(wind)
end
```

- **World sources in the cockpit:** the pilot also hears the aircraft's `ContextWorld` sources, muffled with the cockpit openness (`dcs-aircraft`, canopy section). `sound.cockpit_world[<type name>]` in `$DCS_GAME_ROOT/Config/sound.lua` sets their closed `gain` and `lowpass` (Hz) per aircraft type, keyed by the exact type name (`F-16C_50` `0.15`/`1000`, `UH-1H` `0.3`/`3000`). A user line in Saved Games `Config/autoexec.cfg` (`dcs-config`), which runs after `sound.lua`, sets it for a mod type: `sound.cockpit_world['MyPlane'] = { gain = 0.4, lowpass = 3000 }`.
- A sound that must be clear inside, such as a mechanism beside the pilot, needs a cockpit source too. Playing the same loop in the world and in the cockpit, keep the cockpit source quieter (about half): two equally loud copies from different places sound wrong (comb-filtered) with a door open.
- DCS passes these EFM values (`ed_fm_get_param`) to `onUpdate(params)`. An EFM value alone plays no sound:

| EFM value | `params` |
| --- | --- |
| `ED_FM_ENGINE_N_CORE_RELATED_RPM` | `coreRPM_N` |
| `ED_FM_ENGINE_N_RELATED_RPM` | `fanRPM_N` |
| `ED_FM_ENGINE_N_COMBUSTION` | `flame_N` (combustion and start transitions; 1 = stable, below 1 = unstable or misfiring) |
| `ED_FM_ENGINE_N_RELATED_THRUST` | `thrust_N` |
| `ED_FM_ENGINE_N_CORE_RELATED_THRUST` | `turbPower_N` |
| `ED_FM_ENGINE_0_CORE_RELATED_RPM` | `APU_RPM`, not `coreRPM_0` |

- `params` holds engines `N = 1..engines_count` (aircraft descriptor, at most 6), with all five values; EFM values of higher engines do not arrive. Enum: `$DCS_GAME_ROOT/API/include/FM/wHumanCustomPhysicsAPI.h` (`ed_fm_param_enum`). Other values: stub.
- An AI-controlled aircraft of an EFM type sends its SFM values instead: every engine `1..engines_count` the same (`coreRPM_N` and `thrust_N` relative, `turbPower_N = thrust_N`, `flame_N = 1` while running, `fanRPM_N = 0`) and `APU_RPM = 0`. A sounder that reads values only a player's EFM sends needs a marker from the EFM to tell them apart, such as a fixed `ED_FM_ENGINE_0_CORE_RELATED_RPM` (`APU_RPM`) in an aircraft without an APU.
- There is no propeller or rotor RPM in `params`: `ED_FM_PROPELLER_0_RPM` only drives the built-in helicopter rotor sound. To control a rotor sound in a sounder, send the rotor speed through an unused engine, such as `ED_FM_ENGINE_2_CORE_RELATED_RPM` as `coreRPM_2`. With a jet `engine.type` and no `sound_name`, a `coreRPM_N` above 0 also plays DCS's generic jet sound for that engine: silence it (`references/aircraft-builtin-sounds.md`).
- An aircraft without `sounderName` can still have a sounder from its DLL instead of a script. The OH-58D's external sounder is in `$DCS_GAME_ROOT/CoreMods/aircraft/OH-58D/bin/OH58D_AI.dll`, so a search in `Sounds/Sounders` finds nothing.
- Examples: `$USERPROFILE/Saved Games/DCS/Mods/aircraft/A-4E-C/Sounds/Sounders/Aircraft/Engines/J52P8.lua` (pitch and gain curves per source; its helper functions belong to the mod, not to `ED_AudioAPI`), `.../AI_Lancaster/Sounds/Sounders/Aircraft/Aircraft.lua` (complete aircraft with cockpit hosts; `sounderName = "Aircraft/Planes/Lancaster"`), `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Sounds/Sounders/Aircraft/Planes/DebugMod.lua` (one test tone per value), `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Sounds/Sounders/Aircraft/Planes/KITT.lua` (own engine sound from EFM values with start, RPM and load loops, stop; door and window sounds; world and cockpit sources per part). Others: search for `sounderName\s*=\s*"` in `$DCS_GAME_ROOT/CoreMods/aircraft` and in the Saved Games mods.

## Weapon sounders

`sounderName` in `declare_weapon` selects a script like on an aircraft: `"Weapons/MyBomb"` is `Sounds/Sounders/Weapons/MyBomb.lua`. Whether DCS uses it depends on the weapon:

| Weapon | Sounder |
| --- | --- |
| Bomb (copy of `BR_250`, `scheme = "bomb-common"`) | its own `sounderName`: `onInit`, `onEvent_init(caliber in mm)`, then `onUpdate` while it falls |
| AIM-120 copy (`wAmmunitionSelfHoming`) | always `Weapons/Missile`, also with its own `sounderName`: `onInit`, `onEvent_init(caliber in mm)`, `onUpdate`. The key is shared: a mod file with this key can also change other missiles (untested) |
| Rocket (BM-13's M-13, `nurs-standard`) | none, `sounderName` is ignored |

`onUpdate` gets only the common position and velocity values. Other schemes and shells are not tested. Launch sounds of surface weapons: `references/ground-unit-sounds.md`.

## Cockpit

**Clicks:** when `device_init.lua` defines `MainPanel`, DCS loads `sounds_init.lua` and `clickabledata.lua`. `sounds_init.lua` maps sound IDs to `.sdef` keys, and `clickabledata.lua` assigns the IDs to the controls. The IDs can be named in a shared `sound_defs.lua`. Schema: `references/stubs/sounds-init.lua`; example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/sounds_init.lua`.

- `sound` is a list with one ID list per action. A plain `sound = ID` plays nothing.
- A one-action button that is not animated uses `sound = {{RELEASE_ID, PRESS_ID}}`: release first, then press (`debug-mod/Cockpit/Scripts/clickable_defs.lua`). `{{ID}}` plays on press and release. `{{A}, {B}}` plays A both times.
- Without `sound`, a button or switch that is not animated plays DCS's standard click. With `is_repeatable`, the button clicks again and again while it is held. Animated controls and the wheel of a `LEV` are silent.
- ID `-2` is silent and also turns off the standard click, without changing how the button moves: `{{-2, PRESS_ID}}` plays only on press, `{{RELEASE_ID, -2}}` only on release, `{{-2, -2}}` never. Stock modules name this value `SOUND_NOSOUND = -2` (`CH-47F/Cockpit/Scripts/sounds.lua`). `animated` also silences it, but delays the command until the movement ends (`dcs-cockpit`).
- A device sound started in `SetCommand` plays in addition to the click (`$OPSDCS_ROOT/Mods/aircraft/flying-carpet/Cockpit/Scripts/Systems/Atari.lua`). If only the device sound should play, use `sound = {{-2, -2}}`.

**Device sounds:** create them in the device's `post_initialize()`:

```lua
local host = create_sound_host("MY_DEVICE", "2D", 0, 0, 0) -- name, "2D" | "3D" | "HEADPHONES", position
local tone = host:create_sound("MyMod/Tone")               -- .sdef key
tone:play_continue()                                       -- also play_once(), stop(), is_playing()
```

- `"2D"` uses the In-Cockpit volume setting, `"HEADPHONES"` the Headphones volume.
- Device sounds play only in the cockpit view; in the external views they are silent. A sound that must also be heard outside (doors, canopy, engine) goes through the aircraft sounder ([Aircraft sounder](#aircraft-sounder)).

## Mission and GUI

- Mission files: put the audio file into the `.miz` under `sounds/` (`dcs-mission`) and pass that path: `trigger.action.outSound("sounds/name.ogg")`. Radio example: `../dcs-sse/examples/radio-transmit-from-point-or-unit.lua`.
- SSE functions: `trigger.action.outSound`, `outSoundForCoalition`, `outSoundForCountry`, `outSoundForGroup`, `outSoundForUnit` and `radioTransmission` (`../dcs-sse/references/stubs/sse.lua`).
- GUI: `require("sound")` plays music and effects and sets their volume (`playMusic`, `playSound`, gain functions; `../dcs-lua/references/stubs/packages/sound.lua`).
- `playSound(wave_key)` plays a wave without extracting it. Use the `wave:` value from `sdef_and_wave_list.txt` without extension, such as `"Effects/Aircrafts/Engines/Distant_Jet_Flyby_S"`, not the `.sdef` key or a `Sounds/` prefix.
- `getWaveInfo(wave_key)` returns the duration if DCS finds the wave. Check it first: `playSound` plays the whole wave and cannot be stopped; `setEffectsGain(0)` mutes it.
- Both only test the wave. They do not show which sounder or source plays it in the simulation.

## Testing and troubleshooting

- No sound: check the player's key, the `.sdef` path, its `wave` path and the mounted file. `can't find proto` in `dcs.log` is a missing `.sdef`; also check the log for script load errors. Check that the sounder loads by writing text from it ([Sounders](#sounders)).
- Wrong volume or direction: check `gain`, `position`, `direction`, the radii and the cone. Wrong playback: check `detached`, `streaming`, `listmode`, `attack` and `release`.
- `scripts/listen.py` records the default speaker's output (loopback), independent of the Windows volume and including other programs. It prints the level, the strongest frequencies, and which `--expect` test tones play and their common pitch factor. Sine test waves: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Sounds/Effects/DebugMod/Sounder*.wav` (220-1100 Hz). Give each sound its own tone to see which one plays.

## Routing

- Aircraft descriptor: `dcs-aircraft`. `SFM_Data.engine` and EFM values: `dcs-fm`. Units and `GT.snd`: `dcs-surface-unit`. Weapons: `dcs-weapons`. Sound mods and `entry.lua`: `dcs-plugin`.
- `device_init.lua` and clickables: `dcs-cockpit`. Devices: `dcs-device`. Native sounders: `dcs-cpp`. Mission scripts: `dcs-sse`.
