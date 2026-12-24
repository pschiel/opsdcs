---@meta
------------------------------------------------------------------------------
--- Global/module: `math` (standard Lua 5.1; LuaLS supplies the typed standard declarations)
--- Availability: environment-dependent; see owning environment stub.
--- Members in DCS: abs, acos, asin, atan, atan2, ceil, cos, cosh, deg, exp, floor, fmod,
--- frexp, huge, ldexp, log, log10, max, min, mod, modf, pi, pow, rad, random, randomseed,
--- sin, sinh, sqrt, tan, tanh.
------------------------------------------------------------------------------

--- Lua 5.0 name of `math.fmod`; present in DCS.
---@param x number
---@param y number
---@return number
function math.mod(x, y) end

--- Availability varies by runtime. Current SSE and server scripting omit this
--- function; GUI, Export, and internal mission state expose it.
---@param seed number
function math.randomseed(seed) end
