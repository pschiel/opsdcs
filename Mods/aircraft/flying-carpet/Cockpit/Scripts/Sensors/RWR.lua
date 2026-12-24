-- Class: avSimpleRWR
-- Backed by Sensors.RWR in flying-carpet.lua. It publishes
-- RWR_CONTACT_01..08_* parameters; RWR.BAS on the Atari (Systems/Atari.lua)
-- reads them. No electrical system: the power bus parameter is set here.
power_bus_handle = "FLYING_CARPET_POWER_BUS"
MaxThreats = 8
EmitterLiveTime = 7.0
RWR_detection_coeff = 0.85

-- Four broad sectors around the aircraft origin (x forward, z right).
eyes = {}
for i, azimuth in ipairs({ 45, -45, 135, -135 }) do
    eyes[i] = {
        position = { x = 0, y = 0, z = 0 },
        orientation = { azimuth = math.rad(azimuth), elevation = 0 },
        field_of_view = math.rad(120),
    }
end

local device = GetSelf() --[[@as avSimpleRWR]]
local bus = get_param_handle(power_bus_handle)
bus:set(28)

function post_initialize()
    bus:set(28)
    device:set_power(true)
end

need_to_be_closed = false
