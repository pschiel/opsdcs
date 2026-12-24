-- The TVs of kitt.edm show the same render targets as in the cockpit (Cockpit_KITT/default/description.lua), so they
-- are also visible from outside and in the mirrors.
livery = {
    { "TV_Screen_Left", DIFFUSE, "mfd0", true },
    { "TV_Screen_Left", SELF_ILLUMINATION, "mfd0", true },
    { "TV_Screen_Right", DIFFUSE, "mfd1", true },
    { "TV_Screen_Right", SELF_ILLUMINATION, "mfd1", true },
    -- LCDs: all on one page in render target 3 (Cockpit/Scripts/Displays/LCD)
    { "LCD_Displays", DIFFUSE, "mfd2", true },
    { "LCD_Displays", SELF_ILLUMINATION, "mfd2", true },
}
