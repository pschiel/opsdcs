-- Text page ATTITUDE; lines from Systems/Status_Pages.lua (ADI, compass).
return function(page, mfd)
    mfd.text_page(page, "ATTITUDE", "DEBUG_MOD_ATTITUDE")
end
