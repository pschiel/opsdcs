-- Class: avLuaDevice
-- Cab doors: left arg 38 (DCS's canopy argument), right arg 600, on the exterior and in the cockpit model (same
-- argument numbers there). A toggle command opens or closes a door over open_time. DCS writes the canopy argument
-- itself, so an open door is written again every update; a closed door is written only once, which leaves the
-- argument to DCS (bail-out). The other players see seat 1's doors through net_animation.
dofile(LockOn_Options.script_path .. "command_defs.lua")

local dev = GetSelf()
local update_time_step = 0.02
make_default_activity(update_time_step)

local open_time = 2.0 -- s, closed to open
local doors = {
    [device_commands.DOORS.LEFT_TOGGLE] = { arg = 38, value = 0, target = 0 },
    [device_commands.DOORS.RIGHT_TOGGLE] = { arg = 600, value = 0, target = 0 },
}
local cockpit = GetDevice(0)

for command in pairs(doors) do
    dev:listen_command(command)
end

function SetCommand(command, value)
    local door = doors[command]
    if door then
        door.target = door.target > 0 and 0 or 1
    end
end

function update()
    local step = update_time_step / open_time
    for _, door in pairs(doors) do
        if door.value ~= door.target or door.value > 0 then
            if door.value < door.target then
                door.value = math.min(door.target, door.value + step)
            elseif door.value > door.target then
                door.value = math.max(door.target, door.value - step)
            end
            set_aircraft_draw_argument_value(door.arg, door.value)
            cockpit:set_argument_value(door.arg, door.value)
        end
    end
end

need_to_be_closed = false
