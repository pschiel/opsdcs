-- Cockpit model: the open cockpit (interior, seats, panel, instruments, wheels and columns), in exterior
-- coordinates (Views.lua CockpitAnchorPoint {0, 0, 0}). Cockpit arguments: Shapes/Sources/build_curtiss_f.py.
shape_name = "Cockpit_Curtiss_Model_F"

local controllers = LoRegisterPanelControls()

-- Flight controls; the EFM reports the positions (ED_FM_FC3_STICK_PITCH, ED_FM_FC3_STICK_ROLL).
-- Controller values: pitch -1 = stick back, roll -1 = stick right (the EFM returns -pitch, -roll).
local function control_gauge(controller, arg, sign)
    local gauge = CreateGauge()
    gauge.controller = controller
    gauge.arg_number = arg
    gauge.input = { -1, 1 }
    gauge.output = { -sign, sign }
    return gauge
end

-- Both wheels on their columns and the floor shaft: arg 200 1 = pulled back (elevator up)
Columns = control_gauge(controllers.base_gauge_StickPitchPosition, 200, -1)
-- Wheels turned with the roll (Deperdussin system of the 1917-18 boats): arg 201 1 = clockwise (roll right)
Wheels = control_gauge(controllers.base_gauge_StickRollPosition, 201, -1)
