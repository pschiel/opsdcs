-- Aircraft plugin entry point. Loaded at DCS startup; cockpit scripts load
-- later when this aircraft's cockpit is created. Plugin APIs and properties:
-- $OPSDCS_ROOT/skills/dcs-plugin/references/stubs/plugin.lua

-- Plugin ID identifies the module/FM provider; aircraft_id is the unit type
-- used by add_aircraft, make_view_settings, make_flyable and InputProfiles.
local plugin_id = "Debug Mod by ops"
local display_name = "[ops] Debug Mod" -- Module Manager, Instant Action list
local aircraft_id = "DebugMod"
-- Second flyable type: the same aircraft on the built-in SFM (variants.lua).
local sfm_id = aircraft_id .. "-SFM"
-- Third flyable type: the debug EFM with a piston engine (variants.lua), for piston stack fire.
local piston_id = aircraft_id .. "-Piston"

-- Diagnostic fixture: enumerate plugin globals. Remove this call when copying
-- the entry point for a normal aircraft; it is not required for registration.
local dump = dofile(current_mod_path .. "/Cockpit/Scripts/Common/debug_dump.lua")
dump("plugin", _G)

-- Only declare resources supplied by the mod. Skins supplies menu icons;
-- Liveries (mounted below) supplies the aircraft's paint schemes.
declare_plugin(plugin_id, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    update_id = "DEBUG-MOD",
    developerName = "ops",
    version = "1.0.0",
    state = "installed",
    info = _("Minimal flyable aircraft and Lua environment probe"),
    binaries = { "debug_efm" },
    -- The Controls menu selects the profile keyed by the unit type name.
    InputProfiles = {
        [aircraft_id] = current_mod_path .. "/Input/" .. aircraft_id,
        [sfm_id] = current_mod_path .. "/Input/" .. aircraft_id,
        [piston_id] = current_mod_path .. "/Input/" .. aircraft_id,
    },
    Skins = {
        { name = _(plugin_id), dir = "Skins/1" },
    },
    Missions = {
        { name = _(plugin_id), dir = "Missions" },
    },
    LogBook = {
        { name = _(plugin_id), type = aircraft_id },
    },
    Options = {
        { name = _(plugin_id), nameId = aircraft_id, dir = "Options" },
    },
})

-- EDMs and textures resolve by name from mounted paths; mounting a directory
-- does not itself register an aircraft. Layout follows ED modules: exterior in
-- Shapes/ + Textures/, cockpit in Cockpit/Shape/ + Cockpit/Textures/.
mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures")
mount_vfs_model_path(current_mod_path .. "/Cockpit/Shape")
mount_vfs_texture_path(current_mod_path .. "/Cockpit/Textures")
mount_vfs_liveries_path(current_mod_path .. "/Liveries")

dofile(current_mod_path .. "/Weapons/debug_aam.lua") -- before the variant whose pylons use its CLSID
-- The descriptor calls add_aircraft(...). Views binds the same type name.
dofile(current_mod_path .. "/variants.lua") -- loads debug-mod.lua, then the DebugMod-* test variants
dofile(current_mod_path .. "/Views.lua")
make_view_settings(aircraft_id, ViewSettings, SnapViews)
make_view_settings(sfm_id, ViewSettings, SnapViews)
make_view_settings(piston_id, ViewSettings, SnapViews)

-- This fixture selects its own debug EFM; its mass/suspension configuration
-- is an example rig, not tuned aircraft data. See dcs-fm/dcs-suspension.
local cfg_path = current_mod_path .. "/FM/config.lua"
dofile(cfg_path)
DEBUG_MOD_FM.config_path = cfg_path
-- The cockpit path leads to device_init.lua; comm.lua is the radio-menu script.
make_flyable(aircraft_id, current_mod_path .. "/Cockpit/Scripts/",
    DEBUG_MOD_FM, current_mod_path .. "/comm.lua")
-- nil FM table selects the built-in SFM from the descriptor's SFM_Data.
make_flyable(sfm_id, current_mod_path .. "/Cockpit/Scripts/",
    nil, current_mod_path .. "/comm.lua")
make_flyable(piston_id, current_mod_path .. "/Cockpit/Scripts/",
    DEBUG_MOD_FM, current_mod_path .. "/comm.lua")

-- Finish registration after all mounts, content files and flyable wiring.
plugin_done()
