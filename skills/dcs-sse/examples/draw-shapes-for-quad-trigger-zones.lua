-- Draw configured static quadrilateral Mission Editor trigger zones as filled map markup.

local zoneNames = { "ZONE-1", "ZONE-2" }
local borderColor = { 1, 0, 0, 1 }
local fillColor = { 1, 0, 0, 0.2 }
local firstMarkupId = 1000

local function getAuthoredZone(name)
    for _, zone in ipairs(env.mission.triggers.zones or {}) do
        if zone.name == name then
            return zone
        end
    end
end

local function signedArea(vertices)
    local area = 0
    for index = 1, #vertices do
        local current = vertices[index]
        local nextVertex = vertices[index % #vertices + 1]
        area = area + current.x * nextVertex.y - nextVertex.x * current.y
    end
    return area
end

local function clockwiseWorldPoints(vertices)
    local points = {}
    local reverse = signedArea(vertices) > 0
    for index = 1, #vertices do
        local vertex = vertices[reverse and #vertices - index + 1 or index]
        points[index] = { x = vertex.x, y = 0, z = vertex.y }
    end
    return points
end

for index, zoneName in ipairs(zoneNames) do
    local zone = getAuthoredZone(zoneName)
    if not zone or not zone.verticies or #zone.verticies ~= 4 then
        env.warning("Expected quadrilateral trigger zone: " .. zoneName)
    elseif zone.linkUnit then
        env.warning("Linked quadrilateral requires live unit-pose vertex transformation: " .. zoneName)
    else
        local points = clockwiseWorldPoints(zone.verticies)
        trigger.action.quadToAll(
            -1,
            firstMarkupId + index - 1,
            points[1],
            points[2],
            points[3],
            points[4],
            borderColor,
            fillColor,
            1,
            true,
            zoneName
        )
    end
end
