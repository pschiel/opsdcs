---@meta

--- Built-in startup/shutdown macro device. Without `check_condition` entries, `avLuaDevice` runs
--- the stock `Macro_handler.lua` the same way.
---@class avAutostartDevice: avDevice
avAutostartDevice = {}

--- Checks an autostart condition; `Macro_handler.lua` calls it for `check_condition` in a sequence entry.
---@param self avAutostartDevice
---@param condition_id integer Module-defined condition; 0 = before the start sequence.
---@return integer # 0 = met; otherwise an index into the sequence script's `alert_messages`, and the sequence stops.
function avAutostartDevice.check_autostart_condition(self, condition_id) end

-- Creator example:
-- creators[devices.MACROS] = {
--     "avAutostartDevice",
--     LockOn_Options.common_script_path .. "Macro_handler.lua",
-- }
