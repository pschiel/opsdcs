-- Single-player F10 tools for inspecting and removing scenery near the player.

local searchRadius = 250
local removalTypeName = "KAMAZ-FIRE"

local function findScenery(typeName)
    local player = world.getPlayer()
    if not player or not player:isExist() then return nil end

    -- Project the player's position onto the terrain so the search sphere is ground-centered.
    local center = player:getPoint()
    center.y = land.getHeight({ x = center.x, y = center.z })
    local matches = {}
    world.searchObjects(
        Object.Category.SCENERY,
        {
            id = world.VolumeType.SPHERE,
            params = { point = center, radius = searchRadius },
        },
        function(object)
            if not typeName or object:getTypeName() == typeName then
                matches[#matches + 1] = object
            end
            return true
        end
    )
    return matches
end

local function listSceneryTypes()
    local objects = findScenery()
    if not objects then
        trigger.action.outText("Player aircraft not found", 5)
        return
    end

    local counts = {}
    for _, object in ipairs(objects) do
        local typeName = object:getTypeName()
        counts[typeName] = (counts[typeName] or 0) + 1
    end

    local lines = {}
    for typeName, count in pairs(counts) do
        lines[#lines + 1] = string.format("%s: %d", typeName, count)
    end
    table.sort(lines)
    trigger.action.outText(#lines > 0 and table.concat(lines, "\n") or "No scenery found", 15, true)
end

local function removeConfiguredType()
    local objects = findScenery(removalTypeName)
    if not objects then
        trigger.action.outText("Player aircraft not found", 5)
        return
    end
    for _, object in ipairs(objects) do
        object:destroy()
    end
    trigger.action.outText(string.format("Removed %d nearby %s objects", #objects, removalTypeName), 5)
end

missionCommands.addCommand("List nearby scenery types", nil, listSceneryTypes)
missionCommands.addCommand("Remove nearby " .. removalTypeName, nil, removeConfiguredType)
