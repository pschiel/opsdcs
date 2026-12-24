---@meta
---------------------------------------------------------------------------
--- Environment: ModelViewer `autoexec.lua`
--- ($DCS_GAME_ROOT/Config/ModelViewer/autoexec.lua; user override
--- Saved Games/edModelViewerTrunk/autoexec.lua, see ../modelviewer.md).
--- Also provides mount_vfs_texture_path, mount_vfs_liveries_path and
--- mount_vfs_animations_path (declared in ../../../dcs-plugin/references/stubs/plugin.lua).
---------------------------------------------------------------------------

---Mounts a model directory or archive.
---@param path string
function mount_vfs_models_path(path) end

---Mounts a texture directory or archive.
---@param path string
function mount_vfs_textures_path(path) end

---Registers an environment cube map; the stock autoexec passes each `.dds` file name found in the environment folder.
---@param file string DDS file name.
function AddEnvironmentMap(file) end
