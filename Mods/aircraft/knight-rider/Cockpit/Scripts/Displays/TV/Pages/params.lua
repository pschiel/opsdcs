-- Tuning parameters (Displays/TV/Params/params.lua): the category, its parameters with their values, and the step and
-- default of the selected one (tv.list). Texts: KITT_PARAMS_HEADER, KITT_PARAMS_LINE_<n>, KITT_PARAMS_STATUS; the
-- selection: KITT_PARAMS_CURSOR.
local LINES = 9 -- as in Params/params.lua

return function(page, tv)
    tv.list(page, "KITT_PARAMS", LINES)
end
