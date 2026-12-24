# Built-In Aircraft Sounds

DCS plays these sounds without a Lua sounder: engines, rotors, afterburner, guns, wind, gear, flaps, brakes, landing, carrier and damage. `SFM_Data.engine.type` selects the engine sounds of a plane; helicopters have their own fields. A Lua sounder (`sounderName`) plays in addition and does not replace them: silence the built-in sounds here when the sounder plays the engine.

## Per-type and shared keys

`bin/Sound.dll` asks for fixed `.sdef` keys, and for some keys it inserts a name (`%s`). These per-type keys and the descriptor fields change a built-in sound for one type:

| Sound | Outside | Cockpit |
| --- | --- | --- |
| Jet engine ([Jet planes](#jet-planes)) | `SFM_Data.engine.sound_name` | per-type keys under `Aircrafts/Engines/<TypeName>/` |
| Piston engine and starter ([Piston planes](#piston-planes)) | per-type keys under `Aircrafts/<TypeName>/` | the same |
| Turboprop engine ([Turboprop planes](#turboprop-planes)) | stock only | stock only |
| Helicopter ([Helicopters](#helicopters)) | `sound_name` (rotor), `engine_data.sound_name` (engine) | built-in cockpit sound: not covered here; additional sounds: Lua sounder (`../SKILL.md` "Aircraft sounder") |
| Gun ([Guns](#guns)) | per-type keys under `Aircrafts/<TypeName>/` | the same |

- Keys without a name are fixed and shared by every mod type, such as the afterburner, distant and flyby sounds (`../SKILL.md` "Stock sounds and overrides").
- List the keys DCS builds from a name:

  ```text
  rg -a -o "[ -~]{4,}" "$DCS_GAME_ROOT/bin/Sound.dll" | rg "%s" | rg "/"
  ```

- Of the listed keys, the jet starter keys `Aircrafts/Engines/<TypeName>/Starter`, `StarterSpinDown`, `StarterClutch` and `Cockpit/Starter*In` are untested. `Aircrafts/<TypeName>/ThrottleIn` has no effect; the other control sounds after `Aircrafts/%s/` in `Sound.dll` (`StickPitchLim`, `StickRollLim`, `RudderLim`, `ThrottleLim` and their `In` keys) are untested.
- Folders of stock modules, such as `Aircrafts/F-16/Afterburner`, `Aircrafts/FA-18/Cockpit/Afterburner_In` or `Aircrafts/AH-64D/Flyby_Close_Fast`, do not apply to a mod type.

## Jet planes

Every `type` except `"Piston"`, `"Inline"`, `"Radial"` and `"TurboProp"`. Without `sound_name` and without the cockpit keys, a mod jet plays DCS's generic Su-25 engine sounds, with a whistle that rises with core RPM.

**Outside:** `SFM_Data.engine.sound_name` is a list of `.sdef` keys relative to `Aircrafts/Engines/`. `"DebugMod/Front"` is `Sounds/sdef/Aircrafts/Engines/DebugMod/Front.sdef`. The place in the list is the role:

| Place | Sound |
| --- | --- |
| 1, 2 | front, front 2 |
| 3 | around |
| 4, 5 | back, back 2 |
| 6, 7 | additional |

- Each place selects one `.sdef`. Entries after the seventh are ignored. `{}` silences all outside engine sounds.
- A string instead of a list is one full key, including `Aircrafts/Engines/`, for place 1 only. The other places stay silent. If the key does not exist, all are silent.
- Pitch is proportional to core RPM: `ED_FM_ENGINE_n_CORE_RELATED_RPM` for a player EFM, the aircraft's Lua SFM for AI. Places 4, 5 and 7 become audible only at higher RPM; 4 and 5 have a higher pitch than the others.
- A fly-by (F3) of a mod jet, player or AI, plays these engine sounds with distance and Doppler. The dry distant keys `Aircrafts/Engines/Distant_Jet_Front`, `_Front2`, `_Side`, `_Back`, `_Flyby_S` and `_Flyby_B` do not play for a mod jet, and per-type copies under `Aircrafts/<TypeName>/` or `Aircrafts/Engines/<TypeName>/` have no effect.

**Cockpit:** `sound_name` does not set these. They are `.sdef` files with fixed names under `Sounds/sdef/Aircrafts/Engines/<TypeName>/`:

| Engine | Keys |
| --- | --- |
| 1 | `LeftIn`, `LeftIn2`, `AmbientLeft` |
| 2 | `RightIn`, `RightIn2`, `AmbientRight` |

- With `engines_count = 1`, only the keys of engine 1 play. Engines 3 and up have no cockpit engine sound.
- The pitch of `*In` and `*In2` follows the core RPM of their engine. `Ambient*` keeps its pitch and gets louder with RPM.
- Silence a key: `wave = "Effects/empty"` and `gain = 0.0`. Use a stock sound with its stock settings: `inherit = "Aircrafts/Engines/F15InEngineL"`.
- Example, all six keys silenced: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Sounds/sdef/Aircrafts/Engines/DebugMod/`.

**Afterburner:** shared keys under `Aircrafts/Engines/`. A per-type copy of `Distant_Jet_Afterburner` under `Aircrafts/<TypeName>/` or `Aircrafts/Engines/<TypeName>/` has no effect:

| Where | Keys |
| --- | --- |
| Cockpit | `CockpitAfterburner`; `CockpitAfterburnerFake` with the sound option "Loud Cockpit Afterburner Sound" (`FakeAfterburner`) |
| Outside | `PlaneAfterburner`, `PlaneNearbyAfterburner`, `Distant_Jet_Afterburner`, `Distant_Jet_Afterburner_Front`, `_Front2`, `_Side`, `_Back`, `_Flyby_S`, `_Flyby_B` |

- They play with `has_afteburner = true` while the afterburner args 28/29 are above 0, and get louder as the args rise. A player EFM writes the args (`../../dcs-aircraft/references/effects.md`).
- `has_afteburner = false` silences all of them for that type, inside and outside, but also removes the `engines_nozzles` flame and the SFM afterburner (thrust above `ForsRUD`, RPM curve: `../../dcs-fm/references/sfm.md`).
- Own afterburner sound: play it from the Lua sounder under the mod's own keys (`../SKILL.md` "Aircraft sounder"), on top of the stock sound or, with `has_afteburner = false`, alone.

## Piston planes

Piston and turboprop engines use other sounds than jets, and `SFM_Data.engine.sound_name` does not apply to piston engines.

- `Sounds/sdef/Aircrafts/<TypeName>/<key>.sdef` (without `Engines/`) replaces the stock piston sound `<key>` for that type, such as `Engine` (outside) and `Cockpit/EngineIn` (cockpit).
- Key lists: `$DCS_GAME_ROOT/CoreMods/aircraft/I-16/Sounds/sdef/Aircrafts/I-16/` (outside, plaintext); `Aircrafts/La-7/` in `$DCS_GAME_ROOT/Doc/Sounds/sdef_and_wave_list.txt` (outside and cockpit).
- On the pilot's client, the sound follows the absolute shaft speed `ED_FM_ENGINE_n_CORE_RPM` of the EFM in rev/min, and `ED_FM_ENGINE_n_GAIN` scales it. Percent values in `CORE_RPM` leave it almost silent.
- On other clients, it follows `ED_FM_ENGINE_n_CORE_RELATED_RPM` with the descriptor's `Nominal_RPM`. `CORE_RPM` and `GAIN` have no effect there: set all four. Both values also drive the exhaust stack fire: `../../dcs-aircraft/references/effects.md`.
- To silence the engine inside and outside, add a silent per-type file for every key of the stock set `Aircrafts/Engines/PackardMerlinProp/` (listed in `sdef_and_wave_list.txt`), plus `StarterSpinDown`, `StarterClutch`, `Cockpit/StarterIn`, `Cockpit/StarterSpinDownIn` and `Cockpit/StarterClutchIn`.
- Per-type `PlaneWind` and `PlaneWingTurbulence` (in the La-7 and I-16 folders) have no effect on a mod type.

## Turboprop planes

- `"TurboProp"` plays stock propeller and turbine sounds. Per-type files do not replace them.
- For your own turboprop sound, declare a jet `type`, silence the jet sounds (`sound_name = {}` and the six cockpit keys), and play the propeller and turbine in the Lua sounder.

## Helicopters

The rotor and the engine each have a field. Both name an `.sdef` key:

| Field | Plays | Speed from the EFM |
| --- | --- | --- |
| `sound_name` | while the rotor turns | `ED_FM_PROPELLER_0_RPM`, in rev/min. DCS compares it with `rotor_RPM` (normal rotor speed, rev/min) from the aircraft Lua to set the pitch |
| `engine_data.sound_name` | while the engine core turns, at the `position` from the `.sdef`; the pitch follows the core speed | `ED_FM_ENGINE_1_CORE_RELATED_RPM`, 0 = stopped (silent), 1 = maximum |

- `sound_name` is one string for the main rotor. A different tail rotor sound needs a source in a Lua sounder.
- `ED_FM_PROPELLER_0_INTEGRITY_FACTOR` is the condition of the rotor: 1 = intact, 0 = broken and silent.
- For AI, the rotor and engine state come from its SFM.

## Guns

The gun of the aircraft's `Guns` table (`gun_mount`) plays per-type keys under `Aircrafts/<TypeName>/`. A file there replaces the stock gun sound for that type, inside and outside:

| Key | Where |
| --- | --- |
| `Cannon`, `CannonEnd` | outside |
| `CannonIn`, `CannonEndIn` | cockpit |
| `CannonLowRPM`, `CannonLowRPMIn` | untested |
| `Gunpod`, `GunpodEnd`, `GunpodIn` | untested |

- Stock example: `Aircrafts/La-7/Cannon` in `$DCS_GAME_ROOT/Doc/Sounds/sdef_and_wave_list.txt`.
- Shell impacts are separate world sounds and stay.
