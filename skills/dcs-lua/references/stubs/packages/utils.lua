---@meta
------------------------------------------------------------------------------
--- Module: `require("utils")`
--- Source: `$DCS_GAME_ROOT/Scripts/Common/utils.lua`
------------------------------------------------------------------------------

---@class utils
---@field COLOR table
---@field PI number
---@field units table units of measurement
utils = {}

---@param value number
---@param maxAccuracy number
---@return number
function utils.adv_round(value, maxAccuracy) end

---@param dd number
---@param mm number
---@param ss number
---@return number
function utils.angleDegrees(dd, mm, ss) end

---@param x number
---@param y number
---@return number
function utils.bitor(x, y) end

---@param dest table
---@param src table
function utils.copyTable(dest, src) end

---@param src table
---@return table
function utils.createTableCopy(src) end

---@param filename string
---@param env table
---@return any
---@return any
function utils.dofileIn(filename, env) end

---@param filename string
---@param env table
---@param base table
function utils.dofileInEx(filename, env, base) end

---@param sec number
---@return number hours
---@return number minutes
---@return number seconds
function utils.getTime(sec) end

---@param vec vec3
---@return number
function utils.get_azimuth(vec) end

---@param vec vec3
---@return number
function utils.get_elevation(vec) end

---@param vec vec3
---@return number
function utils.get_lengthZX(vec) end

---@param vec vec3
---@return number
function utils.get_vec_length(vec) end

---@param x number
---@param p number
---@return boolean
function utils.hasbit(x, p) end

---@param color number
---@return number
function utils.invertColor(color) end

--- Loads a file into a compiled chunk with the given environment (current environment: `getfenv()`).
--- Parameters passed when calling the chunk are accessible with `...` in the script.
---@param filename string
---@param env table
---@return any
---@return any
function utils.loadfileIn(filename, env) end

---@param r number
---@param g number
---@param b number
---@return number
function utils.makeColor(r, g, b) end

---@param str string
---@return number latitude
---@return number longitude
---@return number course
function utils.parseCordinates(str) end

---@param value number
---@param accuracy number
---@return number
function utils.round(value, accuracy) end

---@param qty number
---@return number
function utils.round_qty(qty) end

--- Verifies a chunk (nil check, else error).
---@param chunk function
---@param errmsg string
function utils.verifyChunk(chunk, errmsg) end
