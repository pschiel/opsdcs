------------------------------------------------------------------------------
--- Weather
--- 
--- Example usage: (in gui env, device or wherever require() is available)
---
--- ```lua
--- local Weather = require("Weather")
--- local sd = Export.LoGetSelfData()
--- local p = sd.Position
--- local t, pressure = Weather.getTemperatureAndPressureAtPoint({ position = p })
--- local wind = Weather.getWindAtPoint({ position = p })
--- local grid = Weather.getWindVelDir({ rectangle = { x1 = p.x - 1000, z1 = p.z - 1000, x2 = p.x + 1000, z2 = p.z + 1000, step = 1000 } })
--- ```
------------------------------------------------------------------------------

--- @class WeatherWind
--- @field v number @Wind speed.
--- @field a number @Wind direction angle in radians.

--- @class WeatherWindGridEntry
--- @field x number
--- @field z number
--- @field wind WeatherWind

--- @class WeatherCloudDensityGridEntry
--- @field x number
--- @field z number
--- @field density number

--- @class Weather
Weather = {}

--- Returns ground wind speed and direction at a world position.
--- @param pos table @`{ position = { x:number, y:number, z:number } }`
--- @return WeatherWind @e.g. `{ "a": 0, "v": 0 }`
function Weather.getGroundWindAtPoint(pos) end

--- Returns ground wind velocity-direction samples for a rectangle grid.
--- @param pos table @`{ rectangle = { x1:number, z1:number, x2:number, z2:number, step:number } }`
--- @return table<integer, WeatherWindGridEntry>
function Weather.getGroundWindVelDir(pos) end

--- Returns air temperature (°C) and pressure (Pa) at a world position.
--- @param pos table @`{ position = { x:number, y:number, z:number } }`
--- @return number temperature_c
--- @return number pressure_pa
function Weather.getTemperatureAndPressureAtPoint(pos) end

--- Returns wind speed and direction at a world position.
--- @param pos table @`{ position = { x:number, y:number, z:number } }`
--- @return WeatherWind @e.g. `{ "a": 0, "v": 0 }`
function Weather.getWindAtPoint(pos) end

--- Gets cloud density samples for a rectangle grid.
--- @param pos table @`{ rectangle = { x1:number, z1:number, x2:number, z2:number, step:number } }`
--- @return table<integer, WeatherCloudDensityGridEntry> @e.g. `[{"density":5,"x":-277785,"z":634415},{"density":5,"x":-277785,"z":635415},{"density":5,"x":-276785,"z":634415},{"density":5,"x":-276785,"z":635415}]`
function Weather.getCloudsDensity(pos) end

--- Returns wind velocity-direction samples for a rectangle grid.
--- @param pos table @`{ rectangle = { x1:number, z1:number, x2:number, z2:number, step:number } }`
--- @return table<integer, WeatherWindGridEntry> @e.g. `[{"x":-317599,"wind":{"a":-0,"v":0},"z":634394},{"x":-317599,"wind":{"a":-0,"v":0},"z":635394},{"x":-316599,"wind":{"a":-0,"v":0},"z":634394},{"x":-316599,"wind":{"a":-0,"v":0},"z":635394}]`
function Weather.getWindVelDir(pos) end

--- Initializes atmospheric model state from a weather table.
--- @param weather table
function Weather.initAtmospere(weather) end

--- Converts wind speed and direction between two altitude levels.
--- @param levelFrom number
--- @param levelTo number
--- @param speed number
--- @param dir number
--- @return number speed
--- @return number dir
function Weather.updateSpeedDirForOtherLevel(levelFrom, levelTo, speed, dir) end

--- Returns ground wind components. (n/a)
--- @param pos table @unknown
--- @return table @returned `{}` in tested runs
function Weather.getGroundWindComponents(pos) end

--- Returns wind components. (n/a)
--- @param pos table @unknown
--- @return table @returned `{}` in tested runs
function Weather.getWindComponents(pos) end
