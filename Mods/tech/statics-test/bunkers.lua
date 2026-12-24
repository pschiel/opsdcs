-- Hard-target test statics: walls and roof around a 32 x 24 x 8 m inner space (two fighters).
-- Geometry and the variant list come from Shapes/Sources/build_bunkers.py, which also writes
-- Shapes/bunker_variants.lua. Static descriptors take no runtime arguments: a static is
-- drawn with every model argument at 0, livery custom_args do not apply in game.
local variants = dofile(current_mod_path .. "/Shapes/bunker_variants.lua")

for i, v in ipairs(variants) do -- not `_`: that would hide the localization function _()
    add_surface_unit({
        Name = v.name,
        DisplayName = _("[ops] " .. v.label),
        ShapeName = v.shape,
        Life = v.life,
        Rate = 100,
        category = "Fortification",
        mapclasskey = "P0091000076",
        attribute = {wsType_Static, wsType_Standing},
        shape_table_data = {{
            file = v.shape,
            username = v.name,
            life = v.life,
            desrt = "self",
            classname = "lLandVehicle",
            positioning = "ONLYHEIGTH",
        }},
    })
end

-- Stock shelter model (Bazar/World/Shapes/ukrytie.lods) as an unarmed ground unit.
-- Unlike a static, a ground unit drives model arguments: alarm_state = 0 maps the unit's
-- alarm state to argument 0, the shelter door (0 closed, 1 open).
-- armour: chassis.armour_thickness (m; stock M1A2 chassis: 0.1), nil = GT_t.CH_t.STATIC default.
local function shelterUnit(name, label, armour)
    GT = {}
    GT_t.ws = 0
    set_recursive_metatable(GT, GT_t.generic_stationary)
    set_recursive_metatable(GT.chassis, GT_t.CH_t.STATIC)
    GT.chassis.life = 8000
    GT.chassis.armour_thickness = armour or GT.chassis.armour_thickness
    GT.visual.shape = "ukrytie"
    GT.visual.shape_dstr = "ukrytie_crush"
    GT.visual.fire_size = 0
    GT.visual.fire_time = 0
    GT.animation_arguments.alarm_state = 0
    GT.Name = name
    GT.DisplayName = _("[ops] " .. label)
    GT.DisplayNameShort = _("Stock Shelter")
    GT.Rate = 100
    GT.DetectionRange = 0
    GT.ThreatRange = 0
    GT.mapclasskey = "P0091000076"
    GT.attribute = {wsType_Ground, wsType_Tank, wsType_NoWeapon, wsType_GenericFort, "Fortifications"}
    GT.category = "Fortification"
    add_surface_unit(GT)
end
shelterUnit("StaticsTest-StockShelterUnit", "Statics Test Stock Shelter (unit)")
shelterUnit("StaticsTest-StockShelterArmour", "Statics Test Stock Shelter (unit, 0.5 m armour)", 0.5)
