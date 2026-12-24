# Debug Mod

A box-shaped aircraft for trying things out. The model is a handful of cubes; what matters is underneath:
one mod that has a working, commented example of most features a DCS aircraft modder sooner or later asks
about, from cockpit devices and radios to carrier gear and multicrew.

It doubles as a research tool. The cockpit scripts write the contents of each Lua environment to `dcs.log`,
which shows what DCS offers a device and what changed after an update.

Flight models are placeholders: both the EFM and the SFM get the aircraft into the air and back, so the
systems can be tested in flight, but neither is tuned.

## What's in it

- Cockpit: electrics, ADI, standby compass, NVG, radar and RWR, clickable panel
- MFDs: a basic indicator setup with three displays and page switching, plus test pages
- Radios: two UHF, VHF AM and FM, guard and intercom, with Mission Editor presets
- Multiplayer: synchronised cockpit state and two seats with control handover
- Airframe: brake chute, carrier launch bar and arresting hook, refuelling probe, three mirrors (the DCS
  maximum), AI lights
- Damage: damage cells with wing breakoff (both debris styles), and an X-ray damage model with its own shape
- Effects: overwing vapor, startup flame
- Lua dumps and helpers for checking the cockpit environments
- EFM source in `EFM/`, with its own `README.md`

## Use

Copy the folder to `Saved Games/DCS/Mods/aircraft/` and restart DCS. Instant Action has ready missions:
cold and hot start, night, air refuelling, carrier launch and landing. Single player and multiplayer.

| Type | |
| --- | --- |
| `DebugMod` | flyable, EFM |
| `DebugMod-SFM` | flyable, built-in SFM (the same data the AI flies) |
| `DebugMod-Piston` | flyable, EFM with piston engine effects |
| `DebugMod-XRay` | AI only, X-ray damage model |
| `DebugMod-Weapons` | AI only, shooter for weapon tests |

## Notes

- Known `dcs.log` messages that do no harm: missing ILV, `uh1h_pipeJetFire` deprecation, OXYGEN link for
  `HEARING`, `mirrorsN` not found.
