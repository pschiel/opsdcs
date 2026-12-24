-- Air radar side view: own aircraft left centre, avSimpleRadar returns by horizontal range (right, display range) and
-- height difference (up, same scale); elevation scan cone and tracked target; drawn natively by the EFM
-- (EFM/src/cockpit/air_radar_pages.cpp). Ticks and height lines every sixth of the range: page x = -0.8125 + 0.2942 per
-- tick, y = 0.2942 per tick. Range 15/30/60/120 km: front panel radar range switch (Sensors/Radar.lua).
return function(page, mfd)
    local label = mfd.native_picture(page, "cockpit_debug-mod_air-radar-side-signature.png")
    label("title", -0.92, 0.9, "LeftCenter", "SIDE")
    for tick, parameter in pairs({ [2] = "DEBUG_MOD_AIR_RADAR_SIDE_TICK_2", [4] = "DEBUG_MOD_AIR_RADAR_SIDE_TICK_4", [6] = "DEBUG_MOD_AIR_RADAR_RANGE" }) do
        label("range_" .. tick, -0.8125 + tick * 0.2942, -0.08, tick == 6 and "RightCenter" or "CenterCenter", nil, parameter, "%g")
    end
    label("height_up", -0.98, 0.2942, "LeftCenter", nil, "DEBUG_MOD_AIR_RADAR_SIDE_TICK_1", "+%g")
    label("height_down", -0.98, -0.2942, "LeftCenter", nil, "DEBUG_MOD_AIR_RADAR_SIDE_TICK_1", "-%g")
end
