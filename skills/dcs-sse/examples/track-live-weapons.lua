-- Displays live and completed weapons in mission scripting/SSE.
-- The last confirmed position is retained. The estimated position projects the
-- last velocity for at most one update interval and is not an observed impact.

local updateInterval = 0.1
local displayDuration = 2
local logSamples = false
local logPrefix = "[weapon-tracker] "

liveWeaponTracker = liveWeaponTracker or {
    generation = 0,
    handler = nil,
    live = {},
    recent = {},
    known = {},
    nextId = 1,
}

local tracker = liveWeaponTracker
tracker.generation = tracker.generation + 1
tracker.live = {}
tracker.recent = {}
tracker.known = {}
tracker.nextId = 1
local generation = tracker.generation

if tracker.handler then
    world.removeEventHandler(tracker.handler)
end

local function log(message)
    env.info(logPrefix .. message)
end

local function safeCall(method, object)
    if not method or not object then return nil end
    local ok, value = pcall(method, object)
    if not ok then return nil end
    return value
end

local function objectName(object)
    return safeCall(Object.getName, object)
        or safeCall(Object.getTypeName, object)
        or "n/a"
end

local function vec3String(point)
    if not point then return "n/a" end
    return string.format("%.0f/%.0f/%.0f", point.x, point.y, point.z)
end

local function speed(velocity)
    if not velocity then return nil end
    return math.sqrt(
        velocity.x * velocity.x
        + velocity.y * velocity.y
        + velocity.z * velocity.z
    )
end

local function sample(item, now, weapon)
    weapon = weapon or item.weapon
    local point = safeCall(Object.getPoint, weapon)
    local velocity = safeCall(Object.getVelocity, weapon)

    if point then
        item.previousPoint = item.lastPoint
        item.lastPoint = point
        item.lastSeen = now
    end
    if velocity then
        item.lastVelocity = velocity
    end

    if logSamples and point then
        log(string.format(
            "sample id=%d type=%s pos=%s speed=%.1f",
            item.id,
            item.typeName,
            vec3String(point),
            speed(velocity) or 0
        ))
    end
    return point ~= nil
end

local function pointDistanceSquared(a, b)
    if not a or not b then return nil end
    local dx = a.x - b.x
    local dy = a.y - b.y
    local dz = a.z - b.z
    return dx * dx + dy * dy + dz * dz
end

local function findWeaponForHit(weapon, now)
    local direct = tracker.known[weapon]
    if direct then return direct end

    local point = safeCall(Object.getPoint, weapon)
    local typeName = safeCall(Object.getTypeName, weapon)
    local launcherName = objectName(safeCall(Weapon.getLauncher, weapon))
    local best
    local bestDistanceSquared

    local function consider(item)
        if item.typeName ~= typeName or item.launcherName ~= launcherName then return end
        local distanceSquared = pointDistanceSquared(point, item.lastPoint)
        if distanceSquared and distanceSquared <= 500 * 500
            and (not bestDistanceSquared or distanceSquared < bestDistanceSquared)
        then
            best = item
            bestDistanceSquared = distanceSquared
        end
    end

    for _, item in pairs(tracker.live) do
        consider(item)
    end
    for _, item in pairs(tracker.recent) do
        if now - item.finishedAt <= 1 then
            consider(item)
        end
    end
    return best
end

local function trackWeapon(weapon, source, now)
    if not weapon then return nil end

    local item = tracker.known[weapon]
    if item then return item end

    item = {
        id = tracker.nextId,
        weapon = weapon,
        typeName = safeCall(Object.getTypeName, weapon) or "unknown",
        launcherName = objectName(safeCall(Weapon.getLauncher, weapon)),
        source = source,
        firstSeen = now,
        lastSeen = now,
        terminalReason = nil,
        targetName = nil,
    }
    tracker.nextId = tracker.nextId + 1
    tracker.known[weapon] = item
    tracker.live[weapon] = item
    sample(item, now)

    log(string.format(
        "start id=%d type=%s source=%s launcher=%s pos=%s",
        item.id,
        item.typeName,
        source,
        item.launcherName,
        vec3String(item.lastPoint)
    ))
    return item
end

