-- Images that DCS renders, on the materials of Cockpit_KITT.edm (Shapes/Sources/build_kitt_mirrors.py)
livery = {
    { "Kitt_Mirror_Left", 0, "mirrors0", true },
    { "Kitt_Mirror_Right", 0, "mirrors1", true },
    -- TVs: render targets 1 and 2 (Cockpit/Scripts/Displays/TV), also as emissive so they glow at night
    { "TV_Screen_Left", DIFFUSE, "mfd0", true },
    { "TV_Screen_Left", SELF_ILLUMINATION, "mfd0", true },
    { "TV_Screen_Right", DIFFUSE, "mfd1", true },
    { "TV_Screen_Right", SELF_ILLUMINATION, "mfd1", true },
    -- LCDs: all on one page in render target 3 (Cockpit/Scripts/Displays/LCD)
    { "LCD_Displays", DIFFUSE, "mfd2", true },
    { "LCD_Displays", SELF_ILLUMINATION, "mfd2", true },
}
