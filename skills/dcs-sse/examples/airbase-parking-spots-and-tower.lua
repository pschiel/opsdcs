-- Load in SSE to mark an airbase with smoke: tower white, runway starts blue, free parking red, occupied parking green.
local airbaseName = "Vaziani"
local towerColor = trigger.smokeColor.White
local runwayColor = trigger.smokeColor.Blue
local availableColor = trigger.smokeColor.Red
local occupiedColor = trigger.smokeColor.Green

local airbase = assert(Airbase.getByName(airbaseName), "airbase not found")
local parking = airbase:getParking()
local tower = airbase:getDispatcherTowerPos()

-- White marks the tower and fDistToRW == 0 marks runway starts in blue;
-- otherwise TO_AC false is red (available) and true is green (occupied).
trigger.action.smoke(tower.pos, towerColor)

for _, spot in ipairs(parking) do
    local color
    if spot.fDistToRW == 0 then
        color = runwayColor
    elseif spot.TO_AC == false then
        color = availableColor
    else
        color = occupiedColor
    end
    trigger.action.smoke(spot.vTerminalPos, color)
end
