-- The two offshore EDMs have identical meshes and collision shells.
-- Static Structures and Heliports use direct descriptors: ShapeName selects
-- the model, and shape_table_data registers its shape. GT-based ground/naval
-- units instead select models through GT.visual.shape.
local function register(spec)
    add_surface_unit({
        Name = spec.name,
        DisplayName = _("[ops] " .. spec.label),
        ShapeName = spec.shape,
        Life = 2500,
        Rate = 100,
        category = spec.category,
        SeaObject = spec.water,
        isPutToWater = spec.water,
        numParking = spec.parking,
        mapclasskey = "P0091000022",
        attribute = {wsType_Static, wsType_Standing},
        shape_table_data = {{
            file = spec.shape,
            username = spec.name,
            life = 2500,
            desrt = "self",
            classname = spec.classname,
            positioning = spec.positioning,
        }},
    })
end

register({
    name = "StaticsTest-Road",
    label = "Statics Test Road",
    shape = "st_road",
    category = "Fortification",
    water = false,
    classname = "lLandVehicle",
    positioning = "BYNORMAL",
})

register({
    name = "StaticsTest-Offshore",
    label = "Statics Test Offshore",
    shape = "st_offshore",
    category = "Fortification",
    water = true,
    classname = "lLandVehicle",
    positioning = "BYNORMAL",
})

-- Oil-platform heliports use water flags, category Heliport,
-- classname lOilPlatform and numParking=1. Their EDMs have no parking
-- connector; the single test pad is centered on the model origin.
register({
    name = "StaticsTest-OffshoreHeliport",
    label = "Statics Test Offshore Heliport",
    shape = "st_offshore_heliport",
    category = "Heliport",
    water = true,
    classname = "lOilPlatform",
    positioning = "YES",
    parking = 1,
})

register({
    name = "StaticsTest-RoadLoop",
    label = "Statics Test Road Loop",
    shape = "st_road_loop",
    category = "Fortification",
    water = false,
    classname = "lLandVehicle",
    positioning = "BYNORMAL",
})

register({
    name = "StaticsTest-SkiJump",
    label = "Statics Test Ski Jump",
    shape = "st_ski_jump",
    category = "Fortification",
    water = false,
    classname = "lLandVehicle",
    positioning = "BYNORMAL",
})

-- Non-rendering four-place heliport. Its EDM contains only a bounding box.
register({
    name = "StaticsTest-InvisibleOilrig",
    label = "Statics Test Invisible Oilrig",
    shape = "st_invisible_oilrig",
    category = "Heliport",
    water = true,
    classname = "lOilPlatform",
    positioning = "YES",
    parking = 4,
})
