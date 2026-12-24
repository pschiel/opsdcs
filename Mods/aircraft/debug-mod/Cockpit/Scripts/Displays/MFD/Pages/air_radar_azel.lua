-- Air radar AZ/EL page: avSimpleRadar returns by azimuth (+-60 deg across) and elevation (+-30 deg up), with the scan
-- zone, cursor azimuth and tracked target; drawn natively by the EFM (EFM/src/cockpit/air_radar_pages.cpp).
-- Page x = azimuth / 60 deg * 0.9375, y = elevation / 30 deg * 0.9375 (picture scale).
return function(page, mfd)
    local label = mfd.native_picture(page, "cockpit_debug-mod_air-radar-azel-signature.png")
    label("title", -0.92, 0.9, "LeftCenter", "AZ/EL")
    label("el_up", -0.98, 0.6, "LeftCenter", "+20")
    label("el_down", -0.98, -0.6, "LeftCenter", "-20")
    label("az_left", -0.94, -0.9, "LeftCenter", "L60")
    label("az_right", 0.94, -0.9, "RightCenter", "R60")
end
