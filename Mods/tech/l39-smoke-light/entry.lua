-- Wildcard registration; device_init.lua composes only for hosts in host_defs.lua.
local id = "L-39 Smoke Light by ops"
local display_name = "[ops] L-39 Smoke Light" -- Module Manager, Instant Action list
declare_plugin(id, {
    installed = true,
    dirName = current_mod_path,
    displayName = _(display_name),
    shortName = display_name,
    fileMenuName = _(display_name),
    version = "0.1.0",
    state = "installed",
})

add_plugin_systems("L39SmokeLight", "*", current_mod_path .. "/Cockpit/Scripts/")
plugin_done()
