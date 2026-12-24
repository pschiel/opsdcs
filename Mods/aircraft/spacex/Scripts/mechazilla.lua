-- Mechazilla mission helper (SSE, single player only): flight program targets at a
-- Mechazilla_Tower, and its chopsticks driven by the booster's program phases.
-- Loads Scripts/superheavy.lua (SuperHeavy) first if it is missing; load this file after it.
--
-- Load once per mission, e.g. trigger MISSION START -> DO SCRIPT (lfs needs a desanitized
-- MissionScripting.lua):
--   dofile(lfs.writedir() .. "Mods/aircraft/spacex/Scripts/mechazilla.lua")
--
--   Mechazilla.nearest(point)  nearest tower within towerRange of point (default: the player; without a
--                              player any tower), or nil
--   Mechazilla.pad(tower)      land target: booster origin on the launch mount
--   Mechazilla.catch(tower)    catch target: pins on the closed rails; the return guidance works to
--                              the launch mount height
--   Mechazilla.spawnPoint(tower)  { x, z, hdg } for SuperHeavy.spawn on the launch mount
--   e.g. SuperHeavy.setTarget(Mechazilla.catch(Mechazilla.nearest()))
--
-- Chopsticks (tower alarm state): RED = open, GREEN = closed; one move takes 8 s.
--   countdown: the tower next to the booster opens (launch clearance)
--   coast, landing, final, hover with a catch target: its tower opens
--   catch_close: the catch target's tower closes; done: an open tower closes
-- Launch blast: from ignition until the booster climbs above LAUNCH_BLAST_STOP_AGL, explosions go
-- off underground below it (shake, dust, fire). Mechazilla.launchBlast() starts it by hand.

if not SuperHeavy then dofile(lfs.writedir() .. "Mods/aircraft/spacex/Scripts/superheavy.lua") end

local LAUNCH_BLAST_RATE_MIN = 4     -- explosions per second, lower bound
local LAUNCH_BLAST_RATE_MAX = 6     -- explosions per second, upper bound (random in between)
local LAUNCH_BLAST_DEPTH = -15      -- m relative to the ground below the booster (negative = underground)
local LAUNCH_BLAST_POWER = 50       -- trigger.action.explosion power
local LAUNCH_BLAST_STOP_AGL = 70    -- m; explosions stop once the booster is this high above the ground
local LAUNCH_BLAST_MAX_TIME = 20    -- s; safety stop if the booster never gets that high (abort)
local LAUNCH_BLAST_RADIUS_RATE = 2  -- m/s; explosions scatter within a radius growing this fast (10: 20 m after 2 s)

Mechazilla = {
    towerType = "Mechazilla_Tower",
    towerRange = 2000,     -- m; nearest() searches this far
    -- Geometry in the tower frame (Mechazilla_Tower.edm, lift arg 0, Mechazilla.lua): booster axis
    -- this far ahead of the tower origin (tower +X); booster origin (18 m above its engine
    -- exits) on the launch mount this high above the tower origin (mount deck 19.97 m);
    -- rail top above the tower origin; catch-pin bottom above the booster origin (65.18 m above the exits).
    catchForward = 27.94,
    catchLateral = 0.0,    -- m toward tower +Z (DCS right)
    padHeight = 19.97 + 18.0,
    railTop = 124.59,
    pinBottom = 65.18 - 18.0,
    open = {},             -- tower name -> true while RED
}

local M = Mechazilla
local ALARM = AI.Option.Ground.val.ALARM_STATE

function M.log(text)
    env.info("[mechazilla] " .. text)
end

-- RED opens the chopsticks, GREEN closes them (tower alarm_state = arg 1).
function M.setTower(tower, open)
    if not (tower and tower:isExist()) then return end
    if (M.open[tower:getName()] or false) == open then return end
    tower:getGroup():getController():setOption(AI.Option.Ground.id.ALARM_STATE,
        open and ALARM.RED or ALARM.GREEN)
    M.open[tower:getName()] = open or nil
    M.log((open and "RED (open) " or "GREEN (closed) ") .. tower:getName())
end

