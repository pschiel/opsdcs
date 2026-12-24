-- Super Heavy flight program helper (SSE, single player only).
-- Spawns the player's booster, gives its flight program a target, starts program phases and reports
-- phase changes. The program (Cockpit/Scripts/Systems/FlightPrograms/<name>.lua, chosen in device_init.lua) runs in the booster's
-- cockpit; the SSE reaches its cockpit params through the SP export-state bridge.
--
-- Load once per mission, e.g. trigger MISSION START -> DO SCRIPT (lfs needs a desanitized
-- MissionScripting.lua):
--   dofile(lfs.writedir() .. "Mods/aircraft/spacex/Scripts/superheavy.lua")
--
-- Positions are world x (north) / z (east) in m, headings in degrees.
--   SuperHeavy.spawn{ x =, z =, agl =, hdg =, speed =, ship =, fuel = }
--       Player booster, replacing the current player aircraft. agl nil: on the ground (on a launch
--       mount if one stands there); else an air start with the origin (18 m above the exits) agl m above the ground,
--       speed m/s along hdg.
--       Then switches to the F2 view.
--   SuperHeavy.setTarget{ kind = "land" | "catch", x =, z =, y =, ground_y =, hdg = }
--       Where the program ends: land = touchdown with the booster origin (originHeight above the
--       engine exits) at y (default: ground height + originHeight); catch = rest point of
--       the catch (Mechazilla.catch). ground_y: height the return
--       guidance works to (default y). setTarget(nil) clears it.
--   SuperHeavy.start("auto" | "countdown" | "coast" | "landing" | "final")
--       auto: on the ground the full flight from the countdown, in the air the return from coast.
--       The return starts need a target; the program moves on through the phases from there.
--   SuperHeavy.hover{ x =, y =, z =, hdg = }
--       EFM hold at the point (booster origin, y absolute); hdg nil keeps the current heading. Leave
--       it with another start, e.g. setTarget + start("final").
--   SuperHeavy.abort()                 hands control back to the pilot
--   SuperHeavy.plan{ separation = { x =, z = } | { zone = "name" } | false, apogee =, reserve = }
--       Read at the countdown. separation: where the ship separates (the ascent heads there, MECO when
--       it is reached); default: the nearest trigger zone named "SuperHeavy Separation..." within
--       300 km of the booster; false: none (ascent along the booster heading, MECO at the reserve).
--       apogee: booster alone, lowest apogee above the launch point (m, default 10000).
--       reserve: fuel at MECO (kg, default 600000). A booster without the ship flies to its target:
--       it heads there and cuts off when its impact point reaches it.
--   SuperHeavy.onPhase["final"] = function(phase, old) end
--   SuperHeavy.listeners[#SuperHeavy.listeners + 1] = function(phase, old) end
--
-- Phases: manual, countdown, ignition, ascent, meco, staging, flip, boostback, coast, landing,
-- final, done (touchdown), hover, catch_close (arms close), caught; "lost" (helper only: crash or
-- destroyed, logged as "booster lost").
-- Mechazilla pad and catch targets and the chopsticks: Scripts/mechazilla.lua.

if SuperHeavy and SuperHeavy.stop then SuperHeavy.stop() end

SuperHeavy = {
    interval = 0.25,       -- poll period, s
    type = "SuperHeavy",
    originHeight = 18.0,   -- m: model origin above the engine exits
    shipStore = "{OPS_SUPERHEAVY_SHIP25_TANK}",
    country = country.id.USA,
    launchFuel = 3400000,  -- kg, default for ground spawns
    returnFuel = 300000,   -- kg, default for air spawns (about the reserve at the return)
    target = nil,
    flightPlan = {},       -- SuperHeavy.plan
    separationZone = "SuperHeavy Separation", -- name prefix of the default separation zones
    separationRange = 300000, -- m; default zones farther from the booster are ignored
    phase = nil,
    onPhase = {},
    listeners = {},
    running = true,
    seq = 0,               -- last start request number
    pending = nil,         -- start request not yet confirmed by the program
    spawned = 0,
}

local S = SuperHeavy
local VIEW_AIR = 8         -- iCommandViewAir (F2)

function S.log(text)
    env.info("[superheavy] " .. text)
end

local function export(code)
    return net.dostring_in("export", code)
end

-- Sets cockpit params: values = { NAME = number or string }.
local function setParams(values)
    local parts = { "local function s(n, v) get_param_handle(n):set(v) end" }
    for name, v in pairs(values) do
        if type(v) == "string" then
            parts[#parts + 1] = string.format("s(%q, %q)", name, v)
        else
            parts[#parts + 1] = string.format("s(%q, %.6f)", name, v)
        end
    end
    parts[#parts + 1] = "return true"
    export(table.concat(parts, " "))
end

local function getParam(name)
    local value = export(string.format("local h = get_param_handle(%q) return h and h:get() or ''", name))
    if value == nil or value == "" then return nil end
    return value
end

-- Written every poll: the cockpit params are recreated with each new cockpit (spawn, restart).
local function writeTarget()
    local t = S.target
    if t then
        setParams({
            SH_TARGET = t.kind == "catch" and 2 or 1,
            SH_TARGET_X = t.x, SH_TARGET_Y = t.y, SH_TARGET_Z = t.z,
            SH_TARGET_GROUND_Y = t.ground_y, SH_TARGET_HDG = math.rad(t.hdg),
        })
    else
        setParams({ SH_TARGET = 0 })
    end
end

-- Separation point of the plan: given point or zone, else the nearest default zone, or nil.
local function separationPoint()
    local sep = S.flightPlan.separation
    if sep == false then return nil end
    if sep and sep.zone then
        local z = trigger.misc.getZone(sep.zone)
        if not z then
            S.log("separation zone not found: " .. sep.zone)
            return nil
        end
        return { x = z.point.x, z = z.point.z }
    end
    if sep then return sep end
    local player = world.getPlayer()
    local p = player and player:isExist() and player:getPoint()
    if not p then return nil end
    local best, bestDist
    for _, zone in pairs((env.mission.triggers or {}).zones or {}) do
        if type(zone.name) == "string" and zone.name:sub(1, #S.separationZone) == S.separationZone then
            local z = trigger.misc.getZone(zone.name)
            if z then
                local d = math.sqrt((z.point.x - p.x) ^ 2 + (z.point.z - p.z) ^ 2)
                if d <= S.separationRange and (not bestDist or d < bestDist) then
                    best, bestDist = { x = z.point.x, z = z.point.z, zone = zone.name }, d
                end
            end
        end
    end
    return best
end

-- Written every poll, like the target.
local function writePlan()
    local sep = separationPoint()
    setParams({
        SH_PLAN_SEP = sep and 1 or 0, SH_PLAN_SEP_X = sep and sep.x or 0, SH_PLAN_SEP_Z = sep and sep.z or 0,
        SH_PLAN_APOGEE = S.flightPlan.apogee or 0, SH_PLAN_RESERVE = S.flightPlan.reserve or 0,
    })
end

function S.plan(p)
    S.flightPlan = p or {}
    local sep = separationPoint()
    S.log("plan: separation " .. (sep and string.format("(%.0f, %.0f)%s", sep.x, sep.z,
        sep.zone and " zone " .. sep.zone or "") or "none") .. ", apogee " .. tostring(S.flightPlan.apogee)
        .. ", reserve " .. tostring(S.flightPlan.reserve))
    writePlan()
end

local function writeStart()
    local p = S.pending
    if not p then return end
    local values = { SH_START_SEQ = p.seq, SH_START_PHASE = p.name }
    if p.point then
        values.SH_HOVER_X, values.SH_HOVER_Y, values.SH_HOVER_Z = p.point.x, p.point.y, p.point.z
        values.SH_HOVER_HDG = p.point.hdg and math.rad(p.point.hdg) or -999
    end
    setParams(values)
end

function S.setTarget(t)
    if t == nil then
        S.target = nil
        S.log("target cleared")
    else
        local y = t.y or land.getHeight({ x = t.x, y = t.z }) + S.originHeight
        S.target = { kind = t.kind or "land", x = t.x, y = y, z = t.z, ground_y = t.ground_y or y,
            hdg = t.hdg or 0, tower = t.tower }
        S.log(string.format("target %s (%.1f, %.1f, %.1f) ground_y %.1f hdg %.1f", S.target.kind,
            S.target.x, S.target.y, S.target.z, S.target.ground_y, S.target.hdg))
    end
    writeTarget()
end

function S.start(name, point)
    S.seq = S.seq + 1
    S.pending = { seq = S.seq, name = name, point = point }
    S.log("start " .. name .. " (request " .. S.seq .. ")")
    writeTarget()
    writePlan()
    writeStart()
end

function S.hover(point)
    S.start("hover", point)
end

function S.abort()
    S.start("abort")
end

function S.spawn(o)
    o = o or {}
    S.spawned = S.spawned + 1
    local name = o.name or ("Super Heavy " .. S.spawned)
    local ground = land.getHeight({ x = o.x, y = o.z })
    local air = o.agl ~= nil
    local point = {
        x = o.x, y = o.z, alt_type = "BARO",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
    if air then
        point.alt, point.speed = ground + o.agl, o.speed or 0
        point.type, point.action = "Turning Point", "Turning Point"
    else
        point.alt, point.speed = ground, 0
        point.type, point.action = "TakeOffGroundHot", "From Ground Area Hot"
    end
    coalition.addGroup(S.country, Group.Category.AIRPLANE, {
        name = name,
        task = "Nothing",
        route = { points = { point } },
        units = { {
            name = name, type = S.type, skill = "Player",
            x = o.x, y = o.z, alt = point.alt, alt_type = "BARO", speed = point.speed,
            heading = math.rad(o.hdg or 0),
            payload = {
                pylons = o.ship and { [1] = { CLSID = S.shipStore } } or {},
                fuel = o.fuel or (air and S.returnFuel or S.launchFuel), flare = 0, chaff = 0, gun = 100,
            },
        } },
    })
    -- New cockpit: requests for the previous booster are dropped.
    S.pending, S.phase, S.lostName = nil, nil, nil
    S.log(string.format("spawned %s at (%.0f, %.0f) %s hdg %.0f", name, o.x, o.z,
        air and string.format("%.0f m AGL, %.0f m/s", o.agl, point.speed) or "on the ground", o.hdg or 0))
    timer.scheduleFunction(function()
        export("LoSetCommand(" .. VIEW_AIR .. ") return true")
        return nil
    end, nil, timer.getTime() + 0.5)
    return name
end

local function poll(_, time)
    if not S.running then return nil end
    local ok, err = pcall(function()
        local player = world.getPlayer()
        if not (player and player:isExist() and player:getTypeName() == S.type) then return end
        writeTarget()
        writePlan()
        if S.pending then
            if tonumber(getParam("SH_START_ACK")) == S.pending.seq then
                S.log("start " .. S.pending.name .. " confirmed")
                S.pending = nil
            else
                writeStart()
            end
        end
        local phase = getParam("SH_PHASE")
        if phase and phase ~= S.phase then
            local old = S.phase
            S.phase = phase
            S.log("phase " .. tostring(old) .. " -> " .. phase)
            local handler = S.onPhase[phase]
            if handler then pcall(handler, phase, old) end
            for _, listener in ipairs(S.listeners) do pcall(listener, phase, old) end
        end
    end)
    if not ok then S.log("poll error: " .. tostring(err)) end
    return time + S.interval
end

-- Lost booster (crash, destroyed): phase "lost" for the listeners, once per booster.
local LOST_EVENTS = {
    [world.event.S_EVENT_CRASH] = "crash", [world.event.S_EVENT_DEAD] = "dead",
    [world.event.S_EVENT_PILOT_DEAD] = "pilot dead", [world.event.S_EVENT_UNIT_LOST] = "unit lost",
}
S.lostHandler = {}
function S.lostHandler:onEvent(e)
    local reason = LOST_EVENTS[e.id]
    local u = e.initiator
    if not (reason and u and u.getTypeName and u:getTypeName() == S.type) then return end
    local name = u.getName and u:getName() or "?"
    if S.lostName == name then return end
    S.lostName = name
    S.log("booster lost: " .. name .. " (" .. reason .. ") in phase " .. tostring(S.phase))
    local old = S.phase
    S.phase = "lost"
    for _, listener in ipairs(S.listeners) do pcall(listener, "lost", old) end
end
world.addEventHandler(S.lostHandler)

function S.stop()
    S.running = false
    world.removeEventHandler(S.lostHandler)
end

-- Request numbers continue above any left in the cockpit params, so a new request never matches
-- an old confirmation.
S.seq = math.max(tonumber(getParam("SH_START_SEQ")) or 0, tonumber(getParam("SH_START_ACK")) or 0)
timer.scheduleFunction(poll, nil, timer.getTime() + S.interval)
S.log("helper loaded")
