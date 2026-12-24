-- Load in SSE to add an F10 menu that toggles a live display of every user flag the Mission Editor triggers use; reload-safe.
local updateInterval = 1
local messageDuration = 2
local initialDelay = 0.1

-- Remove the previous menu entry when this script is reloaded during development.
if FlagDebugMenuPath then
    pcall(missionCommands.removeItem, FlagDebugMenuPath)
end

-- Scheduled callbacks from an older script copy stop when this token changes.
FlagDebugGeneration = (FlagDebugGeneration or 0) + 1
local generation = FlagDebugGeneration
local running = false
local runId = 0
local flagNames = {}

-- Collect every flag referenced by Mission Editor trigger actions and conditions.
for _, triggerRule in ipairs(env.mission.trigrules or {}) do
    for _, action in pairs(triggerRule.actions or {}) do
        if action.flag then flagNames[action.flag] = true end
    end
    for _, rule in ipairs(triggerRule.rules or {}) do
        if rule.flag then flagNames[rule.flag] = true end
    end
end

local sortedFlagNames = {}
for flagName in pairs(flagNames) do sortedFlagNames[#sortedFlagNames + 1] = flagName end
table.sort(sortedFlagNames, function(a, b) return tostring(a) < tostring(b) end)

local function output()
    local lines = { "Flags:" }
    for _, flagName in ipairs(sortedFlagNames) do
        lines[#lines + 1] = tostring(flagName) .. " = " .. trigger.misc.getUserFlag(flagName)
    end
    return table.concat(lines, "\n")
end

local function update(args, time)
    if generation ~= FlagDebugGeneration or args.runId ~= runId or not running then return end
    trigger.action.outText(output(), messageDuration, true)
    return time + updateInterval
end

local function toggle()
    running = not running
    runId = runId + 1
    if running then
        timer.scheduleFunction(update, { runId = runId }, timer.getTime() + initialDelay)
    end
end

FlagDebugMenuPath = missionCommands.addCommand("Toggle Flag Debugger", nil, toggle)
