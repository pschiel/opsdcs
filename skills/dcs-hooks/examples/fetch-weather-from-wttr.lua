-- Load this module in the GUI/hook environment, then request current weather:
-- local weather = dofile("fetch-weather-from-wttr.lua")
-- local current, err = weather.get("London")
-- The HTTP request blocks for up to five seconds; do not call it every frame.

package.path = package.path .. ";./LuaSocket/?.lua"
package.cpath = package.cpath .. ";./LuaSocket/?.dll"

local http = require("socket.http")
http.TIMEOUT = 5

local weather = {}

local function urlEncode(value)
    return value:gsub("([^%w%-_%.~])", function(character)
        return string.format("%%%02X", string.byte(character))
    end)
end

function weather.get(city)
    local url = "http://wttr.in/" .. urlEncode(city) .. "?format=j1"
    local body, code, headers, status = http.request(url)
    if code ~= 200 then
        return nil, string.format("wttr.in request failed: code=%s status=%s", tostring(code), tostring(status))
    end

    local data = net.json2lua(body)
    local current = data and data.current_condition and data.current_condition[1]
    if not current then
        return nil, "wttr.in response has no current_condition"
    end

    local description = current.weatherDesc and current.weatherDesc[1]
    return {
        temperatureC = tonumber(current.temp_C),
        humidityPercent = tonumber(current.humidity),
        description = description and description.value or nil,
        responseHeaders = headers,
    }
end

return weather
