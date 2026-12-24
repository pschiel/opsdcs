-- Class: avLuaDevice
-- Front panel device: commands of the front-panel clickables (clickabledata.lua) and their
-- key bindings. Synced controls arrive through Systems/Sync.lua on every crew seat;
-- gear, launch bar, hook and engine start/stop are clicked straight on this device, so only
-- the clicking seat sends them to the EFM. Also owns the RADIOS page and the Debug Mod
-- test fixtures (fake lights, refuelling probe, canopy test positions, piston readout).
local device = GetSelf()
local main_panel = GetDevice(0)
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local start = dofile(LockOn_Options.script_path .. "Common/start_state.lua")
local text = dofile(LockOn_Options.script_path .. "Common/text_lines.lua")
local cmd = device_commands.FRONT_PANEL
local exterior = arguments.EXTERIOR
local sensors = get_base_data()

local handlers = {} -- command -> function(value)
local pressed = function(value) return value > 0.5 end -- push buttons: 1 on press, 0 on release

-- dispatch_action(nil, command, value) sends an input command to the EFM, as the stock
-- autostart does; always pass a value.
local function send_to_efm(command)
    local ok, err = pcall(dispatch_action, nil, command, 1)
    if not ok then log.error("[debug-mod:front-panel] EFM command " .. command .. ": " .. tostring(err)) end
end

-- Moves a synced control (clickable on devices.SYNC) to a value. This also sends its command,
-- which the sync device runs on every seat: handlers ignore a value that is already set.
-- Writing the argument directly would leave the clickable's own position behind.
local function move_synced_control(command, value)
    local sync_device = GetDevice(devices.SYNC)
    if sync_device then sync_device:performClickableAction(command, value, true) end
end

---------------------------------------------------------------------------------------------
-- MFD pages: each 3-position spring switch steps its MFD's page once per nonzero edge.
-- Page numbers by name: the position in Displays/MFD/MFD_page_list.lua.
local MFD_PAGE_LIST = dofile(LockOn_Options.script_path .. "Displays/MFD/MFD_page_list.lua")
local MFD_PAGE_COUNT = #MFD_PAGE_LIST
local MFD_PAGE = {}
for number, name in ipairs(MFD_PAGE_LIST) do MFD_PAGE[name] = number end
local mfds = {
    [cmd.MFD_PAGE.LEFT] = { param = get_param_handle("DEBUG_MOD_MFD_L_PAGE"), initial = MFD_PAGE.radar },
    [cmd.MFD_PAGE.CENTER] = { param = get_param_handle("DEBUG_MOD_MFD_C_PAGE"), initial = MFD_PAGE.home },
    [cmd.MFD_PAGE.RIGHT] = { param = get_param_handle("DEBUG_MOD_MFD_R_PAGE"), initial = MFD_PAGE.weapons },
}
for command, mfd in pairs(mfds) do
    handlers[command] = function(value)
        local direction = value > 0.5 and 1 or (value < -0.5 and -1 or 0)
        if direction ~= 0 and direction ~= mfd.last_direction then
            mfd.page = (mfd.page - 1 + direction + MFD_PAGE_COUNT) % MFD_PAGE_COUNT + 1
            mfd.param:set(mfd.page)
        end
        mfd.last_direction = direction
    end
end

---------------------------------------------------------------------------------------------
-- Weapon station selector and mirror knobs: positions published as DEBUG_MOD_<name>
-- (selector read by Systems/Weapons.lua, mirror yaw knob by Sensors/Radar.lua as its
-- scan knob). Mirror knobs also drive the mirror arguments (centre tilt, lower yaw).
local positions = {
    [cmd.STATION_SELECT] = { param = get_param_handle("DEBUG_MOD_STATION_SELECT") },
    [cmd.MIRROR_TILT] = { param = get_param_handle("DEBUG_MOD_MIRROR_TILT"), arg = arguments.MIRRORS.TILT },
    [cmd.MIRROR_YAW] = { param = get_param_handle("DEBUG_MOD_MIRROR_YAW"), arg = arguments.MIRRORS.YAW },
}
for command, position in pairs(positions) do
    device:listen_command(command)
    handlers[command] = function(value)
        local state = math.max(-1, math.min(1, value))
        position.param:set(state)
        if position.arg then main_panel:set_argument_value(position.arg, state) end
    end
