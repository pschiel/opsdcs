-- Class: avLuaDevice
-- Drive modes: AUTO, NORM and PURSUIT select one mode (the active button again: nothing), only while the engine runs
-- (KITT_ENGINE_RPM above 0, or jet only in the air: KITT_JET_ONLY). None at the start, without power and with the engine off. With power, the buttons glow dim; the selected one and its cruise lamp beside the
-- voice box are lit. A button that selects its mode plays its tone (TONES).
--   KITT_DRIVE_MODE: 0 = none, 1 = AUTO, 2 = NORM, 3 = PURSUIT. Export can write it too (with power and the engine running).
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local MODES = { "AUTO", "NORM", "PURSUIT" } -- KITT_DRIVE_MODE 1 to 3
-- Tone of each button when it selects its mode: .sdef key (Sounds/sdef/KITT/DTMF, Sounds/Sources/make_dtmf.py)
local TONES = {
    AUTO = "KITT/DTMF/dtmf_5_long",
    NORM = "KITT/DTMF/dtmf_5_norm",
    PURSUIT = "KITT/DTMF/dtmf_5_long",
}
local TONE_AT = { 0.6, -0.3, 0.385 } -- metres from the driver's eyes (forward, up, right): the middle of the dashboard

local drive_mode = get_param_handle("KITT_DRIVE_MODE")
drive_mode:set(0)
local engine_rpm = get_param_handle("KITT_ENGINE_RPM") -- EFM
local jet_only = get_param_handle("KITT_JET_ONLY")     -- EFM: in the air only the jet runs
local function engine_running() return tools.read(engine_rpm, 0, math.huge) > 0 or tools.is_on(jet_only) end

local power = false
local mode = 0 -- the mode that the lights show
local tones = {} -- [mode name] = sound

function post_initialize()
    local host = create_sound_host("KITT_DRIVE_TONES", "3D", TONE_AT[1], TONE_AT[2], TONE_AT[3])
    for name, key in pairs(TONES) do tones[name] = host:create_sound(key) end
end

-- Lights of the buttons and the cruise lamps
local function show()
    for index, name in ipairs(MODES) do
        local lit = index == mode
        tools.set(arguments.DRIVE.BUTTON_LIGHTS[name], power and (lit and lights.BUTTON or lights.BUTTON_DIM) or 0)
        tools.set(arguments.DRIVE.CRUISE_LIGHTS[name], power and lit and lights.DRIVE.CRUISE or 0)
    end
end

function SetCommand(command, value)
    if command == device_commands.POWER then
        power = value > 0
        drive_mode:set(0)
        mode = 0
        show()
    elseif power and value > 0 and engine_running() then
        for index, name in ipairs(MODES) do
            if command == device_commands.DRIVE.BUTTONS[name] then
                -- The active mode stays: only another one switches (none again only when the engine stops)
                if math.floor(tools.read(drive_mode, 0, 3) + 0.5) ~= index then
                    drive_mode:set(index)
                    if tones[name] then tones[name]:play_once() end
                end
            end
        end
    end
end

-- Follows KITT_DRIVE_MODE: the buttons above, or Export
make_default_activity(0.05)

function update()
    -- Engine off (its RPM is 0): no mode
    if not engine_running() and tools.read(drive_mode, 0, 3) > 0 then drive_mode:set(0) end

    local selected = power and math.floor(tools.read(drive_mode, 0, 3) + 0.5) or 0
    if selected ~= mode then
        mode = selected
        show()
    end
end
