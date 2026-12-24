-- Independently placeable structure and AI tractor, sharing the GMC model.
add_surface_unit({
    Name = "FLAG_GMC_General",
    DisplayName = _("[ops] F.L.A.G. Semi (GMC General)"),
    ShapeName = "FLAG_GMC_General",
    category = "Fortification",
    mapclasskey = "P0091000022",
    Life = 100,
    Rate = 1,
    attribute = {wsType_Static, wsType_Standing},
    shape_table_data = {{
        file = "FLAG_GMC_General", username = "FLAG_GMC_General",
        life = 100, classname = "lLandVehicle", positioning = "BYNORMAL",
    }},
})

local semi = {}
set_recursive_metatable(semi, GT_t.generic_wheel_vehicle)
set_recursive_metatable(semi.chassis, GT_t.CH_t.KrAZ_258B1)
semi.Name = "FLAG_GMC_Tractor"
semi.DisplayName = _("[ops] F.L.A.G. Semi (GMC General)")
semi.Rate = 3
semi.DisplayNameShort = "Semi"
semi.visual.shape = "FLAG_GMC_General"
semi.visual.shape_dstr = semi.visual.shape
semi.category = "Unarmed"
semi.tags = {"Unarmed", "Support & Logistics"}
semi.attribute = {wsType_Ground, wsType_Tank, wsType_NoWeapon, WSTYPE_PLACEHOLDER, "Trucks"}
semi.mapclasskey = "P0091000212"
semi.canTow = {"FLAG_FifthWheel"}
semi.swing_on_run = true
semi.chassis.mass = 8500
semi.chassis.length = 6.7
semi.chassis.width = 2.45
semi.chassis.engine_power = 260
semi.chassis.r_max = 0.526
local steerX = (1841-1555.5)*12.192/1321 -- steer axle ahead of body midpoint
semi.chassis.X_gear_1 = steerX
semi.chassis.X_gear_2 = steerX-5.35
semi.chassis.Z_gear_1 = 1.02
semi.chassis.Z_gear_2 = 1.02
for i, axle in ipairs({0, 0, -4.21, -4.21, -5.35, -5.35}) do
    semi.chassis.wheelPosts[i].pos = {steerX+axle, 0, i % 2 == 1 and -1.02 or 1.02}
end
semi.DetectionRange = 0
semi.ThreatRange = 0
add_surface_unit(semi)
