-- Draw hex territory around red and blue airbases. Load MIST before this script
-- in packaged missions; the fallback below supports a desanitized dev setup.
--
-- mist.hex rules (MIST 4.6.135):
-- - Pointy-top cells in cube coordinates {r, q, s} with r + q + s == 0; r follows DCS world x
--   (north/south), q is diagonal and contributes to world z. The grid is anchored at the map origin.
-- - Radius = center-to-corner length, default 10000 m; set it once with mist.hex.setRadius() and keep
--   conversion, neighbor data and drawing on the same radius.
-- - neighbor(hex, 1..6) but diagonalNeighbor(hex, 0..5). Stable cell keys: mist.hex.hash(cell).
-- - aStar(start, dest, blocked): blocked is a set keyed by hash; returns Vec3 route points from the
--   cell after start through dest, or nil after 5000 expansions.
-- - draw(cell, vars) creates one F10 polygon through mist.marker.add and returns the record (markId).
--   Drawing the same vars.id again replaces it; markForCoa limits it to a coalition; color and
--   fillColor are RGBA 0..1 (values above 1 read as 0..255). A world point instead of a cell draws a
--   polygon centered exactly there. Each cell goes to all clients: draw a bounded area and redraw
--   only changed cells.
-- - MIST keeps no tile state: this script keeps owners in its own table keyed by cell hash.

if not mist or not mist.hex then
    dofile(lfs.writedir() .. "Scripts/MissionScriptingTools/mist.lua")
end

local hexRadius = 5000
local claimRadius = 5
local tiles = {}
local airbaseCount = 0

mist.hex.setRadius(hexRadius)

local function claimAirbases(side)
    for _, airbase in ipairs(coalition.getAirbases(side)) do
        airbaseCount = airbaseCount + 1
        local center = mist.hex.pointToHex(airbase:getPoint())
        for key, hex in pairs(mist.hex.cubeSpiral(center, claimRadius)) do
            local distance = mist.hex.distance(center, hex)
            local tile = tiles[key]
            if not tile or distance < tile.distance then
                tiles[key] = { hex = hex, owner = side, distance = distance }
            elseif distance == tile.distance and tile.owner ~= side then
                tile.owner = coalition.side.NEUTRAL
            end
        end
    end
end

claimAirbases(coalition.side.RED)
claimAirbases(coalition.side.BLUE)

local colors = {
    [coalition.side.RED] = { { 1, 0.2, 0.2, 1 }, { 1, 0.1, 0.1, 0.25 } },
    [coalition.side.BLUE] = { { 0.2, 0.5, 1, 1 }, { 0.1, 0.2, 1, 0.25 } },
    [coalition.side.NEUTRAL] = { { 0.7, 0.7, 0.7, 1 }, { 0.5, 0.5, 0.5, 0.2 } },
}

local tileCount = 0
for key, tile in pairs(tiles) do
    local color = colors[tile.owner]
    mist.hex.draw(tile.hex, {
        id = "mist-airbase-ownership:" .. key,
        radius = hexRadius,
        color = color[1],
        fillColor = color[2],
        lineType = 1,
        readOnly = true,
    })
    tileCount = tileCount + 1
end

local status = string.format("MIST airbase hex ownership: %d airbases, %d tiles", airbaseCount, tileCount)
trigger.action.outText(status, 10)
env.info("MIST_HEX_AIRBASES " .. status)
