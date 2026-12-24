---@meta
------------------------------------------------------------------------------
--- Module: `require("log")`
--- Global: `log`
------------------------------------------------------------------------------

---DCS logging module/table.
---@class log
---@field ALERT number
---@field ALL number
---@field ASYNC number
---@field DEBUG number
---@field ERROR number
---@field FULL number
---@field IMMEDIATE number
---@field INFO number
---@field LEVEL number
---@field MESSAGE number
---@field MODULE number
---@field RELIABLE number
---@field THREAD number
---@field TIME number
---@field TIME_LOCAL number
---@field TIME_RELATIVE number
---@field TIME_UTC number
---@field TRACE number
---@field WARNING number
log = {}

--- Logs an alert message.
---@param message string
function log.alert(message) end

--- Logs a debug message.
---@param message string
function log.debug(message) end

--- Logs an error message.
---@param message string
function log.error(message) end

--- Logs an info message.
---@param message string
function log.info(message) end

--- `level_mask` is the sum of log levels; `output_mode` is the sum of output flags.
---@param filename any
---@param subsystem any
---@param level_mask any
---@param output_mode any
function log.set_output(filename, subsystem, level_mask, output_mode) end

function log.set_output_rules() end

--- Logs a warning message.
---@param message string
function log.warning(message) end

--- Sends the message to the logger. With arguments after `message`, the actual string is formed as `string.format(message, ...)`.
---@param subsystem any
---@param loglevel any
---@param message any
---@param ... any
function log.write(subsystem, loglevel, message, ...) end
