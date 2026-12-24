-- Class: avSimpleWeaponSystem
-- Ship separation: emergency_jettison(0) releases the Ship 25 store on Pylon1 (zero-based station 0). Hot staging:
-- once per request of the flight program (SH_STAGE_REQ, Systems/FlightPrograms/); manual: key J
-- (device_commands.STAGING.SEPARATE).
local device = GetSelf() --[[@as avSimpleWeaponSystem]]
dofile(LockOn_Options.script_path .. "command_defs.lua")
local cmd = device_commands.STAGING

local SHIP_STATION = 0
local stage_req = get_param_handle("SH_STAGE_REQ") -- 1 while separation is requested
local staged = false

local function separate(reason)
    local station = device:get_station_info(SHIP_STATION)
    log.info("[super-heavy] " .. reason .. ": jettison station " .. SHIP_STATION
        .. " CLSID=" .. tostring(station and station.CLSID) .. " count=" .. tostring(station and station.count))
    device:emergency_jettison(SHIP_STATION)
end

device:listen_command(cmd.SEPARATE)

function SetCommand(command, value)
    if command == cmd.SEPARATE and value > 0.5 then
        separate("manual separation")
    end
end

make_default_activity(0.05)

function post_initialize()
    staged = false
end

function update()
    if (tonumber(stage_req:get()) or 0) > 0.5 then
        if not staged then
            staged = true
            separate("hot staging")
        end
    else
        staged = false
    end
end

need_to_be_closed = false
