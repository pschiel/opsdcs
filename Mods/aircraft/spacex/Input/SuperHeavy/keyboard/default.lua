local cockpit = folder .. "../../../Cockpit/Scripts/"
dofile(cockpit .. "devices.lua")
dofile(cockpit .. "command_defs.lua")

local res = external_profile("Config/Input/Aircrafts/base_keyboard_binding.lua")

-- The EFM reads these engine-start commands as ring toggles; drop the base
-- entries so only the named toggles below remain, and free plain 1/2/3/J
-- from base bindings (e.g. "(1) Navigation Modes").
local ring_commands = { [iCommandEnginesStart] = true, [iCommandLeftEngineStart] = true, [iCommandRightEngineStart] = true }
local own_keys = { ["1"] = true, ["2"] = true, ["3"] = true, ["J"] = true }
local kept = {}
for _, entry in ipairs(res.keyCommands) do
    if not ring_commands[entry.down] then
        if entry.combos then
            local combos = {}
            for _, combo in ipairs(entry.combos) do
                if not (own_keys[combo.key] and not combo.reformers) then
                    combos[#combos + 1] = combo
                end
            end
            entry.combos = combos
        end
        kept[#kept + 1] = entry
    end
end
res.keyCommands = kept

join(res.keyCommands, {
    -- The EFM receives iCommandPlaneAutopilot (62): engage the automatic flight
    -- program on the pad, or abort it and return to manual control.
    { combos = { { key = "A" } }, down = iCommandPlaneAutopilot, name = _("Flight program - engage/abort"), category = _("Autopilot") },
    -- Engine ring toggles (manual mode).
    { combos = { { key = "1" } }, down = iCommandLeftEngineStart, name = _("Engines - centre 3 toggle"), category = _("Engines") },
    { combos = { { key = "2" } }, down = iCommandRightEngineStart, name = _("Engines - inner ring 10 toggle"), category = _("Engines") },
    { combos = { { key = "3" } }, down = iCommandEnginesStart, name = _("Engines - outer ring 20 toggle"), category = _("Engines") },
    -- Ship separation: Systems/Staging.lua calls emergency_jettison on Pylon1.
    { combos = { { key = "J" } }, down = device_commands.STAGING.SEPARATE, value_down = 1, cockpit_device_id = devices.STAGING, name = _("Ship separation"), category = _("Engines") },
})

return res
