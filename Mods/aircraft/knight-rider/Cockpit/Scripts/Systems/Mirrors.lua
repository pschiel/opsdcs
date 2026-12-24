-- Class: avLuaDevice
-- Side mirror adjustment: writes four parameters (-1..1) to the arguments (cockpit and exterior) that turn the glass and the
-- connector (Shapes/Sources/build_kitt_mirrors.py). Up/down: 1 = up. Left/right: 1 = right. 0 = adjusted for the
-- driver's eyes. A parameter gauge does not work here: after a single change, it goes on past the new value.
-- The clickable on the glass (clickable.lever_2): left-button drag and the mouse wheel change left/right, right-button
-- drag up/down. The keys move a mirror at KEY_RATE while held. Every direction has its own command, so a track replays
-- the mirrors exactly.
-- Set them from the Export environment: get_param_handle("KITT_MIRROR_LEFT_UP_DOWN"):set(0.5)
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local UPDATE_TIME = 0.012 -- s
local KEY_RATE = 0.5      -- per second while a key is held: the whole way (-1..1) in 4 s

-- One direction of one mirror: its parameter, argument and key rate (-1, 0, 1)
local function axis(parameter, argument)
    local handle = get_param_handle(parameter)
    handle:set(0)
    return { parameter = handle, argument = argument, moving = 0 }
end

local AXES = {
    axis("KITT_MIRROR_LEFT_UP_DOWN", arguments.MIRRORS.LEFT_UP_DOWN),
    axis("KITT_MIRROR_LEFT_LEFT_RIGHT", arguments.MIRRORS.LEFT_LEFT_RIGHT),
    axis("KITT_MIRROR_RIGHT_UP_DOWN", arguments.MIRRORS.RIGHT_UP_DOWN),
    axis("KITT_MIRROR_RIGHT_LEFT_RIGHT", arguments.MIRRORS.RIGHT_LEFT_RIGHT),
}
local LEFT_UP_DOWN, LEFT_LEFT_RIGHT, RIGHT_UP_DOWN, RIGHT_LEFT_RIGHT = AXES[1], AXES[2], AXES[3], AXES[4]
local commands = device_commands.MIRRORS
-- Clickables: a change of the axis
local CHANGE = {
    [commands.LEFT_ADJUST] = LEFT_LEFT_RIGHT,
    [commands.LEFT_UP_DOWN] = LEFT_UP_DOWN,
    [commands.RIGHT_ADJUST] = RIGHT_LEFT_RIGHT,
    [commands.RIGHT_UP_DOWN] = RIGHT_UP_DOWN,
}
-- Keys: the direction while held
local MOVE = {
    [commands.LEFT_MOVE_UP_DOWN] = LEFT_UP_DOWN,
    [commands.LEFT_MOVE_LEFT_RIGHT] = LEFT_LEFT_RIGHT,
    [commands.RIGHT_MOVE_UP_DOWN] = RIGHT_UP_DOWN,
    [commands.RIGHT_MOVE_LEFT_RIGHT] = RIGHT_LEFT_RIGHT,
}

local function change(direction, delta)
    direction.parameter:set(tools.clamp(tools.read(direction.parameter, -1, 1) + delta, -1, 1))
end

function SetCommand(command, value)
    if CHANGE[command] then
        change(CHANGE[command], value)
    elseif MOVE[command] then
        MOVE[command].moving = tools.clamp(value, -1, 1)
    end
end

-- Follows the parameters: the clickables and keys above, or Export
make_default_activity(UPDATE_TIME)

function update()
    for _, direction in ipairs(AXES) do
        if direction.moving ~= 0 then change(direction, direction.moving * KEY_RATE * UPDATE_TIME) end
        tools.set(direction.argument, tools.read(direction.parameter, -1, 1))
    end
end
