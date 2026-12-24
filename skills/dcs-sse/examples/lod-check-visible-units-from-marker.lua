-- Show units that have unobstructed terrain line of sight from F10 map markers.
-- Add or rename a marker to "los" to activate it. Remove or rename the marker
-- to stop tracking it.

local markerCommand = "los"
local nameFilter = ""
local observerHeight = 2
local updateInterval = 1

local markers = {}

local function isCommand(text)
    return text and string.lower(text) == markerCommand
end

local function matchesFilter(unit)
    if nameFilter == "" then
        return true
    end
    local needle = string.lower(nameFilter)
    local nameAndType = (unit:getName() or "") .. " " .. (unit:getTypeName() or "")
    return string.find(string.lower(nameAndType), needle, 1, true) ~= nil
end

local function getUnits()
    local units = {}
    local sides = { coalition.side.RED, coalition.side.BLUE, coalition.side.NEUTRAL }
    for _, side in ipairs(sides) do
        for _, group in ipairs(coalition.getGroups(side) or {}) do
            for _, unit in ipairs(group:getUnits() or {}) do
                if unit:isExist() and matchesFilter(unit) then
                    units[#units + 1] = unit
                end
            end
        end
    end
    return units
end

local eventHandler = {}

-- Keep only markers whose text matches the command; rename or removal stops tracking.
function eventHandler:onEvent(event)
    if not event or not event.idx then
        return
    end

    if event.id == world.event.S_EVENT_MARK_REMOVED then
        markers[event.idx] = nil
    elseif event.id == world.event.S_EVENT_MARK_ADDED
        or event.id == world.event.S_EVENT_MARK_CHANGE
    then
        if event.pos and isCommand(event.text) then
            markers[event.idx] = event.pos
        else
            markers[event.idx] = nil
        end
    end
end

world.addEventHandler(eventHandler)

-- Rebuild the visible-unit list for every active observer marker each interval.
local function update(_, time)
    if next(markers) then
        local units = getUnits()
        local lines = {}
        for markerId, markerPosition in pairs(markers) do
            local origin = {
                x = markerPosition.x,
                y = land.getHeight({ x = markerPosition.x, y = markerPosition.z }) + observerHeight,
                z = markerPosition.z,
            }
            local visibleNames = {}
            for _, unit in ipairs(units) do
                if land.isVisible(origin, unit:getPoint()) then
                    visibleNames[#visibleNames + 1] = unit:getName()
                end
            end
            table.sort(visibleNames)
            lines[#lines + 1] = "marker-" .. markerId .. ": "
                .. (#visibleNames > 0 and table.concat(visibleNames, ", ") or "none")
        end
        table.sort(lines)
        trigger.action.outText(table.concat(lines, "\n"), updateInterval, true)
    end
    return time + updateInterval
end

timer.scheduleFunction(update, nil, timer.getTime() + updateInterval)
