-- Run this in the Mission Editor GUI Lua state after opening a mission.
-- It creates ordinary trigger zones, so remove them or leave the mission unsaved
-- if the geometry is only needed for inspection.
-- Terrain.getRunwayList(roadnet) gives runway endpoints without width; Terrain.getStandList(roadnet,
-- { "WIDTH", "LENGTH" }) returns the requested stand dimensions in each stand's params.

local CONFIG = {
    airbase = "Mozdok", -- Airdrome table key/ID, display_name, name, or names.en.
    namePrefix = "[Airbase geometry]",
    drawApiGeometry = true,
    drawServiceEstimates = true,

    -- getRunwayList() returns endpoints but no width. Set the width appropriate
    -- for the airbase when drawing the estimated runway service area.
    estimatedRunwayWidth = 60,

    -- The native runtime center is not exposed by these GUI Terrain APIs. Supply
    -- an SSE Airbase.getPoint() result as { x = ..., y = mapZ } to draw its ring.
    runtimeCenter = nil,
}

local Terrain = require("terrain")
local TriggerZoneData = require("Mission.TriggerZoneData")

local COLORS = {
    reference = { 0.2, 0.6, 1.0, 0.22 },
    runway = { 1.0, 0.65, 0.1, 0.22 },
    terminal = { 0.2, 1.0, 0.35, 0.20 },
    service = { 1.0, 0.15, 0.15, 0.15 },
}

local function airdromeName(airdrome)
    return airdrome.display_name or airdrome.name
        or (airdrome.names and airdrome.names.en)
end

local function findAirdrome(selector)
    local airdromes = assert(Terrain.GetTerrainConfig("Airdromes"), "Airdromes config is unavailable")
    if airdromes[selector] then
        return selector, airdromes[selector]
    end

    local wanted = string.lower(tostring(selector))
    for id, airdrome in pairs(airdromes) do
        local candidates = {
            id,
            airdrome.ID,
            airdrome.id,
            airdrome.display_name,
            airdrome.name,
            airdrome.names and airdrome.names.en,
        }
        for _, candidate in pairs(candidates) do
            if candidate ~= nil and string.lower(tostring(candidate)) == wanted then
                return id, airdrome
            end
        end
    end
    error("airbase not found: " .. tostring(selector))
end

local function addCircle(name, point, radius, color)
    return TriggerZoneData.addTriggerZone(name, point.x, point.y, radius, {}, color, 0)
end

local function addOrientedRectangle(name, center, length, width, dx, dy, color)
    local px, py = -dy, dx
    local halfLength, halfWidth = length / 2, width / 2
    local points = {
        { x = dx * halfLength + px * halfWidth, y = dy * halfLength + py * halfWidth },
        { x = dx * halfLength - px * halfWidth, y = dy * halfLength - py * halfWidth },
        { x = -dx * halfLength - px * halfWidth, y = -dy * halfLength - py * halfWidth },
        { x = -dx * halfLength + px * halfWidth, y = -dy * halfLength + py * halfWidth },
    }
    return TriggerZoneData.addTriggerZone(name, center.x, center.y, halfLength, {}, color, 2, points)
end

local function runwayGeometry(runway)
    local dx = runway.edge2x - runway.edge1x
    local dy = runway.edge2y - runway.edge1y
    local length = math.sqrt(dx * dx + dy * dy)
    assert(length > 0, "runway endpoints coincide")
    return {
        center = { x = (runway.edge1x + runway.edge2x) / 2, y = (runway.edge1y + runway.edge2y) / 2 },
        dx = dx / length,
        dy = dy / length,
        length = length,
    }
end

local function standNumber(stand, index)
    return stand.name or stand.crossroad_index or index
end

local function draw(options)
    local id, airdrome = findAirdrome(options.airbase)
    assert(airdrome.roadnet, "airbase has no roadnet: " .. tostring(options.airbase))

    local label = airdromeName(airdrome) or tostring(id)
    local prefix = options.namePrefix .. " " .. label
    local runways = Terrain.getRunwayList(airdrome.roadnet) or {}
    local stands = Terrain.getStandList(airdrome.roadnet, { "WIDTH", "LENGTH" }) or {}
    local created = {}

    if options.drawApiGeometry and airdrome.reference_point then
        created[#created + 1] = addCircle(prefix .. " API reference point", airdrome.reference_point, 25, COLORS.reference)
    end

    for index, runway in ipairs(runways) do
        local geometry = runwayGeometry(runway)
        local name = runway.edge1name and runway.edge2name
            and (runway.edge1name .. "/" .. runway.edge2name) or tostring(index)
        if options.drawApiGeometry then
            created[#created + 1] = addOrientedRectangle(
                prefix .. " API runway centerline " .. name,
                geometry.center, geometry.length, 10, geometry.dx, geometry.dy, COLORS.runway)
        end
        if options.drawServiceEstimates then
            created[#created + 1] = addOrientedRectangle(
                prefix .. " service runway " .. name,
                geometry.center, geometry.length + 1200, options.estimatedRunwayWidth + 1200,
                geometry.dx, geometry.dy, COLORS.service)
        end
    end

    for index, stand in ipairs(stands) do
        local params = stand.params or {}
        local width = tonumber(params.WIDTH)
        local length = tonumber(params.LENGTH)
        local point = { x = stand.x, y = stand.y }
        local number = standNumber(stand, index)
        if options.drawApiGeometry then
            local footprintRadius = width and length and 0.5 * math.sqrt(width * width + length * length) or 10
            created[#created + 1] = addCircle(prefix .. " API terminal " .. number, point, footprintRadius, COLORS.terminal)
        end
        if options.drawServiceEstimates and width and length then
            local serviceRadius = 100 + 0.25 * math.sqrt(width * width + length * length)
            created[#created + 1] = addCircle(prefix .. " service terminal " .. number, point, serviceRadius, COLORS.service)
        end
    end

    if options.drawServiceEstimates and options.runtimeCenter then
        created[#created + 1] = addCircle(prefix .. " service runtime center", options.runtimeCenter, 2000, COLORS.service)
    end

    return {
        airdromeId = id,
        airdrome = airdrome,
        runways = runways,
        stands = stands,
        createdZoneIds = created,
    }
end

return draw(CONFIG)