function M.nearest(point)
    if not point then
        local player = world.getPlayer()
        point = player and player:isExist() and player:getPoint() or nil
    end
    local best, bestDist
    for side = 0, 2 do
        for _, group in ipairs(coalition.getGroups(side, Group.Category.GROUND)) do
            for _, unit in ipairs(group:getUnits()) do
                if unit:getTypeName() == M.towerType then
                    if not point then return unit end -- no player: any tower
                    local p = unit:getPoint()
                    local d = math.sqrt((p.x - point.x) ^ 2 + (p.z - point.z) ^ 2)
                    if d <= M.towerRange and (not bestDist or d < bestDist) then
                        best, bestDist = unit, d
                    end
                end
            end
        end
    end
    return best
end

-- World point in the tower frame: forward along tower +X, lateral along +Z, up from the tower origin.
local function towerPoint(tower, forward, lateral, up)
    local p = tower:getPosition()
    return {
        x = p.p.x + p.x.x * forward + p.z.x * lateral,
        y = p.p.y + up,
        z = p.p.z + p.x.z * forward + p.z.z * lateral,
        hdg = math.deg(math.atan2(p.x.z, p.x.x)),
    }
end

function M.pad(tower)
    local p = towerPoint(tower, M.catchForward, M.catchLateral, M.padHeight)
    return { kind = "land", x = p.x, y = p.y, z = p.z, hdg = p.hdg, tower = tower:getName() }
end

function M.catch(tower)
    local p = towerPoint(tower, M.catchForward, M.catchLateral, M.railTop - M.pinBottom)
    return { kind = "catch", x = p.x, y = p.y, z = p.z, hdg = p.hdg, tower = tower:getName(),
        ground_y = tower:getPoint().y + M.padHeight }
end

function M.spawnPoint(tower)
    local p = towerPoint(tower, M.catchForward, M.catchLateral, 0)
    return { x = p.x, z = p.z, hdg = p.hdg }
end

-- Underground explosions below the player's booster until it is high enough.
function M.launchBlast()
    if M.blastActive then return end
    M.blastActive = true
    local started = timer.getTime()
    local manualStart = SuperHeavy.phase == nil or SuperHeavy.phase == "manual"
    M.log("launch blast on")
    local function boom(_, time)
        local booster = world.getPlayer()
        local p = booster and booster:isExist() and booster:getPoint()
        local agl = p and p.y - SuperHeavy.originHeight - land.getHeight({ x = p.x, y = p.z }) -- engine exits
        if not (p and agl < LAUNCH_BLAST_STOP_AGL and (manualStart or SuperHeavy.phase ~= "manual"))
            or time - started > LAUNCH_BLAST_MAX_TIME then
            M.blastActive = false
            M.log(string.format("launch blast off (agl %s)", agl and string.format("%.0f m", agl) or "-"))
            return nil
        end
        -- Random point, evenly spread over a disc around the booster whose radius grows with time
        local radius = LAUNCH_BLAST_RADIUS_RATE * (time - started) * math.sqrt(math.random())
        local angle = math.random() * 2 * math.pi
        local x, z = p.x + radius * math.cos(angle), p.z + radius * math.sin(angle)
        trigger.action.explosion({ x = x, y = land.getHeight({ x = x, y = z }) + LAUNCH_BLAST_DEPTH, z = z },
            LAUNCH_BLAST_POWER)
        local rate = LAUNCH_BLAST_RATE_MIN + math.random() * (LAUNCH_BLAST_RATE_MAX - LAUNCH_BLAST_RATE_MIN)
        return time + 1 / rate
    end
    timer.scheduleFunction(boom, nil, timer.getTime() + 0.01)
end

-- Tower of the current catch target, or nil.
local function catchTower()
    local t = SuperHeavy.target
    if t and t.kind == "catch" and t.tower then return Unit.getByName(t.tower) end
    return nil
end

local RETURN_PHASE = { coast = true, landing = true, final = true, hover = true }

SuperHeavy.listeners[#SuperHeavy.listeners + 1] = function(phase)
    if phase == "countdown" then
        M.setTower(M.nearest(), true)
    elseif phase == "ignition" then
        M.launchBlast()
    elseif RETURN_PHASE[phase] then
        M.setTower(catchTower(), true)
    elseif phase == "catch_close" then
        M.setTower(catchTower(), false)
    elseif phase == "done" then
        for name in pairs(M.open) do M.setTower(Unit.getByName(name), false) end
    end
end

M.log("helper loaded")
