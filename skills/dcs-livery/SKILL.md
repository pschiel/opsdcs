---
name: dcs-livery
description: |
  Load to create, package or fix DCS liveries (skins, paint schemes) and their description.lua: livery folders and zips, texture replacements per model material and channel (diffuse, normal, decal, roughmet, damage, glass), local, shared and mounted textures, custom_args, names, countries and list order, livery_id in missions and scripts, and cockpit liveries (kneeboard, mirrors, displays). Has a description.lua stub and an annotated example.
---

# Skill: dcs-livery

## Model

A livery changes how an existing model looks without changing its EDM file. It is a folder or zip with a `description.lua` and usually some textures. `description.lua` does two things:

- `livery` replaces textures. Each entry names a material of the model, one of its texture channels (such as color or normals) and the new texture. Everything without an entry keeps the model's own texture.
- `custom_args` sets model arguments to fixed values, for example to open a canopy or show a ladder.

The folder above the livery is its target: the unit type, or the EDM name of a cockpit. DCS finds all liveries when it starts. A unit uses the livery named by its `livery_id`; a cockpit uses the one named by `livery` in `mainpanel_init.lua`, or `default` if `livery` is not set.

Build order: find the target folder, get the material names from ModelViewer, write `description.lua`, add the textures, restart DCS, select the livery.

- Globals, fields and constants: `references/stubs/description.lua`.
- Annotated, aircraft-specific template: `examples/description.lua`. Replace its placeholder texture and check its `custom_args` against your model.

## Folders and zips

| Livery | Place |
| --- | --- |
| User livery | `Saved Games/DCS/Liveries/<target>/<livery>/` |
| In a mod | `<mod>/Liveries/<target>/<livery>/`; mount the root once in `entry.lua`: `mount_vfs_liveries_path(current_mod_path .. "/Liveries")` |
| In a mod, zipped | `<mod>/Liveries/<target>/<livery>.zip` with `description.lua` at the top level of the zip. Zips in `Saved Games/DCS/Liveries` are not found: unpack them. |

