-- Class: avLuaDevice
-- Gear selector on the center tunnel. The lever is a clickable: DCS moves it in the cockpit by itself. This device adds
-- the keys that move it one step, KITT_GEAR, and the same position in the exterior model. A gear change without a drive
-- mode selects NORM.
--   KITT_GEAR: -1 = R, 0 = N, 1 = D, 2 = 2, 3 = 1 (the selector from the front: R N D 2 1). Later the EFM reads it.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local START = -0.5 -- argument of the lever at the start: N
local LEVER_AT = { 0.3, -0.5, 0.385 } -- metres from the driver's eyes (forward, up, right): the center tunnel

local device = GetSelf()
local gear = get_param_handle("KITT_GEAR")
gear:set(0)
local drive_mode = get_param_handle("KITT_DRIVE_MODE") -- Drive.lua
local target = 0 -- gear that the lever moves to; the lever reports it only when the movement ends
local click -- sound of the lever moving one step; the clickable itself is animated, so it plays none

-- Gear (-1..3) from the argument of the lever, and back
local function gear_of(argument) return tools.clamp(math.floor(argument * 2 + 0.5) + 1, -1, 3) end
local function argument_of(gear_number) return (gear_number - 1) / 2 end

function SetCommand(command, value)
    if command == device_commands.GEAR_SELECTOR.GEAR then
        -- The lever moved (click, key or start): exterior model the same (the lit gear letter outside)
        local moved_to = gear_of(value)
        if moved_to ~= tools.read(gear, -1, 3) then
            if click then click:play_once() end
            -- No drive mode: NORM, as its button would (Drive.lua: only with power and the engine running)
            local drive = GetDevice(devices.DRIVE)
            if drive and tools.read(drive_mode, 0, 3) < 0.5 then
                drive:SetCommand(device_commands.DRIVE.BUTTONS.NORM, 1)
            end
        end
        target = moved_to
        gear:set(target)
        set_aircraft_draw_argument_value(arguments.GEAR_SELECTOR.LEVER, value)
    elseif command == device_commands.GEAR_SELECTOR.STEP then
        -- A key: move the lever one step further, as a click would
        local next_gear = tools.clamp(target - value, -1, 3)
        if next_gear ~= target then
            target = next_gear
            device:performClickableAction(device_commands.GEAR_SELECTOR.GEAR, argument_of(next_gear), true)
        end
    end
end

function post_initialize()
    local host = create_sound_host("KITT_GEAR_LEVER", "3D", LEVER_AT[1], LEVER_AT[2], LEVER_AT[3])
    click = host:create_sound("KITT/gear-lever")
    set_aircraft_draw_argument_value(arguments.GEAR_SELECTOR.LEVER, START)
    device:performClickableAction(device_commands.GEAR_SELECTOR.GEAR, START, false) -- the lever starts in N
end
