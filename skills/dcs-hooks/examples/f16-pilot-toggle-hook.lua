-- F-16C pilot body auto-toggle hook.
-- Load from a Saved Games hook or copy there, then restart DCS. It polls the
-- camera every 0.1 seconds and toggles command 835 based on aircraft-local view.

local DT = 0.10
local HIDE_DOWN_DEG = -45
local HIDE_LEFT_DEG = -45
local HIDE_RIGHT_DEG = 45
local BODY_ARG = 540
local TOGGLE_COMMAND = 835

local lastTime = 0
local running = false

local function debug_log(s)
    --log.info("[f16-pilot-toggle] " .. s)
end

local function export(code)
    local ok, result = pcall(net.dostring_in, "export", code)
    if not ok then
        debug_log("export error: " .. tostring(result))
        return nil
    end
    if result == "Invalid state name" then return nil end
    return result
end

local function tick()
    local result = export(([[
local hideDownDeg = %f
local hideLeftDeg = %f
local hideRightDeg = %f
local bodyArgId = %d
local toggleCommand = %d

local selfData = LoGetSelfData()
local cam = LoGetCameraPosition()
local dev = GetDevice(0)
if not selfData or not cam or not cam.x or not dev then return "no data" end
if selfData.Name ~= "F-16C_50" then return "not f16" end

local h = selfData.Heading or 0
local p = selfData.Pitch or 0
local b = selfData.Bank or 0

local acF = { x = math.cos(p) * math.cos(h), y = math.sin(p), z = math.cos(p) * math.sin(h) }
local right0 = { x = -math.sin(h), y = 0, z = math.cos(h) }
local up0 = { x = -math.sin(p) * math.cos(h), y = math.cos(p), z = -math.sin(p) * math.sin(h) }
local acR = {
    x = right0.x * math.cos(b) - up0.x * math.sin(b),
    y = right0.y * math.cos(b) - up0.y * math.sin(b),
    z = right0.z * math.cos(b) - up0.z * math.sin(b),
}
local acU = {
    x = right0.x * math.sin(b) + up0.x * math.cos(b),
    y = right0.y * math.sin(b) + up0.y * math.cos(b),
    z = right0.z * math.sin(b) + up0.z * math.cos(b),
}

local camF = cam.x
local localF = camF.x * acF.x + camF.y * acF.y + camF.z * acF.z
local localR = camF.x * acR.x + camF.y * acR.y + camF.z * acR.z
local localU = camF.x * acU.x + camF.y * acU.y + camF.z * acU.z
local sideDeg = math.deg(math.atan2(localR, localF))
local downDeg = math.deg(math.atan2(localU, math.sqrt(localF * localF + localR * localR)))

local bodyArg = tonumber(dev:get_argument_value(bodyArgId) or 0) or 0
local isHidden = bodyArg >= 0.95 -- > 0.1: hide head, 1.0: hide body
local shouldHide = downDeg < hideDownDeg and (sideDeg < hideLeftDeg or sideDeg > hideRightDeg)
local action = "none"
if shouldHide ~= isHidden then
    LoSetCommand(toggleCommand, 1)
    action = shouldHide and "hide" or "show"
end

return string.format("sideDeg=%%.2f downDeg=%%.2f body540=%%.3f action=%%s", sideDeg, downDeg, bodyArg, action)
]]):format(HIDE_DOWN_DEG, HIDE_LEFT_DEG, HIDE_RIGHT_DEG, BODY_ARG, TOGGLE_COMMAND))

    if result and result ~= "not f16" then
        debug_log(tostring(result))
    end
end

DCS.setUserCallbacks({
    onMissionLoadEnd = function() running = true end,
    onSimulationStop = function() running = false end,
    onSimulationFrame = function()
        if not running then return end
        local t = DCS.getRealTime()
        if t < lastTime + DT then return end
        lastTime = t
        tick()
    end,
})
