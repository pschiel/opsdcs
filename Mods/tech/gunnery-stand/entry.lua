-- Gunnery stand: Combined Arms controllable test guns with the sight on the barrel axis.
local self_ID = "Gunnery Stand by ops"
local display_name = "[ops] Gunnery Stand" -- Module Manager, Instant Action list

declare_plugin(self_ID, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    version = "0.1.0",
    state = "installed",
    developerName = "ops",
    info = _("Combined Arms controllable test guns for damage-model tests"),
})

mount_vfs_model_path(current_mod_path .. "/Shapes")

dofile(current_mod_path .. "/Database/gunnery_stand.lua")

plugin_done()
