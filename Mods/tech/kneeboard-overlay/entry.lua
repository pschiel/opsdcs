-- Wildcard registration; device_init.lua gates composition by host_defs.lua.
local id = "Kneeboard Overlay by ops"
local display_name = "[ops] Kneeboard Overlay" -- Module Manager, Instant Action list
declare_plugin(id, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    version = "0.2.0",
    state = "installed",
})

mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures")
mount_vfs_liveries_path(current_mod_path .. "/Liveries")

add_plugin_systems("KneeboardOverlay", "*", current_mod_path .. "/Cockpit/Scripts/")
plugin_done()