local function finishWeapon(weapon, item, now, reason)
    local elapsed = now - (item.lastSeen or now)
    if elapsed < 0 then elapsed = 0 end
    if elapsed > updateInterval then elapsed = updateInterval end

    local estimatedPoint
    if not item.terminalPointFromEvent and item.lastPoint and item.lastVelocity then
        estimatedPoint = {
            x = item.lastPoint.x + item.lastVelocity.x * elapsed,
            y = item.lastPoint.y + item.lastVelocity.y * elapsed,
            z = item.lastPoint.z + item.lastVelocity.z * elapsed,
        }
    end

    item.finishedAt = now
    item.reason = reason or item.terminalReason or "disappeared"
    item.estimatedPoint = estimatedPoint
    tracker.live[weapon] = nil
    tracker.recent[#tracker.recent + 1] = item

    log(string.format(
        "finish id=%d type=%s reason=%s target=%s last=%s estimated=%s lifetime=%.1f",
        item.id,
        item.typeName,
        item.reason,
        item.targetName or "n/a",
        vec3String(item.lastPoint),
        vec3String(item.estimatedPoint),
        now - item.firstSeen
    ))
end

local function update(_, now)
    if generation ~= tracker.generation then return nil end

    local liveItems = {}
    for weapon, item in pairs(tracker.live) do
        local exists = safeCall(Object.isExist, weapon)
        if exists then
            sample(item, now)
            liveItems[#liveItems + 1] = item
        else
            finishWeapon(weapon, item, now)
        end
    end

    local recentItems = tracker.recent

    table.sort(liveItems, function(a, b) return a.id < b.id end)
    table.sort(recentItems, function(a, b) return a.id < b.id end)

    local lines = {
        string.format(
            "WEAPON TRACKER t=%.1f live=%d ended=%d",
            now,
            #liveItems,
            #recentItems
        ),
    }

    for _, item in ipairs(liveItems) do
        lines[#lines + 1] = string.format(
            "#%d LIVE %s p=%s v=%.0f t=%.1f",
            item.id,
            item.typeName,
            vec3String(item.lastPoint),
            speed(item.lastVelocity) or 0,
            now - item.firstSeen
        )
    end

    for _, item in ipairs(recentItems) do
        local reason = item.reason
        if item.hitCount and item.hitCount > 1 then
            reason = string.format("%s x%d", reason, item.hitCount)
        end
        if item.estimatedPoint then
            lines[#lines + 1] = string.format(
                "#%d END %s (%s) p=%s est=%s t=%.1f",
                item.id,
                item.typeName,
                reason,
                vec3String(item.lastPoint),
                vec3String(item.estimatedPoint),
                now - item.finishedAt
            )
        else
            lines[#lines + 1] = string.format(
                "#%d END %s (%s) p=%s t=%.1f",
                item.id,
                item.typeName,
                reason,
                vec3String(item.lastPoint),
                now - item.finishedAt
            )
        end
    end

    trigger.action.outText(table.concat(lines, "\n"), displayDuration, true)
    return now + updateInterval
end

local handler = {}

function handler:onEvent(event)
    if not event or not event.id then return end

    local now = event.time or timer.getTime()
    if event.id == world.event.S_EVENT_SHOT and event.weapon then
        trackWeapon(event.weapon, "shot", now)
    elseif event.id == world.event.S_EVENT_WEAPON_ADD and event.weapon then
        trackWeapon(event.weapon, "weapon-add", now)
    elseif event.id == world.event.S_EVENT_WEAPON_DROP and event.weapon then
        trackWeapon(event.weapon, "weapon-drop", now)
    elseif event.id == world.event.S_EVENT_HIT and event.weapon then
        local item = findWeaponForHit(event.weapon, now)
        if item then
            -- A final point can remain readable during the callback even if the
            -- weapon becomes invalid immediately afterward.
            if sample(item, now, event.weapon) then
                item.terminalPointFromEvent = true
                item.estimatedPoint = nil
            end
            item.terminalReason = "hit"
            item.hitCount = (item.hitCount or 0) + 1
            item.targetName = objectName(event.target)
            if item.finishedAt then
                item.reason = "hit"
                item.estimatedPoint = nil
            end
        else
            log("unmatched hit type=" .. (safeCall(Object.getTypeName, event.weapon) or "unknown"))
        end
    end
end

tracker.handler = handler
world.addEventHandler(handler)
timer.scheduleFunction(update, nil, timer.getTime() + updateInterval)

log(string.format("started interval=%.2f display=%.1f", updateInterval, displayDuration))
