-- Only the shared DCS commands (views, general, communications, kneeboard, ...) plus the S-64 commands; no FC3
-- aircraft commands.
dofile(folder .. "../../../Cockpit/Scripts/devices.lua")
dofile(folder .. "../../../Cockpit/Scripts/command_defs.lua")

local res = external_profile("Config/Input/Aircrafts/common_keyboard_binding.lua")

-- commands.lua runs in this profile's environment: the iCommand constants exist only here, a plain dofile
-- would see them as nil.
local load_commands = assert(loadfile(folder .. "../commands.lua"))
setfenv(load_commands, getfenv(1))
local skycrane = load_commands()

-- The inherited commands lose the key combos that the S-64 uses. They stay in the controls list.
local function combo_id(combo)
    local reformers = {}
    for _, reformer in ipairs(combo.reformers or {}) do reformers[#reformers + 1] = reformer end
    table.sort(reformers)
    return tostring(combo.key) .. "|" .. table.concat(reformers, "+")
end

local used = {}
for _, command in ipairs(skycrane) do
    for _, combo in ipairs(command.combos or {}) do used[combo_id(combo)] = true end
end
for _, command in ipairs(res.keyCommands) do
    if command.combos then
        local free = {}
        for _, combo in ipairs(command.combos) do
            if not used[combo_id(combo)] then free[#free + 1] = combo end
        end
        command.combos = #free > 0 and free or nil
    end
end

join(res.keyCommands, skycrane)

return res
