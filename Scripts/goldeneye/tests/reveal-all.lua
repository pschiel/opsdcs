-- Goldeneye test: reveals all units and statics of one coalition to the other as F10 markers, without
-- flying (marker tests). Each object counts as seen now with high information (type and status, no
-- position error); the normal marker code groups and numbers them.
-- Run in a mission with goldeneye-mission.lua loaded, e.g.:
--   dcs_control.py lua --file Scripts/goldeneye/tests/reveal-all.lua
-- or DO SCRIPT: dofile(lfs.writedir() .. "Scripts/goldeneye/tests/reveal-all.lua")
-- Like a scan, it skips ignored statics, all statics without includeStatics, and flying aircraft
-- without includeAirborne.

local target = coalition.side.RED  -- coalition whose objects are revealed
local viewer = coalition.side.BLUE -- coalition that gets the markers

local G = Goldeneye
local time = timer.getTime()
local count = 0

local function revealObject(object)
    if not (object and object:isExist()) then return end
    local meta = G:objectMeta(object)
    if meta.category == Object.Category.STATIC and G.ignoredStatics[meta.typeName] then return end
    if meta.canFly and not G.options.includeAirborne and object:inAir() then return end
    G:reveal(viewer, {
        key = meta.key,
        name = meta.name,
        typeName = meta.typeName,
        displayName = meta.displayName,
        className = meta.className,
        category = meta.category,
        coalition = meta.coalition,
        groupName = meta.groupName,
        point = object:getPoint(),
        error = 0,
        info = "high",
        status = G:objectStatus(object),
        object = object,
        time = time,
        stamp = G:timestamp(time),
        sensor = "reveal-all",
        platform = "test",
        platformType = "test",
    })
    count = count + 1
end

for _, category in pairs(Group.Category) do
    for _, group in ipairs(coalition.getGroups(target, category) or {}) do
        for _, unit in ipairs(group:getUnits() or {}) do revealObject(unit) end
    end
end
if G.options.includeStatics then
    for _, static in ipairs(coalition.getStaticObjects(target) or {}) do revealObject(static) end
end

return { revealed = count }
