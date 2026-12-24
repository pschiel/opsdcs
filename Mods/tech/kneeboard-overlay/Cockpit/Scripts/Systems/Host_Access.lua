-- Class: avLuaDevice
-- Host <-> overlay access example; works on every aircraft in host_defs.lua and changes
-- nothing on the host. Logs "[kneeboard-overlay]" lines; the prop itself needs no device.
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
local COMMAND = device_commands.HOST_ACCESS.TEST
local dev = GetSelf()

-- While the scripts load, GetDevice() returns this overlay's devices; from post_initialize()
-- on it returns the host's. Handles saved here stay valid.
local overlay_panel = GetDevice(0) -- this overlay's ccMainPanel

-- Parameters are shared by the host and all overlays.
local active = get_param_handle("KNEEBOARD_OVERLAY_ACTIVE")

local function info(text) log.info("[kneeboard-overlay] " .. text) end

function SetCommand(command, value)
    if command == COMMAND then
        active:set(value)
        info("received command " .. command .. " value " .. value)
    end
end

-- Finds an overlay device from any script (host, overlay, Export): its ID is
-- 256 * overlay number + device ID. The number depends on the overlays loaded on this
-- aircraft, so search for it; use a device ID that no other overlay has.
local function find_overlay_device(id)
    for number = 1, 16 do
        local device = GetDevice(256 * number + id)
        if device then return device, number end
    end
end

function post_initialize()
    local host_panel = GetDevice(0) -- nil on hosts without a MainPanel
    info("host " .. get_aircraft_type() .. ", overlay panel " .. tostring(overlay_panel ~= nil)
        .. ", host panel " .. tostring(host_panel ~= nil and host_panel ~= overlay_panel))

    dev:SetCommand(COMMAND, 1) -- 1: this device through its own handle

    local found, number = find_overlay_device(devices.HOST_ACCESS)
    info("overlay number " .. tostring(number))
    if found then found:SetCommand(COMMAND, 2) end -- 2: as a host or another overlay does it
end

need_to_be_closed = false
