-- Resource-only plugin: install as Saved Games/DCS/Mods/resource/<name>/; its Sounds/ (sdef + Effects)
-- replace stock sounds. declare_plugin + plugin_done is the whole entry point.
declare_plugin("example-resourcemod", {
    installed = true,
    dirName = current_mod_path,
    displayName = "example-resourcemod",
    shortName = "example-resourcemod",
    fileMenuName = "example-resourcemod",
    version = "1.0.0",
    state = "installed",
    developerName = "ops",
    info = "example-resourcemod",
})

plugin_done()
