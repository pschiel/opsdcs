-- Location: $USERPROFILE/Saved Games/DCS/Config/dbg_chart.lua
-- ccChart debug scope: read by Scripts/Aircrafts/_Common/Cockpit/dbg_chart.lua
-- for every aircraft. Delete this file or set is_enabled = false to hide the chart.
is_enabled = true

-- Up to 16 numeric cockpit parameters, plotted against model time.
mapped_params = {
    [1] = "BASE_SENSOR_PITCH",
    [2] = "BASE_SENSOR_ROLL",
    [3] = "BASE_SENSOR_VERTICAL_ACCEL",
    [4] = "BASE_SENSOR_STICK_PITCH_POS",
}

abscissa_limits    = {0, 20}       -- seconds shown
ordinata_limits    = {-3.5, 3.5}   -- value range
abscissa_grid_step = 5.0
ordinata_grid_step = 0.5
