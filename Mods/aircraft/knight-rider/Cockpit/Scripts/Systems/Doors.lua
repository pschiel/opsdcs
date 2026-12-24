-- Class: avLuaDevice
-- Doors and windows: moves their exterior arguments. Gauges in mainpanel_init.lua copy them to the cockpit, as the
-- F-16 does with its canopy. Their sounds play in the sounder (Sounds/Sounders/Aircraft/Planes/KITT.lua), which gets
-- the door and motor parameters through the EFM. AUTO ROOF L/R on the steering wheel toggle the doors; their lamps
-- show the door: red closed, yellow moving, green open (with power).
-- KITT_DOOR_LEFT, KITT_DOOR_RIGHT: 0 = close, 1 = open.
-- KITT_WINDOW_LEFT, KITT_WINDOW_RIGHT: position, 0 = closed, 1 = lowered. The keys move it while they are held.
-- KITT_WINDOW_LEFT_MOTOR, KITT_WINDOW_RIGHT_MOTOR: 1 while the window motor runs.
-- Set them from the Export environment: get_param_handle("KITT_DOOR_LEFT"):set(1)
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local OPEN_TIME = 1.27  -- seconds: the length of door-open.ogg
local CLOSE_TIME = 1.02 -- seconds: the length of door-close.ogg
local WINDOW_TIME = 2   -- seconds

local commands = device_commands.DOORS
local args = arguments.DOORS

-- Each door and window: its argument, its parameters and how it moves
-- lamps: the lamps above its button on the steering wheel (AUTO ROOF L/R, which toggle the doors through Wheel.lua),
-- with power one at a time: red = closed, yellow = moving, green = open
local doors = {
    [commands.DOOR_LEFT_TOGGLE] = { argument = args.DOOR_L, parameter = get_param_handle("KITT_DOOR_LEFT"), position = 0,
        lamps = arguments.WHEEL.LAMPS.AUTO_ROOF_L },
    [commands.DOOR_RIGHT_TOGGLE] = { argument = args.DOOR_R, parameter = get_param_handle("KITT_DOOR_RIGHT"), position = 0,
        lamps = arguments.WHEEL.LAMPS.AUTO_ROOF_R },
}
local power = get_param_handle("KITT_POWER") -- Electrics.lua
local windows = {
    [commands.WINDOW_LEFT_MOVE] = { argument = args.WINDOW_L, parameter = get_param_handle("KITT_WINDOW_LEFT"),
        motor = get_param_handle("KITT_WINDOW_LEFT_MOTOR"), direction = 0, moving = false },
    [commands.WINDOW_RIGHT_MOVE] = { argument = args.WINDOW_R, parameter = get_param_handle("KITT_WINDOW_RIGHT"),
        motor = get_param_handle("KITT_WINDOW_RIGHT_MOTOR"), direction = 0, moving = false },
}
for _, door in pairs(doors) do door.parameter:set(0) end
for _, window in pairs(windows) do
    window.parameter:set(0)
    window.motor:set(0)
end

local last_time = get_model_time()

function SetCommand(command, value)
    if doors[command] then
        if value > 0 then tools.toggle(doors[command].parameter) end -- handles and keys also send 0 on release
    elseif windows[command] then
        windows[command].direction = value
    end
end

-- Doors and windows move: every frame
make_default_activity(0.02)

function update()
    local now = get_model_time()
    local dt = now - last_time
    last_time = now

    for _, door in pairs(doors) do
        local target = tools.is_on(door.parameter) and 1 or 0
        door.position = tools.approach(door.position, target, dt / (target == 1 and OPEN_TIME or CLOSE_TIME))
        set_aircraft_draw_argument_value(door.argument, tools.smooth(door.position))

        -- Lamps, written only when they change (the light test of Electrics.lua sets them too)
        local state = not tools.is_on(power) and "off" or door.position == 0 and "closed"
            or door.position == 1 and "open" or "moving"
        if state ~= door.state then
            door.state = state
            tools.set_lamps(door.lamps, { state == "open", state == "moving", state == "closed" }) -- green, yellow, red
        end
    end

    for _, window in pairs(windows) do
        local position = tools.read(window.parameter, 0, 1)
        local moving = (window.direction > 0 and position < 1) or (window.direction < 0 and position > 0)
        if moving then
            position = tools.clamp(position + window.direction * dt / WINDOW_TIME, 0, 1)
            window.parameter:set(position)
        end
        if moving ~= window.moving then
            window.moving = moving
            window.motor:set(moving and 1 or 0)
        end
        set_aircraft_draw_argument_value(window.argument, position)
    end
end
