-- Gunnery stand variants: one static turret (Shapes/gunnery_stand.edm) per stock launcher template.
-- Combined Arms control comes from GT.WS[ws].cockpit (CA sight script); the CA gunner camera sits at
-- GT.WS[ws].pointer. POINT_SIGHT and POINT_GUN share one spot on the barrel axis, so sight line = bore line.
-- Spawn with playerCanDrive = true to take control (F7 view + iCommandPlaneJump).

local function stand(name, display, launcher, launcher_type)
    if not launcher then
        print("gunnery-stand: launcher template missing for " .. name)
        return
    end
    GT = {}
    GT_t.ws = 0
    set_recursive_metatable(GT, GT_t.generic_stationary)
    set_recursive_metatable(GT.chassis, GT_t.CH_t.STATIC)
    GT.chassis.life = 4

    GT.visual.shape = "gunnery_stand"
    GT.visual.shape_dstr = "gunnery_stand"
    GT.visual.fire_size = 0
    GT.visual.fire_time = 0
    GT.animation_arguments.alarm_state = -1
    GT.defaultStartAlarmState = GT_t.START_ALARM_STATES.RED

    GT.sensor = {}
    set_recursive_metatable(GT.sensor, GT_t.SN_visual)
    GT.sensor.height = 1.5

    GT.WS = {}
    GT.WS.maxTargetDetectionRange = 10000
    local ws = GT_t.inc_ws()
    GT.WS[ws] = {
        center = "CENTER_POINT",                       -- static elevation pivot connector
        pointer = "POINT_SIGHT",                       -- CA gunner camera
        cockpit = { "genericAAA", { 0.0, 0.0, 0.0 }, open = true }, -- CA sight script: makes the station player-controllable
        omegaY = math.rad(40),
        omegaZ = math.rad(40),
        angles = { { math.rad(180), math.rad(-180), math.rad(-10), math.rad(85) } },
        drawArgument1 = 0,                             -- EDM GS_Aim_Azimuth
        drawArgument2 = 1,                             -- EDM GS_Aim_Elevation
        pidY = GT_t.AAA_PIDY,
        pidZ = GT_t.AAA_PIDZ,
    }
    local ln = add_launcher(GT.WS[ws], launcher)
    ln.sightMasterMode = 1
    ln.sightIndicationMode = 1
    ln.BR = { { connector_name = "POINT_GUN" } }
    ln.depends_on_unit = nil                           -- no fire-control radar dependency
    -- Heavy AA launchers (type 11) ask a fire director for the time-fuze delay; on manual fire without one DCS
    -- crashes. Type 2 (direct-fire heavy gun) fires with impact fuzes instead.
    if launcher_type then ln.type = launcher_type end

    GT.Name = name
    GT.DisplayName = _("[ops] " .. display)
    GT.DisplayNameShort = _(display)
    GT.Rate = 1
    GT.Crew = 1
    GT.DetectionRange = GT.sensor.max_range_finding_target
    GT.ThreatRange = GT.WS[1].LN[1].distanceMax
    GT.mapclasskey = "P0091000015"
    GT.attribute = { wsType_Ground, wsType_SAM, wsType_Gun, WSTYPE_PLACEHOLDER, "AA_flak", "Static AAA" }
    GT.category = "Air Defence"
    GT.tags = { "Air Defence", "AAA" }
    add_surface_unit(GT)
end

stand("GunneryStand-Flak18", "Gunnery Stand 88 mm Flak 18", GT_t.LN_t.Flak18, 2)
stand("GunneryStand-KS19", "Gunnery Stand 100 mm KS-19", GT_t.LN_t.KS19, 2)
stand("GunneryStand-KS19AP", "Gunnery Stand 100 mm KS-19 AP", GT_t.LN_t.KS19AP)
stand("GunneryStand-S60", "Gunnery Stand 57 mm S-60", GT_t.LN_t.S_60_gun)
stand("GunneryStand-M2", "Gunnery Stand 12.7 mm M2", GT_t.LN_t.machinegun_12_7_M2)
