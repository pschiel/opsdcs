-- This external file is shared across unrelated missions and traditional campaign
-- transitions. It requires trusted mission desanitization for io and lfs access.
-- For DCS mission-state saves, prefer world.setPersistenceHandler() and
-- world.getPersistenceData() instead.
--
-- Mission Editor setup:
-- 1. MISSION START -> DO SCRIPT FILE: load this file; it restores flags below.
-- 2. ON MISSION ENDS -> DO SCRIPT: PersistentUserFlags.save()
-- 3. To reset explicitly -> DO SCRIPT: PersistentUserFlags.clear()

local persistenceFile = lfs.writedir() .. "Missions/persisted-user-flags.json"
local flagNames = {
    "trucks_destroyed",
    "whatever",
}

PersistentUserFlags = {}

function PersistentUserFlags.save()
    local values = {}
    for _, flagName in ipairs(flagNames) do
        values[flagName] = trigger.misc.getUserFlag(flagName)
    end

    local ok, json = pcall(net.lua2json, values)
    if not ok or type(json) ~= "string" then
        env.error("[persist-user-flags] could not encode flag data: " .. tostring(json))
        return false
    end

    local file, err = io.open(persistenceFile, "w")
    if not file then
        env.error("[persist-user-flags] could not open output file: " .. tostring(err))
        return false
    end

    file:write(json)
    file:close()
    env.info("[persist-user-flags] saved " .. #flagNames .. " flags")
    return true
end

function PersistentUserFlags.load()
    local file = io.open(persistenceFile, "r")
    if not file then
        env.info("[persist-user-flags] no saved flags found")
        return false
    end

    local json = file:read("*a")
    file:close()

    local ok, values = pcall(net.json2lua, json)
    if not ok or type(values) ~= "table" then
        env.error("[persist-user-flags] could not decode saved flags: " .. tostring(values))
        return false
    end

    for _, flagName in ipairs(flagNames) do
        trigger.action.setUserFlag(flagName, tonumber(values[flagName]) or 0)
    end
    env.info("[persist-user-flags] restored " .. #flagNames .. " flags")
    return true
end

function PersistentUserFlags.clear()
    for _, flagName in ipairs(flagNames) do
        trigger.action.setUserFlag(flagName, 0)
    end
    return PersistentUserFlags.save()
end

PersistentUserFlags.load()
