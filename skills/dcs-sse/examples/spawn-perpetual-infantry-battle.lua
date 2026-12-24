-- Inject into SSE in a running mission, or embed with MISSION START -> DO SCRIPT FILE.
-- Default x/y map coordinates are on open ground near Kobuleti (Caucasus).
-- For other maps, change the centers below; no trigger zones are needed.
-- Each soldier is its own group, so losses are replaced one at a time.
-- Uses stock mission scripting APIs; no MIST/MOOSE or desanitization needed.

local config = {
    blueSpawn = { x = -318065, y = 635362, radius = 200 },
    redSpawn = { x = -318104, y = 635241, radius = 200 },
    blueCountry = country.id.USA,
    redCountry = country.id.RUSSIA,
    blueType = "Soldier M4",
    redType = "Soldier AK",
    troopsPerSide = 50,
    minSpacing = 3,       -- minimum distance between friendly spawn points (m)
    respawnDelay = 5,     -- seconds after a loss before replacing that soldier
    checkInterval = 2,   -- seconds between casualty checks
}

local dx = config.redSpawn.x - config.blueSpawn.x
local dy = config.redSpawn.y - config.blueSpawn.y
assert(config.blueSpawn.radius > 0 and config.redSpawn.radius > 0, "Spawn radii must be positive")
local separation = math.sqrt(dx * dx + dy * dy)
assert(separation >= 30, "Move the opposing spawn centers at least 30 m apart")

local function waypoint(point)
    return {
        x = point.x,
        y = point.y,
        action = "Off Road",
        speed = 0,
        type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

local slots = {}
for index = 1, config.troopsPerSide do
    slots[#slots + 1] = {
        name = string.format("Perma Battle Blue %02d", index),
        country = config.blueCountry,
        unitType = config.blueType,
        area = config.blueSpawn,
        heading = math.atan2(dy, dx),
    }
    slots[#slots + 1] = {
        name = string.format("Perma Battle Red %02d", index),
        country = config.redCountry,
        unitType = config.redType,
        area = config.redSpawn,
        heading = math.atan2(-dy, -dx),
    }
end

local function spawnPoint(slot)
    local radius = slot.area.radius
    for _ = 1, 100 do
        local distance = radius * math.sqrt(math.random())
        local angle = 2 * math.pi * math.random()
        local point = {
            x = slot.area.x + distance * math.cos(angle),
            y = slot.area.y + distance * math.sin(angle),
        }
        local clear = true
        for _, other in ipairs(slots) do
            if other ~= slot and other.area == slot.area and other.point then
                local px = point.x - other.point.x
                local py = point.y - other.point.y
                if px * px + py * py < config.minSpacing * config.minSpacing then
                    clear = false
                    break
                end
            end
        end
        if clear then
            return point
        end
    end
    return nil
end

local function spawn(slot)
    -- Clear a surviving group shell (or an older copy when re-running the script).
    local old = Group.getByName(slot.name)
    if old and old:isExist() then
        old:destroy()
    end

    local point = spawnPoint(slot)
    if not point then
        env.warning("[perma-battle] no free spawn point: " .. slot.name)
        return
    end
    local group = coalition.addGroup(slot.country, Group.Category.GROUND, {
        name = slot.name,
        task = "Ground Nothing",
        units = {
            {
                name = slot.name .. " Unit",
                type = slot.unitType,
                x = point.x,
                y = point.y,
                heading = slot.heading,
                skill = "Excellent",
            },
        },
        route = { points = { waypoint(point) } },
    })
    if not group then
        env.warning("[perma-battle] spawn failed: " .. slot.name)
        return
    end

    local controller = group:getController()
    controller:setOption(AI.Option.Ground.id.ROE, AI.Option.Ground.val.ROE.OPEN_FIRE)
    controller:setOption(AI.Option.Ground.id.ALARM_STATE, AI.Option.Ground.val.ALARM_STATE.RED)
    slot.point = point
    slot.lostAt = nil
    slot.graceUntil = timer.getTime() + config.checkInterval
end

local function checkSlots(_, now)
    for _, slot in ipairs(slots) do
        local group = Group.getByName(slot.name)
        local unit = group and group:isExist() and group:getUnit(1)
        local alive = unit and unit:isExist() and unit:getLife() > 0
        if alive then
            slot.lostAt = nil
        elseif now >= (slot.graceUntil or 0) then
            if not slot.lostAt then
                slot.lostAt = now
            elseif now - slot.lostAt >= config.respawnDelay then
                spawn(slot)
            end
        end
    end
    return now + config.checkInterval
end

-- Re-running the file replaces the previous loop and its groups cleanly.
if _G.permaBattleTimer then
    timer.removeFunction(_G.permaBattleTimer)
end
for _, slot in ipairs(slots) do
    spawn(slot)
end
_G.permaBattleTimer = timer.scheduleFunction(checkSlots, nil, timer.getTime() + config.checkInterval)
env.info(string.format("[perma-battle] running: %d soldiers per side", config.troopsPerSide))
