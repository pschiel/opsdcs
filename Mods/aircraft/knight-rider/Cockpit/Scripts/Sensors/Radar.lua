-- Class: avSimpleRadar
-- KITT's air radar (KITT.lua declares Sensors.RADAR): returns of aircraft around the car, for KITT's contacts report
-- (Systems/Voice.lua, 6RM on the steering wheel). Only in the air: DCS gives no returns while KITT stands on the ground.
-- On with power (KITT_POWER, Electrics.lua). It looks all around: the scan steps through SECTORS (centers in degrees
-- from the nose, each SECTOR_WIDTH wide), SECTOR_TIME seconds each, centered SCAN_ELEVATION above the horizon. The
-- returns stay about 10 s, so a report sees all sectors.
-- Parameters: KITT_RADAR_CONTACT_<nn>_RANGE, _AZIMUTH (rad from the nose, + right), _TIME (age, s), _FRIENDLY, ...
-- Schema: $OPSDCS_ROOT/skills/dcs-device/references/stubs/devices/avSimpleRadar.lua
power_bus_handle = "KITT_POWER"
export_prefix = "KITT_"

-- m; also scales how far it detects fighters (Debug Mod: 60 km found them at 28 km head-on and 19 km crossing, 150 km
-- at about 50 and 30 km; tail-on much closer)
local MAX_RANGE = 300000
local SECTORS = { 0, 120, -120 } -- degrees from the nose
local SECTOR_WIDTH = 120         -- degrees
local SECTOR_TIME = 4.5          -- s per sector: several full scans of it (perfomance below)
local SCAN_ELEVATION = 0         -- degrees above the horizon, center of the scan (it only works in the air)

-- Native field spelling is perfomance
perfomance = {
    roll_compensation_limits = { math.rad(-180), math.rad(180) },
    pitch_compensation_limits = { math.rad(-45), math.rad(45) },
    tracking_azimuth = { math.rad(-180), math.rad(180) },
    tracking_elevation = { math.rad(-10), math.rad(60) },
    scan_volume_azimuth = math.rad(SECTOR_WIDTH),
    -- The beam scans the sector row by row: SECTOR_TIME must cover several full scans (height / beam rows x width /
    -- speed), or targets in the last rows are missed
    scan_volume_elevation = math.rad(20),
    scan_beam = math.rad(4),
    scan_speed = math.rad(360),
    max_available_distance = MAX_RANGE,
    dead_zone = 100,
    ground_clutter = {
        sea = { 0, 0, 0 },
        land = { 0, 0, 0 },
        artificial = { 0, 0, 0 },
        max_distance = MAX_RANGE,
        rays_density = 0.01,
    },
}

local dev = GetSelf() --[[@as avSimpleRadar]]
local scan_azimuth = get_param_handle(export_prefix .. "SCAN_ZONE_ORIGIN_AZIMUTH")
local scan_elevation = get_param_handle(export_prefix .. "SCAN_ZONE_ORIGIN_ELEVATION")
local scan_width = get_param_handle(export_prefix .. "SCAN_ZONE_VOLUME_AZIMUTH")

function post_initialize()
    for _, name in ipairs({ "RADAR_PITCH_BANK_STABILIZATION", "RADAR_PITCH_STABILIZATION", "RADAR_BANK_STABILIZATION" }) do
        get_param_handle(export_prefix .. name):set(1)
    end
    dev:set_power(true) -- the bus (KITT_POWER) still switches it
end

make_default_activity(0.1)
local sector, sector_until = 1, 0

function update()
    local now = get_model_time()
    if now >= sector_until then
        sector, sector_until = sector % #SECTORS + 1, now + SECTOR_TIME
    end
    scan_azimuth:set(math.rad(SECTORS[sector]))
    scan_elevation:set(math.rad(SCAN_ELEVATION))
    scan_width:set(math.rad(SECTOR_WIDTH))
end

need_to_be_closed = false
