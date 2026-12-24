-- Aircraft from the returns of KITT's radar (Sensors/Radar.lua: KITT_RADAR_CONTACT_<nn>_*), for any device:
--   local radar_returns = dofile(LockOn_Options.script_path .. "Sensors/radar_returns.lua")
--   for _, a in ipairs(radar_returns.aircraft(false)) do ... a.range, a.azimuth, a.elevation, a.rate, a.friendly end
-- One aircraft fills many slots; returns close in range and azimuth are one aircraft, at its newest return. Its newest
-- and oldest return give the range rate.
local SLOTS = 128                -- KITT_RADAR_CONTACT_01 .. _128
local RETURN_AGE = 10            -- s: older returns do not count
local SAME_RANGE, SAME_AZIMUTH = 1500, math.rad(3) -- returns this close are one aircraft

local slots = {}
for i = 1, SLOTS do
    local prefix = string.format("KITT_RADAR_CONTACT_%02d_", i)
    slots[i] = { range = get_param_handle(prefix .. "RANGE"), azimuth = get_param_handle(prefix .. "AZIMUTH"),
        elevation = get_param_handle(prefix .. "ELEVATION"), time = get_param_handle(prefix .. "TIME"),
        friendly = get_param_handle(prefix .. "FRIENDLY") }
end

local M = {}

-- Aircraft, nearest first: { range (m), azimuth (rad from the nose, + right), elevation (rad), time (age of the newest
-- return, s), rate (m/s, + moving away; nil = unknown), friendly }. with_friendly: friendly returns count too.
function M.aircraft(with_friendly)
    local returns = {}
    for _, slot in ipairs(slots) do
        local range, time = slot.range:get(), slot.time:get()
        local friendly = slot.friendly:get() > 0.5
        if range > 0 and time >= 0 and time < RETURN_AGE and (with_friendly or not friendly) then
            returns[#returns + 1] = { range = range, azimuth = slot.azimuth:get(), elevation = slot.elevation:get(),
                time = time, friendly = friendly }
        end
    end
    table.sort(returns, function(a, b) return a.time < b.time end) -- newest first
    local aircraft = {}
    for _, r in ipairs(returns) do
        local found
        for _, a in ipairs(aircraft) do
            local turn = math.abs((r.azimuth - a.azimuth + math.pi) % (2 * math.pi) - math.pi)
            if math.abs(r.range - a.range) < SAME_RANGE + 300 * (r.time - a.time) and turn < SAME_AZIMUTH then
                found = a
                break
            end
        end
        if found then
            found.oldest = r
        else
            aircraft[#aircraft + 1] = { range = r.range, azimuth = r.azimuth, elevation = r.elevation, time = r.time,
                friendly = r.friendly }
        end
    end
    for _, a in ipairs(aircraft) do
        local o = a.oldest
        if o and o.time - a.time > 0.5 then a.rate = (a.range - o.range) / (o.time - a.time) end
        a.oldest = nil
    end
    table.sort(aircraft, function(a, b) return a.range < b.range end)
    return aircraft
end

return M
