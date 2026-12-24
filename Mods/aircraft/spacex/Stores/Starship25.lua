-- B9/S25 test stack: a jettisonable fuel-tank loadout, not a flyable ship.
-- The ship's EDM origin is 18 m above the stage interface; Pylon1 is 18 m above the booster
-- top, so the store's mass also sits there (Shapes/Sources/build_starship.py SHIP_ORIGIN_Z).
-- Starship.edm is also the flyable-ship model; a store shows it at argument 0
-- (flaps spread, engines centred).
local shape = "Starship"
local clsid = "{OPS_SUPERHEAVY_SHIP25_TANK}"

declare_loadout({
    category = CAT_FUEL_TANKS,
    CLSID = clsid,
    displayName = _("Ship 25 (full, 1,320 t)"),
    attribute = { wsType_Air, wsType_Free_Fall, wsType_FuelTank, WSTYPE_PLACEHOLDER },
    Count = 1,
    Weight_Empty = 120000, -- estimated dry ship, kg
    Capacity = 1200000, -- approximate S25 propellant, kg
    Weight = 1320000,
    Cx_pil = 0, -- EFM drag will be measured/tuned separately
    shape_table_data = {
        {
            name = shape, file = shape, username = shape,
            index = WSTYPE_PLACEHOLDER, life = 1, fire = { 0, 1 },
        },
    },
    Elements = { { ShapeName = shape } },
})
