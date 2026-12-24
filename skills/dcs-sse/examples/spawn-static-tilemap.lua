-- Place copies of Mission Editor static templates from ASCII maps stored in
-- properties of zones named static-tilemap-1, static-tilemap-2, etc.
--
-- Supported zone properties:
--   tilemap        required ASCII map
--   tilewidth      grid spacing in meters (default 11)
--   rotation       map rotation in degrees (default 0)
--   country        country.id key (default USA)
--   frequency      first FARP frequency in MHz (default 130)
--   frequency_step increment for each FARP (default 1)
--
-- Letters copy statics named tilemap_<letter>. Digits copy HESCO templates:
-- tilemap_1 is a straight wall and tilemap_2 is a corner, with the digit
-- selecting its rotation as on a numeric keypad.
--
-- Example tilemap property:
--[[
788888888888888888888888888888888888888888888888888888889
4                                                       6
4                             R                         6
4                    F F F                              6
4                    F F                    H  H        6
4                      FF      S                        6
4           CCC        FF                               6
4           CCC                  S             H        6
4           CCC                                         6
4           CCC                                         6
4                                                       6
4                          72222222222229               1888889
4      A   A               6            4                     6
4      A                   6            4     X           78886
4      A                   6            4                 4   6
4            AA            6            4                 4 F 6
4            A             6            4                     6
4                          6            12222222222222222222223
4                          6
4               6          6
4               6          6
4   72229       6          6
4   6   122222223    2222223
12223
]]--

local zonePrefix = "static-tilemap-"
local templatePrefix = "tilemap_"
local defaultTileWidth = 11
local defaultCountryId = country.id.USA
local defaultFrequency = 130
local defaultFrequencyStep = 1

local wallTiles = {
    ["8"] = { template = "1", rotation = 90 },
    ["2"] = { template = "1", rotation = 270 },
    ["4"] = { template = "1", rotation = 0 },
    ["6"] = { template = "1", rotation = 180 },
    ["7"] = { template = "2", rotation = 0 },
    ["9"] = { template = "2", rotation = 90 },
    ["1"] = { template = "2", rotation = 270 },
    ["3"] = { template = "2", rotation = 180 },
}

local templates = {}
local usedTemplates = {}
local spawnNumber = 0

-- Index the first unit in each Mission Editor static group for later cloning.
for _, coalitionData in pairs(env.mission.coalition) do
    for _, countryData in pairs(coalitionData.country or {}) do
        for _, groupData in pairs(countryData.static and countryData.static.group or {}) do
            local unitData = groupData.units and groupData.units[1]
            if unitData then
                templates[unitData.name] = {
                    countryId = countryData.id,
                    unit = unitData,
                }
            end
        end
    end
end

local function copyTable(source)
    local copy = {}
    for key, value in pairs(source) do
        copy[key] = value
    end
    return copy
end

-- Clone one template, routing FARPs through addGroup so their radio fields are
-- retained.
local function spawnTemplate(templateName, countryId, x, y, heading, farp)
    local template = templates[templateName]
    if not template then
        env.warning("Tilemap static template not found: " .. templateName)
        return
    end

    spawnNumber = spawnNumber + 1
    usedTemplates[templateName] = true

    local unit = copyTable(template.unit)
    unit.name = string.format("%s-spawn-%d", templateName, spawnNumber)
    unit.unitId = nil
    unit.groupId = nil
    unit.x = x
    unit.y = y
    unit.heading = math.rad(heading)

    if farp then
        unit.heliport_callsign_id = farp.callsign
        unit.heliport_frequency = farp.frequency
        unit.heliport_modulation = 0
        coalition.addGroup(countryId, -1, {
            visible = true,
            hidden = false,
            name = unit.name,
            x = x,
            y = y,
            units = { unit },
        })
    else
        coalition.addStaticObject(countryId, unit)
    end
end

-- Convert each numbered zone's ASCII grid into rotated world positions and
-- spawn matching templates.
for _, zone in ipairs(env.mission.triggers.zones) do
    if zone.name:sub(1, #zonePrefix) == zonePrefix then
        local properties = {}
        for _, property in ipairs(zone.properties or {}) do
            properties[property.key] = property.value
        end

        local tilemap = properties.tilemap
        if tilemap then
            local tileWidth = tonumber(properties.tilewidth) or defaultTileWidth
            local rotation = tonumber(properties.rotation) or 0
            local countryId = country.id[properties.country] or defaultCountryId
            local frequency = tonumber(properties.frequency) or defaultFrequency
            local frequencyStep = tonumber(properties.frequency_step) or defaultFrequencyStep
            local callsign = 1
            local angle = math.rad(rotation)
            local row = 0

            for line in tilemap:gmatch("[^\r\n]+") do
                row = row + 1
                for column = 1, #line do
                    local character = line:sub(column, column)
                    local wall = wallTiles[character]
                    local templateName
                    if wall then
                        templateName = templatePrefix .. wall.template
                    elseif character ~= " " and not character:match("%d") then
                        templateName = templatePrefix .. character
                    end

                    if templateName then
                        local columnOffset = (column - 1) * tileWidth
                        local rowOffset = (row - 1) * tileWidth
                        local x = zone.x - rowOffset * math.cos(angle) - columnOffset * math.sin(angle)
                        local y = zone.y + columnOffset * math.cos(angle) - rowOffset * math.sin(angle)
                        local object = StaticObject.getByName(templateName)
                        local isFarp = object and object:getCategory() == Object.Category.BASE
                        local farp = isFarp and { callsign = callsign, frequency = frequency } or nil

                        spawnTemplate(templateName, countryId, x, y, rotation + (wall and wall.rotation or 0), farp)

                        if farp then
                            frequency = frequency + frequencyStep
                            callsign = callsign % 10 + 1
                        end
                    end
                end
            end
        end
    end
end

-- Remove source template objects after all requested copies have been spawned.
for templateName in pairs(usedTemplates) do
    local template = StaticObject.getByName(templateName)
    if template then
        template:destroy()
    end
end
