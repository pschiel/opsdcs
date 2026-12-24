dofile(LockOn_Options.script_path .. "host_defs.lua")
local host = hosts[get_aircraft_type()]

shape_name = host.shape or "Kneeboard_Clipboard"

-- A connector with this name on the host cockpit takes precedence;
-- otherwise attachment_position is used.
attachment_point_connector = "KneeboardOverlayConnector"
attachment_position = {x = host.x, y = host.y, z = host.z, yaw = host.yaw, pitch = host.pitch, roll = host.roll}

need_to_be_closed = true
