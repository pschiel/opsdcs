-- KITT wall as a static object (loaded by entry.lua): the warehouse wall from the Knight Rider intro, which KITT
-- drives through. Model: Shapes/Sources/build_kitt_wall.py; origin on the ground in the middle of the wall, facing
-- away from the outside (KITT drives in along the model's forward axis).
-- Intact, the breakout zone has no collision; destroyed (any hit with enough damage, see LIFE), the model shows the
-- hole and the pieces lying in the room (kitt-wall_destroyed). Scripts/kitt-fx-wall.lua blows it up as KITT reaches it.
local NAME = "KITT_Wall"
local SHAPE = "kitt-wall"
local SHAPE_DESTROYED = "kitt-wall_destroyed"
local LIFE = 1

add_surface_unit({
    Name = NAME,
    DisplayName = _("[ops] KITT Wall"),
    ShapeName = SHAPE,
    Life = LIFE,
    Rate = 1,
    category = "Fortification",
    mapclasskey = "P0091000022",
    attribute = { wsType_Static, wsType_Standing },
    shape_table_data = {
        {
            file = SHAPE,
            username = NAME,
            life = LIFE,
            desrt = SHAPE_DESTROYED,
            fire = { 0, 0 },
            classname = "lLandVehicle",
            positioning = "ONLYHEIGTH",
        },
        { name = SHAPE_DESTROYED, file = SHAPE_DESTROYED },
    },
})

-- Invisible jump ramp in front of the opening: a static of its own (a hit on the wall's shells costs the wall life).
-- Same origin and heading as the wall.
add_surface_unit({
    Name = "KITT_Wall_Ramp",
    DisplayName = _("[ops] KITT Wall Ramp"),
    ShapeName = "kitt-wall_ramp",
    Life = 100000,
    Rate = 1,
    category = "Fortification",
    mapclasskey = "P0091000022",
    attribute = { wsType_Static, wsType_Standing },
    shape_table_data = {
        {
            file = "kitt-wall_ramp",
            username = "KITT_Wall_Ramp",
            life = 100000,
            desrt = "self",
            fire = { 0, 0 },
            classname = "lLandVehicle",
            positioning = "ONLYHEIGTH",
        },
    },
})
