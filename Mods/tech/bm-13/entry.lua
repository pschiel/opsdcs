-- BM-13 surface unit and single-rocket launcher prototype.
local self_ID = "BM-13 by ops"
local display_name = "[ops] BM-13" -- Module Manager, Instant Action list

declare_plugin(self_ID, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    version = "0.1.0",
    state = "installed",
    developerName = "ops",
    info = _("BM-13 Katyusha rocket launcher truck"),
    -- Module icon in the mission lists: Skins/icon-38x38.png. The Instant Action list only shows plugins with Skins.
    Skins = {
        { name = _(display_name), dir = "Skins" },
    },
    -- Instant Action: Missions/QuickStart/ with quickstart.lua
    Missions = {
        { name = _(display_name), dir = "Missions" },
    },
})

mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures")

dofile(current_mod_path .. "/Database/m13_rocket.lua")
dofile(current_mod_path .. "/Database/bm_13.lua")

plugin_done()
