-- BM-13N Studebaker: CCKW_353 supplies the wheel/ground-vehicle physics;
-- this file overrides dimensions and equips one 16-position M-13 station.
-- entry.lua declares OPS_M13_HE before loading this file: PL uses its wsType.
GT = {}
GT_t.ws = 0 -- reset the shared weapon-station counter before inc_ws()
set_recursive_metatable(GT, GT_t.generic_wheel_vehicle) -- inherit vehicle defaults not repeated here
set_recursive_metatable(GT.chassis, GT_t.CH_t.CCKW_353) -- provisional six-wheel chassis donor
GT.chassis.mass = 6200 -- kg, complete vehicle
GT.chassis.length = 6.78 -- m, body length (visible EDM extends farther at some parts)
GT.chassis.width = 2.27 -- m, vehicle width; EDM protrusions are wider
GT.chassis.max_road_velocity = 15.3 -- m/s, approximately 55 km/h
GT.chassis.engine_power = 86 -- chassis engine-power parameter, overriding the donor
GT.chassis.r_max = 0.4625 -- m, approximately half the modeled tyre diameter

GT.visual.shape = "bm_13" -- Shapes/bm_13.edm, the animated truck and launcher
GT.visual.shape_dstr = "bm_13" -- same EDM for damage; no separate wreck model
GT.animation_arguments.headlights = 31 -- EDM front lens emission, spots, and halos
GT.animation_arguments.stoplights = 30 -- EDM rear brake lens and halo
GT.animation_arguments.alarm_state = 50 -- 0: windshield clear; 1: shield lowered on red alert
GT.toggle_alarm_state_interval = 12 -- s allowed for that shield/alarm transition
GT.swing_on_run = false -- suppress generic vehicle sway while driving
GT.snd.engine = "GndTech/TruckEngine" -- engine .sdef key
GT.snd.move = "GndTech/TruckMove" -- movement .sdef key
GT.snd.starter = "GndTech/TruckStarter" -- starter .sdef key (trigger unverified)
GT.snd.turn = "GndTech/TruckTurn" -- vehicle-turn .sdef key

GT.sensor = {}
set_recursive_metatable(GT.sensor, GT_t.SN_visual) -- use the visual-sensor template
GT.sensor.height = 2.8 -- m above ground, sensor viewpoint near the roof

GT.WS = {}
GT.WS.maxTargetDetectionRange = 8500 -- m, cap for weapon-station target detection
GT.WS.fire_on_march = false -- stop the truck before firing

-- Coordinate mapping: DCS body {x,y,z} <- Blender {X,Z,-Y}; +X forward,
-- Blender +Z up and +Y left. EDM connectors follow their Blender parents.
local ws = GT_t.inc_ws() -- allocate the station index used by WS, LN, and the sounder
GT.WS[ws] = {
    center = "CENTER_TOWER", -- fixed EDM azimuth pivot; not a muzzle or rocket tail
    pointer = "POINT_ROCKET_01", -- station reference on the first guide
    cockpit = {"genericMLRS", {0, 0, 0}}, -- stock MLRS fire-control type, zero station offset
    angles = {{math.rad(10), math.rad(-10), math.rad(7), math.rad(45)}}, -- yaw +10 deg/-10 deg, pitch 7 deg..45 deg
    reference_angle_Z = math.rad(9), -- station elevation reference, separate from EDM's 7.5 deg source pitch
    drawArgument1 = 0, -- EDM BM13_Aim_Azimuth and visible traverse crank
    drawArgument2 = 1, -- EDM BM13_Aim_Elevation, loaded rockets and elevation crank
    omegaY = math.rad(2), -- traverse slew limit: 2 deg/s
    omegaZ = math.rad(2), -- elevation slew limit: 2 deg/s
    pidY = {p = 30, i = 0, d = 9, inn = 5}, -- traverse servo response, not its speed limit
    pidZ = {p = 30, i = 0, d = 9, inn = 5}, -- elevation servo response, not its speed limit
    canSetTacticalDir = true, -- permit aiming the narrow traverse sector toward a task
    mount_before_move = true, -- stow the launcher before driving
    animation_alarm_state = {time = 12, arg = 99}, -- station readiness timer; do not also drive shield arg 50
}

