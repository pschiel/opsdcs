-- Return the authored pylon CLSIDs for a plane or helicopter in env.mission.
-- This is the payload saved in the mission, not the current payload after rearming.

---@param unitName string Mission unit name, not player name.
---@return table<integer, string>|nil pylons CLSID by station, or nil when not found
function getPylonDataFromMission(unitName)
    for _, coalitionData in pairs(env.mission.coalition) do
        for _, countryData in ipairs(coalitionData.country or {}) do
            for _, categoryName in ipairs({ "plane", "helicopter" }) do
                local category = countryData[categoryName]
                for _, groupData in ipairs(category and category.group or {}) do
                    for _, unitData in ipairs(groupData.units or {}) do
                        if unitData.name == unitName then
                            local result = {}
                            local pylons = unitData.payload and unitData.payload.pylons or {}
                            for station, pylon in pairs(pylons) do
                                if pylon.CLSID then
                                    result[station] = pylon.CLSID
                                end
                            end
                            return result
                        end
                    end
                end
            end
        end
    end
end
