-- Track fired weapons and set weapon_in_<zone name> when a matching weapon
-- enters a configured mission trigger zone.
--
-- Add zone properties named check1, check2, etc. Their values are matched as
-- prefixes against the weapon type name. A polygon zone may also define a
-- numeric height property as its maximum world altitude in meters.

local zoneNames = { "zone1", "zone2" }
local updateInterval = 0.1
local debugMessages = true

local weapons = {}
local zones = {}

local function getConfiguredZone(name)
    for _, zone in pairs(env.mission.triggers.zones or {}) do
        if zone.name == name then
            local properties = {}
            for _, property in pairs(zone.properties or {}) do
                properties[property.key] = tostring(property.value or "")
            end
            return { definition = zone, properties = properties }
        end
    end
end

-- Use a ray-crossing test, mapping the zone vertex y coordinate to world z.
local function pointInPolygon(point, vertices)
    local inside = false
    local previous = vertices[#vertices]
    for _, current in ipairs(vertices) do
        if (current.y > point.z) ~= (previous.y > point.z)
            and point.x < (previous.x - current.x) * (point.z - current.y)
                / (previous.y - current.y) + current.x
        then
            inside = not inside
        end
        previous = current
    end
    return inside
end

local function pointInZone(point, configuredZone)
    local zone = configuredZone.definition
    -- Mission Editor polygon zones use type 2; their vertices are stored in map x/y coordinates.
    if zone.type == 2 then
        local maximumAltitude = tonumber(configuredZone.properties.height)
        return (not maximumAltitude or point.y <= maximumAltitude)
            and pointInPolygon(point, zone.verticies)
    end

    local runtimeZone = trigger.misc.getZone(zone.name)
    if not runtimeZone then return false end
    local dx = point.x - runtimeZone.point.x
    local dz = point.z - runtimeZone.point.z
    return dx * dx + dz * dz < runtimeZone.radius * runtimeZone.radius
end

local function matchesZoneProperties(typeName, properties)
    for key, value in pairs(properties) do
        if key:sub(1, 5) == "check" and typeName:sub(1, #value) == value then
            return true
        end
    end
    return false
end

for _, zoneName in ipairs(zoneNames) do
    local zone = getConfiguredZone(zoneName)
    if zone then
        zones[#zones + 1] = zone
    else
        env.warning("Weapon zone tracker: zone not found: " .. zoneName)
    end
end

local eventHandler = {}

function eventHandler:onEvent(event)
    if not event or event.id ~= world.event.S_EVENT_SHOT or not event.weapon then
        return
    end

    local descriptor = event.weapon:getDesc()
    if descriptor and descriptor.typeName then
        weapons[event.weapon] = descriptor.typeName
        if debugMessages then
            trigger.action.outText("Tracking " .. descriptor.typeName, 5)
        end
    end
end

world.addEventHandler(eventHandler)

-- Poll tracked weapons until they enter a matching zone or cease to exist.
local function update(_, time)
    for weapon, typeName in pairs(weapons) do
        if weapon:isExist() then
            local point = weapon:getPoint()
            for _, configuredZone in ipairs(zones) do
                local zone = configuredZone.definition
                if pointInZone(point, configuredZone)
                    and matchesZoneProperties(typeName, configuredZone.properties)
                then
                    trigger.action.setUserFlag("weapon_in_" .. zone.name, 1)
                    if debugMessages then
                        trigger.action.outText(typeName .. " entered " .. zone.name, 5)
                    end
                    weapons[weapon] = nil
                    break
                end
            end
        else
            weapons[weapon] = nil
        end
    end
    return time + updateInterval
end

timer.scheduleFunction(update, nil, timer.getTime() + updateInterval)
