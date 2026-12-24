-- Ground radar page: real-beam ground map drawn natively by the EFM (EFM/src/cockpit/ground_radar.cpp), shown in place
-- of the placeholder texture by EFM/src/cockpit/radar_texture.cpp; without the EFM hook it reads "NO RADAR TEXTURE".
-- Text from DEBUG_MOD_GROUND_RADAR_RANGE (km), DEBUG_MOD_GROUND_RADAR_CONTACTS (targets painted in the last sweep) and
-- DEBUG_MOD_GROUND_RADAR_MODE (0 MAP, 1 GMT).
-- Range: device_commands.EFM.GROUND_RADAR.RANGE_NEXT; mode MAP/GMT: GROUND_RADAR.MODE.
return function(page, mfd)
    local label = mfd.native_picture(page, "cockpit_debug-mod_ground-radar-signature.png")
    label("range", 0.92, 0.9, "RightCenter", nil, "DEBUG_MOD_GROUND_RADAR_RANGE", "%.0f KM")
    label("contacts", 0.92, -0.92, "RightCenter", nil, "DEBUG_MOD_GROUND_RADAR_CONTACTS", "TGT %.0f")

    -- Mode label: one string per mode value, shown while the page and the mode match.
    local font = MakeFont({ class = "ceUITTF", ttf = "DejaVuLGCSansMono.ttf", size = 32 }, { 0, 255, 0, 255 })
    for mode, text in pairs({ [0] = "MAP", [1] = "GMT" }) do
        local element = CreateElement "ceStringPoly"
        element.name = "ground_radar_mode_" .. text .. "_" .. page
        element.value = text
        element.material = font
        element.stringdefs = { 0.008 * 2.0, 0.006 * 2.0, 0, 0 }
        element.alignment = "LeftCenter"
        element.init_pos = { -0.92, 0.9, 0 }
        element.element_params = { MFD_PAGE_PARAM, "DEBUG_MOD_GROUND_RADAR_MODE" }
        element.controllers = {
            { "parameter_in_range", 0, page - 0.1, page + 0.1 },
            { "parameter_in_range", 1, mode - 0.1, mode + 0.1 },
        }
        Add(element)
    end
end
