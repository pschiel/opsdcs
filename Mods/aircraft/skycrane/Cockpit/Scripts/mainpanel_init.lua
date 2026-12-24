-- Cockpit model: the cab of the exterior model at full detail, origin at the pilot's eye (Views.lua).
-- Cockpit arguments: Shapes/Sources/s64_cockpit.py.
shape_name = "Cockpit_S64_Skycrane"

local controllers = LoRegisterPanelControls()

-- Flight controls in every seat; the EFM reports the positions (ED_FM_FC3_STICK_PITCH/ROLL, ED_FM_FC3_RUDDER_PEDALS).
-- The controller values: pitch -1 = stick back, roll -1 = stick right (the EFM returns -pitch, -roll), pedals 1 = right.
local function control_gauge(controller, arg, sign)
    local gauge = CreateGauge()
    gauge.controller = controller
    gauge.arg_number = arg
    gauge.input = { -1, 1 }
    gauge.output = { -sign, sign }
    return gauge
end

StickPitch = control_gauge(controllers.base_gauge_StickPitchPosition, 201, 1) -- arg 1 = stick forward
StickRoll = control_gauge(controllers.base_gauge_StickRollPosition, 202, -1)  -- arg 1 = stick right
Pedals = control_gauge(controllers.base_gauge_RudderPosition, 203, 1)         -- arg 1 = right pedal forward
