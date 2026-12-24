-- plugin entry point
--
-- this file is loaded once during DCS startup
-- for available functions in the environment used, see $OPSDCS_ROOT/skills/dcs-plugin/references/stubs/plugin.lua

-- the plugin ID
local plugin_id = "Flying Carpet by ops"
local display_name = "[ops] Flying Carpet" -- Module Manager, Instant Action list

-- aircraft id/name
local aircraft_id = "FlyingCarpet"

---@type PluginProperties
local props = {
    installed = true,                                  -- if false that will be place holder, or advertising
    dirName = current_mod_path,                        -- path to plugin directory
    displayName = _(display_name),                        -- localized display name
    shortName = display_name,                             -- short name
    fileMenuName = _(display_name),                       -- localized file menu name
    update_id = "FLYING-CARPET",                       -- id used for updater
    developerName = "ops",                             -- your name
    version = "1.0.0",                                 -- version of plugin (often __DCS_VERSION__)
    state = "installed",                               -- "installed", "sale"
    info = _("flyable carpet aircraft mod"),           -- localized description
    binaries = { "flying_carpet_efm" },                -- EFM and native TV indicator (EFM/)
    InputProfiles = {                                  -- input profiles
        [aircraft_id] = current_mod_path .. "/Input/" .. aircraft_id, -- key+path follow stock module pattern
    },
    Skins = {                                          -- skins (background)
        { name = _(plugin_id), dir = "Skins" },        -- name = "localized name", dir = "relative path"
    },
    Missions = {                                       -- missions
        { name = _(plugin_id), dir = "Missions" },     -- name = "localized name", dir = "relative path"
    },
    LogBook = {                                        -- log book
        { name = _(plugin_id), type = aircraft_id },   -- { name = "localized name", type = "aircraft type" }
    },
    preload_resources = {                              -- preload resources
        textures = {},
        models = {},
        fonts = {},
        explotions = {},
    }
}

-- start plugin declaration
declare_plugin(plugin_id, props)

-- mount the "Shapes" folder into model VFS
mount_vfs_model_path(current_mod_path .. "/Shapes")

-- mount external-model textures referenced by EDM material names
mount_vfs_texture_path(current_mod_path .. "/Textures")

-- mount the "Liveries" folder into liveries VFS
-- at least aircraft_id/default/description.lua is required for default livery
mount_vfs_liveries_path(current_mod_path .. "/Liveries")

-- load aircraft declaration (it calls add_aircraft itself)
dofile(current_mod_path .. "/flying-carpet.lua")

-- load view tables and bind them
dofile(current_mod_path .. "/Views.lua")
make_view_settings(aircraft_id, ViewSettings, SnapViews)

-- EFM selection and configuration (bin/flying_carpet_efm.dll)
local cfg_path = current_mod_path ..  "/FM/config.lua"
dofile(cfg_path)
FLYING_CARPET_FM.config_path = cfg_path

-- make flyable (links cockpit scripts, FM and radio comm script)
make_flyable(aircraft_id, current_mod_path .. "/Cockpit/Scripts/", FLYING_CARPET_FM, current_mod_path .. "/comm.lua")

-- finalize plugin declaration
plugin_done()
