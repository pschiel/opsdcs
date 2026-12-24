-- Slowly vary fog visibility while keeping a fixed fog layer thickness.
local updateInterval = 1
local fogThickness = 5000
local minimumVisibility = 200
local maximumVisibility = 5000
local visibilityStep = 100

local visibility = minimumVisibility
local direction = 1

world.weather.setFogThickness(fogThickness)

local function updateFog(_, time)
    visibility = visibility + visibilityStep * direction
    if visibility >= maximumVisibility or visibility <= minimumVisibility then
        direction = -direction
    end
    world.weather.setFogVisibilityDistance(visibility)
    return time + updateInterval
end

timer.scheduleFunction(updateFog, nil, timer.getTime() + updateInterval)
