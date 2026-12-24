-- infantry-dog: rigged dog infantry unit.
local self_ID = "Infantry Dog by ops"
local display_name = "[ops] Infantry Dog" -- Module Manager, Instant Action list

declare_plugin(self_ID, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    version = "0.1.0",
    state = "installed",
    developerName = "ops",
    info = _("Infantry Dog"),
    -- Mission dialog: Missions/Single/*.miz (no QuickStart, so no Instant Action entry)
    Missions = {
        { name = _("Infantry Dog"), dir = "Missions" },
    },
})

mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures")

dofile(current_mod_path .. "/Database/infantry_dog_bite.lua")
dofile(current_mod_path .. "/Database/infantry_dog.lua")

plugin_done()
