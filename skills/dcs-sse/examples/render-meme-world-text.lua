-- Run this file in SSE to render SKILL / ISSUE 300 m ahead of the SP
-- player using fire and small explosions.
-- The reusable API can also render other text:
-- local worldText = dofile("render-meme-world-text.lua")
-- local renderer = worldText.renderers.staticCone({ countryId = country.id.USA })
-- local objects, pixelCount = worldText.render("DCS", { x = 0, y = 0, z = 0 }, 10, renderer)
--
-- cellSize is meters and options.heading is radians. Renderers create static
-- cones, smoke markers, named fire effects, or damaging explosions. A custom
-- function(point, pixelContext) can render each set pixel another way.
-- Alternatives include renderers.smoke(trigger.smokeColor.White),
-- renderers.fire({ preset = 1 }), and renderers.explosion(1).

local WorldText = {}

-- Each number is one five-bit row in a 5x7 glyph.
local glyphs = {
    A = { 14, 17, 17, 31, 17, 17, 17 },
    B = { 30, 17, 17, 30, 17, 17, 30 },
    C = { 14, 17, 16, 16, 16, 17, 14 },
    D = { 30, 17, 17, 17, 17, 17, 30 },
    E = { 31, 16, 16, 30, 16, 16, 31 },
    F = { 31, 16, 16, 30, 16, 16, 16 },
    G = { 14, 17, 16, 23, 17, 17, 15 },
    H = { 17, 17, 17, 31, 17, 17, 17 },
    I = { 14, 4, 4, 4, 4, 4, 14 },
    J = { 7, 2, 2, 2, 18, 18, 12 },
    K = { 17, 18, 20, 24, 20, 18, 17 },
    L = { 16, 16, 16, 16, 16, 16, 31 },
    M = { 17, 27, 21, 21, 17, 17, 17 },
    N = { 17, 25, 21, 19, 17, 17, 17 },
    O = { 14, 17, 17, 17, 17, 17, 14 },
    P = { 30, 17, 17, 30, 16, 16, 16 },
    Q = { 14, 17, 17, 17, 21, 18, 13 },
    R = { 30, 17, 17, 30, 20, 18, 17 },
    S = { 15, 16, 16, 14, 1, 1, 30 },
    T = { 31, 4, 4, 4, 4, 4, 4 },
    U = { 17, 17, 17, 17, 17, 17, 14 },
    V = { 17, 17, 17, 17, 17, 10, 4 },
    W = { 17, 17, 17, 17, 21, 21, 10 },
    X = { 17, 17, 10, 4, 10, 17, 17 },
    Y = { 17, 17, 10, 4, 4, 4, 4 },
    Z = { 31, 1, 2, 4, 8, 16, 31 },
}

local function pixelIsSet(rowMask, column)
    return math.floor(rowMask / 2 ^ (5 - column)) % 2 == 1
end

