-- Load in SSE to spawn random explosions, smoke and fire in a cone in front of the named player unit.
local playerUnitName = "player"
local minimumDistanceMeters = 100
local maximumDistanceMeters = 1000
local horizontalHalfAngleDegrees = 45
local minimumEffectsPerCycle = 1
local maximumEffectsPerCycle = 3
local minimumInterval = 1
local maximumInterval = 2
local explosionChance = 0.65
local explosionPower = 100
local smokeDensity = 0.5
local smokeAndFirePresets = { 1, 2, 3, 4, 5, 6, 7, 8 }

-- Creates temporary spectacle effects inside a ground-projected cone in front
-- of the named unit. Big-smoke presets include the corresponding fire effects.
RandomViewEffectsGeneration = (RandomViewEffectsGeneration or 0) + 1
local generation = RandomViewEffectsGeneration
local coneTangent = math.tan(math.rad(horizontalHalfAngleDegrees))

local function randomBetween(minimum, maximum)
    return minimum + math.random() * (maximum - minimum)
end

local function update(_, time)
    if generation ~= RandomViewEffectsGeneration then return end

    local player = Unit.getByName(playerUnitName)
    if player and player:isExist() then
        -- Flatten and normalize the unit's forward/right axes for ground-plane
        -- placement.
        local position = player:getPosition()
        local forwardLength = math.sqrt(position.x.x * position.x.x + position.x.z * position.x.z)
        local rightLength = math.sqrt(position.z.x * position.z.x + position.z.z * position.z.z)
        local forwardX, forwardZ = position.x.x / forwardLength, position.x.z / forwardLength
        local rightX, rightZ = position.z.x / rightLength, position.z.z / rightLength

        for _ = 1, math.random(minimumEffectsPerCycle, maximumEffectsPerCycle) do
            local distance = randomBetween(minimumDistanceMeters, maximumDistanceMeters)
            local lateral = randomBetween(-distance * coneTangent, distance * coneTangent)
            local point = {
                x = position.p.x + forwardX * distance + rightX * lateral,
                z = position.p.z + forwardZ * distance + rightZ * lateral,
            }
            point.y = land.getHeight({ x = point.x, y = point.z })

            if math.random() <= explosionChance then
                trigger.action.explosion(point, explosionPower)
            end
            local preset = smokeAndFirePresets[math.random(1, #smokeAndFirePresets)]
            trigger.action.effectSmokeBig(point, preset, smokeDensity)
        end
    end

    return time + randomBetween(minimumInterval, maximumInterval)
end

timer.scheduleFunction(update, nil, timer.getTime() + 0.1)
