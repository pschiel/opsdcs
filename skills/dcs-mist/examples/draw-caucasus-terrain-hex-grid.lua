-- Sample and draw a coarse Caucasus terrain grid. This creates many F10 map
-- polygons and is intended only for development experiments.

if not mist or not mist.hex then
    dofile(lfs.writedir() .. "Scripts/MissionScriptingTools/mist.lua")
end

local bounds = { 40.3895774, 27.5420023, 47.6790855, 43.7848066 } -- south, west, north, east
local hexRadius = 10000
local maxGrade = 0.08
local tiles = {}

mist.hex.setRadius(hexRadius)

local function updateRange(range, latitude, longitude)
    local point = coord.LLtoLO(latitude, longitude, 0)
    local hex = mist.hex.pointToHex(point)
    range.minR = math.min(range.minR, hex.r)
    range.maxR = math.max(range.maxR, hex.r)
    range.minQ = math.min(range.minQ, hex.q)
    range.maxQ = math.max(range.maxQ, hex.q)
end

local south, west, north, east = unpack(bounds)
local range = { minR = math.huge, maxR = -math.huge, minQ = math.huge, maxQ = -math.huge }
for index = 0, 32 do
    local fraction = index / 32
    local latitude = south + (north - south) * fraction
    local longitude = west + (east - west) * fraction
    updateRange(range, south, longitude)
    updateRange(range, north, longitude)
    updateRange(range, latitude, west)
    updateRange(range, latitude, east)
end

local surfaceNames = {
    [land.SurfaceType.LAND] = "land",
    [land.SurfaceType.SHALLOW_WATER] = "shallow_water",
    [land.SurfaceType.WATER] = "water",
    [land.SurfaceType.ROAD] = "road",
    [land.SurfaceType.RUNWAY] = "runway",
}

for r = range.minR - 1, range.maxR + 1 do
    for q = range.minQ - 1, range.maxQ + 1 do
        local hex = mist.hex.to(r, q, -r - q)
        local center2 = mist.hex.makeVec2(hex)
        local latitude, longitude = coord.LOtoLL({ x = center2.x, y = 0, z = center2.y })
        if latitude >= south and latitude <= north and longitude >= west and longitude <= east then
            local height = land.getHeight(center2)
            local surfaceType = land.getSurfaceType(center2)
            local key = mist.hex.hash(hex)
            tiles[key] = {
                hex = hex,
                center = { x = center2.x, y = height, z = center2.y },
                height = height,
                surfaceType = surfaceType,
                surfaceName = surfaceNames[surfaceType] or "unknown",
            }
        end
    end
end

local function horizontalDistance(a, b)
    return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

for _, tile in pairs(tiles) do
    tile.maxNeighborGrade = 0
    for direction = 1, 6 do
        local neighbor = tiles[mist.hex.hash(mist.hex.neighbor(tile.hex, direction))]
        if neighbor then
            local grade = math.abs(tile.height - neighbor.height) / horizontalDistance(tile.center, neighbor.center)
            tile.maxNeighborGrade = math.max(tile.maxNeighborGrade, grade)
        end
    end
    tile.isWater = tile.surfaceType == land.SurfaceType.WATER
        or tile.surfaceType == land.SurfaceType.SHALLOW_WATER
    tile.passable = not tile.isWater and tile.maxNeighborGrade <= maxGrade
end

local function terrainColors(tile)
    if tile.surfaceType == land.SurfaceType.WATER then
        return { 0.05, 0.25, 0.8, 1 }, { 0.05, 0.25, 0.8, 0.3 }
    elseif tile.surfaceType == land.SurfaceType.SHALLOW_WATER then
        return { 0.1, 0.65, 0.9, 1 }, { 0.1, 0.65, 0.9, 0.3 }
    end

    local fill
    if tile.height < 100 then
        fill = { 0.15, 0.55, 0.12, 0.28 }
    elseif tile.height < 500 then
        fill = { 0.35, 0.55, 0.15, 0.28 }
    elseif tile.height < 1000 then
        fill = { 0.55, 0.45, 0.15, 0.28 }
    elseif tile.height < 2000 then
        fill = { 0.42, 0.24, 0.08, 0.3 }
    else
        fill = { 0.2, 0.08, 0.025, 0.32 }
    end
    return { fill[1], fill[2], fill[3], 1 }, fill
end

local queue = {}
for key, tile in pairs(tiles) do
    queue[#queue + 1] = { key = key, tile = tile }
end

local drawn = 0
local function drawBatch(_, time)
    for _ = 1, 100 do
        local entry = table.remove(queue)
        if not entry then
            local status = string.format("MIST terrain grid complete: %d Caucasus tiles", drawn)
            trigger.action.outText(status, 10)
            env.info("MIST_HEX_TERRAIN " .. status)
            return
        end
        local outline, fill = terrainColors(entry.tile)
        mist.hex.draw(entry.tile.hex, {
            id = "mist-hex-terrain:" .. entry.key,
            radius = hexRadius,
            color = outline,
            fillColor = fill,
            lineType = 1,
            readOnly = true,
        })
        drawn = drawn + 1
    end
    return time + 0.05
end


timer.scheduleFunction(drawBatch, nil, timer.getTime() + 0.1)
trigger.action.outText(string.format("Sampling %d Caucasus terrain tiles", #queue), 10)
