-- Spawn a small number of AI aircraft at currently available parking spots.
-- This complements airbase-parking-spots-and-tower.lua, which only visualizes them.

local airbaseName = "Vaziani"
local countryId = country.id.USA
local unitType = "F-16C_50"
local maximumAircraft = 3
local descriptor = assert(Unit.getDescByName(unitType), "Unknown unit type: " .. unitType)

local airbase = assert(Airbase.getByName(airbaseName), "Airbase not found: " .. airbaseName)
local spawned = 0

for _, parking in ipairs(airbase:getParking(true)) do
    if spawned >= maximumAircraft then break end
    if parking.fDistToRW > 0 then
        spawned = spawned + 1
        local name = string.format("Parking Spawn %d", spawned)
        local point = parking.vTerminalPos
        coalition.addGroup(countryId, Group.Category.AIRPLANE, {
            name = name,
            task = "Nothing",
            route = {
                points = {
                    {
                        x = point.x,
                        y = point.z,
                        alt = point.y,
                        alt_type = "BARO",
                        speed = 0,
                        action = "From Parking Area",
                        type = AI.Task.WaypointType.TAKEOFF_PARKING,
                        airdromeId = airbase:getID(),
                        task = { id = "ComboTask", params = { tasks = {} } },
                    },
                },
            },
            units = {
                {
                    name = name,
                    type = unitType,
                    skill = "High",
                    x = point.x,
                    y = point.z,
                    alt = point.y,
                    alt_type = "BARO",
                    speed = 0,
                    heading = 0,
                    parking = parking.Term_Index,
                    payload = {
                        fuel = descriptor.fuelMassMax,
                        flare = 0,
                        chaff = 0,
                        gun = 100,
                        pylons = {},
                    },
                },
            },
        })
    end
end

trigger.action.outText(string.format("Spawned %d aircraft at %s", spawned, airbaseName), 5)
