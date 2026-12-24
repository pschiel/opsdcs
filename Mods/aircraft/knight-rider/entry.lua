-- KITT aircraft scaffold. Start with these two files:
--   KITT.lua             aircraft mass, dimensions, and initial ground placement
--   FM/config.lua        COM, inertia, spring/damper values, and wheel contacts
-- The flight model is in EFM/ (bin/kitt_efm.dll).
-- The model is built by Shapes/Sources/build_kitt.py.
local plugin_id = "Knight Rider by ops"
local display_name = "[ops] Knight Rider" -- Module Manager, Instant Action list
local aircraft_id = "KITT"

declare_plugin(plugin_id, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    update_id = "KITT",
    developerName = "ops",
    version = "0.1.0",
    state = "installed",
    info = _("KITT aircraft mod"),
    binaries = { "kitt_efm" },
    -- Module icon in the mission lists: Skins/1/icon-38x38.png (placeholder)
    Skins = {
        { name = "KITT", dir = "Skins/1" },
    },
    -- Instant Action: Missions/QuickStart/ with quickstart.lua
    Missions = {
        { name = _("KITT"), dir = "Missions", CLSID = "{KITT missions}" },
    },
    InputProfiles = {
        [aircraft_id] = current_mod_path .. "/Input/" .. aircraft_id,
    },
})

mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures")
mount_vfs_liveries_path(current_mod_path .. "/Liveries")

dofile(current_mod_path .. "/KITT.lua")
dofile(current_mod_path .. "/Semi.lua")
dofile(current_mod_path .. "/Trailer.lua")
dofile(current_mod_path .. "/Wall.lua")
dofile(current_mod_path .. "/Views.lua")
make_view_settings(aircraft_id, ViewSettings, SnapViews)

local cfg_path = current_mod_path .. "/FM/config.lua"
dofile(cfg_path)
KITT_FM.config_path = cfg_path
make_flyable(aircraft_id, current_mod_path .. "/Cockpit/Scripts/", KITT_FM, nil)

plugin_done()
