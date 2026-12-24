-- Sikorsky S-64E Skycrane helicopter. Start with these files:
--   skycrane.lua         aircraft descriptor: masses, rotors, gear, AI helicopter values (Mi-24P donor)
--   FM/config.lua        COM, inertia and wheel contacts of the player EFM
-- The flight model is in EFM/ (bin/skycrane_efm.dll), a simple force model for testing.
-- The models (Shapes/) and Textures/ are built by Shapes/Sources/build_s64.py from the downloaded
-- FlightGear/Sketchfab OBJ (helijah).
local plugin_id = "Skycrane by ops"
local display_name = "[ops] S-64 Skycrane" -- Module Manager, Instant Action list
local aircraft_id = "S-64E" -- aircraft type name; also the input profile and livery key

declare_plugin(plugin_id, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    update_id = "SKYCRANE",
    developerName = "ops",
    version = "0.1.0",
    state = "installed",
    info = _("Sikorsky S-64E Skycrane heavy-lift helicopter (test EFM)"),
    binaries = { "skycrane_efm" },
    -- Module icon in the mission lists: Skins/1/icon-38x38.png (rendered from the model)
    Skins = {
        { name = "S-64 Skycrane", dir = "Skins/1" },
    },
    -- Instant Action: Missions/QuickStart/ with quickstart.lua
    Missions = {
        { name = _("S-64 Skycrane"), dir = "Missions", CLSID = "{Skycrane missions}" },
    },
    InputProfiles = {
        [aircraft_id] = current_mod_path .. "/Input/" .. aircraft_id,
    },
})

mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures")
mount_vfs_liveries_path(current_mod_path .. "/Liveries")

dofile(current_mod_path .. "/skycrane.lua")
dofile(current_mod_path .. "/Views.lua")
make_view_settings(aircraft_id, ViewSettings, SnapViews)
local cfg_path = current_mod_path .. "/FM/config.lua"
local fm = dofile(cfg_path)
fm.config_path = cfg_path
make_flyable(aircraft_id, current_mod_path .. "/Cockpit/Scripts/", fm, current_mod_path .. "/comm.lua")

plugin_done()
