-- Pause the simulation (DCS.setPause) when an exported ballistic object comes within
-- pauseDistanceMeters of targetUnitName. Temporary single-player debugging hook: it scans
-- exported units and ballistic objects every frame, so disable it when the test is complete.
-- Copy into Saved Games/DCS/Scripts/Hooks/ and restart DCS.

local targetUnitName = "Aerial-1-1"
local pauseDistanceMeters = 2
local disappearanceFallbackDistanceMeters = 100

local tracker = {
    armed = false,
    weapons = {},
}

local function getPoint(object)
    return object.PositionAsMatrix and object.PositionAsMatrix.p or object.Position
end

local function findTargetPoint()
    for _, object in pairs(Export.LoGetWorldObjects("units") or {}) do
        if object.UnitName == targetUnitName then return getPoint(object) end
    end
end

local function distance(a, b)
    local dx = a.x - b.x
    local dy = a.y - b.y
    local dz = a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function pause(reason)
    tracker.armed = false
    DCS.setPause(true)
    log.write("weapon-proximity-pause", log.INFO, reason)
end

local callbacks = {}

function callbacks.onMissionLoadEnd()
    tracker.weapons = {}
    tracker.armed = true
end

function callbacks.onSimulationStop()
    tracker.weapons = {}
    tracker.armed = false
end

function callbacks.onSimulationFrame()
    if not tracker.armed then return end

    local targetPoint = findTargetPoint()
    if not targetPoint then
        tracker.weapons = {}
        return
    end

    local currentWeapons = {}
    for objectId, weapon in pairs(Export.LoGetWorldObjects("ballistic") or {}) do
        local weaponPoint = getPoint(weapon)
        if weaponPoint then
            local id = objectId
            local currentDistance = distance(weaponPoint, targetPoint)
            local record = tracker.weapons[id] or { closestDistance = math.huge }
            record.closestDistance = math.min(record.closestDistance, currentDistance)
            currentWeapons[id] = record

            if currentDistance <= pauseDistanceMeters then
                pause(string.format("weapon %s reached %.2f m from %s", tostring(id), currentDistance, targetUnitName))
                return
            end
        end
    end

    -- A projectile can disappear on impact between frames. Bound this fallback
    -- to weapons that were already near the target to avoid unrelated despawns.
    for id, record in pairs(tracker.weapons) do
        if not currentWeapons[id] and record.closestDistance <= disappearanceFallbackDistanceMeters then
            pause(string.format("nearby weapon %s disappeared after reaching %.2f m", tostring(id), record.closestDistance))
            return
        end
    end

    tracker.weapons = currentWeapons
end

DCS.setUserCallbacks(callbacks)