-- One unguided-rocket launcher on this station. LN -> PL supplies ammunition;
-- LN -> BR maps each round to an EDM connector. No aircraft CLSID is involved.
GT.WS[ws].LN = {{
    type = 34, -- rocket-launcher type, matching the PHL-11/Grad-family donor
    out_velocity = 70, -- m/s at guide exit; propulsion continues in flight
    distanceMin = 800, -- m, minimum launcher engagement distance
    distanceMax = 8500, -- m, maximum launcher engagement distance
    reactionTime = 12, -- s, AI engagement reaction setting
    reactionTimeLOFAC = 12, -- s, separate donor AI reaction-time field; LOFAC meaning unverified
    launch_delay = 0.5, -- s, launch timing field; salvo spacing is set in PL below
    maxShootingSpeed = 0, -- stationary firing only
    barrels_reload_type = GT_t.BarrelsReloadTypes.SEQUENTIALY, -- ordered barrel handling
    show_external_missile = true, -- show rounds on their guides before firing
    external_tracking_awacs = false, -- no external/AWACS targeting feed
    sensor = {},
    PL = {{
        ammo_capacity = 16, -- eight upper plus eight lower guide positions
        type_ammunition = OPS_M13_HE.wsTypeOfWeapon, -- declared in m13_rocket.lua
        switch_on_delay = 0, -- no extra launcher power-up delay
        reload_time = 600, -- s between full-load replenishments
        shot_delay = 0.5, -- s between rounds; 16 shots span about 8 s in DCS
    }},
    BR = {}, -- filled in firing order with POINT_ROCKET_01..16 below
}}
set_recursive_metatable(GT.WS[ws].LN[1].sensor, GT_t.WSN_t[8]) -- donor launcher sensor template
GT.WS[ws].LN[1].sightMasterMode = 1 -- donor MLRS aiming mode
GT.WS[ws].LN[1].sightIndicationMode = 1 -- donor MLRS sight-display mode
-- Blender rocket-tail centers: X=-3.39 m; upper Z=2.31 m, lower Z=1.98 m;
-- Y lanes are +/-0.157, +/-0.425, +/-0.740, +/-1.007 m. Connectors belong
-- to BM13_Aim_Elevation, so both station arguments move the loaded rounds.
-- This upper/lower interleave is the configured firing order, not a claim
-- about the historically documented electrical contact sequence.
local rocket_connectors = {
    "POINT_ROCKET_01", "POINT_ROCKET_02", "POINT_ROCKET_03", "POINT_ROCKET_04",
    "POINT_ROCKET_05", "POINT_ROCKET_06", "POINT_ROCKET_07", "POINT_ROCKET_08",
    "POINT_ROCKET_09", "POINT_ROCKET_10", "POINT_ROCKET_11", "POINT_ROCKET_12",
    "POINT_ROCKET_13", "POINT_ROCKET_14", "POINT_ROCKET_15", "POINT_ROCKET_16",
}
for i = 1, #rocket_connectors do
    GT.WS[ws].LN[1].BR[i] = {connector_name = rocket_connectors[i]} -- one round per EDM guide
end

GT.Name = "BM-13"
GT.DisplayName = _("[ops] BM-13 Katyusha")
GT.DisplayNameShort = _("BM-13")
GT.Rate = 12 -- unit database rating; not rockets per minute
GT.DetectionRange = 0 -- unit detection-range metadata; WS and visual sensor configured above
GT.ThreatRangeMin = 800 -- m, unit threat-ring minimum
GT.ThreatRange = 8500 -- m, unit threat-ring maximum
GT.mapclasskey = "P0091000208" -- tactical-map symbol key used by the ground-unit donor
GT.attribute = {wsType_Ground, wsType_Tank, wsType_Miss, wsType_GenericMLRS,
                WSTYPE_PLACEHOLDER, "MLRS"} -- ground-based MLRS classification and placeholder ID
GT.category = "Artillery" -- descriptor category; ME uses GT.tags when present
GT.tags = {"Artillery", "MRL"} -- ME category and MRL subcategory filters

add_surface_unit(GT) -- register the descriptor under GT.Name in the plugin database