- `<target>` of a unit is its type name, or `livery_entry` from its descriptor. Upper and lower case do not matter. Replace `/` in a type name with `_`. Check the module's installed livery folders or its type name; the updater ID, plugin ID and install folder can differ.
- `<target>` of a cockpit: [Cockpit liveries](#cockpit-liveries).
- Only folders directly under `<target>` that contain `description.lua` become liveries. Deeper folders are not searched, and a folder without `description.lua` can hold [shared textures](#texture-paths).
- A mod livery hides a livery with the same target and folder name in `Saved Games/DCS/Liveries`.

## `description.lua`

```lua
name = "My squadron"
livery = {
    {"MyAircraft_Body", DIFFUSE, "my_body", false},                        -- my_body.dds in this folder
    {"MyAircraft_Body", ROUGHNESS_METALLIC, "my_body_roughmet", false},
    {"MyAircraft_Glass", DIFFUSE, "myaircraft_glass", true},               -- mounted texture
}
countries = {"USA", "ISR"}
custom_args = {[38] = 0.9}
```

- ModelViewer's Save/Generate livery file command exports a `description.lua` scaffold for the loaded EDM. Review its sections and channels, keep only the replacements you need, and add the livery metadata yourself.
- For forward compatibility, include only material channels that the livery replaces.
- For an argument-only livery, use `livery = {}`: all existing textures stay.
- `name` is the displayed name; without it, DCS shows the folder name. `name_<language>` replaces it in that game language (`name_ru`, `name_cn`, `name_de`, `name_en`).
- `countries` limits the list to these country short names, such as `"USA"` or `"ISR"`. Without it, the livery is listed for all countries; `{}` does not hide it for `USA`. The Mission Editor does not filter for the countries `BLUE` and `RED` (the joint task forces).
- `order` sorts the list, lowest first: -100 comes before the liveries without `order`, 5 and 999 after them. Liveries without `order` are sorted by displayed name, with capital letters before small ones.
- The file is Lua, so `if`, local variables and `livery[#livery + 1] = {...}` work (`FA-18C/Liveries/Cockpit_F-18C/default/description.lua`). Available globals: stub. A Lua error removes the livery from the list and logs `Can't open livery '<name>'`.

## Texture replacements

Each `livery` entry has this form:

```lua
{ materialName, textureChannel, textureName, useVfs }
```

- `materialName` is the model's material/section name.
- `textureName` works with or without the file extension.
- `"empty"` with `true` is a transparent stock texture. Use it on the `DIFFUSE` channel of decal or number materials to hide them. An opaque material turns black instead.

### Texture paths

The fourth value decides where DCS looks. It looks only there: a missing texture is drawn as the yellow-green missing-texture pattern, and `dcs.log` has `texture '...' not found`, with the full path for `false` and only the name for a plain mounted texture.

| `useVfs` | `textureName` | Loads from |
| --- | --- | --- |
| `false` | `"name"` | this livery's folder or zip |
| `false` | `"../<folder>/name"` | a folder beside this livery, also from a zip in a mod: shared textures for several liveries |
| `true` (= `FROM_PATHS`) | `"name"` | mounted texture paths, not the livery folder; also [runtime textures](#cockpit-liveries) |
| omitted | `"name"` | mounted texture paths, like `true` |
| omitted | `"$LIVERIES/<folder>/name"` | `Liveries/<target>/<folder>/`; fails with `true` or `false` |
| omitted | `"$GLOBAL/name"` | the root of the mounted texture paths; fails with `false` |

### Channels

Use the Lua constant where one exists. Channels without one need the number.

| Value | Lua constant | Purpose |
|---:|---|---|
| 0 | `DIFFUSE` | Diffuse or PBR base color |
| 1 | `NORMAL_MAP` | Normals and surface depth |
| 2 | `SPECULAR` | Specular material data |
| 3 | `DECAL` | Alpha-blended decals over base color |
| 4 | `DIRT` | Dirt buildup; rare in installed liveries |
| 5 | `DAMAGE` | Damage color (EDM `Damage Base`) |
| 6 | `PUDDLES` | Puddles map |
| 7 | `SNOW` | Snow map |
| 8 | `SELF_ILLUMINATION` | Color in RGB, strength in alpha |
| 9 | `AMBIENT_OCCLUSION` | Ambient occlusion map |
| 10 | | Damage normal map (EDM `Damage Normal`) |
| 11 | | Specular color |
| 12 | | Reflection |
| 13 | `ROUGHNESS_METALLIC` | PBR ambient occlusion, roughness, and metallic data |
| 14 | | Glass color map |
| 15 | | Damage mask (single-mask damage materials) |
| 16 | `FLIR` | FLIR map |
| 17 | | Season mask |
| 18 | | RGBA damage mask (EDM `Damage Map`, four stages in R, G, B, A) |

- EDM Default inputs map to Base Color `DIFFUSE`, Damage Base `DAMAGE`, Damage Normal `10`, and Damage Map `18`; ModelViewer's generated scaffold uses the same channels. Installed examples: SA342 (`DAMAGE`, `10`), AH-64D and CH-47F glass (`14`).
- Roughmet textures: red is ambient occlusion, green roughness, blue metallic. Black to white means high to low occlusion, smooth to rough, and dielectric to metal.
- Choose specular or roughmet replacements from the target material and an installed working livery; they are not interchangeable.
- Damage: `DAMAGE` (`5`) replaces the damage color, `10` the damage normal, and `18` the RGBA damage mask of an existing damage-enabled material. They need matching EDM material sections and do not assign damage arguments or render regions. Author the material inputs and mesh damage assignments with `dcs-edm`; use livery replacements only after checking the target model's material channels.
- A model's own texture damage (`Damage Base` / `Damage Map` on the EDM Default material) ships in the model's mounted textures and works without a livery. Its art and mask rules are in `dcs-edm`.

## Model arguments

- `custom_args` maps model argument numbers to fixed values. Inspect the arguments in ModelViewer; common aircraft arguments: `../dcs-edm/references/aircraft-exterior-arguments.md`.
- Not every argument takes the livery value: on an AI F/A-18C in flight, canopy (38), intake covers (24), ladder (323) and 224 do, but 115 stays at 0. A static F/A-18C shows the open canopy and the ladder.
- Stock ship and vehicle liveries also set arguments (`Bazar/Liveries/perry`: `[66]`, `Uragan_9k57`: `[100]`, the driver).
- Static objects from `add_surface_unit` ignore them (`dcs-surface-unit`).
- Some aircraft lights can be enabled this way; the argument numbers depend on the module. `examples/description.lua` has the AH-64D lights.
- Some modules have their own board-number arguments. AH-64D (`default` livery): `[1000]` and `[1002]` select the number type, `[1001]` and `[1003]` the visibility.

## Selecting a livery

- `livery_id` is the folder name in any letter case, or the lowercase zip name without `.zip`. Set it on the unit in a mission, in the unit table of `coalition.addGroup`, or in the table of `coalition.addStaticObject`.
- The Mission Editor lists the liveries of the unit's country. For planes and helicopters without `livery_id`, it stores the first one in the list. Ground vehicles start with the `Default` entry, which means no `livery_id`; static personnel, structures and vehicles also offer it.
- A ground unit from `coalition.addGroup` without `livery_id`, or with an unknown one, keeps the model's own textures. DCS does not use the `default` folder or the first livery in the list. For any unit that needs a certain livery, set it explicitly: `livery_id = "default"` for a runtime texture on the exterior (`$OPSDCS_ROOT/Mods/aircraft/flying-carpet/Liveries/FlyingCarpet/default/description.lua`).
- List what DCS found, in order, from `lua --env opsdcs` (`dcs-opsdcs-api`). `nil` as country means all; the last value is the language. Each entry is `{livery_id, displayed name}`; IDs of zips are lowercase:

```lua
return DCS.getObjectLiveriesNames("FA-18C_hornet", nil, "en")
```

## Cockpit liveries

- A cockpit livery is in `Liveries/<shape_name>/<livery>/`, where `<shape_name>` is the cockpit EDM name from `mainpanel_init.lua`. Without a matching folder, DCS logs `no livery for <shape_name> , mirrors and MFDs can be broken`, and `mfdN`/`mirrorsN` replacements stay blank.
- Some modules let the player choose it with `CPLocalList` in Special Options. The choice is saved under that module's options in `Saved Games/DCS/Config/options.lua`. Fill the list in `optionsDb.lua` with `CPLocalList = oms.getCPLocalList("<shape_name>")` (`FA-18C/Options/optionsDb.lua`) and read it in `mainpanel_init.lua` with `find_custom_livery` (`dcs-cockpit`).

A cockpit livery also puts images that DCS draws at runtime onto materials. These textures are not image files. Bind each with `{exact_edm_material_name, 0, runtime_name, true}`:

| Runtime name | Image |
| --- | --- |
| `mirrors` | shared mirror output |
| `mirrorsN` | target `N` of a multi-target `mirrors_data.flaps_data` (Debug Mod uses 0 to 4) |
| `mfdN` | indicator render target `N + 1`; `mfd3` is the stock kneeboard. Which indicators fill a target: `dcs-indicator` |

- Kneeboard page: `{"<material name>", 0, "mfd3", true}`. The material name must exactly match the EDM; `Kneeboard_Page` is only an example name.
- A self-lit display maps its runtime texture to both `DIFFUSE` and `SELF_ILLUMINATION`. The EDM Default material needs a texture linked to `Emissive` so the self-illumination slot exists. Example: `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/Liveries/Cockpit_FlyingCarpet/default/description.lua`.

## Troubleshooting

- Restart DCS after adding or changing a livery; restart ModelViewer after changing `description.lua`.
- Not listed: check the target folder, the depth of `description.lua`, the zip location, `countries`, a mod livery with the same name, and `Can't open livery` in `dcs.log`.
- Wrong look: check the material name, channel, fourth value, exact texture filename, mounts, `texture '...' not found` in `dcs.log`, and the livery in ModelViewer.

## Routing

- Materials, textures, arguments and ModelViewer: `dcs-edm`. Mounts and `entry.lua`: `dcs-plugin`. `livery_entry`: `dcs-aircraft`.
- `mainpanel_init.lua` and mirrors: `dcs-cockpit`. Displays and render targets: `dcs-indicator`. Spawning: `dcs-sse`. Mission files: `dcs-mission`.
