-- Missile stand: ground launcher for guided test missiles.
local self_ID = "Missile Stand by ops"
local display_name = "[ops] Missile Stand" -- Module Manager, Instant Action list

declare_plugin(self_ID, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    version = "0.1.0",
    state = "installed",
    developerName = "ops",
    info = _("Ground launcher for guided missile tests"),
})

mount_vfs_model_path(current_mod_path .. "/Shapes")

dofile(current_mod_path .. "/Database/stand_sam.lua")     -- the missile first: the launcher uses its wsTypeOfWeapon
dofile(current_mod_path .. "/Database/missile_stand.lua")

plugin_done()
