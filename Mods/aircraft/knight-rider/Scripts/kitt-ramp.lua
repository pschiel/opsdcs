-- Ramp of the F.L.A.G. trailer (mission scripting, SSE, single player): automatic by the player's distance and
-- position, or by hand. The ramp follows the trailer group's alarm state (RED = open, GREEN = closed).
-- Automatic:
--   opens when KITT comes within open_distance of the trailer's center;
--   closes when KITT is fully inside (both ends in the cargo box, on its floor) for INSIDE_TIME;
--   opens again when KITT is inside and in R (KITT_GEAR, read through the Export state); closes again if it stays
--   inside in another gear for INSIDE_TIME;
--   closes when KITT leaves (beyond close_distance after being that close) or turns away (beyond open_distance), and
--   is ready again beyond open_distance.
-- Load (also as DO SCRIPT in a mission, after the trailer has spawned):
--   python dcs_control.py lua --env sse --file Mods/aircraft/knight-rider/Scripts/kitt-ramp.lua
-- Use (python dcs_control.py lua --env sse --code "return KittRamp.open()"):
--   KittRamp.open(), KittRamp.close(): by hand; the automatic goes off, so it does not undo them
--   KittRamp.auto(true | false): the automatic on (from the ramp's and KITT's current state) or off
--   KittRamp.status(): mode, ramp, phase, KITT's distance, and where its ends are in the cargo box
--   KittRamp.open_distance, close_distance, box_rear, box_front: metres, live
-- Keys (KITT controls, Cockpit/Scripts/Systems/Trailer_Ramp.lua): "Trailer ramp - open/close" opens or closes it by
-- hand (as open() and close()), "Trailer ramp - automatic on/off" as auto().
-- Stop: KittRamp.auto(false). Load again: it starts over with the values below (one watcher only). Mission restart:
-- gone, load it again.
KittRamp = KittRamp or {}
local R = KittRamp
-- Each load applies these values
R.trailer_type = "FLAG_Dorsey_Trailer" -- the first ground unit of this type is the trailer
R.open_distance = 50                   -- m from the trailer's center: opens on approach ...
R.close_distance = 15                  -- ... and closes on departure, after KITT was this close
-- Cargo box along the trailer from its origin, m (+ forward): the model's 1321 px are 12.192 m, origin at px 751.5
-- (Trailer.lua), the box from px 0 to its front wall at px 1321
R.box_rear = (0 - 751.5) * 12.192 / 1321
R.box_front = (1321 - 751.5) * 12.192 / 1321
local AUTO = false          -- automatic at the load
local CHECK_INTERVAL = 0.25 -- s between checks
local INSIDE_TIME = 1.0     -- s fully inside (or inside, not in R) before it closes
local MARGIN = 0.3          -- m: KITT's ends at least this far inside the box
local BOX_HALF_WIDTH = 1.1  -- m: KITT's ends at most this far beside the trailer's axis
local FLOOR_HEIGHT = 0.6    -- m: KITT's origin at least this high above the trailer's origin (on the cargo floor)
local KITT_FRONT, KITT_REAR = 2.50, -2.47 -- m: KITT's ends from its origin (+ forward)
local GEAR_R = -1           -- KITT_GEAR in R (Gear_Selector.lua)

local function find_trailer()
    for _, side in ipairs({ coalition.side.BLUE, coalition.side.RED, coalition.side.NEUTRAL }) do
        for _, group in ipairs(coalition.getGroups(side, Group.Category.GROUND) or {}) do
            for _, unit in ipairs(group:getUnits() or {}) do
                if unit:getTypeName() == R.trailer_type then return unit end
            end
        end
    end
end

local function trailer()
    if not (R.unit and R.unit:isExist()) then R.unit = find_trailer() end
    return R.unit
end

local function kitt()
    local player = world.getPlayer()
    return player and player:isExist() and player or nil
end

-- Sets the ramp; the text of what it did
local function set(open, why)
    local unit = trailer()
    if not unit then return "no " .. R.trailer_type .. " ground unit found" end
    local ground = AI.Option.Ground
    unit:getGroup():getController():setOption(ground.id.ALARM_STATE,
        open and ground.val.ALARM_STATE.RED or ground.val.ALARM_STATE.GREEN)
    R.is_open = open
    env.info(string.format("KITT ramp: %s (%s)", open and "opens" or "closes", why))
    return open and "ramp opens" or "ramp closes"
end

local function distance()
    local unit, car = trailer(), kitt()
    if not unit or not car then return nil end
    local p, t = car:getPoint(), unit:getPoint()
    return math.sqrt((p.x - t.x) ^ 2 + (p.y - t.y) ^ 2 + (p.z - t.z) ^ 2)
end

-- KITT's ends in the trailer's frame: along (m, + forward), beside, and the height of its origin; and whether it is
-- fully inside the cargo box
local function in_box()
    local unit, car = trailer(), kitt()
    if not unit or not car then return false end
    local f, c = unit:getPosition(), car:getPosition()
    local function local_point(offset)
        local dx = c.p.x + c.x.x * offset - f.p.x
        local dy = c.p.y + c.x.y * offset - f.p.y
        local dz = c.p.z + c.x.z * offset - f.p.z
        return dx * f.x.x + dy * f.x.y + dz * f.x.z, dx * f.z.x + dy * f.z.y + dz * f.z.z,
            dx * f.y.x + dy * f.y.y + dz * f.y.z
    end
    local front_along, front_side = local_point(KITT_FRONT)
    local rear_along, rear_side = local_point(KITT_REAR)
    local _, _, height = local_point(0)
    R.ends = { front = front_along, rear = rear_along, height = height }
    local function inside(along, side)
        return along >= R.box_rear + MARGIN and along <= R.box_front - MARGIN and math.abs(side) <= BOX_HALF_WIDTH
    end
    return inside(front_along, front_side) and inside(rear_along, rear_side) and height >= FLOOR_HEIGHT
