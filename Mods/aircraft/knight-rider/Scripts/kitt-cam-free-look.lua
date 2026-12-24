-- DCS free camera that follows a unit with its eyes (Export environment, single player): it stays where the camera is
-- at the load and turns every frame to look at TARGET_UNIT. Switch to a free camera first (LCtrl+F11) and move it into
-- place. It turns only while the mission runs (Export frames stop during pause).
-- Load:
--   python dcs_control.py lua --env export --file Mods/aircraft/knight-rider/Scripts/kitt-cam-free-look.lua
-- Stop: python dcs_control.py lua --env export --code "CameraLook.stop()"
-- Load again: takes the camera's new position. Mission restart: gone, load it again.

local TARGET_UNIT = "Aerial-1-1"
local LOOK_HEIGHT = 0.8 -- m above the unit's origin: where the camera looks

CameraLook = CameraLook or {}
local S = CameraLook

-- Camera at eye, looking at target (world: x north, y up, z east), horizon level
local function place_camera(eye, target)
    local fx, fy, fz = target.x - eye.x, target.y - eye.y, target.z - eye.z
    local n = math.sqrt(fx * fx + fy * fy + fz * fz)
    if n < 0.01 then return end
    fx, fy, fz = fx / n, fy / n, fz / n
    local rx, rz = -fz, fx
    local m = math.sqrt(rx * rx + rz * rz)
    if m < 1e-6 then return end -- straight up or down
    rx, rz = rx / m, rz / m
    LoSetCameraPosition({ p = eye, x = { x = fx, y = fy, z = fz },
                          y = { x = -fy * rz, y = fx * rz - fz * rx, z = fy * rx }, z = { x = rx, y = 0, z = rz } })
end

-- Object ID of the unit, found once by name. Export gives a player's unit its callsign as UnitName (e.g. "New
-- callsign"), so "Aerial-1-1" also matches the only unit of group "Aerial-1".
local function find_unit(name)
    local group, in_group = name:match("^(.*)%-%d+$"), {}
    for id, object in pairs(LoGetWorldObjects() or {}) do
        if object.UnitName == name then return id end
        if object.GroupName == group then in_group[#in_group + 1] = id end
    end
    if #in_group == 1 then return in_group[1] end
end

function S.stop()
    S.running = false
end

function S.step()
    if not S.running then return end
    local object = LoGetObjectById(S.target)
    if not object then
        S.running = false
        return
    end
    local p = object.Position
    place_camera(S.eye, { x = p.x, y = p.y + LOOK_HEIGHT, z = p.z })
end

-- Start
local id = find_unit(TARGET_UNIT)
if not id then return "unit " .. TARGET_UNIT .. " not found" end
local camera = LoGetCameraPosition()
if not camera then return "no camera position" end
S.eye = { x = camera.p.x, y = camera.p.y, z = camera.p.z }
S.target, S.running = id, true

if not S.hooked then
    local previous = LuaExportAfterNextFrame
    LuaExportAfterNextFrame = function()
        if previous then previous() end
        local ok, err = pcall(S.step)
        if not ok then S.error = err; S.running = false end
    end
    S.hooked = true
end
return string.format("looking at %s from %.0f, %.0f, %.0f", TARGET_UNIT, S.eye.x, S.eye.y, S.eye.z)
