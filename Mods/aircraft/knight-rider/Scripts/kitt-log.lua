-- CSV log of KITT (Export environment, single player): KIND "cruise" logs the flight and the auto cruise
-- (Cockpit/Scripts/Systems/Auto_Cruise.lua, the route and its guidance), "radar" the radar's returns
-- (Cockpit/Scripts/Sensors/Radar.lua) against the true positions of the other aircraft. Every INTERVAL s of model time
-- into Saved Games Logs/kitt-<kind>-<time>.csv; it stops by itself after DURATION s of model time.
-- Load (starts a new log, with KITT in a running mission):
--   python dcs_control.py lua --env export --file Mods/aircraft/knight-rider/Scripts/kitt-log.lua
-- Stop: python dcs_control.py lua --env export --code "KittLog.stop(); return KittLog.path"
-- Load again: closes the running log, starts a new one with the values below. Mission restart: gone, load it again.
-- Columns, cruise: t, heading, pitch, roll (deg), altitude (m), climb (m/s), true air speed (mph), radar altitude (m),
--   the cruise's active, pitch, roll and gas inputs, the drive mode, the route (active, target north and east),
--   position (x north, z east), ground speed (mph), the cruise's steer and brake, the guidance's speed limit (mph),
--   metres off the route, its state and instruction text.
-- Columns, radar: t, kind (self / return / target), then
--   self:   heading, pitch, roll (deg), altitude (m), scan azimuth, scan elevation, scan width (deg)
--   return: slot, range (m), azimuth, elevation (deg, from the nose), age (s), friendly
--   target: name, range (m), azimuth from the nose, elevation (deg), altitude (m)
local KIND = "cruise"  -- "cruise" or "radar"
local DURATION = 60    -- s of model time
local INTERVAL = 0.05  -- s: 20 Hz
local RADAR_SLOTS = 128
local MPH = 0.44704    -- m/s

if KittLog and KittLog.stop then KittLog.stop() end
local L = {}
KittLog = L

local function param(name)
    local handle = get_param_handle(name)
    return handle and tonumber(handle:get()) or 0
end

local function wrap(angle) return (angle + math.pi) % (2 * math.pi) - math.pi end

-- One row (or several) per sample: [kind] = { header, function(t, me, file) }
local KINDS = {}

KINDS.cruise = { "t,heading,pitch,roll,alt,climb,mph,agl,active,in_pitch,in_roll,in_gas,drive,route,tn,te,x,z,gs_mph,"
    .. "in_steer,in_brake,limit_mph,off,guidance,text\n", function(t, me, f)
    f:write(string.format("%.2f,%.1f,%.2f,%.2f,%.1f,%.2f,%.1f,%.1f,%d,%.3f,%.3f,%.3f,%d,%d,%.0f,%.0f", t,
        math.deg(me.Heading), math.deg(me.Pitch), math.deg(me.Bank), me.Position.y, LoGetVerticalVelocity() or 0,
        (LoGetTrueAirSpeed() or 0) / MPH, LoGetAltitudeAboveGroundLevel() or 0, param("KITT_CRUISE_ACTIVE"),
        param("KITT_CRUISE_PITCH"), param("KITT_CRUISE_ROLL"), param("KITT_CRUISE_GAS"), param("KITT_DRIVE_MODE"),
        param("KITT_ROUTE_ACTIVE"), param("KITT_ROUTE_TARGET_NORTH"), param("KITT_ROUTE_TARGET_EAST")))
    local v = LoGetVectorVelocity() or { x = 0, z = 0 }
    local text = tostring(get_param_handle("KITT_GUIDANCE_TEXT"):get()):gsub(",", " ")
    f:write(string.format(",%.1f,%.1f,%.1f,%.3f,%.3f,%.1f,%.1f,%d,%s\n", me.Position.x, me.Position.z,
        math.sqrt(v.x * v.x + v.z * v.z) / MPH, param("KITT_CRUISE_STEER"), param("KITT_CRUISE_BRAKE"),
        param("KITT_GUIDANCE_SPEED_LIMIT") / MPH, param("KITT_GUIDANCE_OFF"), param("KITT_GUIDANCE_ACTIVE"), text))
end }

KINDS.radar = { "t,kind,a,b,c,d,e,f,g\n", function(t, me, f)
    local deg = math.deg
    f:write(string.format("%.2f,self,%.1f,%.1f,%.1f,%.0f,%.1f,%.1f,%.1f\n", t, deg(me.Heading), deg(me.Pitch),
        deg(me.Bank), me.Position.y, deg(param("KITT_SCAN_ZONE_ORIGIN_AZIMUTH")),
        deg(param("KITT_SCAN_ZONE_ORIGIN_ELEVATION")), deg(param("KITT_SCAN_ZONE_VOLUME_AZIMUTH"))))
    for i = 1, RADAR_SLOTS do
        local prefix = string.format("KITT_RADAR_CONTACT_%02d_", i)
        local range = param(prefix .. "RANGE")
        if range > 0 then
            f:write(string.format("%.2f,return,%d,%.0f,%.1f,%.1f,%.1f,%.0f\n", t, i, range,
                deg(param(prefix .. "AZIMUTH")), deg(param(prefix .. "ELEVATION")), param(prefix .. "TIME"),
                param(prefix .. "FRIENDLY")))
        end
    end
    local p = me.Position
    for id, o in pairs(LoGetWorldObjects() or {}) do
        if o.Position and o.Type and o.Type.level1 == 1 and o.Name ~= me.Name and id ~= LoGetPlayerPlaneId() then
            local dx, dy, dz = o.Position.x - p.x, o.Position.y - p.y, o.Position.z - p.z
            local flat = math.sqrt(dx * dx + dz * dz)
            f:write(string.format("%.2f,target,%s,%.0f,%.1f,%.1f,%.0f\n", t, tostring(o.UnitName or o.Name),
                math.sqrt(flat * flat + dy * dy), deg(wrap(math.atan2(dz, dx) - me.Heading)),
                deg(math.atan2(dy, flat)), o.Position.y))
        end
    end
end }

local kind = assert(KINDS[KIND], "KIND: cruise or radar")
L.path = lfs.writedir() .. "Logs/kitt-" .. KIND .. "-" .. os.date("%Y%m%d-%H%M%S") .. ".csv"
L.file = assert(io.open(L.path, "w"))
L.file:write(kind[1])
L.next, L.until_time, L.rows = 0, LoGetModelTime() + DURATION, 0

function L.stop()
    if L.file then
        L.file:close()
        L.file = nil
    end
end

function L.frame()
    if not L.file then return end
    local t = LoGetModelTime()
    if t > L.until_time then return L.stop() end
    if t < L.next then return end
    L.next = t + INTERVAL
    local me = LoGetSelfData()
    if not me then return end
    kind[2](t, me, L.file)
    L.rows = L.rows + 1
end

-- Every Export frame, after the other Export tools (chained once per Export state; it calls the current KittLog)
if not KittLogChained then
    KittLogChained = true
    local previous = LuaExportAfterNextFrame
    LuaExportAfterNextFrame = function(...)
        if previous then previous(...) end
        if KittLog and KittLog.frame then KittLog.frame() end
    end
end

return L.path