end

-- From the cockpit, through the Export state, once per check: KITT_GEAR and the key counters of Trailer_Ramp.lua
local COCKPIT = "local function get(name) return tostring(get_param_handle(name):get()) end "
    .. "return get('KITT_GEAR') .. ',' .. get('KITT_RAMP_TOGGLE') .. ',' .. get('KITT_RAMP_AUTO')"
local cockpit = { gear = 0 }
local function read_cockpit()
    local reply = net.dostring_in("export", COCKPIT) or ""
    local gear, toggle, auto = reply:match("^([^,]*),([^,]*),([^,]*)$")
    cockpit.gear, cockpit.toggle, cockpit.auto = tonumber(gear) or 0, tonumber(toggle), tonumber(auto)
end

-- KITT in R (as read in this check); false when it cannot be read
local function reverse()
    return math.floor(cockpit.gear + 0.5) == GEAR_R
end

-- A key was pressed since the last check (the first read only sets the count)
local function pressed(name)
    local count = cockpit[name]
    local last = R.keys[name]
    R.keys[name] = count
    return count ~= nil and last ~= nil and count > last
end

-- True once condition has held for INSIDE_TIME (the timer restarts whenever it does not hold)
local function held(condition, now)
    if not condition then
        R.since = nil
        return false
    end
    R.since = R.since or now
    return now - R.since >= INSIDE_TIME
end

-- Automatic. Phases: ready (far, closed), approaching (opened), loaded (inside, closed), unloading (inside, opened by
-- R), left (closed after leaving; ready again beyond open_distance)
local function check(now)
    local d = distance()
    if not d then return end
    local inside = in_box()
    if R.phase == "ready" then
        if d <= R.open_distance then
            set(true, string.format("KITT %.0f m away", d))
            R.phase, R.near, R.since = "approaching", false, nil
        end
    elseif R.phase == "approaching" then
        if d <= R.close_distance then R.near = true end
        if held(inside, now) then
            set(false, "KITT inside")
            R.phase, R.since = "loaded", nil
        elseif d > R.open_distance then
            set(false, "KITT turned away")
            R.phase = "ready"
        elseif R.near and d > R.close_distance and not inside then
            set(false, "KITT left the trailer")
            R.phase = "left"
        end
    elseif R.phase == "loaded" then
        if inside and reverse() then
            set(true, "KITT in R")
            R.phase, R.since = "unloading", nil
        elseif not inside and d > R.open_distance then
            R.phase = "ready" -- gone without the ramp (e.g. flown out)
        end
    elseif R.phase == "unloading" then
        if held(inside and not reverse(), now) then
            set(false, "KITT inside, not in R")
            R.phase, R.since = "loaded", nil
        elseif not inside and d > R.close_distance then
            set(false, "KITT left the trailer")
            R.phase = "left"
        end
    elseif R.phase == "left" then
        if d > R.open_distance then R.phase = "ready" end
    end
end

function R.auto(on)
    R.automatic = on and true or false
    if R.automatic then
        -- From the ramp and KITT as they are
        local d, inside = distance(), in_box()
        if inside then
            R.phase = R.is_open and "unloading" or "loaded"
        elseif R.is_open then
            R.phase, R.near = "approaching", d ~= nil and d <= R.close_distance
        else
            R.phase = d and d <= R.open_distance and "left" or "ready"
        end
        R.since = nil
    end
    return "automatic " .. (R.automatic and "on" or "off")
end

function R.open()
    R.automatic = false
    return set(true, "by hand")
end

function R.close()
    R.automatic = false
    return set(false, "by hand")
end

function R.status()
    local d, inside = distance(), in_box()
    local ends = R.ends and string.format(", KITT rear %.2f front %.2f height %.2f m (box %.2f to %.2f)",
        R.ends.rear, R.ends.front, R.ends.height, R.box_rear, R.box_front) or ""
    return string.format("%s, ramp %s, phase %s, KITT %s%s%s", R.automatic and "automatic" or "by hand",
        R.is_open and "open" or "closed", tostring(R.phase), d and string.format("%.0f m", d) or "-",
        inside and ", fully inside" or "", ends)
end

-- One watcher per load: an older one ends at its next check
R.run = (R.run or 0) + 1
local run = R.run
local function step(now)
    read_cockpit()
    if pressed("toggle") then
        if R.is_open then R.close() else R.open() end
    end
    if pressed("auto") then
        env.info("KITT ramp: key, " .. R.auto(not R.automatic))
    end
    if R.automatic then check(now) end
end

timer.scheduleFunction(function(_, now)
    if run ~= R.run then return nil end
    local ok, err = pcall(step, now)
    if not ok and R.error ~= err then
        R.error = err
        env.error("KITT ramp: " .. tostring(err))
    end
    return now + CHECK_INTERVAL
end, nil, timer.getTime() + CHECK_INTERVAL)

R.unit, R.since, R.error, R.keys = nil, nil, nil, {}
local result = set(false, "load")
-- At the load (e.g. the mission start) KITT near the trailer counts as an approach: it opens at the first check
R.automatic, R.phase = AUTO, in_box() and "loaded" or "ready"
return result .. ", automatic " .. (AUTO and "on" or "off") .. ", phase " .. tostring(R.phase)
