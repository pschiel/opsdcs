-- Starbase Pad A, split into two units. Pad origin: launch-mount axis at
-- ground level. Tower origin: tower centre at ground level. Same heading;
-- the pad sits 27.94 m in front of the tower (tower +x, model +X, chopstick
-- side). At 27.94 m the Ship QD head clears the Ship 25 skin by ~0.12 m.
-- A ground unit stands on any static collision under its origin, so the tower
-- origin must stay off the pad's 20 m PAD_DECK shell.
-- Source: Shapes/Sources/build_mechazilla.py (EXPORT/TOWER and EXPORT/PAD).

-- Launch mount: heliport-style static with one parking spot at the origin.
-- The PAD_DECK collision shell tops out at 20 m, the mount ring height.
add_surface_unit({
    Name = "Mechazilla_Pad",
    DisplayName = _("[ops] Starbase Orbital Launch Mount"),
    ShapeName = "Mechazilla_Pad",
    Life = 5000,
    Rate = 100,
    category = "Heliport",
    SeaObject = true, -- stock FARP_SINGLE_01 uses the same flags; placeable on land
    isPutToWater = true,
    numParking = 1,
    mapclasskey = "P0091000022",
    attribute = { wsType_Static, wsType_Standing },
    shape_table_data = { {
        file = "Mechazilla_Pad",
        username = "Mechazilla_Pad",
        life = 5000,
        desrt = "self",
        classname = "lOilPlatform",
        positioning = "YES",
    } },
})

-- Tower: stationary ground unit. EDM arguments: 0 lift, 1 grip, 2 QD swing.
-- Alarm state drives the grip: GREEN = 0 (chopsticks closed, parallel),
-- RED = 1 (open). Switch it with
--   ctrl:setOption(AI.Option.Ground.id.ALARM_STATE, AI.Option.Ground.val.ALARM_STATE.RED)
GT = {}
GT_t.ws = 0
set_recursive_metatable(GT, GT_t.generic_stationary)
set_recursive_metatable(GT.chassis, GT_t.CH_t.STATIC)
GT.chassis.life = 5000

GT.visual.shape = "Mechazilla_Tower"
GT.visual.shape_dstr = "Mechazilla_Tower"
GT.visual.fire_size = 0
GT.visual.fire_time = 0
GT.animation_arguments.alarm_state = 1
GT.toggle_alarm_state_interval = 8.0 -- seconds for a full open/close
GT.defaultStartAlarmState = GT_t.START_ALARM_STATES.GREEN

GT.sensor = {}
set_recursive_metatable(GT.sensor, GT_t.SN_visual)
GT.sensor.height = 140

GT.Name = "Mechazilla_Tower"
GT.DisplayName = _("[ops] Starbase Launch Tower (Mechazilla)")
GT.DisplayNameShort = _("Mechazilla")
GT.Rate = 1
GT.DetectionRange = 0
GT.ThreatRange = 0
GT.mapclasskey = "P0091000212"
GT.attribute = { wsType_Ground, wsType_Tank, wsType_NoWeapon, WSTYPE_PLACEHOLDER, "Trucks" }
GT.category = "Unarmed"
GT.tags = { "Unarmed" }
GT.Countries = { "USA" }

add_surface_unit(GT)
GT = nil
