dofile(folder .. "../../../Cockpit/Scripts/devices.lua")
dofile(folder .. "../../../Cockpit/Scripts/command_defs.lua")

local res = external_profile("Config/Input/Aircrafts/common_keyboard_binding.lua")

local kitt = dofile(folder .. "../commands.lua")

-- The inherited commands (views, general, kneeboard, ...) lose the key combos that KITT uses. They stay in
-- the controls list.
local function combo_id(combo)
    local reformers = {}
    for _, reformer in ipairs(combo.reformers or {}) do reformers[#reformers + 1] = reformer end
    table.sort(reformers)
    return tostring(combo.key) .. "|" .. table.concat(reformers, "+")
end

local used = {}
for _, command in ipairs(kitt) do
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

join(res.keyCommands, kitt)

return res