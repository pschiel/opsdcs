-- Class: avLuaDevice
-- Optional experiment, not in device_init.lua: read the current aircraft's saved logbook kill counts.
function post_initialize()
    local aircraft_type = get_aircraft_type()
    logbook = nil -- set by MissionEditor/logbook.lua
    pcall(dofile, lfs.writedir() .. "MissionEditor/logbook.lua")
    if not logbook then return end
    local stats = logbook.players[1].statistics[aircraft_type]
    local message = string.format(
        "%d aa kills, %d ag kills",
        stats.aaKills or 0,
        stats.agKills or 0
    )
    print_message_to_user(message)
end

need_to_be_closed = true
