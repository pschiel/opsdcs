-- Single-player race timer with ordered checkpoints and optional altitude score.
-- Required circular zones: race-start, race-end, race-checkpoint-1, ...

local config = {
    updateInterval = 0.05,
    blinkSeconds = 5,
    showSmoke = true,
    playSounds = false,
    targetTime = 240,
    maxScoreAltitudeFeet = 800,
    timeScorePerSecond = 2000,
}

local startZoneName = "race-start"
local endZoneName = "race-end"
local checkpointPrefix = "race-checkpoint-"
local startZone = assert(trigger.misc.getZone(startZoneName), "Missing zone: " .. startZoneName)
local endZone = assert(trigger.misc.getZone(endZoneName), "Missing zone: " .. endZoneName)
local checkpoints = {}

-- Discover consecutively numbered checkpoint zones, stopping at the first gap.
while true do
    local zone = trigger.misc.getZone(checkpointPrefix .. (#checkpoints + 1))
    if not zone then break end
    checkpoints[#checkpoints + 1] = zone
end

-- Exposed for Mission Editor conditions/actions that need the completed result.
RaceTimer = {
    finalTime = nil,
    score = 0,
}

local state = {
    running = false,
    startTime = nil,
    lastUpdateTime = timer.getTime(),
    nextCheckpoint = 1,
    lastCheckpointTime = nil,
}

local function readZoneProperties()
    for _, zone in pairs(env.mission.triggers.zones or {}) do
        if zone.name == startZoneName then
            for _, property in pairs(zone.properties or {}) do
                local value = tonumber(property.value)
                if property.key == "updateInterval" and value then config.updateInterval = value
                elseif property.key == "blinkSeconds" and value then config.blinkSeconds = value
                elseif property.key == "showSmoke" and value then config.showSmoke = value ~= 0
                elseif property.key == "playSounds" and value then config.playSounds = value ~= 0
                elseif property.key == "targetTime" and value then config.targetTime = value
                elseif property.key == "maxScoreAltitudeFeet" and value then config.maxScoreAltitudeFeet = value
                elseif property.key == "timeScorePerSecond" and value then config.timeScorePerSecond = value
                end
            end
            return
        end
    end
end

local function formatTime(seconds)
    local centiseconds = math.floor(seconds * 100)
    return string.format("%02d:%02d:%02d",
        math.floor(centiseconds / 6000),
        math.floor(centiseconds / 100) % 60,
        centiseconds % 100)
end

local function pointInZone(point, zone)
    local dx = point.x - zone.point.x
    local dz = point.z - zone.point.z
    return dx * dx + dz * dz < zone.radius * zone.radius
end

local function getPlayer()
    local blue = coalition.getPlayers(coalition.side.BLUE)
    if blue[1] then return blue[1] end
    return coalition.getPlayers(coalition.side.RED)[1]
end

local function playSound(name)
    if config.playSounds then
        trigger.action.outSound("sounds/" .. name .. ".ogg")
    end
end

local function resetFlags()
    trigger.action.setUserFlag("race-started", 0)
    trigger.action.setUserFlag("race-ended", 0)
    for index = 1, #checkpoints do
        trigger.action.setUserFlag(checkpointPrefix .. index, 0)
    end
end

local function startRace(now)
    state.running = true
    state.startTime = now
    state.lastUpdateTime = now
    state.nextCheckpoint = 1
    state.lastCheckpointTime = now
    RaceTimer.finalTime = nil
    RaceTimer.score = 0
    resetFlags()
    trigger.action.setUserFlag("race-started", 1)
    trigger.action.outText("RACE STARTED", 5, true)
    playSound("race-start")
end

local function finishRace(now)
    state.running = false
    RaceTimer.finalTime = now - state.startTime
    trigger.action.setUserFlag("race-ended", 1)

    -- Combine the altitude score with the target-time bonus; missed checkpoints
    -- invalidate the result.
    local valid = state.nextCheckpoint > #checkpoints
    local altitudeScore = RaceTimer.score
    local timeScore = math.floor(config.targetTime - RaceTimer.finalTime) * config.timeScorePerSecond
    RaceTimer.score = math.max(RaceTimer.score + timeScore, 0)
    if not valid then RaceTimer.score = 0 end

    trigger.action.outText(
        string.format(
            "RACE ENDED\nTime: %s\nCheckpoints: %d/%d\nAltitude score: %d\nTime score: %d\nTotal score: %d%s",
            formatTime(RaceTimer.finalTime),
            state.nextCheckpoint - 1,
            #checkpoints,
            altitudeScore,
            timeScore,
            RaceTimer.score,
            valid and "" or " [CHECKPOINTS FAILED]"
        ),
        30,
        true
    )
    playSound("race-end")
end

local function update(_, now)
    local player = getPlayer()
    if not player or not player:isExist() then
        state.lastUpdateTime = now
        return now + 1
    end

    local point = player:getPoint()
    if not state.running then
        if pointInZone(point, startZone) then startRace(now) end
        return now + config.updateInterval
    end

    local checkpoint = checkpoints[state.nextCheckpoint]
    if checkpoint and pointInZone(point, checkpoint) then
        trigger.action.setUserFlag(checkpointPrefix .. state.nextCheckpoint, 1)
        state.lastCheckpointTime = now
        playSound(checkpointPrefix .. state.nextCheckpoint)
        state.nextCheckpoint = state.nextCheckpoint + 1
    end

    -- Accumulate score for time spent below the configured altitude ceiling.
    local ground = land.getHeight({ x = point.x, y = point.z })
    local altitudeFeet = math.floor((point.y - ground) * 3.28084)
    local elapsed = now - state.lastUpdateTime
    if altitudeFeet < config.maxScoreAltitudeFeet then
        RaceTimer.score = RaceTimer.score + math.floor(
            elapsed * 1000 * (config.maxScoreAltitudeFeet - altitudeFeet) / config.maxScoreAltitudeFeet
        )
    end
    state.lastUpdateTime = now

    if pointInZone(point, endZone) then
        finishRace(now)
        return now + config.updateInterval
    end

    local checkpointText = string.format(
        "Checkpoints: %d/%d",
        state.nextCheckpoint - 1,
        #checkpoints
    )
    if now - state.lastCheckpointTime < config.blinkSeconds then
        checkpointText = checkpointText .. "  CHECKPOINT"
    end
    trigger.action.outText(
        string.format(
            "Time: %s\n%s\nAltitude: %d ft [target < %d]\nScore: %d",
            formatTime(now - state.startTime),
            checkpointText,
            altitudeFeet,
            config.maxScoreAltitudeFeet,
            RaceTimer.score
        ),
        1,
        true
    )
    return now + config.updateInterval
end

readZoneProperties()
RaceTimer.formatTime = formatTime
resetFlags()

if config.showSmoke then
    trigger.action.smoke(startZone.point, trigger.smokeColor.Red)
    trigger.action.smoke(endZone.point, trigger.smokeColor.Red)
    for _, zone in ipairs(checkpoints) do
        trigger.action.smoke(zone.point, trigger.smokeColor.Green)
    end
end

timer.scheduleFunction(update, nil, timer.getTime() + config.updateInterval)
