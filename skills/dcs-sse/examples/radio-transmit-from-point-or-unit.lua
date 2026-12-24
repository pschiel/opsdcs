-- Compare an independent world transmitter with a transmission made by a unit.
-- Keep the audio file in the mission's sounds folder so Mission Editor resaves
-- do not discard it as an unknown root-level file.

local unitName = "Ground-1-1"
local audioFile = "sounds/dangerzone.ogg"
local frequency = 50000000
local modulation = radio.modulation.FM
local power = 1000
local transmissionName = "example-world-transmission"

local function startWorldTransmission()
    local unit = Unit.getByName(unitName)
    if not unit or not unit:isExist() then return end
    trigger.action.radioTransmission(
        audioFile,
        unit:getPoint(),
        modulation,
        true,
        frequency,
        power,
        transmissionName
    )
end

local function stopWorldTransmission()
    trigger.action.stopRadioTransmission(transmissionName)
end

local function startUnitTransmission()
    local unit = Unit.getByName(unitName)
    if not unit or not unit:isExist() then return end
    local controller = unit:getController()
    controller:setCommand({
        id = "SetFrequency",
        params = { frequency = frequency, modulation = modulation, power = power },
    })
    controller:setCommand({
        id = "TransmitMessage",
        params = { file = audioFile, duration = 5, loop = true },
    })
end

local function stopUnitTransmission()
    local unit = Unit.getByName(unitName)
    if not unit or not unit:isExist() then return end
    unit:getController():setCommand({ id = "StopTransmission", params = {} })
end

missionCommands.addCommand("Start world radio transmission", nil, startWorldTransmission)
missionCommands.addCommand("Stop world radio transmission", nil, stopWorldTransmission)
missionCommands.addCommand("Start unit radio transmission", nil, startUnitTransmission)
missionCommands.addCommand("Stop unit radio transmission", nil, stopUnitTransmission)
