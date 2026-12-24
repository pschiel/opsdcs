-- SP only: read selected cockpit arguments, parameters, and one indication from the same process's Export state.
-- On a server this bridge reaches the server's Export state, never the Export states of remote clients.
-- The selections below are F-16C_50-specific; other aircraft use different argument and indication IDs.

local argumentsToRead = {
    { id = 510, name = "MAIN PWR" }, -- -1 off, 0 battery, 1 main power
    { id = 105, name = "MASTER ARM" },
    { id = 755, name = "Throttle" }, -- -1 cutoff, about -0.8 idle, 1 full AB
}
local parameterNames = {
    "BASE_SENSOR_CANOPY_POS",
    "BASE_SENSOR_LEFT_ENGINE_RPM",
}
local indicationId = 6 -- F-16 DED
local indicationFields = {
    "Selected UHF Frequency",
    "Selected Steerpoint",
}

local lines = { "Cockpit state (local SP cockpit)" }

-- Read the configured argument values directly from the main cockpit device.
for _, argument in ipairs(argumentsToRead) do
    local code = string.format("local d=GetDevice(0);return d and tostring(d:get_argument_value(%d))", argument.id)
    local value = net.dostring_in("export", code)
    lines[#lines + 1] = string.format("%s (%d): %s", argument.name, argument.id, value or "unavailable")
end

-- Parameter names are positive-matched in the complete cockpit parameter dump.
local parameters = net.dostring_in("export", "return list_cockpit_params()") or ""
for _, name in ipairs(parameterNames) do
    local value = parameters:match(name .. ":([^\r\n]+)")
    lines[#lines + 1] = name .. ": " .. (value and value:match("^%s*(.-)%s*$") or "not found")
end

-- Indication output is also positive-matched; no generic structure parsing is needed.
local indication = net.dostring_in("export", "return list_indication(" .. indicationId .. ")") or ""
for _, name in ipairs(indicationFields) do
    local value = indication:match(name .. "\n[ \t]*([^\r\n]+)")
    lines[#lines + 1] = name .. ": " .. (value and value:match("^%s*(.-)%s*$") or "not found")
end
trigger.action.outText(table.concat(lines, "\n"), 20)