function WorldText.render(text, origin, cellSize, renderer, options)
    options = options or {}
    local heading = options.heading or 0
    local maxPixels = options.maxPixels or 512
    local lineSpacing = options.lineSpacing or 8
    local cosHeading = math.cos(heading)
    local sinHeading = math.sin(heading)
    local columnOffset = 0
    local rowOffset = 0
    local pixelCount = 0
    local rendered = {}

    -- Walk each 5x7 glyph and call the selected renderer for every lit pixel.
    for character in text:upper():gmatch(".") do
        if character == "\n" then
            columnOffset = 0
            rowOffset = rowOffset + lineSpacing
        else
            local glyph = glyphs[character]
            if glyph then
                for row = 1, 7 do
                    for column = 1, 5 do
                        if pixelIsSet(glyph[row], column) then
                            assert(pixelCount < maxPixels, "World text exceeds maxPixels")
                            pixelCount = pixelCount + 1
                            local localX = (columnOffset + column - 1) * cellSize
                            local localZ = (rowOffset + row - 1) * cellSize
                            local point = {
                                x = origin.x + localX * cosHeading - localZ * sinHeading,
                                y = origin.y or 0,
                                z = origin.z + localX * sinHeading + localZ * cosHeading,
                            }
                            local result = renderer(point, {
                                character = character,
                                column = column,
                                row = row,
                                pixel = pixelCount,
                            })
                            if result ~= nil then
                                rendered[#rendered + 1] = result
                            end
                        end
                    end
                end
            end
            columnOffset = columnOffset + 6
        end
    end

    return rendered, pixelCount
end

WorldText.renderers = {}

-- Renderer factories keep object/effect creation separate from glyph layout.
function WorldText.renderers.staticCone(options)
    options = options or {}
    local nextId = options.firstId or 6000
    local countryId = options.countryId or country.id.USA
    local namePrefix = options.namePrefix or "world-text-cone-"

    return function(point)
        local id = nextId
        nextId = nextId + 1
        return coalition.addStaticObject(countryId, {
            category = "Fortifications",
            type = "Airshow_Cone",
            shape_name = "Comp_cone",
            name = namePrefix .. id,
            heading = options.heading or 0,
            x = point.x,
            y = point.z,
        })
    end
end

function WorldText.renderers.smoke(color)
    color = color or trigger.smokeColor.White
    return function(point)
        trigger.action.smoke(point, color)
    end
end

function WorldText.renderers.fire(options)
    options = options or {}
    local nextId = options.firstId or 1
    local namePrefix = options.namePrefix or "world-text-fire-"

    return function(point)
        local name = namePrefix .. nextId
        nextId = nextId + 1
        trigger.action.effectSmokeBig(
            point,
            options.preset or 1,
            options.density or 0.5,
            name
        )
        return name
    end
end

function WorldText.renderers.explosion(power)
    power = power or 1
    return function(point)
        trigger.action.explosion(point, power)
    end
end

local function renderDemo()
    local player = world.getPlayer()
    if not player or not player:isExist() then
        trigger.action.outText("Player aircraft not found", 5)
        return
    end

    -- Place and orient the text block relative to the player's horizontal heading.
    local pose = player:getPosition()
    local forwardX, forwardZ = pose.x.x, pose.x.z
    local forwardLength = math.sqrt(forwardX * forwardX + forwardZ * forwardZ)
    forwardX, forwardZ = forwardX / forwardLength, forwardZ / forwardLength
    local rightX, rightZ = -forwardZ, forwardX

    -- Size the two-line block and derive its centered world-space origin.
    local cellSize = 15
    local blockWidth = 28 * cellSize
    local blockHeight = 14 * cellSize
    local centerX = pose.p.x + forwardX * 300
    local centerZ = pose.p.z + forwardZ * 300
    local heading = math.atan2(rightZ, rightX)
    local rowX, rowZ = -math.sin(heading), math.cos(heading)
    local origin = {
        x = centerX - rightX * blockWidth / 2 - rowX * blockHeight / 2,
        y = 0,
        z = centerZ - rightZ * blockWidth / 2 - rowZ * blockHeight / 2,
    }

    -- Each lit pixel starts a terrain-aligned fire and a small damaging explosion.
    local fire = WorldText.renderers.fire({
        preset = 1,
        density = 0.6,
        namePrefix = "world-text-demo-" .. math.floor(timer.getTime()) .. "-",
    })
    local function fireAndExplosion(point)
        point.y = land.getHeight({ x = point.x, y = point.z })
        local effectName = fire(point)
        trigger.action.explosion(point, 1)
        return effectName
    end

    -- Schedule one letter every half second, continuing onto the second line.
    local lines = { "SKILL", "ISSUE" }
    local startTime = timer.getTime() + 0.1
    local sequence = 0
    for lineIndex, line in ipairs(lines) do
        for letterIndex = 1, #line do
            local letterOrigin = {
                x = origin.x + rightX * (letterIndex - 1) * 6 * cellSize + rowX * (lineIndex - 1) * 8 * cellSize,
                y = 0,
                z = origin.z + rightZ * (letterIndex - 1) * 6 * cellSize + rowZ * (lineIndex - 1) * 8 * cellSize,
            }
            local data = {
                letter = line:sub(letterIndex, letterIndex),
                origin = letterOrigin,
            }
            timer.scheduleFunction(function(data)
                WorldText.render(
                    data.letter,
                    data.origin,
                    cellSize,
                    fireAndExplosion,
                    { heading = heading }
                )
            end, data, startTime + sequence * 0.5)
            sequence = sequence + 1
        end
    end

    trigger.action.outText("Scheduled SKILL / ISSUE 300 m ahead", 5)
end

renderDemo()

return WorldText