end
-- Key bindings step the mirror knobs by 0.1.
for command, step in pairs({
    [cmd.MIRROR_TILT_INCREASE] = { cmd.MIRROR_TILT, 0.1 },
    [cmd.MIRROR_TILT_DECREASE] = { cmd.MIRROR_TILT, -0.1 },
    [cmd.MIRROR_YAW_INCREASE] = { cmd.MIRROR_YAW, 0.1 },
    [cmd.MIRROR_YAW_DECREASE] = { cmd.MIRROR_YAW, -0.1 },
}) do
    handlers[command] = function(value)
        if not pressed(value) then return end
        local next_value = math.max(-1, math.min(1, positions[step[1]].param:get() + step[2]))
        local sync_device = GetDevice(devices.SYNC)
        if sync_device then sync_device:performClickableAction(step[1], next_value, false) end
    end
end

---------------------------------------------------------------------------------------------
-- Canopy (exterior CANOPY). Stock "Canopy Open/Close" (LCtrl+C) toggles 0/1; the canopy knob
-- R_Rotary_3 sets it continuously (knob -1..1 = canopy 0..1); CANOPY_SET (RCtrl+C) steps
-- through test positions, or sets a value >= 0 directly. A position above 0 is held every
-- update; 0 is written once so ejection can still jettison the canopy.
local iCommandPlaneFonar = 71
local canopy_positions = { 0, 0.3, 0.5, 0.7, 0.8, 0.85, 0.9, 1.0 }
local canopy_position_index = 1
local canopy_value = 0
device:listen_command(iCommandPlaneFonar)
device:listen_command(cmd.CANOPY_SET)

local function set_canopy(value, move_knob)
    canopy_value = math.max(0, math.min(1, value))
    set_aircraft_draw_argument_value(exterior.CANOPY, canopy_value)
    if move_knob then move_synced_control(cmd.CANOPY_KNOB, canopy_value * 2 - 1) end
end
handlers[iCommandPlaneFonar] = function() set_canopy(canopy_value > 0 and 0 or 1, true) end
handlers[cmd.CANOPY_KNOB] = function(value) set_canopy((value + 1) / 2, false) end
handlers[cmd.CANOPY_SET] = function(value)
    if value >= 0 then
        set_canopy(value, true)
    else
        canopy_position_index = canopy_position_index % #canopy_positions + 1
        set_canopy(canopy_positions[canopy_position_index], true)
        print_message_to_user(string.format("Canopy arg %d = %.2f", exterior.CANOPY, canopy_value))
    end
end

---------------------------------------------------------------------------------------------
-- Radios: UHF1, UHF2, UHF G (left block columns), VHF AM, VHF FM (centre block columns).
-- The EFM bridge (EFM/src/cockpit/radio.cpp) reads each radio's power parameter (0/1) and
-- DEBUG_MOD_RADIO_SELECT (device ID of the transmitting radio). Presets (Common/radio_presets.lua,
-- Mission Editor channels except UHF G): detent knobs (-1..1, one position per preset: 5 each;
-- clickabledata.lua) and the "preset next" commands; each radio script starts on preset 1.
-- UHF G is fixed on 243.000 (one preset, no knob).
local radio_page = text.page("DEBUG_MOD_RADIO") -- MFD page RADIOS
local radio_select = get_param_handle("DEBUG_MOD_RADIO_SELECT")
local presets = dofile(LockOn_Options.script_path .. "Common/radio_presets.lua")
local radio_commands = cmd.RADIO
local radios = {
    { name = "UHF1", id = devices.UHF1_RADIO, power_param = "DEBUG_MOD_UHF1_POWER", commands = radio_commands.UHF1 },
    { name = "UHF2", id = devices.UHF2_RADIO, power_param = "DEBUG_MOD_UHF2_POWER", commands = radio_commands.UHF2 },
    { name = "UHF G", id = devices.UHF_GUARD_RADIO, power_param = "DEBUG_MOD_UHF_GUARD_POWER", commands = radio_commands.UHF_GUARD },
    { name = "VHF AM", id = devices.VHF_AM_RADIO, power_param = "DEBUG_MOD_VHF_AM_POWER", commands = radio_commands.VHF_AM },
    { name = "VHF FM", id = devices.VHF_FM_RADIO, power_param = "DEBUG_MOD_VHF_FM_POWER", commands = radio_commands.VHF_FM },
}
local MODULATION = { [0] = "AM", [1] = "FM" }

