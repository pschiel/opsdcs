-- SP only: continuously display changing cockpit argument IDs.

local maxArgumentId = 1200
local minimumChange = 0.05
local pollInterval = 0.2
local excluded = {}

-- Fetch one semicolon-separated snapshot from Export and turn it back into an ID-indexed table.
local exportCode = "local d=GetDevice(0);if not d then return nil end;local r={};for i=0," .. maxArgumentId
    .. " do r[#r+1]=tostring(d:get_argument_value(i)) end;return table.concat(r,';')"
local function readArguments()
    local csv, success = net.dostring_in("export", exportCode)
    if not success or not csv then return nil end

    local values = {}
    local id = 0
    for value in (csv .. ";"):gmatch("(.-);") do
        values[id] = tonumber(value)
        id = id + 1
    end
    return values
end

-- Map argument IDs to clickable element names and cockpit hints once at startup.
local clickableCode = [[
local rows = {}
for element, data in pairs(GetClickableElements() or {}) do
    if type(data.arg) == "table" then
        for _, id in ipairs(data.arg) do
            rows[#rows + 1] = table.concat({ tostring(id), element, (data.hint or ""):gsub("%c", " ") }, "\t")
        end
    end
end
return table.concat(rows, "\n")
]]
local clickableById = {}
local clickableText = net.dostring_in("export", clickableCode) or ""
for line in clickableText:gmatch("[^\n]+") do
    local id, element, hint = line:match("^(%d+)\t([^\t]*)\t(.*)$")
    if id then clickableById[tonumber(id)] = { element = element, hint = hint } end
end

local running = false
local runId = 0
local previous = {}
local changes = {}

-- Compare each snapshot and display the changed IDs in numeric order.
local function update(thisRun, time)
    if not running or thisRun ~= runId then return end

    local current = readArguments()
    if not current then return time + pollInterval end -- Export unavailable this tick
    for id = 0, maxArgumentId do
        local old, new = previous[id], current[id]
        if old and new and not excluded[id] and math.abs(new - old) >= minimumChange then
            changes[id] = { old = old, new = new }
        end
    end
    previous = current

    local lines = { "Changed cockpit arguments" }
    for id = 0, maxArgumentId do
        local change = changes[id]
        if change then
            local clickable = clickableById[id]
            if clickable then
                local label = clickable.element .. " | " .. clickable.hint
                lines[#lines + 1] = string.format("%d %s: %.3f -> %.3f", id, label, change.old, change.new)
            else
                lines[#lines + 1] = string.format("%d: %.3f -> %.3f", id, change.old, change.new)
            end
        end
    end
    if #lines == 1 then lines[#lines + 1] = "None" end
    trigger.action.outText(table.concat(lines, "\n"), 2, true)
    return time + pollInterval
end

local function start()
    local snapshot = readArguments()
    if not snapshot then
        trigger.action.outText("Cockpit arguments are unavailable", 5)
        return
    end
    previous = snapshot
    changes = {}
    running = true
    runId = runId + 1
    timer.scheduleFunction(update, runId, timer.getTime() + pollInterval)
    trigger.action.outText("Cockpit argument detector started", 2)
end

local function stop()
    running = false
    runId = runId + 1
    trigger.action.outText("Cockpit argument detector stopped", 2, true)
end

local function excludeCurrent()
    local count = 0
    for id in pairs(changes) do
        excluded[id] = true
        count = count + 1
    end
    changes = {}
    trigger.action.outText(string.format("Excluded %d displayed arguments", count), 2, true)
end

missionCommands.addCommand("Start argument detector", nil, start)
missionCommands.addCommand("Stop argument detector", nil, stop)
missionCommands.addCommand("Exclude current changes", nil, excludeCurrent)
start()
