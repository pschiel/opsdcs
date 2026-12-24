local plugin_id = "SpaceX by ops"
local display_name = "[ops] SpaceX" -- Module Manager, Instant Action list
local aircraft_id = "SuperHeavy"

declare_plugin(plugin_id, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    update_id = "SPACEX",
    developerName = "ops",
    version = "0.1.0",
    state = "installed",
    info = _("Booster 9 ground-contact and EFM experiment"),
    binaries = { "superheavy_efm" },
    -- Module icon in the mission lists: Skins/1/icon-38x38.png. The Instant Action list only shows plugins with Skins.
    Skins = {
        { name = _(display_name), dir = "Skins/1" },
    },
    -- Instant Action: Missions/QuickStart/ with quickstart.lua
    Missions = {
        { name = _(display_name), dir = "Missions", CLSID = "{SpaceX missions}" },
    },
    InputProfiles = {
        [aircraft_id] = current_mod_path .. "/Input/" .. aircraft_id,
    },
})

mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures")
mount_vfs_liveries_path(current_mod_path .. "/Liveries")

dofile(current_mod_path .. "/Stores/Starship25.lua")
dofile(current_mod_path .. "/SuperHeavy.lua")
dofile(current_mod_path .. "/Mechazilla.lua")
dofile(current_mod_path .. "/Views.lua")
make_view_settings(aircraft_id, ViewSettings, SnapViews)

local cfg_path = current_mod_path .. "/FM/config.lua"
dofile(cfg_path)
SUPERHEAVY_FM.config_path = cfg_path
make_flyable(aircraft_id, current_mod_path .. "/Cockpit/Scripts/", SUPERHEAVY_FM, nil)

plugin_done()
