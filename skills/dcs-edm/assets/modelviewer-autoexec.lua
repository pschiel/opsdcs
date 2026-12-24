-- Community ModelViewer mount script.
-- Source: https://modding.caffeinesimulations.com/UsefulBits/ModelViewer/
-- Install as: Saved Games/edModelViewerTrunk/autoexec.lua

log.set_output('animator-log', 'ANIMATOR', log.ALL, log.MESSAGE)

-- ModelViewer examples:
-- mount_vfs_liveries_path("Mods/aircrafts/Wunderluft/Liveries")
-- mount_vfs_texture_path("Mods/aircrafts/Wunderluft/Textures/base_zip_package")
-- LoadModel("Bazar/World/Shapes/A-10.edm")
-- LoadLivery("A-10C", "184th FS Arkansas ANG, Fort Smith (FS)")
-- SetArgument(0, 1)

local saved_games_path = "C:/Users/YOUR_USERNAME/Saved Games/DCS/" -- Edit this path.

animator =
{
    statistics_enabled = true;
}

local lfs = require("lfs")
local function service_file(file)
    return file == "." or
           file == ".." or
           file == ".svn" or
           file == "_svn"
end

local function scan_for_environment_cubes(path)
    if lfs.attributes(path, "mode") ~= "directory" then
        return
    end
    for file in lfs.dir(path) do
        if not service_file(file) then
            local fn = path .. "/" .. file
            local attrMode = lfs.attributes(fn, "mode")
            if attrMode == "file" then
                local ext = string.sub(file, -4):lower()
                if ".dds" == ext then
                    AddEnvironmentMap(file)
                end
            end
        end
    end
end

local function scan_for_textures(path)
    if lfs.attributes(path, "mode") ~= "directory" then
        return
    end
    local lower_case = path:lower()
    if lower_case:find("liveries") then
        mount_vfs_liveries_path(path)
        return
    end
    local is_texture_path = lower_case:find("texture") ~= nil
    local mounted_already = false
    for file in lfs.dir(path) do
        if not service_file(file) then
            local fn = path .. "/" .. file
            local attr = lfs.attributes(fn)
            if attr ~= nil then
                if attr.mode == "directory" then
                    scan_for_textures(fn)
                elseif is_texture_path then
                    local ext = string.sub(file, -4):lower()
                    if ".zip" == ext then
                        mount_vfs_texture_path(fn)
                    elseif not mounted_already and (
                        ".dds" == ext or
                        ".bmp" == ext or
                        ".jpg" == ext or
                        ".png" == ext or
                        ".tga" == ext) then
                        mount_vfs_texture_path(path)
                        mounted_already = true
                    end
                end
            end
        end
    end
end

print("----------------------------------------------------------------")
print("scan for environment cubes")
print("----------------------------------------------------------------")
scan_for_environment_cubes("Bazar/EffectViewer/envcubes")
print("scan done")
print("----------------------------------------------------------------")
print("mount extra stuff")
print("----------------------------------------------------------------")

local mod_paths = {
    saved_games_path .. "Mods/aircraft",
    saved_games_path .. "Mods/tech",
    saved_games_path .. "Mods/resource",
    saved_games_path .. "Mods/Services",
}

for _, path in ipairs(mod_paths) do
    if lfs.attributes(path, "mode") == "directory" then
        scan_for_textures(path)
        mount_vfs_liveries_path(path)
        mount_vfs_models_path(path)
        mount_vfs_textures_path(path)
    end
end

local liveries_path = saved_games_path .. "Liveries"

print("scan done")
print("----------------------------------------------------------------")

if lfs.attributes(liveries_path, "mode") == "directory" then
    mount_vfs_liveries_path(liveries_path)
    mount_vfs_textures_path(liveries_path)
end

mount_vfs_liveries_path("CoreMods/tech/Animals/Liveries")
mount_vfs_models_path("CoreMods/tech/Animals/models")
mount_vfs_textures_path("CoreMods/tech/Animals/Textures")
mount_vfs_animations_path("CoreMods/tech/Animals/animations")

mount_vfs_models_path("CoreMods/characters/models")
mount_vfs_textures_path("CoreMods/characters/textures")
mount_vfs_animations_path("CoreMods/characters/animations")
mount_vfs_textures_path("Mods/terrains/Caucasus/Models/Communication/Communication.texture.zip")

print("done")
print("----------------------------------------------------------------")
