-- Curtiss Model F flying boat. Start with these files:
--   curtiss-f.lua        aircraft descriptor: masses, hull contacts, crew, damage cells, AI placeholder SFM
--   FM/config.lua        COM, inertia and hull contacts of the player EFM
-- The flight model is in EFM/ (bin/curtiss_f_efm.dll), a minimal placeholder force model.
-- The models (Shapes/) and Textures/ are built by Shapes/Sources/build_curtiss_f.py from the downloaded
-- FlightGear/Sketchfab model (helijah).
local plugin_id = "Curtiss Model F by ops"
local display_name = "[ops] Curtiss Model F" -- Module Manager, Instant Action list
local aircraft_id = "Curtiss-F" -- aircraft type name; also the input profile and livery key

declare_plugin(plugin_id, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    update_id = "CURTISS-F",
    developerName = "ops",
    version = "0.1.0",
    state = "installed",
    info = _("Curtiss Model F flying boat, 1914 (test EFM)"),
    binaries = { "curtiss_f_efm" },
    -- Module icon in the mission lists: Skins/1/icon-38x38.png
    Skins = {
        { name = "Curtiss Model F", dir = "Skins/1" },
    },
    -- Instant Action: Missions/QuickStart/ with quickstart.lua
    Missions = {
        { name = _("Curtiss Model F"), dir = "Missions", CLSID = "{Curtiss-F missions}" },
    },
    InputProfiles = {
        [aircraft_id] = current_mod_path .. "/Input/" .. aircraft_id,
    },
})

mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures")
mount_vfs_liveries_path(current_mod_path .. "/Liveries")

dofile(current_mod_path .. "/curtiss-f.lua")
dofile(current_mod_path .. "/Views.lua")
make_view_settings(aircraft_id, ViewSettings, SnapViews)
local cfg_path = current_mod_path .. "/FM/config.lua"
local fm = dofile(cfg_path)
fm.config_path = cfg_path
make_flyable(aircraft_id, current_mod_path .. "/Cockpit/Scripts/", fm, current_mod_path .. "/comm.lua")

plugin_done()
