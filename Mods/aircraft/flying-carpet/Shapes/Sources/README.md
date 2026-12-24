# Flying Carpet model source

- `build_flying_carpet.py`: builds `../flying-carpet.edm` (exterior) and `../Cockpit_FlyingCarpet.edm` (TV and Atari in the cockpit) from the downloads below, and writes their textures into `Textures/`.
- `flying_carpet_parts.json`: the hand-made data on top of the downloads, one section per part: `carpet` (object offset, the six woven bort-number patches, bounding box, connectors, gear collision lines), `gun` (aim root and muzzle connector), `character` (rig transform, the seated pose of all bones, head/torso yaw and salute actions), `devices` (for every TV and Atari object of both EDMs: the GLB faces it uses, its transform, connectors and actions).
- `build_flying_carpet_args.py`: writes `Cockpit/Scripts/argument_defs.lua`.

## Rebuild

Download the five models into one folder (default `D:/Blender`, else set `BLENDER_ORIGINALS`):

| Model | Folder | Files the builder reads |
| --- | --- | --- |
| ["Flying Carpet"](https://sketchfab.com/3d-models/flying-carpet-2be3311db3724f268179e9cf696df743) | `Aircraft/Flying Carpet` | `source/carpet-01-original.blend`, `textures/` |
| ["Tm Phoenix V2"](https://sketchfab.com/3d-models/tm-phoenix-v2-csgo-terrorist-characters-8cd9781067b24cf4b36f0f2916f9ac35) | `Characters/TM Phoenix v2 CSGO Terrorist` | `source/tm_phoenix_v2/tm_phoenix_v2.fbx`, `textures/*.png` |
| Fedorov-Shpagin 1922 (Pavel Kutejnikov) | `Weapons/Fedorov-Shpagin Machine Gun Model 1922` | `source/MachineGun.blend`, `source/textures_{gun,bipod,magazine}/` |
| ["Old TV"](https://sketchfab.com/3d-models/old-tv-7cef86bade2b447d841c333bcab9287c) | `Devices/Old TV` | `old_tv.glb` |
| ["Atari 800 XL"](https://sketchfab.com/3d-models/atari-800-xl-4c13f37ab16a4bf7b5fee746cbe3634d) | `Devices/Atari 800 XL` | `atari_800_xl.glb` |

Then run, with Blender 4.5 and the official EDM exporter:

    blender -b --python Mods/aircraft/flying-carpet/Shapes/Sources/build_flying_carpet.py

`FLYING_CARPET_EXPORT_OVERWRITE=1` replaces existing EDMs; `OPSDCS_ROOT` is needed if the script is copied elsewhere. The builder starts from an empty scene for each EDM, stops on an audit or export error, and prints the preflight warnings.

`Textures/FlyingCarpet_BortDigits.png` (the woven digit atlas) and `Textures/OldTV_Screen_Placeholder.png` are part of the mod, not of a download; all other textures are written by the builder.

Licenses: `../../ATTRIBUTION.md`.
