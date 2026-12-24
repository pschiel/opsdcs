-- KITT intro shot (Export environment, single player), in a mission with a ground unit CAMERA_UNIT in front of KITT:
-- 1. P ENG (power and engine), scanner on, F7 (ground unit view)
-- 2. LCtrl+F11 (free camera), then the camera once at CAMERA_UNIT, looking at KITT; it does not move after that
-- 3. after DRIVE_AFTER: gear D, KITT drives straight at the camera at SPEED_MPH until KittShot.stop()
-- Driving: the EFM's input axes (steering 3017, pedals 3020: + gas, - brake), as a player's controller.
-- Load (once the mission runs):
--   python dcs_control.py lua --env export --file Mods/aircraft/knight-rider/Scripts/kitt-shot-intro-drive.lua
-- Stop: python dcs_control.py lua --env export --code "KittShot.stop()" (gas and steering to 0).
-- Load again: starts the shot over. Mission restart: gone, load it again.

local CAMERA_UNIT = "Camera-1"
local CAMERA_HEIGHT = 2.0   -- m above the camera unit
local LOOK_HEIGHT = 0.8     -- m above KITT's origin: where the camera looks
local SCANNER_SWEEP = 0.55  -- s per pass (default 0.95; smaller = faster)
local SPEED_MPH = 53
local DRIVE_AFTER = 8.0     -- s from P ENG to driving off

KittShot = KittShot or {}
local S = KittShot
local function set(name, value) get_param_handle(name):set(value) end

local function find_unit(name)
    for _, object in pairs(LoGetWorldObjects() or {}) do
        if object.UnitName == name then return object.Position end
    end
end

-- Camera at eye, looking at target (world: x north, y up, z east)
local function place_camera(eye, target)
    local fx, fy, fz = target.x - eye.x, target.y - eye.y, target.z - eye.z
    local n = math.sqrt(fx * fx + fy * fy + fz * fz)
    fx, fy, fz = fx / n, fy / n, fz / n
    local rx, rz = -fz, fx
    local m = math.sqrt(rx * rx + rz * rz)
    rx, rz = rx / m, rz / m
    LoSetCameraPosition({ p = eye, x = { x = fx, y = fy, z = fz },
                          y = { x = -fy * rz, y = fx * rz - fz * rx, z = fy * rx }, z = { x = rx, y = 0, z = rz } })
end

function S.stop()
    S.running = false
    LoSetCommand(3020, 0)
    LoSetCommand(3017, 0)
end

function S.step()
    if not S.running then return end
    local t = LoGetModelTime() - S.start
    -- Camera: F7 (ground unit view, at the start), then LCtrl+F11 (free camera from there), then the pose, once each
    if t > 0.5 and not S.free then
        LoSetCommand(158) -- iCommandViewFreeJump, LCtrl+F11 (F11 alone is the airport camera)
        S.free = true
    end
    if t > 1 and not S.placed then
        place_camera(S.eye, S.look)
        S.placed = true
    end
    -- Scanner: after the power-up, which starts it switched off
    if t > 2 and not S.scanner then
        set("KITT_SCANNER_SWEEP", SCANNER_SWEEP)
        set("KITT_SCANNER", 1)
        S.scanner = true
    end
    if t < DRIVE_AFTER then return end
    if not S.driving then
        GetDevice(17):performClickableAction(3021, 0, false) -- gear D
        S.driving = true
    end
    local self = LoGetSelfData()
    local v = LoGetVectorVelocity()
    if not self or not v then return end
    local car = self.Position
    local bearing = math.atan2(S.eye.z - car.z, S.eye.x - car.x)
    local err = (bearing - self.Heading + math.pi) % (2 * math.pi) - math.pi
    LoSetCommand(3017, math.max(-1, math.min(1, err * 3)))
    local speed = math.sqrt(v.x * v.x + v.z * v.z)
    LoSetCommand(3020, math.max(-1, math.min(1, (SPEED_MPH * 0.44704 - speed) * 0.25)))
end

-- Start
local unit = find_unit(CAMERA_UNIT)
if not unit then return "unit " .. CAMERA_UNIT .. " not found" end
local car = LoGetSelfData().Position
S.eye = { x = unit.x, y = unit.y + CAMERA_HEIGHT, z = unit.z }
S.look = { x = car.x, y = car.y + LOOK_HEIGHT, z = car.z }
S.start, S.free, S.placed, S.scanner, S.driving, S.running = LoGetModelTime(), false, false, false, false, true

GetDevice(11):performClickableAction(3107, 1, false) -- P ENG: power and engine
LoSetCommand(10) -- iCommandViewGround, F7: to the ground unit (the camera unit)

if not S.hooked then
    local previous = LuaExportAfterNextFrame
    LuaExportAfterNextFrame = function()
        if previous then previous() end
        local ok, err = pcall(S.step)
        if not ok then S.error = err; S.running = false end
    end
    S.hooked = true
end
return "started"
