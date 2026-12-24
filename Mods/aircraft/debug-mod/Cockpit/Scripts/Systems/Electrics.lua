-- Class: avSimpleElectricSystem
-- Battery and AC generator 1; publishes DC bus 1 voltage as the power bus of the RWR and radar.
log.info("[debug-mod] Systems/Electrics.lua")
local dev = GetSelf() --[[@as avSimpleElectricSystem]]
dofile(LockOn_Options.script_path .. "command_defs.lua")
local cmd = device_commands.ELECTRICS
local text = dofile(LockOn_Options.script_path .. "Common/text_lines.lua")
-- The RWR and radar use this named cockpit parameter as their power bus.
local power_bus = get_param_handle("DEBUG_MOD_POWER_BUS")
-- Switch states for the home page (Systems/Status_Pages.lua), 0/1.
local battery_param = get_param_handle("DEBUG_MOD_BATTERY")
local generator_param = get_param_handle("DEBUG_MOD_GENERATOR")
local page = text.page("DEBUG_MOD_ELECTRIC") -- MFD page ELECTRIC

-- Debug Mod fixture diagnostics; not required to operate the electrical bus.
local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
dump("Electrics/_G", _G)
dump("Electrics/GetSelf", dev, 3)

-- Stock "Electric Power Switch" (RShift+L, base_keyboard_binding.lua) switches battery and
-- generator together: both off if either is on, else both on. Front-panel push buttons
-- Batt / Gen (BATTERY_TOGGLE, GENERATOR_TOGGLE, synced by Systems/Sync.lua) toggle one each.
local iCommandPowerOnOff = 315
local battery_on, generator_on = false, false
dev:listen_command(iCommandPowerOnOff)

local function set_power(battery, generator, announce)
    battery_on, generator_on = battery, generator
    dev:DC_Battery_on(battery)
    dev:AC_Generator_1_on(generator)
    battery_param:set(battery and 1 or 0)
    generator_param:set(generator and 1 or 0)
    log.info("[debug-mod:electric] battery=" .. tostring(battery) .. " generator=" .. tostring(generator))
    if announce then
        print_message_to_user(string.format("Battery %s, generator %s", text.on_off(battery), text.on_off(generator)))
    end
end

-- AC generator 1/2 supply AC bus 1/2 only while engine 1/2 RELATED_RPM is above 0.5;
-- the EFM idles at 0.6 (EFM/src/aircraft.cpp), so AC is available whenever the engines run.
-- Hot/air start: battery and generator on; cold start: both off.
local start = dofile(LockOn_Options.script_path .. "Common/start_state.lua")
function post_initialize()
    set_power(start.hot, start.hot)
    log.info("[debug-mod:electric] birth_place=" .. tostring(start.birth_place))
end

function SetCommand(command, value)
    if command == iCommandPowerOnOff then
        local on = not (battery_on or generator_on)
        set_power(on, on, true)
    elseif command == cmd.BATTERY_TOGGLE and value > 0.5 then
        set_power(not battery_on, generator_on, true)
    elseif command == cmd.GENERATOR_TOGGLE and value > 0.5 then
        set_power(battery_on, not generator_on, true)
    elseif command == cmd.BATTERY_ON and value > 0.5 then
        set_power(true, generator_on)
    elseif command == cmd.GENERATOR_ON and value > 0.5 then
        set_power(battery_on, true)
    end
end

-- Publish DC Bus 1 voltage to both receivers every 0.2 model seconds.
make_default_activity(0.2)

local function volts(value)
    return string.format("%.1f V", value)
end

function update()
    local dc1 = dev:get_DC_Bus_1_voltage()
    power_bus:set(dc1)
    page.set({
        text.row("BATTERY", text.on_off(battery_on)),
        text.row("GENERATOR", text.on_off(generator_on)),
        " ",
        text.row("DC BUS 1", volts(dc1)),
        text.row("DC BUS 2", volts(dev:get_DC_Bus_2_voltage())),
        text.row("AC BUS 1", volts(dev:get_AC_Bus_1_voltage())),
        text.row("AC BUS 2", volts(dev:get_AC_Bus_2_voltage())),
    })
end

-- Retain this Lua state for periodic update() calls.
need_to_be_closed = false
