-- Special Options defaults. Key matches debugParamsCheckbox in options.dlg.
-- The cockpit reads this option by nameId "DebugMod" (entry.lua).
local DbOption = require("Options.DbOption")

return {
    debugParams = DbOption.new():setValue(false):checkbox(),
}
