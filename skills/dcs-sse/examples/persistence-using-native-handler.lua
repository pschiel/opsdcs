-- Native DCS mission-state persistence. DCS decides when persistence handlers
-- are collected and restored; this does not write an external file by itself.

local persistenceName = "example_counter"

MissionCounter = world.getPersistenceData(persistenceName) or { value = 0 }

world.setPersistenceHandler(persistenceName, function()
    return MissionCounter
end)

missionCommands.addCommand("Increment persistent counter", nil, function()
    MissionCounter.value = MissionCounter.value + 1
    trigger.action.outText("Persistent counter: " .. MissionCounter.value, 5)
end)
