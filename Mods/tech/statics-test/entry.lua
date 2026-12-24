local id = "Statics Test by ops"
local display_name = "[ops] Statics Test" -- Module Manager, Instant Action list

declare_plugin(id, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    version = "0.1",
    state = "installed",
    info = _("Static object tests: collision, water placement, heliports, fortifications"),
})

mount_vfs_model_path(current_mod_path .. "/Shapes")
dofile(current_mod_path .. "/platforms.lua")
dofile(current_mod_path .. "/bunkers.lua")

plugin_done()
