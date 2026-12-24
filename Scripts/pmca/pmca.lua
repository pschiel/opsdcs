-- Poor Man's Combined Arms: command own-coalition AI groups with F10 map markers.
-- Load once per mission (ME: MISSION START -> DO SCRIPT FILE). No MIST/MOOSE needed.
-- Marker text: [who] <verb> [options]; write "help" in a marker for the syntax.
-- Reloading the file (e.g. through a DO SCRIPT) replaces the previous instance.

-- Settings ----------------------------------------------------------------------------------

local cfg = {
    -- Commands
    prefix = "",                -- required leading text for commands, e.g. "!" ("" = none)
    macros = {                  -- word = command it stands for; marker options are appended
        reloc = "move hold green then free red", -- SAM relocation
    },

    -- Map drawings and messages
    updateSeconds = 1,          -- order lines follow their groups at this interval
    lineType = 2,               -- order line: 1 solid, 2 dashed, 3 dotted, 4 dash-dot, 5 long dash, 6 double dash
    arriveDistance = { surface = 50, air = 500 }, -- meters; a move order's drawings go within this distance
    drawSeconds = 60,           -- drawings of fire missions and air strikes stay this long
    messageSeconds = 10,        -- on-screen time of replies

    -- Defaults for orders
    speedKmh = { ground = 40, ship = 30, helo = 200, plane = 700 },
    altitude = { helo = 150, plane = 3000 }, -- helo meters AGL, plane meters MSL
    minMoveDistance = 10,       -- meters; shorter moves do not visibly move units
    attackRadius = 1000,        -- meters; enemy search radius around an "attack" marker
    attackDetectedOnly = true,  -- only attack enemies the own coalition has detected
    fireRadius = 50,            -- meters; FireAtPoint spread when no rN is given
    engageRadius = 5000,        -- meters; "cas" zone radius
    cargoRadius = 500,          -- meters; infantry search radius around a "pickup" marker
    embarkZone = 200,           -- meters; troops wait for the transport within this radius of the marker
    pickupWaitSeconds = 900,    -- a pickup is given up when the troops have not gathered by then
    infoRadius = 3000,          -- meters; "info" search radius

    -- Debug
    debugEvents = true,         -- log every world event to dcs.log
    debugMarksOnScreen = false, -- also show marker events as on-screen text
    debugDrawToAll = true,      -- drawings visible to everyone (spectators), not only the coalition

    -- Internal
    fireWeaponType = 52613349374, -- FireAtPoint weapons: shells, rockets, guided, bombs (ME weaponTable masks)
    drawIdBase = 81000000,      -- ID range of pmca drawings, away from player marker IDs
}

-- Previous instance cleanup -------------------------------------------------------

if PMCA and PMCA.shutdown then pcall(PMCA.shutdown) end
PMCA = { cfg = cfg }

local orders = {}     -- groupName -> { token, drawIds, standingIdx }
local standing = {}   -- marker idx -> { side, text, groups = { name = true } }
local selection = {}  -- author key -> { groupName, ... }
local cargo = {}      -- transport groupName -> { infantry group ID, ... }
local pickups = {}    -- transport groupName -> pickup in progress (see updatePickups)
local removedByUs = {}
local nextDrawId = cfg.drawIdBase
local orderToken = 0
local artyRanges = nil

-- Utilities ---------------------------------------------------------------------------

local function log(text) env.info("[pmca] " .. text) end

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

