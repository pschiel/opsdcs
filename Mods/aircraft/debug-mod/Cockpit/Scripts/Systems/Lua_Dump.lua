-- Class: avLuaDevice
-- Debug Mod cockpit device: dumps its Lua environment and logs CockpitEvents; with the
-- Special Option "debugParams" on (get_plugin_option_value) it opens the param-handle list widget.
log.info("[debug-mod] Systems/Lua_Dump.lua")
local dev = GetSelf()
local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
dump("Lua_Dump/_G", _G)
dump("Lua_Dump/GetSelf", dev, 3)

-- avLuaDevice scripts have separate _G tables from the cockpit init scripts.
local device = dev

-- Sent once from comm.lua when the radio root menu is first built.
dofile(LockOn_Options.script_path .. "command_defs.lua")
local coalition_command = device_commands.LUA_DUMP.COALITION
function SetCommand(command, value)
    if command == coalition_command then
        get_param_handle("DEBUG_MOD_COALITION_ID"):set(value)
        log.info("[debug-mod:device] received coalition command=" .. tostring(command)
            .. " value=" .. tostring(value))
    end
end

-- CockpitEvent requires explicit subscriptions; no wildcard listener is known.
-- Names come from working A-4E-C cockpit devices and may be module-dependent.
local events = {
    "GroundPowerOn", "GroundPowerOff", "GroundPowerStop", "GroundCrewStop",
    "WheelChocksOn", "WheelChocksOff", "Stop", "RefuelDone",
    "WeaponRearmFirstStep", "WeaponRearmSingleStepComplete", "WeaponRearmComplete",
    "Repair", "repair", "Failure", "failure",
}
for _, event in ipairs(events) do
    device:listen_event(event)
end

function CockpitEvent(event, value)
    local text = tostring(value)
    if type(value) == "table" then
        local fields = {}
        for key, item in pairs(value) do
            fields[#fields + 1] = tostring(key) .. "=" .. tostring(item)
        end
        table.sort(fields)
        text = "{" .. table.concat(fields, ", ") .. "}"
    end
    log.info("[debug-mod:event] " .. tostring(event) .. " " .. text)
end

function post_initialize()
    -- Special Options -> Debug Mod checkbox (Options/optionsDb.lua). Off by
    -- default; the dump device remains useful without the on-screen widget.
    if get_plugin_option_value("DebugMod", "debugParams", "local") == true then
        show_param_handles_list(true)
    end
end

need_to_be_closed = false -- Keep CockpitEvent subscribed after initialization.
