-- KITT TV camera on another unit (GUI hook state, single player): every simulation frame it puts TV camera CAMERA in
-- front of, beside and below UNIT, in the unit's level heading frame (so the view stays when it turns, not when it
-- banks), and lets it look at the unit. It drives the world mode of EFM/src/cockpit/camera.cpp (KITT_CAM<n>_WORLD,
-- _EYE_*, _TARGET_*) through the Export state, which it sets up again after every mission start; the TV page of that
-- camera shows it.
-- Load:
--   python dcs_control.py lua --env opsdcs --file Mods/aircraft/knight-rider/Scripts/kitt-cam-tv-target.lua
-- Use: KittCamTarget.forward = 20 (and left, down, look_up, unit, camera), live in the opsdcs state.
-- Stop: KittCamTarget.stop() gives the camera back (world mode off). Load again: applies the values below.
-- Mission restart: stays (the hook state lives until DCS exits).
KittCamTarget = KittCamTarget or {}
local S = KittCamTarget
-- Each injection applies these values
S.unit = "Rotary-1-1" -- unit name in the mission
S.camera = 1          -- 1 to 3
S.forward = 5        -- m in front of the unit (negative: behind)
S.left = 6            -- m to its left (negative: right)
S.down = 5            -- m below it (negative: above)
S.look_up = 0.5       -- m above the unit's origin: where the camera looks

-- Defined in the Export state (it starts new with each mission): finds the unit by name, sets the camera's parameters
local DEFINE = [[
function KittCamTargetFrame(unit, camera, forward, left, down, look_up)
    if not KittCamTargetId or KittCamTargetName ~= unit then
        KittCamTargetId, KittCamTargetName = nil, unit
        for id, object in pairs(LoGetWorldObjects() or {}) do
            if object.UnitName == unit then KittCamTargetId = id end
        end
    end
    local object = KittCamTargetId and LoGetObjectById(KittCamTargetId)
    if not object then
        KittCamTargetId = nil
        return "unit not found"
    end
    local function set(name, value) get_param_handle("KITT_CAM" .. camera .. "_" .. name):set(value) end
    local p, heading = object.Position, object.Heading
    local fx, fz = math.cos(heading), math.sin(heading) -- forward (x north, z east)
    local lx, lz = fz, -fx                              -- left
    set("EYE_X", p.x + fx * forward + lx * left)
    set("EYE_Y", p.y - down)
    set("EYE_Z", p.z + fz * forward + lz * left)
    set("TARGET_X", p.x)
    set("TARGET_Y", p.y + look_up)
    set("TARGET_Z", p.z)
    set("MIRROR", 0)
    set("WORLD", 1)
    return "ok"
end
return "defined"
]]

function S.frame()
    if not S.on then return end
    local code = string.format(
        "if not KittCamTargetFrame then return 'missing' end return KittCamTargetFrame(%q, %d, %.3f, %.3f, %.3f, %.3f)",
        S.unit, S.camera, S.forward, S.left, S.down, S.look_up)
    S.result = net.dostring_in("export", code)
    if S.result == "missing" then net.dostring_in("export", DEFINE) end
end

function S.stop()
    S.on = false
    net.dostring_in("export", string.format("get_param_handle('KITT_CAM%d_WORLD'):set(0)", S.camera))
end

-- Registered once per DCS run; the callback calls the current KittCamTarget.frame, so loading again replaces it
if not S.registered then
    S.registered = true
    DCS.setUserCallbacks({
        onSimulationFrame = function()
            local ok, err = pcall(KittCamTarget.frame)
            if not ok and KittCamTarget.error ~= err then
                KittCamTarget.error = err
                log.write("KITT.CamTarget", log.ERROR, tostring(err))
            end
        end,
    })
end
S.on, S.error = true, nil
S.frame()
return "camera " .. S.camera .. " on " .. S.unit .. ": " .. tostring(S.result)