local function split(s)
    local out = {}
    for token in s:gmatch("%S+") do out[#out + 1] = token end
    return out
end

local function dist2d(a, b)
    return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

local function km(meters) return string.format("%.1f km", meters / 1000) end

local function vec3At(x, z) return { x = x, y = land.getHeight({ x = x, y = z }), z = z } end

-- "*" matches any text, "?" one character; everything else is literal and case-insensitive.
local function globToPattern(glob)
    local p = glob:lower():gsub("[%^%$%(%)%%%.%[%]%+%-]", "%%%0"):gsub("%*", ".*"):gsub("%?", ".")
    return "^" .. p .. "$"
end

local function aliveUnits(group)
    local out = {}
    for _, u in ipairs(group:getUnits() or {}) do
        if u and u:isExist() and u:getLife() > 0 then out[#out + 1] = u end
    end
    return out
end

local function groupPoint(group)
    local u = aliveUnits(group)[1]
    return u and u:getPoint()
end

local function hasPlayer(group)
    for _, u in ipairs(aliveUnits(group)) do
        if u:getPlayerName() then return true end
    end
    return false
end

local kindByCategory = {
    [Group.Category.AIRPLANE] = "plane",
    [Group.Category.HELICOPTER] = "helo",
    [Group.Category.GROUND] = "ground",
    [Group.Category.SHIP] = "ship",
}

local function kindOf(group) return kindByCategory[group:getCategory()] or "other" end

local function isAir(kind) return kind == "plane" or kind == "helo" end

local function hasAttr(group, ...)
    local attrs = { ... }
    for _, u in ipairs(aliveUnits(group)) do
        for _, a in ipairs(attrs) do
            if u:hasAttribute(a) then return true end
        end
    end
    return false
end

-- Troops embarked in the group's units (Embarking task), 0 when none or unsupported.
local function troopsOnBoard(group)
    local n = 0
    for _, u in ipairs(aliveUnits(group)) do
        local ok, count = pcall(u.getDescentOnBoard, u)
        if ok and type(count) == "number" then n = n + count end
    end
    return n
end

-- False when every unit has speedMax 0 (towed launchers, emplaced guns, radars).
local function canMove(group)
    for _, u in ipairs(aliveUnits(group)) do
        if (u:getDesc().speedMax or 1) > 0 then return true end
    end
    return false
end

local function groupLabel(group)
    local units = aliveUnits(group)
    return string.format("%s (%s x%d)", group:getName(), units[1] and units[1]:getTypeName() or "?", #units)
end

-- Artillery min/max ranges from the GUI unit database (ThreatRangeMin/ThreatRange), mods included.
local function loadArtyRanges()
    if artyRanges then return artyRanges end
    artyRanges = {}
    local code = [[
local t = {}
for _, u in ipairs(db.Units.Cars.Car) do
  if (u.ThreatRange or 0) > 0 then
    for _, at in ipairs(u.attribute or {}) do
      if at == "Artillery" or at == "MLRS" then
        t[#t + 1] = u.type .. "\t" .. (u.ThreatRangeMin or 0) .. "\t" .. u.ThreatRange
        break
      end
    end
  end
end
return table.concat(t, "\n")
]]
    local ok, result = pcall(net.dostring_in, "gui", code)
    if ok and type(result) == "string" then
        for typeName, minR, maxR in result:gmatch("([^\t\n]+)\t([%d%.]+)\t([%d%.]+)") do
            artyRanges[typeName] = { tonumber(minR), tonumber(maxR) }
        end
    end
    local count = 0
    for _ in pairs(artyRanges) do count = count + 1 end
    log("artillery ranges loaded: " .. count .. " types")
    return artyRanges
end

-- Messages and drawings ---------------------------------------------------------------

-- pmca drawing IDs, also those of an earlier loaded instance.
local function isOwnDrawing(idx) return idx > cfg.drawIdBase and idx < cfg.drawIdBase + 10000000 end

local function drawSide(side) return cfg.debugDrawToAll and -1 or side end

local function newDrawId()
    nextDrawId = nextDrawId + 1
    return nextDrawId
end

local function sideColor(side, alpha)
    if side == coalition.side.RED then return { 1, 0.2, 0.2, alpha or 1 } end
    return { 0.1, 0.5, 1, alpha or 1 }
end

local function clearDrawings(ids)
    for _, id in ipairs(ids or {}) do trigger.action.removeMark(id) end
end

local function drawLine(ids, side, from, to)
    local id = newDrawId()
    trigger.action.lineToAll(drawSide(side), id, from, to, sideColor(side, 0.9), cfg.lineType, true)
    ids[#ids + 1] = id
    return id
end

local function drawCircle(ids, side, center, radius)
    local id = newDrawId()
    trigger.action.circleToAll(drawSide(side), id, center, radius, sideColor(side, 0.9), sideColor(side, 0.15), 1, true)
    ids[#ids + 1] = id
end

local function drawText(ids, side, point, text)
    local id = newDrawId()
    trigger.action.textToAll(drawSide(side), id, point, sideColor(side, 1), { 0, 0, 0, 0.35 }, 12, true, text)
    ids[#ids + 1] = id
    return id
end

-- Event names, for debug output.
local eventNames = {}
for name, id in pairs(world.event) do eventNames[id] = name end

-- Command parsing -----------------------------------------------------------------------

local formations = {
    offroad = "Off Road", off = "Off Road",
    road = "On Road", onroad = "On Road",
    rank = "Rank", line = "Rank",
    cone = "Cone", vee = "Vee", diamond = "Diamond",
    echl = "EchelonL", echelonl = "EchelonL",
    echr = "EchelonR", echelonr = "EchelonR",
}
local roeWords = { free = "free", ["return"] = "return", hold = "hold" }
local alarmWords = { red = "red", green = "green", auto = "auto" }

-- Class aliases: @name or @name:N (N nearest to the marker). Plural "s" is optional.
local classes = {
    all = function() return true end,
    ground = function(g, k) return k == "ground" end,
    air = function(g, k) return isAir(k) end,
    plane = function(g, k) return k == "plane" end,
    helo = function(g, k) return k == "helo" end,
    heli = function(g, k) return k == "helo" end,
    ship = function(g, k) return k == "ship" end,
    arty = function(g, k) return k == "ground" and hasAttr(g, "Artillery", "MLRS") end,
    mlrs = function(g, k) return k == "ground" and hasAttr(g, "MLRS") end,
    tank = function(g, k) return k == "ground" and hasAttr(g, "Tanks") end,
    ifv = function(g, k) return k == "ground" and hasAttr(g, "IFV") end,
    apc = function(g, k) return k == "ground" and hasAttr(g, "APC") end,
    armor = function(g, k) return k == "ground" and hasAttr(g, "Armored vehicles") end,
    inf = function(g, k) return k == "ground" and hasAttr(g, "Infantry") end,
    sam = function(g, k) return k == "ground" and hasAttr(g, "SAM elements", "SAM") end,
    aaa = function(g, k) return k == "ground" and hasAttr(g, "AAA") end,
    ad = function(g, k) return k == "ground" and hasAttr(g, "Air Defence") end,
    truck = function(g, k) return k == "ground" and hasAttr(g, "Trucks", "Unarmed vehicles") end,
}

local function classPredicate(name)
    return classes[name] or (name:sub(-1) == "s" and classes[name:sub(1, -2)]) or nil
end

local function ownGroups(side, includePlayers)
    local out = {}
    for _, g in ipairs(coalition.getGroups(side) or {}) do
        if g:isExist() and #aliveUnits(g) > 0 and (includePlayers or not hasPlayer(g)) then
            out[#out + 1] = g
        end
    end
    return out
end

-- Resolves "a1,arm*,@arty:2" to own-coalition groups. Returns groups (may be empty) and whether
-- any item could ever match (a known class or a name pattern hitting a group or unit).
local function resolveSelector(selector, side, pos, includePlayers)
    local all = ownGroups(side, includePlayers)
    local picked, seen, recognized = {}, {}, false
    local function add(g)
        if not seen[g:getName()] then
            seen[g:getName()] = true
            picked[#picked + 1] = g
        end
    end
    for item in selector:gmatch("[^,]+") do
        local className, count = item:match("^@([%a]+):?(%d*)$")
        if className then
            local pred = classPredicate(className)
            if pred then
                recognized = true
                local hits = {}
                for _, g in ipairs(all) do
                    if pred(g, kindOf(g)) then
                        local p = groupPoint(g)
                        hits[#hits + 1] = { g = g, d = (p and pos) and dist2d(p, pos) or 0 }
                    end
                end
                table.sort(hits, function(a, b) return a.d < b.d end)
                local n = tonumber(count) or #hits
                for i = 1, math.min(n, #hits) do add(hits[i].g) end
            end
        else
            -- Group names first; unit names only when no group name matches.
            local pattern = globToPattern(item)
            local groupHit = false
            for _, g in ipairs(all) do
                if g:getName():lower():match(pattern) then
                    groupHit, recognized = true, true
                    add(g)
                end
            end
            if not groupHit then
                for _, g in ipairs(all) do
                    for _, u in ipairs(aliveUnits(g)) do
                        if u:getName():lower():match(pattern) then
                            recognized = true
                            add(g)
                            break
                        end
                    end
                end
            end
        end
    end
    return picked, recognized
end

-- Parses option tokens. Returns opts table or nil, error text.
local function parseOptions(tokens, verb)
    local opts = { args = {}, arrival = {} }
    local target = opts
    for _, raw in ipairs(tokens) do
        local t = raw:lower()
        local key, value = t:match("^([%a]+)=(.+)$")
        local num, unit = t:match("^([%d%.]+)(%a*)$")
        if t == "then" then
            target = opts.arrival
        elseif key then
            if key == "speed" or key == "s" then target.speed = tonumber(value)
            elseif key == "alt" or key == "a" then target.alt = tonumber(value)
            elseif key == "r" or key == "radius" then target.radius = tonumber(value)
            elseif key == "n" or key == "rounds" then target.rounds = tonumber(value)
            elseif key == "roe" and roeWords[value] then target.roe = roeWords[value]
            elseif (key == "alarm" or key == "state") and alarmWords[value] then target.alarm = alarmWords[value]
            elseif (key == "form" or key == "formation") and formations[value] then target.formation = formations[value]
            elseif key == "range" then target.range = tonumber(value)
            elseif key == "airweapons" or key == "aw" then target.airWeapons = (value == "on" or value == "1" or value == "true")
            else return nil, "bad option '" .. raw .. "'" end
        elseif formations[t] then
            target.formation = formations[t]
        elseif roeWords[t] then
            target.roe = roeWords[t]
        elseif alarmWords[t] then
            target.alarm = alarmWords[t]
        elseif t:match("^%d+x$") then
            target.rounds = tonumber(t:sub(1, -2))
        elseif t:match("^r%d+$") then
            target.radius = tonumber(t:sub(2))
        elseif num and (unit == "m" or unit == "ft") then
            target.alt = tonumber(num) * (unit == "ft" and 0.3048 or 1)
        elseif num and (unit == "kmh" or unit == "kph") then
            target.speed = tonumber(num)
        elseif num and (unit == "kt" or unit == "kts") then
            target.speed = tonumber(num) * 1.852
        elseif num and unit == "mph" then
            target.speed = tonumber(num) * 1.609
        elseif num and unit == "" then
            if verb == "fire" or verb == "bomb" or verb == "strafe" then target.rounds = tonumber(num)
            else target.speed = tonumber(num) end
        else
            opts.args[#opts.args + 1] = raw
        end
    end
    return opts
end

-- AI options ------------------------------------------------------------------------------

local function optionSet(kind)
    if isAir(kind) then return AI.Option.Air end
    if kind == "ship" then return AI.Option.Naval end
    return AI.Option.Ground
end

-- Returns a list of { id, value } for the option words in opts that apply to this kind.
local function optionList(kind, opts)
    local list = {}
    local set = optionSet(kind)
    if opts.roe then
        local roe = set.val.ROE
        local values = isAir(kind)
            and { free = roe.WEAPON_FREE, ["return"] = roe.RETURN_FIRE, hold = roe.WEAPON_HOLD }
            or { free = roe.OPEN_FIRE, ["return"] = roe.RETURN_FIRE, hold = roe.WEAPON_HOLD }
        list[#list + 1] = { set.id.ROE, values[opts.roe] }
    end
    if kind == "ground" then
        local g = AI.Option.Ground
        if opts.alarm then
            local a = g.val.ALARM_STATE
            list[#list + 1] = { g.id.ALARM_STATE, ({ red = a.RED, green = a.GREEN, auto = a.AUTO })[opts.alarm] }
        end
        if opts.range then list[#list + 1] = { g.id.AC_ENGAGEMENT_RANGE_RESTRICTION, opts.range } end
        if opts.airWeapons ~= nil then list[#list + 1] = { g.id.ENGAGE_AIR_WEAPONS, opts.airWeapons } end
    end
    return list
end

local function applyOptions(group, kind, opts)
    local ctrl = group:getController()
    for _, o in ipairs(optionList(kind, opts)) do ctrl:setOption(o[1], o[2]) end
end

local function optionTasks(kind, opts)
    local tasks = {}
    for _, o in ipairs(optionList(kind, opts)) do
        tasks[#tasks + 1] = { id = "WrappedAction", params = { action = { id = "Option", params = { name = o[1], value = o[2] } } } }
    end
    return tasks
end

-- Routes ------------------------------------------------------------------------------------

local function speedFor(group, kind, opts)
    if opts.speed then return opts.speed / 3.6 end
    if isAir(kind) then
        local u = aliveUnits(group)[1]
        local v = u and u:getVelocity()
        local current = v and math.sqrt(v.x ^ 2 + v.y ^ 2 + v.z ^ 2) or 0
        if current > 30 then return current end
    end
    return cfg.speedKmh[kind] / 3.6
end

local function altFor(group, kind, opts)
    if kind == "helo" then return opts.alt or cfg.altitude.helo, "RADIO" end
    local u = aliveUnits(group)[1]
    if not opts.alt and u and u:inAir() then return u:getPoint().y, "BARO" end
    return opts.alt or cfg.altitude.plane, "BARO"
end

local function waypoint(group, kind, x, y, opts, tasks)
    local wp = {
        x = x, y = y, speed = speedFor(group, kind, opts), type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = tasks or {} } },
    }
    if kind == "ground" then
        wp.action = opts.formation or "Off Road"
    else
        wp.action = "Turning Point"
    end
    if isAir(kind) then wp.alt, wp.alt_type = altFor(group, kind, opts) end
    return wp
end

local function numbered(tasks)
    for i, t in ipairs(tasks) do
        t.number, t.enabled, t.auto = i, true, false
    end
    return tasks
end

-- WP0 at the group, WP1 at the destination carrying tasks.
local function routeTo(group, kind, dest, opts, tasks)
    local p = groupPoint(group)
    local route = { points = {
        waypoint(group, kind, p.x, p.z, opts),
        waypoint(group, kind, dest.x, dest.z, opts, numbered(tasks or {})),
    } }
    group:getController():setTask({ id = "Mission", params = { route = route } })
end

local function nearestAirbase(side, pos, helo)
    local best, bestD
    for _, ab in ipairs(world.getAirbases() or {}) do
        local desc = ab:getDesc()
        local cat = desc and desc.category
        local okCat = cat == Airbase.Category.AIRDROME or (helo and cat == Airbase.Category.HELIPAD)
        local abSide = ab:getCoalition()
        if okCat and (abSide == side or abSide == coalition.side.NEUTRAL) then
            local d = dist2d(ab:getPoint(), pos)
            if not bestD or d < bestD then best, bestD = ab, d end
        end
    end
    return best, bestD
end

local function landAt(group, kind, ab, opts)
    local p, ap = groupPoint(group), ab:getPoint()
    local last = waypoint(group, kind, ap.x, ap.z, opts)
    last.type, last.action, last.alt, last.alt_type = "Land", "Landing", 0, "BARO"
    if ab:getDesc().category == Airbase.Category.HELIPAD then last.helipadId = ab:getID()
    else last.airdromeId = ab:getID() end
    group:getController():setTask({ id = "Mission", params = { route = { points = {
        waypoint(group, kind, p.x, p.z, opts), last,
    } } } })
end

-- Enemy search ------------------------------------------------------------------------------

local function detectedEnemyUnits(side)
    local ids = {}
    for _, g in ipairs(coalition.getGroups(side) or {}) do
        local ok, targets = pcall(function() return g:getController():getDetectedTargets() end)
        if ok and targets then
            for _, t in ipairs(targets) do
                if t.object and t.object.getID then ids[t.object:getID()] = true end
            end
        end
    end
    return ids
end

-- Nearest enemy group (and its nearest unit) within radius of pos.
local function findEnemy(side, pos, radius)
    local enemy = side == coalition.side.RED and coalition.side.BLUE or coalition.side.RED
    local known = cfg.attackDetectedOnly and detectedEnemyUnits(side) or nil
    local best, bestUnit, bestD
    for _, g in ipairs(coalition.getGroups(enemy) or {}) do
        for _, u in ipairs(aliveUnits(g)) do
            local d = dist2d(u:getPoint(), pos)
            if d <= radius and (not known or known[u:getID()]) and (not bestD or d < bestD) then
                best, bestUnit, bestD = g, u, d
            end
        end
    end
    return best, bestUnit, bestD
end

-- Orders -------------------------------------------------------------------------------------

-- Replaces the group's previous order and its drawings; returns the new order record.
local function newOrder(group, standingIdx)
    local name = group:getName()
    local old = orders[name]
    if old then
        clearDrawings(old.drawIds)
        if old.standingIdx and standing[old.standingIdx] then
            standing[old.standingIdx].groups[name] = nil
        end
    end
    orderToken = orderToken + 1
    local rec = { token = orderToken, drawIds = {}, standingIdx = standingIdx }
    orders[name] = rec
    return rec
end

-- Draws the order: a line from the group to the target (kept attached to the group by
-- updateDrawings), a label with the remaining distance, optionally a circle.
-- how.timed: the drawings go after cfg.drawSeconds (fire missions, strikes) instead of on arrival.
-- how.unit: the line ends at this (enemy) unit and follows it; the drawings go when it dies.
local function feedback(rec, ctx, group, text, how)
    how = how or {}
    local from = groupPoint(group)
    local to = how.unit and how.unit:getPoint() or ctx.pos
    if from then rec.line = drawLine(rec.drawIds, ctx.side, from, to) end
    if how.circle then drawCircle(rec.drawIds, ctx.side, ctx.pos, how.circle) end
    rec.labelText = group:getName() .. ": " .. text
    rec.label = drawText(rec.drawIds, ctx.side, to, rec.labelText)
    rec.dest, rec.unit = to, how.unit
    rec.air = isAir(kindOf(group))
    if how.timed then rec.expires = timer.getTime() + cfg.drawSeconds end
end

local function dropDrawings(rec)
    clearDrawings(rec.drawIds)
    rec.drawIds, rec.line, rec.label = {}, nil, nil
end

-- Keeps order lines attached to their groups and removes the drawings of finished orders.
local function updateDrawings()
    local now = timer.getTime()
    for name, rec in pairs(orders) do
        if #rec.drawIds > 0 then
            local g = Group.getByName(name)
            local p = g and g:isExist() and groupPoint(g)
            if not p then
                dropDrawings(rec)
                orders[name] = nil
            elseif rec.expires and now >= rec.expires then
                dropDrawings(rec)
            elseif rec.unit and not (rec.unit:isExist() and rec.unit:getLife() > 0) then
                dropDrawings(rec)
            else
                if rec.unit then
                    rec.dest = rec.unit:getPoint()
                    if rec.line then trigger.action.setMarkupPositionEnd(rec.line, rec.dest) end
                end
                if rec.line then trigger.action.setMarkupPositionStart(rec.line, p) end
                local d = dist2d(p, rec.dest)
                if rec.label then trigger.action.setMarkupText(rec.label, rec.labelText .. " " .. km(d)) end
                local arrived = d <= (rec.air and cfg.arriveDistance.air or cfg.arriveDistance.surface)
                if arrived and not rec.expires and not rec.unit and not rec.standingIdx and not rec.untilBoarded then dropDrawings(rec) end
            end
        end
    end
end

-- Verbs ----------------------------------------------------------------------------------------
-- Each verb runs per group: fn(ctx, group, kind) -> result text, or nil, error text.
-- ctx = { side, pos, opts, verb, standingIdx, rec(group) }

local verbs = {}

verbs.move = { kinds = { ground = true, ship = true, helo = true, plane = true }, fn = function(ctx, g, kind)
    local d = dist2d(groupPoint(g), ctx.pos)
    if d < cfg.minMoveDistance then return nil, "already there" end
    if not canMove(g) then return nil, "cannot move (static unit)" end
    applyOptions(g, kind, ctx.opts)
    routeTo(g, kind, ctx.pos, ctx.opts, optionTasks(kind, ctx.opts.arrival))
    feedback(ctx.rec(g), ctx, g, "move")
    return "move " .. km(d)
end }

verbs.stop = { kinds = { ground = true, ship = true, helo = true, plane = true }, fn = function(ctx, g, kind)
    applyOptions(g, kind, ctx.opts)
    local p = groupPoint(g)
    local ctrl = g:getController()
    if kind == "ground" then
        ctrl:setTask({ id = "Hold", params = {} })
    elseif kind == "ship" then
        routeTo(g, kind, p, { speed = 0 })
    else
        local alt = altFor(g, kind, ctx.opts)
        ctrl:setTask({ id = "Orbit", params = {
            pattern = AI.Task.OrbitPattern.CIRCLE, point = { x = p.x, y = p.z },
            altitude = alt, speed = speedFor(g, kind, ctx.opts) } })
    end
    ctx.rec(g)
    return isAir(kind) and "orbit here" or "hold"
end }

verbs.fire = { kinds = { ground = true, ship = true }, fn = function(ctx, g, kind)
    local d = dist2d(groupPoint(g), ctx.pos)
    local ranges = loadArtyRanges()
    local typeName = aliveUnits(g)[1]:getTypeName()
    local r = ranges[typeName]
    if r and (d < r[1] or d > r[2]) then
        return nil, string.format("out of range (%s, %s-%s)", km(d), km(r[1]), km(r[2]))
    end
    local ctrl = g:getController()
    if kind == "ground" then
        applyOptions(g, kind, { roe = "free", alarm = "red" })
    else
        applyOptions(g, kind, { roe = "free" })
    end
    applyOptions(g, kind, ctx.opts)
    local radius = ctx.opts.radius or cfg.fireRadius
    ctrl:pushTask({ id = "FireAtPoint", params = {
        x = ctx.pos.x, y = ctx.pos.z, zoneRadius = radius,
        expendQtyEnabled = ctx.opts.rounds ~= nil, expendQty = ctx.opts.rounds or 1,
        weaponType = cfg.fireWeaponType, alt_type = 1, templateId = "", counterbattaryRadius = 0,
    } })
    feedback(ctx.rec(g), ctx, g, "fire" .. (ctx.opts.rounds and (" " .. ctx.opts.rounds .. "x") or ""), { circle = radius, timed = true })
    return "fire " .. km(d) .. (ctx.opts.rounds and (", " .. ctx.opts.rounds .. " rounds") or "")
end }

verbs.attack = { kinds = { ground = true, ship = true, helo = true, plane = true }, fn = function(ctx, g, kind)
    local target, unit, d = findEnemy(ctx.side, ctx.pos, ctx.opts.radius or cfg.attackRadius)
    if not target then
        return nil, "no " .. (cfg.attackDetectedOnly and "detected " or "") .. "enemy within "
            .. (ctx.opts.radius or cfg.attackRadius) .. " m"
    end
    if not ctx.opts.roe then applyOptions(g, kind, { roe = "free", alarm = kind == "ground" and "red" or nil }) end
    applyOptions(g, kind, ctx.opts)
    if isAir(kind) then
        g:getController():setTask({ id = "AttackGroup", params = {
            groupId = target:getID(), groupAttack = true, expend = "Auto" } })
    else
        -- Ground AttackUnit without line of sight just waits; drive at the target and engage on contact.
        routeTo(g, kind, unit:getPoint(), ctx.opts)
    end
    feedback(ctx.rec(g), ctx, g, "attack " .. target:getName(), { unit = unit })
    return "attack " .. target:getName() .. " (" .. unit:getTypeName() .. ")"
end }

local function airStrike(taskId)
    return { kinds = { helo = true, plane = true }, fn = function(ctx, g, kind)
        applyOptions(g, kind, ctx.opts)
        local params = {
            x = ctx.pos.x, y = ctx.pos.z, groupAttack = true, expend = "Auto",
            attackQtyLimit = ctx.opts.rounds ~= nil, attackQty = ctx.opts.rounds or 1,
        }
        if ctx.opts.alt and taskId == "Bombing" then params.altitudeEnabled, params.altitude = true, ctx.opts.alt end
        if taskId == "Strafing" then params.length = ctx.opts.radius or 0 end
        g:getController():setTask({ id = taskId, params = params })
        feedback(ctx.rec(g), ctx, g, taskId:lower(), { timed = true })
        return taskId:lower() .. " " .. km(dist2d(groupPoint(g), ctx.pos))
    end }
end
verbs.bomb = airStrike("Bombing")
verbs.strafe = airStrike("Strafing")

local function orbitTask(g, kind, ctx)
    return { id = "Orbit", params = {
        pattern = AI.Task.OrbitPattern.CIRCLE, point = { x = ctx.pos.x, y = ctx.pos.z },
        altitude = (altFor(g, kind, ctx.opts)), speed = speedFor(g, kind, ctx.opts) } }
end

verbs.orbit = { standing = true, kinds = { helo = true, plane = true }, fn = function(ctx, g, kind)
    applyOptions(g, kind, ctx.opts)
    routeTo(g, kind, ctx.pos, ctx.opts, { orbitTask(g, kind, ctx) })
    feedback(ctx.rec(g), ctx, g, "orbit")
    return "orbit " .. km(dist2d(groupPoint(g), ctx.pos))
end }

verbs.cas = { standing = true, kinds = { helo = true, plane = true }, fn = function(ctx, g, kind)
    local radius = ctx.opts.radius or cfg.engageRadius
    if not ctx.opts.roe then applyOptions(g, kind, { roe = "free" }) end
    applyOptions(g, kind, ctx.opts)
    routeTo(g, kind, ctx.pos, ctx.opts, {
        { id = "EngageTargetsInZone", params = {
            x = ctx.pos.x, y = ctx.pos.z, zoneRadius = radius, targetTypes = { "All" }, priority = 0 } },
        orbitTask(g, kind, ctx),
    })
    feedback(ctx.rec(g), ctx, g, "cas", { circle = radius })
    return "cas r" .. radius .. " " .. km(dist2d(groupPoint(g), ctx.pos))
end }

verbs.land = { kinds = { helo = true, plane = true }, fn = function(ctx, g, kind)
    if kind == "helo" then
        routeTo(g, kind, ctx.pos, ctx.opts, { { id = "Land", params = {
            x = ctx.pos.x, y = ctx.pos.z, durationFlag = false, duration = 300 } } })
        feedback(ctx.rec(g), ctx, g, "land")
        return "land " .. km(dist2d(groupPoint(g), ctx.pos))
    end
    local ab = nearestAirbase(ctx.side, ctx.pos, false)
    if not ab then return nil, "no friendly airbase" end
    landAt(g, kind, ab, ctx.opts)
    ctx.rec(g)
    return "land at " .. ab:getName()
end }

verbs.rtb = { kinds = { helo = true, plane = true }, fn = function(ctx, g, kind)
    local ab = nearestAirbase(ctx.side, groupPoint(g), kind == "helo")
    if not ab then return nil, "no friendly airbase" end
    landAt(g, kind, ab, ctx.opts)
    ctx.rec(g)
    return "rtb " .. ab:getName()
end }

local function escortVerb(mode)
    return { kinds = { helo = true, plane = true }, fn = function(ctx, g, kind)
        local name = ctx.opts.args[1]
        if not name then return nil, "usage: " .. mode .. " <group>" end
        local targets = resolveSelector(name, ctx.side, nil, true)
        local t = targets[1]
        if not t then return nil, "no own group '" .. name .. "'" end
        if t:getName() == g:getName() then return nil, "cannot " .. mode .. " itself" end
        local pos = { x = -150, y = 30, z = 150 }
        local task
        if kindOf(t) == "ground" then
            task = { id = "GroundEscort", params = { groupId = t:getID(), engagementDistMax = 3000,
                targetTypes = { "Ground Units" }, lastWptIndexFlag = false } }
        elseif mode == "escort" then
            task = { id = "Escort", params = { groupId = t:getID(), pos = pos, engagementDistMax = 60000,
                targetTypes = { "Air" }, lastWptIndexFlag = false } }
        else
            task = { id = "Follow", params = { groupId = t:getID(), pos = pos, lastWptIndexFlag = false } }
        end
        applyOptions(g, kind, ctx.opts)
        g:getController():setTask(task)
        ctx.rec(g)
        return mode .. " " .. t:getName()
    end }
end
verbs.follow = escortVerb("follow")
verbs.escort = escortVerb("escort")

-- Transports (helicopters, trucks, APCs) pick up own infantry around the marker.
verbs.pickup = { kinds = { helo = true, ground = true }, prepare = function(ctx, groups)
    local infantry = {}
    for _, g in ipairs(ownGroups(ctx.side)) do
        local p = groupPoint(g)
        if hasAttr(g, "Infantry") and not ctx.selected[g:getName()] and p and dist2d(p, ctx.pos) <= cfg.cargoRadius then
            infantry[#infantry + 1] = g
        end
    end
    ctx.infantry = infantry
    ctx.transportIndex = 0
    ctx.transportCount = #groups
end, fn = function(ctx, g, kind)
    if kind == "ground" and hasAttr(g, "Infantry") then return nil, "infantry is not a transport" end
    if #ctx.infantry == 0 then return nil, "no infantry within " .. cfg.cargoRadius .. " m" end
    ctx.transportIndex = ctx.transportIndex + 1
    local ids, names, infantry = {}, {}, {}
    for i, inf in ipairs(ctx.infantry) do
        if (i - 1) % ctx.transportCount == ctx.transportIndex - 1 then
            ids[#ids + 1] = inf:getID()
            names[#names + 1] = inf:getName()
            infantry[#infantry + 1] = inf:getName()
            newOrder(inf)
            -- Infantry outside the boarding zone walks to the marker first; updatePickups tasks it there.
            if dist2d(groupPoint(inf), ctx.pos) > cfg.embarkZone * 0.75 then
                routeTo(inf, "ground", ctx.pos, {})
            end
        end
    end
    if #ids == 0 then return nil, "no infantry left for this transport" end
    -- The transport moves to the marker; Embarking follows once the troops wait there.
    if dist2d(groupPoint(g), ctx.pos) > cfg.embarkZone then routeTo(g, kind, ctx.pos, ctx.opts) end
    local rec = ctx.rec(g)
    feedback(rec, ctx, g, "pickup")
    rec.untilBoarded = true -- updatePickups removes the drawing once the troops are on board
    pickups[g:getName()] = { side = ctx.side, pos = ctx.pos, ids = ids, infantry = infantry, tasked = {},
        token = rec.token, deadline = timer.getTime() + cfg.pickupWaitSeconds }
    return "pickup " .. table.concat(names, ", ")
end }

verbs.drop = { kinds = { helo = true, ground = true }, fn = function(ctx, g, kind)
    local ids = cargo[g:getName()]
    if not ids then return nil, "no pmca pickup to drop" end
    if troopsOnBoard(g) == 0 then return nil, "nobody on board" end
    routeTo(g, kind, ctx.pos, ctx.opts, { { id = "Disembarking", params = {
        x = ctx.pos.x, y = ctx.pos.z, groupsForEmbarking = ids } } })
    cargo[g:getName()] = nil
    feedback(ctx.rec(g), ctx, g, "drop")
    return "drop " .. km(dist2d(groupPoint(g), ctx.pos))
end }

verbs.set = { kinds = { ground = true, ship = true, helo = true, plane = true }, fn = function(ctx, g, kind)
    local list = optionList(kind, ctx.opts)
    if #list == 0 then return nil, "no options for " .. kind end
    applyOptions(g, kind, ctx.opts)
    return "set " .. #list .. " option(s)"
end }

verbs.cancel = { kinds = { ground = true, ship = true, helo = true, plane = true }, fn = function(ctx, g)
    g:getController():resetTask()
    ctx.rec(g)
    return "cancelled"
end }

-- Group-less verbs: fn(ctx) -> message text.
local infoVerbs = {}

local helpText = table.concat({
    "PMCA marker: [who] <verb> [options]",
    "who: group/unit name, * wildcard, a,b list, @class or @class:N (N nearest)",
    "  classes: all ground air plane helo ship arty mlrs tank ifv apc armor inf sam aaa ad truck",
    "  only <who> = select; then markers can skip <who>",
    "verbs: move stop fire attack bomb strafe cas orbit land rtb follow escort pickup drop set cancel",
    "  info (groups near marker) list (all groups) help",
    "options: 40 40kmh 25kt (speed)  3000m 9000ft (alt)  6x (rounds)  r200 (radius)",
    "  road offroad rank cone vee diamond echl echr | free return hold | red green auto",
    "  range=80 (SAM %) aw=on|off | then <options> = on arrival (move)",
    "macros: " .. (function()
        local m = {}
        for k, v in pairs(cfg.macros) do m[#m + 1] = k .. " = " .. v end
        table.sort(m)
        return table.concat(m, "; ")
    end)(),
}, "\n")

infoVerbs.help = function() return helpText end

local function listGroups(side, pos, radius)
    local lines = {}
    for _, g in ipairs(ownGroups(side)) do
        local p = groupPoint(g)
        local d = (pos and p) and dist2d(p, pos) or nil
        if not radius or (d and d <= radius) then
            lines[#lines + 1] = { d = d or 0, text = kindOf(g) .. " " .. groupLabel(g) .. (d and (" " .. km(d)) or "") }
        end
    end
    table.sort(lines, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.text < b.text end)
    local out = {}
    for i, l in ipairs(lines) do out[i] = l.text end
    return #out > 0 and table.concat(out, "\n") or "no groups"
end

infoVerbs.info = function(ctx)
    local radius = ctx.opts.radius or cfg.infoRadius
    return "groups within " .. km(radius) .. ":\n" .. listGroups(ctx.side, ctx.pos, radius)
end
infoVerbs.list = function(ctx) return listGroups(ctx.side) end

local verbAliases = {
    go = "move", hold = "stop", halt = "stop", shoot = "fire", atk = "attack",
    engage = "cas", ["?"] = "help", clear = "cancel", load = "pickup", unload = "drop",
}

local function verbName(token)
    local t = token:lower()
    t = verbAliases[t] or t
    if verbs[t] or infoVerbs[t] or cfg.macros[t] then return t end
    return nil
end

-- Command execution ---------------------------------------------------------------------------

local function reply(mark, text)
    if mark.groupID and mark.groupID > 0 then
        trigger.action.outTextForGroup(mark.groupID, text, cfg.messageSeconds)
    else
        trigger.action.outTextForCoalition(mark.side, text, cfg.messageSeconds)
    end
    log("reply: " .. text:gsub("\n", " | "))
end

local function removeMarkLater(idx)
    removedByUs[idx] = true
    timer.scheduleFunction(function() trigger.action.removeMark(idx) end, nil, timer.getTime() + 0.1)
end

-- Releases a standing marker's remaining groups (they hold where they are).
local function releaseStanding(idx, reason)
    local s = standing[idx]
    if not s then return end
    standing[idx] = nil
    local names = {}
    for name in pairs(s.groups) do
        local g = Group.getByName(name)
        local rec = orders[name]
        if g and g:isExist() and rec and rec.standingIdx == idx then
            clearDrawings(rec.drawIds)
            orders[name] = nil
            local ok = pcall(verbs.stop.fn, { side = s.side, opts = { args = {}, arrival = {} }, rec = function() end }, g, kindOf(g))
            if ok then names[#names + 1] = name end
        end
    end
    if #names > 0 then log("standing order " .. idx .. " " .. reason .. ": " .. table.concat(names, ", ") .. " hold") end
end

-- Drops standing markers whose groups all got other orders.
local function pruneStanding()
    for idx, s in pairs(standing) do
        if next(s.groups) == nil then
            standing[idx] = nil
            removeMarkLater(idx)
        end
    end
end

-- Returns true when the marker was a command (handled or failed), false when it is plain text.
local function execute(mark)
    local text = trim((mark.text or ""):gsub("[\r\n]+", " "))
    if text == "" then return false end
    if cfg.prefix ~= "" then
        if text:sub(1, #cfg.prefix) ~= cfg.prefix then return false end
        text = trim(text:sub(#cfg.prefix + 1))
    end
    local tokens = split(text)
    local selector, verb
    local first = tokens[1]
    if verbName(first) then
        verb = verbName(first)
        table.remove(tokens, 1)
    else
        selector = table.remove(tokens, 1)
        if tokens[1] then
            verb = verbName(tokens[1])
            if not verb then
                local _, recognized = resolveSelector(selector, mark.side, mark.pos)
                if not recognized and not selector:find("^@") then return false end
                reply(mark, "pmca: unknown command '" .. tokens[1] .. "' (write 'help' in a marker)")
                return true
            end
            table.remove(tokens, 1)
        end
    end

    -- Macro expansion: macro words replace the verb, the marker's own options follow.
    if verb and cfg.macros[verb] then
        local expanded = split(cfg.macros[verb])
        verb = verbName(table.remove(expanded, 1))
        for _, t in ipairs(tokens) do expanded[#expanded + 1] = t end
        tokens = expanded
    end

    local opts, err = parseOptions(tokens, verb)
    if not opts then
        reply(mark, "pmca: " .. err)
        return true
    end
    local ctx = { side = mark.side, pos = mark.pos, opts = opts, verb = verb, selected = {} }

    if verb and infoVerbs[verb] then
        reply(mark, infoVerbs[verb](ctx))
        removeMarkLater(mark.idx)
        return true
    end

    -- Resolve groups: explicit selector or the author's last selection.
    local groups
    if selector then
        local recognized
        groups, recognized = resolveSelector(selector, mark.side, mark.pos)
        if not recognized and not selector:find("^@") and not verb then return false end
        if #groups == 0 then
            reply(mark, "pmca: no own groups match '" .. selector .. "'")
            return true
        end
    else
        groups = {}
        for _, name in ipairs(selection[mark.author] or {}) do
            local g = Group.getByName(name)
            if g and g:isExist() and #aliveUnits(g) > 0 then groups[#groups + 1] = g end
        end
        if #groups == 0 then
            reply(mark, "pmca: no selection; start the marker with a group name")
            return true
        end
    end

    local names = {}
    for _, g in ipairs(groups) do
        names[#names + 1] = g:getName()
        ctx.selected[g:getName()] = true
    end
    selection[mark.author] = names

    if not verb then
        reply(mark, "pmca: selected " .. table.concat(names, ", "))
        removeMarkLater(mark.idx)
        return true
    end

    local def = verbs[verb]
    local standingIdx = def.standing and mark.idx or nil
    if standingIdx then
        releaseStanding(standingIdx, "re-issued")
        standing[standingIdx] = { side = mark.side, text = text, groups = {} }
    end
    ctx.standingIdx = standingIdx
    ctx.rec = function(g)
        local rec = newOrder(g, standingIdx)
        if standingIdx then standing[standingIdx].groups[g:getName()] = true end
        return rec
    end
    if def.prepare then def.prepare(ctx, groups) end

    local lines, okCount = {}, 0
    for _, g in ipairs(groups) do
        local kind = kindOf(g)
        local ok, result, failure
        if not def.kinds[kind] then
            ok, failure = true, "cannot " .. verb .. " (" .. kind .. ")"
        else
            ok, result, failure = pcall(def.fn, ctx, g, kind)
            if not ok then failure = "error: " .. tostring(result); result = nil end
        end
        if result then okCount = okCount + 1 end
        lines[#lines + 1] = g:getName() .. ": " .. (result or failure)
    end
    reply(mark, "pmca: " .. table.concat(lines, "\n"))

    if okCount > 0 then
        if not standingIdx then removeMarkLater(mark.idx) end
        pruneStanding()
    elseif standingIdx then
        standing[standingIdx] = nil
    end
    return true
end

-- Marker events ---------------------------------------------------------------------------------

local function markAuthor(idx)
    for _, panel in ipairs(world.getMarkPanels() or {}) do
        if panel.idx == idx then return panel end
    end
end

-- Builds a mark context with the issuing coalition; nil when it cannot be determined.
local function markContext(event)
    local panel = markAuthor(event.idx)
    local side = event.coalition
    if side ~= coalition.side.RED and side ~= coalition.side.BLUE then
        side = panel and panel.coalition
    end
    if (side ~= coalition.side.RED and side ~= coalition.side.BLUE) and event.initiator and event.initiator.getCoalition then
        side = event.initiator:getCoalition()
    end
    if side ~= coalition.side.RED and side ~= coalition.side.BLUE then return nil end
    local author = panel and panel.author
    local key = author and author ~= "" and ("a:" .. author)
        or (event.groupID and event.groupID > 0 and ("g:" .. event.groupID))
        or ("s:" .. side)
    return { idx = event.idx, text = event.text, pos = vec3At(event.pos.x, event.pos.z),
        side = side, groupID = event.groupID, author = key }
end

local function debugEvent(event)
    local name = eventNames[event.id] or tostring(event.id)
    local ini = "-"
    if event.initiator then
        local ok, n = pcall(function() return event.initiator:getName() end)
        if ok and n then ini = n end
    end
    local line = name .. " ini=" .. ini
    if event.idx then
        if isOwnDrawing(event.idx) then return end -- own drawings
        local panel = markAuthor(event.idx)
        line = line .. string.format(" idx=%s text=%q coalition=%s groupID=%s author=%s pos=%s",
            tostring(event.idx), tostring(event.text), tostring(event.coalition), tostring(event.groupID),
            tostring(panel and panel.author),
            event.pos and string.format("%.0f,%.0f", event.pos.x, event.pos.z) or "-")
        if cfg.debugMarksOnScreen then trigger.action.outText("pmca " .. line, 10) end
    end
    log("event " .. line)
end

local handler = {}

function handler:onEvent(event)
    if not event then return end
    if cfg.debugEvents then pcall(debugEvent, event) end
    local id = event.id
    if id ~= world.event.S_EVENT_MARK_ADDED and id ~= world.event.S_EVENT_MARK_CHANGE
        and id ~= world.event.S_EVENT_MARK_REMOVED then
        return
    end
    if not event.idx or (isOwnDrawing(event.idx)) then return end

    if id == world.event.S_EVENT_MARK_REMOVED then
        if removedByUs[event.idx] then
            removedByUs[event.idx] = nil
        else
            releaseStanding(event.idx, "marker removed")
        end
        return
    end

    local ok, err = pcall(function()
        local mark = markContext(event)
        if not mark then
            log("marker " .. event.idx .. " ignored: no coalition (marker visible to all?)")
            return
        end
        local handled = execute(mark)
        -- A standing marker edited into plain text releases its groups.
        if not handled and standing[event.idx] then releaseStanding(event.idx, "marker edited") end
    end)
    if not ok then
        log("error: " .. tostring(err))
        trigger.action.outText("pmca error: " .. tostring(err), 15)
    end
end

world.addEventHandler(handler)

-- Pickup sequence (the order that works in DCS): troops get EmbarkToTransport once they are at
-- the marker, the transport gets Embarking a few seconds later. A transport that arrives first
-- and gets Embarking without waiting troops takes off again.
local function updatePickups()
    local now = timer.getTime()
    for name, pk in pairs(pickups) do
        local g = Group.getByName(name)
        local rec = orders[name]
        if not (g and g:isExist() and #aliveUnits(g) > 0) or not rec or rec.token ~= pk.token then
            pickups[name] = nil -- transport gone or re-ordered
        elseif pk.expected then
            -- Boarding: done when everyone is on board.
            local onBoard = troopsOnBoard(g)
            if onBoard >= pk.expected or now > pk.deadline then
                pickups[name] = nil
                if rec.label then dropDrawings(rec) end
                local text = string.format("pmca: %s: %d of %d on board", name, onBoard, pk.expected)
                trigger.action.outTextForCoalition(pk.side, text, cfg.messageSeconds)
                log(text)
            end
        elseif pk.embarkAt then
            if now >= pk.embarkAt then
                g:getController():setTask({ id = "Embarking", params = {
                    x = pk.pos.x, y = pk.pos.z, groupsForEmbarking = pk.ids,
                    durationFlag = false, duration = 300, distributionFlag = false } })
                cargo[name] = pk.ids
                pk.expected = 0
                for _, infName in ipairs(pk.infantry) do
                    local inf = Group.getByName(infName)
                    pk.expected = pk.expected + (inf and #aliveUnits(inf) or 0)
                end
                pk.deadline = now + cfg.pickupWaitSeconds
                log("pickup " .. name .. ": Embarking " .. table.concat(pk.infantry, ", "))
            end
        elseif now > pk.deadline then
            pickups[name] = nil
            local text = "pmca: " .. name .. ": pickup given up, troops did not reach the marker"
            trigger.action.outTextForCoalition(pk.side, text, cfg.messageSeconds)
            log(text)
        else
            local allThere = true
            for _, infName in ipairs(pk.infantry) do
                local inf = Group.getByName(infName)
                local p = inf and groupPoint(inf)
                if p and dist2d(p, pk.pos) <= cfg.embarkZone then
                    if not pk.tasked[infName] then
                        inf:getController():setTask({ id = "EmbarkToTransport", params = {
                            x = pk.pos.x, y = pk.pos.z, zoneRadius = cfg.embarkZone } })
                        pk.tasked[infName] = true
                    end
                elseif p then
                    allThere = false
                end
            end
            if allThere then pk.embarkAt = now + 5 end
        end
    end
end

local running = true
timer.scheduleFunction(function(_, t)
    if not running then return nil end
    local ok, err = pcall(updateDrawings)
    if not ok then log("update error: " .. tostring(err)) end
    ok, err = pcall(updatePickups)
    if not ok then log("pickup error: " .. tostring(err)) end
    return t + cfg.updateSeconds
end, nil, timer.getTime() + cfg.updateSeconds)

-- F10 radio menu: help and group list per coalition.
local menus = {}
for _, side in ipairs({ coalition.side.RED, coalition.side.BLUE }) do
    local root = missionCommands.addSubMenuForCoalition(side, "PMCA")
    missionCommands.addCommandForCoalition(side, "Help", root, function()
        trigger.action.outTextForCoalition(side, helpText, 30)
    end)
    missionCommands.addCommandForCoalition(side, "List groups", root, function()
        trigger.action.outTextForCoalition(side, listGroups(side), 30)
    end)
    menus[side] = root
end

function PMCA.shutdown()
    running = false
    world.removeEventHandler(handler)
    for side, root in pairs(menus) do missionCommands.removeItemForCoalition(side, root) end
    for _, rec in pairs(orders) do clearDrawings(rec.drawIds) end
end

-- Test and tooling entry point: run a command as if a marker with this text was placed.
function PMCA.run(text, side, x, z, idx)
    return execute({ idx = idx or -1, text = text, side = side or coalition.side.BLUE,
        pos = vec3At(x, z), groupID = 0, author = "test" })
end

log("loaded")
