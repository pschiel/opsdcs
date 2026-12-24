-- Draws runway, parking, and service-area geometry around airbases on the F10 map.
-- Uses only stock SSE APIs and F10 markup, so it ships through DO SCRIPT FILE without GUI injection or opsdcs-api.

local CONFIG = {
    airbaseName = "Mozdok", -- Set to nil to draw all airbases.
    firstMarkId = 950000,
    coalition = -1, -- -1 shows markup to everyone.
    drawApiGeometry = true,
    drawServiceEstimates = true,
    parkingMarkerRadius = 110,
    runwayServiceMargin = 600,
}

local COLORS = {
    center = { 0.2, 0.6, 1.0, 0.9 },
    runway = { 1.0, 0.65, 0.1, 0.9 },
    parking = { 0.2, 1.0, 0.35, 0.9 },
    service = { 1.0, 0.15, 0.15, 0.9 },
    clear = { 0, 0, 0, 0 },
    faint = { 1.0, 0.15, 0.15, 0.08 },
}

local previous = _G.AirbaseGeometryMarkIds or {}
for _, id in ipairs(previous) do
    trigger.action.removeMark(id)
end

local ids = {}
_G.AirbaseGeometryMarkIds = ids
local nextId = CONFIG.firstMarkId

local function allocateId()
    local id = nextId
    nextId = nextId + 1
    ids[#ids + 1] = id
    return id
end

local function circle(point, radius, color, fillColor, label)
    trigger.action.circleToAll(
        CONFIG.coalition, allocateId(), point, radius, color, fillColor,
        1, true, label)
end

local function quad(center, length, width, course, color, fillColor, label)
    local dx, dz = math.cos(course), -math.sin(course)
    local px, pz = -dz, dx
    local halfLength, halfWidth = length / 2, width / 2
    local function point(forward, right)
        return {
            x = center.x + dx * forward + px * right,
            y = center.y,
            z = center.z + dz * forward + pz * right,
        }
    end
    trigger.action.quadToAll(
        CONFIG.coalition, allocateId(),
        point(halfLength, halfWidth), point(halfLength, -halfWidth),
        point(-halfLength, -halfWidth), point(-halfLength, halfWidth),
        color, fillColor, 1, true, label)
end

local function drawAirbase(airbase)
    local name = airbase:getName()
    local center = airbase:getPoint()
    local runways = airbase:getRunways() or {}
    local parking = airbase:getParking(false) or {}

    if CONFIG.drawApiGeometry then
        circle(center, 25, COLORS.center, COLORS.clear, name .. " runtime center")
        for index, runway in ipairs(runways) do
            quad(runway.position, runway.length, runway.width, runway.course,
                COLORS.runway, COLORS.clear, name .. " runway " .. (runway.Name or index))
        end
        for _, spot in ipairs(parking) do
            circle(spot.vTerminalPos, CONFIG.parkingMarkerRadius, COLORS.parking, COLORS.clear,
                name .. " parking " .. spot.Term_Index)
        end
    end

    if CONFIG.drawServiceEstimates then
        circle(center, 2000, COLORS.service, COLORS.faint, name .. " service center")
        for index, runway in ipairs(runways) do
            local margin = 2 * CONFIG.runwayServiceMargin
            quad(runway.position, runway.length + margin, runway.width + margin, runway.course,
                COLORS.service, COLORS.faint, name .. " service runway " .. (runway.Name or index))
        end
    end

    return #runways, #parking
end

local airbases
if CONFIG.airbaseName then
    airbases = { assert(Airbase.getByName(CONFIG.airbaseName), "airbase not found: " .. CONFIG.airbaseName) }
else
    airbases = world.getAirbases() or {}
end

local runwayCount, parkingCount = 0, 0
for _, airbase in ipairs(airbases) do
    local runways, parking = drawAirbase(airbase)
    runwayCount = runwayCount + runways
    parkingCount = parkingCount + parking
end

env.info(string.format(
    "Airbase geometry: drew %d marks for %d airbases (%d runways, %d parking entries)",
    #ids, #airbases, runwayCount, parkingCount))
