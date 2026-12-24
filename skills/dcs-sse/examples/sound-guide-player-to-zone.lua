-- Load in SSE to provide spoken/text movement directions from the named player
-- unit to the target zone. Package matching files such as guide/forward.ogg,
-- guide/12.ogg, and guide/meters.ogg in the mission.

local playerUnitName = "player"
local targetZoneName = "target"
local updateInterval = 5
local deadzoneMeters = 0.5
local targetHeightAboveGround = 0
local playerReferenceHeightOffset = 1.55
local soundDirectory = "guide/"
local maximumSpokenDistance = 50
local requiredWheelContactFlags = { "lg", "rg" }

-- Set requiredWheelContactFlags = {} when position alone should complete the
-- guide.
PositionGuideGeneration = (PositionGuideGeneration or 0) + 1
local generation = PositionGuideGeneration
local instructionIndex = 0

local function playInstruction(direction, distance)
    local roundedDistance = math.floor(distance + 0.5)
    trigger.action.outText(string.format("%s %d meters", direction, roundedDistance), updateInterval, true)
    trigger.action.outSound(soundDirectory .. direction .. ".ogg")
    if roundedDistance <= maximumSpokenDistance then
        trigger.action.outSound(soundDirectory .. roundedDistance .. ".ogg")
        trigger.action.outSound(soundDirectory .. "meters.ogg")
    end
end

local function wheelsAreDown()
    for _, flagName in ipairs(requiredWheelContactFlags) do
        if trigger.misc.getUserFlag(flagName) == 0 then return false end
    end
    return true
end

local function update(_, time)
    if generation ~= PositionGuideGeneration then return end

    local player = Unit.getByName(playerUnitName)
    local zone = trigger.misc.getZone(targetZoneName)
    if not player or not player:isExist() or not zone then
        return time + updateInterval
    end

    -- Project the target offset onto the player's forward/right axes and
    -- compare the adjusted heights.
    local position = player:getPosition()
    local dx = zone.point.x - position.p.x
    local dz = zone.point.z - position.p.z
    local forwardLength = math.sqrt(position.x.x * position.x.x + position.x.z * position.x.z)
    local rightLength = math.sqrt(position.z.x * position.z.x + position.z.z * position.z.z)
    local forward = (dx * position.x.x + dz * position.x.z) / forwardLength
    local right = (dx * position.z.x + dz * position.z.z) / rightLength
    local targetAltitude = land.getHeight({ x = zone.point.x, y = zone.point.z }) + targetHeightAboveGround
    local vertical = targetAltitude - (position.p.y - playerReferenceHeightOffset)

    local corrections = {}
    if math.abs(forward) > deadzoneMeters then
        corrections[#corrections + 1] = { forward >= 0 and "forward" or "backward", math.abs(forward) }
    end
    if math.abs(right) > deadzoneMeters then
        corrections[#corrections + 1] = { right >= 0 and "right" or "left", math.abs(right) }
    end
    if math.abs(vertical) > deadzoneMeters then
        corrections[#corrections + 1] = { vertical >= 0 and "up" or "down", math.abs(vertical) }
    end

    if #corrections == 0 then
        trigger.action.outText("Target reached", updateInterval, true)
        trigger.action.outSound(soundDirectory .. "target_reached.ogg")
        if wheelsAreDown() then return end
    else
        instructionIndex = instructionIndex % #corrections + 1
        playInstruction(corrections[instructionIndex][1], corrections[instructionIndex][2])
    end

    return time + updateInterval
end

timer.scheduleFunction(update, nil, timer.getTime() + 0.1)
