-- Class: avSimpleRadar
-- Backed by Sensors.RADAR in flying-carpet.lua. RADAR.BAS on the Atari
-- (Systems/Atari.lua) draws its returns. Shares the RWR's power bus
-- parameter (Sensors/RWR.lua sets it).
--
-- Outputs: RADAR_MODE (1 = scan) and RADAR_CONTACT_01..30_* raw returns, oldest
-- first. Each target adds a return about every 0.8 s; a slot is valid while
-- RANGE > 0 and TIME (age, s) >= 0, about 10 s. RANGE is metres; AZIMUTH and
-- ELEVATION are radians from the nose, AZIMUTH positive to the right. FRIENDLY is
-- 1 for a friendly IFF reply while IFF_INTERROGATOR_STATUS is 1, -1 without IFF.
power_bus_handle = "FLYING_CARPET_POWER_BUS"

-- Native field spelling is perfomance. These values follow the community avRadar
-- example (60 degree beam, scan_speed, tracking_elevation, stabilization on) and
-- detect continuously; a 3 degree beam without scan_speed, tracking_elevation or
-- stabilization detected once at mission start only. The 360 degree volume with
-- +/-180 degree tracking scans all round for the PPI scope.
perfomance = {
    roll_compensation_limits = { math.rad(-180), math.rad(180) },
    pitch_compensation_limits = { math.rad(-45), math.rad(45) },
    tracking_azimuth = { math.rad(-180), math.rad(180) },
    tracking_elevation = { math.rad(-30), math.rad(30) },
    scan_volume_azimuth = math.rad(360),
    scan_volume_elevation = math.rad(30),
    scan_beam = math.rad(60),
    scan_speed = math.rad(180),
    max_available_distance = 74080, -- 40 NM
    dead_zone = 300,
    ground_clutter = {
        sea = { 0, 0, 0 },
        land = { 0, 0, 0 },
        artificial = { 0, 0, 0 },
        rays_density = 0.01,
        max_distance = 60000,
    },
}

local device = GetSelf() --[[@as avSimpleRadar]]

function post_initialize()
    get_param_handle("RADAR_PITCH_BANK_STABILIZATION"):set(1)
    get_param_handle("RADAR_PITCH_STABILIZATION"):set(1)
    get_param_handle("RADAR_BANK_STABILIZATION"):set(1)
    get_param_handle("IFF_INTERROGATOR_STATUS"):set(1)
    device:set_power(true)
end

need_to_be_closed = false
