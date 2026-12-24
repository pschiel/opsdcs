-- Load in SSE to keep each airbase's dynamic-spawn aircraft stock matching its current coalition.
-- Mission Editor setup:
-- 1. MISSION START -> DO SCRIPT FILE: load this file; it synchronizes once below.
-- 2. ON BASE CAPTURED -> DO SCRIPT: DynamicSpawnWarehouse.syncAircraftStock()

local allowedAircraftStock = 100

DynamicSpawnWarehouse = {}

-- Build an aircraft-to-coalition availability map from the country database.
local coalitionsByAircraft = {}
for countryId, countryData in pairs(country.by_idx) do
    local coalitionId = tostring(coalition.getCountryCoalition(countryId))
    local units = countryData.Units or {}
    local helicopters = units.Helicopters and units.Helicopters.Helicopter or {}
    local planes = units.Planes and units.Planes.Plane or {}

    for _, aircraft in ipairs(helicopters) do
        coalitionsByAircraft[aircraft.Name] = coalitionsByAircraft[aircraft.Name] or {}
        coalitionsByAircraft[aircraft.Name][coalitionId] = true
    end
    for _, aircraft in ipairs(planes) do
        coalitionsByAircraft[aircraft.Name] = coalitionsByAircraft[aircraft.Name] or {}
        coalitionsByAircraft[aircraft.Name][coalitionId] = true
    end
end

function DynamicSpawnWarehouse.syncAircraftStock()
    for _, airbase in ipairs(world.getAirbases()) do
        local coalitionId = airbase:getCoalition()
        if coalitionId ~= coalition.side.NEUTRAL then
            local warehouse = airbase:getWarehouse()
            for aircraftName, allowedCoalitions in pairs(coalitionsByAircraft) do
                local count = allowedCoalitions[tostring(coalitionId)] and allowedAircraftStock or 0
                warehouse:setItem(aircraftName, count)
            end
        end
    end
end

DynamicSpawnWarehouse.syncAircraftStock()
