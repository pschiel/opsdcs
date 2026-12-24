# Currenthill Military Asset Pack local patch

Source: [Currenthill MilSim](https://www.currenthill.com/currenthill-milsim). This patch contains only Lua corrections; download the original packs from the author.

Apply `CH-Military-Asset-Packs-registration-and-AASM.patch` to these exact releases: Germany 1.5.0, Sweden 1.5.0, UK 1.5.0, USA 1.5.0, and Ukraine 2.0.0. The patch removes redundant `add_surface_unit(GT)` calls from 131 unit files and corrects Ukraine's `entry.lua` path from `CH_CH_AASM250.lua` to `CH_AASM250.lua`. Each affected `Database/db_units_cars.lua` or `Database/db_units_ships.lua` already registers the unit after adding `shape_table_data`; keep that wrapper registration.

The other country packs need no Lua patch. Install Russia's 2.0.0 full archive, overlay the five files from the 2.0.0-to-2.0.1 update archive, then name its folder `CH Military Asset Pack Russia 2.0.1`. The Turkey and Ukraine full archives contain an extra same-named folder; flatten it so `entry.lua` is directly under each installed country folder.

From `$USERPROFILE/Saved Games/DCS/Mods/tech/`, after installing the packs and flattening nested folders:

```text
git apply --check "$OPSDCS_ROOT/skills/dcs/assets/patches/CH-Military-Asset-Packs-registration-and-AASM.patch"
git apply "$OPSDCS_ROOT/skills/dcs/assets/patches/CH-Military-Asset-Packs-registration-and-AASM.patch"
```

The patch is version-specific; recheck a newer upstream pack before applying it. Restart DCS and check `Saved Games/DCS/Logs/dcs.log` for missing-file alerts and `unit replace ... not allowed` errors. Other payload-weight/drag messages require separate investigation.
