-- Count all live mission units, with useful ground-unit attribute totals.

local groupCategories = {
    { Group.Category.AIRPLANE, "Aircraft" },
    { Group.Category.HELICOPTER, "Helicopters" },
    { Group.Category.GROUND, "Ground units" },
    { Group.Category.SHIP, "Ships" },
    { Group.Category.TRAIN, "Trains" },
}
local sides = { coalition.side.RED, coalition.side.BLUE, coalition.side.NEUTRAL }
local groundAttributes = { "Tanks", "Infantry", "Artillery" }

local function summarize()
    local counts = { total = 0, Tanks = 0, Infantry = 0, Artillery = 0 }
    for _, category in ipairs(groupCategories) do
        counts[category[2]] = 0
    end

    -- Walk every coalition and group category, counting live units and selected
    -- attributes.
    for _, side in ipairs(sides) do
        for _, category in ipairs(groupCategories) do
            for _, group in ipairs(coalition.getGroups(side, category[1]) or {}) do
                for _, unit in ipairs(group:getUnits() or {}) do
                    if unit:isExist() then
                        counts.total = counts.total + 1
                        counts[category[2]] = counts[category[2]] + 1
                        local attributes = unit:getAttributes() or {}
                        for _, name in ipairs(groundAttributes) do
                            if attributes[name] then
                                counts[name] = counts[name] + 1
                            end
                        end
                    end
                end
            end
        end
    end

    trigger.action.outText(
        string.format(
            "Live mission units: %d"
                .. "\nAircraft: %d  Helicopters: %d  Ships: %d  Trains: %d"
                .. "\nGround: %d  Tanks: %d  Infantry: %d  Artillery: %d",
            counts.total,
            counts.Aircraft,
            counts.Helicopters,
            counts.Ships,
            counts.Trains,
            counts["Ground units"],
            counts.Tanks,
            counts.Infantry,
            counts.Artillery
        ),
        15
    )
end

missionCommands.addCommand("Summarize mission units", nil, summarize)
summarize()
