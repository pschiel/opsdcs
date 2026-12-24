-- Independently placeable structure and towable ground unit, sharing the Dorsey model.
add_surface_unit({
    Name = "FLAG_Dorsey",
    DisplayName = _("[ops] F.L.A.G. Trailer (Dorsey Drop Van)"),
    ShapeName = "FLAG_Dorsey",
    category = "Fortification",
    mapclasskey = "P0091000022",
    Life = 100,
    Rate = 1,
    attribute = {wsType_Static, wsType_Standing},
    shape_table_data = {{
        file = "FLAG_Dorsey", username = "FLAG_Dorsey",
        life = 100, classname = "lLandVehicle", positioning = "BYNORMAL",
    }},
})

local van = {}
set_recursive_metatable(van, GT_t.generic_wheel_vehicle)
set_recursive_metatable(van.chassis, GT_t.CH_t.TZ22_TANK)
van.Name = "FLAG_Dorsey_Trailer"
van.DisplayName = _("[ops] F.L.A.G. Trailer (Dorsey Drop Van)")
van.Rate = 3
van.DisplayNameShort = "Trailer"
van.visual.shape = "FLAG_Dorsey"
van.visual.shape_dstr = van.visual.shape
van.category = "Unarmed"
van.tags = {"Unarmed", "Support & Logistics"}
van.attribute = {wsType_Ground, wsType_Tank, wsType_NoWeapon, WSTYPE_PLACEHOLDER, "Trailers"}
van.mapclasskey = "P0091000212"
van.canBeTowedBy = {"FLAG_FifthWheel"}
van.animation_arguments.alarm_state = 600
van.toggle_alarm_state_interval = 8
van.WS = { fire_on_march = true }
van.animation_arguments.ParkingLegsArg = 3
van.animation_arguments.ParkingLegsAnimTime = 5
van.swing_on_run = true
van.chassis.mass = 6800
van.chassis.length = 12.192
van.chassis.width = 2.44
van.chassis.r_max = 0.36
van.chassis.X_gear_1 = (340-751.5)*12.192/1321
van.chassis.X_gear_2 = (460-751.5)*12.192/1321
van.chassis.Z_gear_1 = 1.02
van.chassis.Z_gear_2 = 1.02
van.DetectionRange = 0
van.ThreatRange = 0
add_surface_unit(van)
