-- Air radar SA page: avSimpleRadar returns top down, heading up, own aircraft near the bottom; range rings every quarter
-- of the display range, scan wedge, cursor and tracked target; drawn natively by the EFM
-- (EFM/src/cockpit/air_radar_pages.cpp). Own aircraft at page (0, -0.6875); a quarter of the range = 0.39 page units.
-- Range 15/30/60/120 km: front panel radar range switch (Sensors/Radar.lua).
return function(page, mfd)
    local label = mfd.native_picture(page, "cockpit_debug-mod_air-radar-sa-signature.png")
    label("title", -0.92, 0.9, "LeftCenter", "SA")
    label("range", 0.92, 0.9, "RightCenter", nil, "DEBUG_MOD_AIR_RADAR_RANGE", "%g KM")
    label("ring_1", 0.41, -0.65, "LeftCenter", nil, "DEBUG_MOD_AIR_RADAR_SA_RING_1", "%g")
    label("ring_2", 0.80, -0.65, "LeftCenter", nil, "DEBUG_MOD_AIR_RADAR_SA_RING_2", "%g")
end