local function select_transmitter(radio)
    radio_select:set(radio.id)
    print_message_to_user("Transmit: " .. radio.name)
end

for _, radio in ipairs(radios) do
    radio.power, radio.tx = radio.commands.POWER, radio.commands.TX
    radio.knob, radio.next = radio.commands.PRESET, radio.commands.PRESET_NEXT
    radio.presets = presets.get(radio.name)
    radio.preset = 1
    radio.power_handle = get_param_handle(radio.power_param)
    device:listen_command(radio.power)
    handlers[radio.power] = function(value)
        if not pressed(value) then return end
        radio.power_handle:set(radio.power_handle:get() > 0.5 and 0 or 1)
        print_message_to_user(radio.name .. " power " .. text.on_off(radio.power_handle:get() > 0.5))
    end
    handlers[radio.tx] = function(value)
        if pressed(value) then select_transmitter(radio) end
    end

    if radio.knob then
        local step = 2 / (#radio.presets - 1) -- knob value per position
        local function select_preset(index, move_knob)
            index = math.max(1, math.min(#radio.presets, index))
            if move_knob then move_synced_control(radio.knob, -1 + (index - 1) * step) end
            if index == radio.preset or not radio.dev then radio.preset = index return end
            radio.preset = index
            local preset = radio.presets[index]
            radio.dev:set_frequency(preset[1])
            radio.dev:set_modulation(preset[2])
            print_message_to_user(string.format("%s preset %d: %.3f %s (%s)", radio.name, index,
                preset[1] / 1e6, MODULATION[preset[2]], preset[3]))
        end
        device:listen_command(radio.next)
        handlers[radio.knob] = function(value) select_preset(math.floor((value + 1) / step + 0.5) + 1, false) end
        handlers[radio.next] = function(value)
            if pressed(value) then select_preset(radio.preset % #radio.presets + 1, true) end
        end
    end
end

handlers[cmd.RADIOS_ON] = function(value)
    if not pressed(value) then return end
    for _, radio in ipairs(radios) do radio.power_handle:set(1) end
end

device:listen_command(cmd.RADIO_SELECT_NEXT)
handlers[cmd.RADIO_SELECT_NEXT] = function(value)
    if not pressed(value) then return end
    local next_index = 1
    for i, radio in ipairs(radios) do
        if radio.id == radio_select:get() then next_index = i % #radios + 1 end
    end
    select_transmitter(radios[next_index])
end

-- Columns: radio, power switch, radio on (bus power and switch), frequency, modulation, transmit;
-- then the preset of each radio with a preset knob.
local function update_radio_page()
    local columns = "%-6s %-3s %-3s %-7s %-3s %s"
    local lines = { string.format(columns, "RADIO", "SW", "ON", "MHZ", "MOD", "TX") }
    for _, radio in ipairs(radios) do
        local dev = radio.dev
        lines[#lines + 1] = string.format(columns, radio.name,
            text.on_off(radio.power_handle:get() > 0.5),
            dev and text.on_off(dev:is_on()) or "--",
            dev and string.format("%.3f", dev:get_frequency() / 1e6) or "--",
            dev and (MODULATION[dev:get_modulation()] or tostring(dev:get_modulation())) or "--",
            radio_select:get() == radio.id and "<" or "")
    end
    lines[#lines + 1] = " "
    for _, radio in ipairs(radios) do
        if radio.knob then
            lines[#lines + 1] = string.format("%-6s %d %s", radio.name, radio.preset,
                radio.presets[radio.preset][3])
        end
    end
    radio_page.set(lines)
end
---------------------------------------------------------------------------------------------
-- Ground-crew intercom: the EFM bridge connects the intercom wire to the ground crew while
-- DEBUG_MOD_GROUND_INTERCOM is 1 and the DC bus is powered.
local ground_intercom = get_param_handle("DEBUG_MOD_GROUND_INTERCOM")
device:listen_command(cmd.GROUND_INTERCOM_TOGGLE)
handlers[cmd.GROUND_INTERCOM_TOGGLE] = function(value)
    if not pressed(value) then return end
    ground_intercom:set(ground_intercom:get() > 0.5 and 0 or 1)
    print_message_to_user("Ground intercom " .. text.on_off(ground_intercom:get() > 0.5))
end
handlers[cmd.GROUND_INTERCOM_ON] = function(value)
    if pressed(value) then ground_intercom:set(1) end
end

---------------------------------------------------------------------------------------------
-- Gear, launch bar and hook switches (-1 down, +1 up). The EFM owns the state, read from the
-- exterior arguments it writes (EFM/src/aircraft.cpp): nose gear extension, hook, launch bar.
-- A switch sends its command when the EFM state differs; otherwise the switch follows the
-- EFM state, so key bindings move it too.
local iCommandPlaneHook, iCommandPlaneGearUp, iCommandPlaneGearDown = 69, 430, 431
local mechanisms = {
    [cmd.GEAR_SWITCH] = {
        name = "Landing gear", exterior_arg = exterior.GEAR.NOSE.EXTENSION, timeout = 10,
        send = function(down) send_to_efm(down and iCommandPlaneGearDown or iCommandPlaneGearUp) end,
    },
    [cmd.LAUNCH_BAR_SWITCH] = {
        name = "Launch bar", exterior_arg = exterior.LAUNCH_BAR, timeout = 3,
        send = function() send_to_efm(device_commands.EFM.LAUNCH_BAR_TOGGLE) end, -- EFM has a toggle only
    },
    [cmd.HOOK_SWITCH] = {
        name = "Hook", exterior_arg = exterior.HOOK, timeout = 3,
        send = function() send_to_efm(iCommandPlaneHook) end, -- EFM has a toggle only
    },
}

local function is_down(mechanism)
    return get_aircraft_draw_argument_value(mechanism.exterior_arg) > 0.5
end

for command, mechanism in pairs(mechanisms) do
    handlers[command] = function(value)
        if math.abs(value) < 0.5 then return end
        local down = value < 0
        local now = get_model_time()
        local pending = mechanism.pending
        -- A repeated command while the EFM is still moving there would toggle it back.
        if pending and pending.down == down and now - pending.time < mechanism.timeout then return end
        mechanism.pending = { down = down, time = now }
        mechanism.shown = down and -1 or 1 -- the clicked switch is already there
        if is_down(mechanism) == down then return end -- also the command from update_mechanisms()
        mechanism.send(down)
        print_message_to_user(mechanism.name .. (down and " DOWN" or " UP"))
    end
end

-- Moves a switch to the EFM state through its clickable, so the clickable's own position
-- matches. This also runs its handler above, which returns because the state already matches.
local function update_mechanisms()
    for command, mechanism in pairs(mechanisms) do
        local down = is_down(mechanism)
        local pending = mechanism.pending
        if pending and (down == pending.down or get_model_time() - pending.time > mechanism.timeout) then
            mechanism.pending = nil
        end
        local position = down and -1 or 1
        if not mechanism.pending and mechanism.shown ~= position then
            mechanism.shown = position
            device:performClickableAction(command, position, true)
        end
    end
end

---------------------------------------------------------------------------------------------
-- Engines start/stop push button: start (EFM.ENGINES_START, as the autostart macro) while the
-- engines are stopped, otherwise stop (iCommandEnginesStop 310). The button remembers what it
-- sent last; engine RPM covers engines already running at spawn.
local iCommandEnginesStop = 310
local engines_on
handlers[cmd.ENGINE_START_STOP] = function(value)
    if not pressed(value) then return end
    if engines_on == nil then
        engines_on = sensors.getEngineLeftRPM() > 0.1 or sensors.getEngineRightRPM() > 0.1
    end
    engines_on = not engines_on
    send_to_efm(engines_on and device_commands.EFM.ENGINES_START or iCommandEnginesStop)
    print_message_to_user(engines_on and "Engines start" or "Engines stop")
end

---------------------------------------------------------------------------------------------
-- Test fixtures.
-- Fake-light arguments of the exterior EDM held at 1. The refuelling probe (REFUEL_PROBE) is not held:
-- iCommandPlaneAirRefuel (155, "Refueling Probe") toggles it, in the EFM (EFM/src/aircraft.cpp)
-- and natively in DebugMod-SFM, which writes it every frame.
-- CANOPY_2_SET: second test canopy (exterior CANOPY_2, no model geometry) for canopy_args tests; held.
local canopy2_value = 0
device:listen_command(cmd.CANOPY_2_SET)
handlers[cmd.CANOPY_2_SET] = function(value)
    canopy2_value = math.max(0, math.min(1, value))
end
-- Piston exhaust test values (RCtrl+RShift+0..8 go to the EFM only): the EFM writes them to the
-- exterior PISTON arguments (-1 = throttle); shown on change,
-- in DebugMod-Piston only.
local is_piston = get_aircraft_type() == "DebugMod-Piston"
local piston_shown = ""
local function show_piston_values()
    local rpm = get_aircraft_draw_argument_value(exterior.PISTON.RPM)
    local related = get_aircraft_draw_argument_value(exterior.PISTON.RELATED_RPM)
    local message = string.format("Piston exhaust: gain %.1f  rpm %s  mixture %.2f  related rpm %s",
        get_aircraft_draw_argument_value(exterior.PISTON.GAIN), rpm < 0 and "throttle" or string.format("%.0f", rpm),
        get_aircraft_draw_argument_value(exterior.PISTON.MIXTURE), related < 0 and "throttle" or string.format("%.2f", related))
    if message ~= piston_shown then
        piston_shown = message
        print_message_to_user(message)
    end
end

---------------------------------------------------------------------------------------------
-- Cold start: radios and ground intercom off. Hot start: all on; air start: intercom off.
-- UHF1 transmits.
function post_initialize()
    for _, radio in ipairs(radios) do
        radio.dev = GetDevice(radio.id)
        radio.power_handle:set(start.hot and 1 or 0)
        if radio.knob then move_synced_control(radio.knob, -1) end -- preset 1
    end
    radio_select:set(devices.UHF1_RADIO)
    ground_intercom:set((start.hot and not start.in_air) and 1 or 0)
    for _, position in pairs(positions) do position.param:set(0) end
    for _, mfd in pairs(mfds) do
        mfd.page = mfd.initial
        mfd.last_direction = 0
        mfd.param:set(mfd.page)
    end
    main_panel:set_argument_value(arguments.MIRRORS.TILT, 0) -- centre mirror reflection on; silver fallback only at -1
    main_panel:set_argument_value(arguments.MIRRORS.YAW, 0) -- side mirrors at neutral yaw
    move_synced_control(cmd.CANOPY_KNOB, -1)       -- canopy closed
    update_mechanisms()
end

make_default_activity(0.2)
function update()
    for _, argument in ipairs(exterior.FAKE_LIGHTS) do set_aircraft_draw_argument_value(argument, 1) end
    if canopy_value > 0 then set_aircraft_draw_argument_value(exterior.CANOPY, canopy_value) end
    set_aircraft_draw_argument_value(exterior.CANOPY_2, canopy2_value)
    update_mechanisms()
    update_radio_page()
    if is_piston then show_piston_values() end
end

function SetCommand(command, value)
    local handler = handlers[command]
    if handler then handler(value) end
end

need_to_be_closed = false
