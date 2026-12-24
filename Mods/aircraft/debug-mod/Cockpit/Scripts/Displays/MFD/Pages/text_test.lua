-- Optional centred DXUnicode font label on page 1; not in MFD_page_list.lua.
return function(page, mfd)
    local label = CreateElement "ceStringPoly"
    label.name = "debug_mod_test_center_label"
    label.value = "debug-mod"
    label.material = MakeFont({used_DXUnicodeFontData = "font_dejavu_lgc_sans_22"}, {0, 255, 0, 255})
    label.stringdefs = {0.022, 0.008, 0, 0}
    label.alignment = "CenterCenter"
    label.init_pos = {0, 0, 0}
    label.collimated = false
    mfd.on_page(label, page)
end
