-- Draw concentric MIST hex rings around a named unit.

if not mist or not mist.hex then
    dofile(lfs.writedir() .. "Scripts/MissionScriptingTools/mist.lua")
end

local unitName = "Aerial-1-1"
local hexRadius = 5000
local ringCount = 5
local unit = Unit.getByName(unitName)

if not unit or not unit:isExist() then
    error("Unit not found: " .. unitName)
end

if MistUnitHexRings and MistUnitHexRings.markIds then
    for _, markId in ipairs(MistUnitHexRings.markIds) do
        mist.marker.remove(markId)
    end
end

MistUnitHexRings = { markIds = {} }
mist.hex.setRadius(hexRadius)

local center = mist.hex.pointToHex(unit:getPoint())
local colors = {
    { 0.15, 0.65, 1, 1 },
    { 0.1, 0.9, 0.75, 1 },
}
local drawn = 0

for ring = 1, ringCount do
    local color = colors[(ring - 1) % #colors + 1]
    for key, hex in pairs(mist.hex.cubeRing(center, ring)) do
        local mark = mist.hex.draw(hex, {
            id = "mist-unit-ring:" .. ring .. ":" .. key,
            radius = hexRadius,
            color = color,
            fillColor = { color[1], color[2], color[3], 0.08 },
            lineType = 1,
            readOnly = true,
        })
        MistUnitHexRings.markIds[#MistUnitHexRings.markIds + 1] = mark.markId
        drawn = drawn + 1
    end
end

local status = string.format("MIST hex rings: %d cells around %s", drawn, unitName)
trigger.action.outText(status, 10)
env.info("MIST_HEX_UNIT_RINGS " .. status)
