-- Guidance along KITT's route (route.lua): where KITT is on it, the next turn, the distance left. Systems/
-- Center_Console.lua loads it with the route and calls update(now) every frame; Systems/Navigation.lua shows it.
--   local guidance = dofile(LockOn_Options.script_path .. "Displays/Moving_Map/guidance.lua")(map_route)
-- Turns come from the shape of the route (it has no junctions): heading changes within TURN_SPAN metres add up; from
-- TURN_MIN degrees on they are a turn, from U_TURN a U-turn. Gentle road curves stay below.
-- No new route when KITT leaves it (the road search holds DCS up for a second or more): off the route (a shortcut) the
-- guidance leads back to it, and on it again further ahead it goes on from there; KITT is looked for near the last
-- position, and more than OFF_ROUTE metres off only ahead of it (never far back on the route). Within
-- ARRIVE metres of the end: arrived, for ARRIVED_TIME seconds, then the route ends. The route starts at KITT: on that
-- first piece to the road, or more than ON_ROUTE metres off the route, "TO ROUTE" and the turn (left, straight, right,
-- U-turn) towards the route LOOK_AHEAD metres ahead, from KITT's heading. On the route but heading more than WRONG_WAY
-- degrees away from it: "U-TURN NOW".
--   KITT_GUIDANCE_ACTIVE: 0 = no route, 1 = guiding, 2 = arrived
--   KITT_GUIDANCE_TURN: the next turn: -1 = left, 1 = right, 2 = U-turn, 0 = none within AHEAD (straight on)
--   KITT_GUIDANCE_TURN_DISTANCE: m to it (or to the end without a turn); KITT_GUIDANCE_REMAINING: m to the end
--   KITT_GUIDANCE_PROGRESS: 0..1 of the way to the target (from the first route to it)
--   Texts for the text display (Navigation.lua, P AUX switches): KITT_GUIDANCE_BEARING_TEXT "BRG 245 SW" (magnetic,
--   straight to the target), KITT_GUIDANCE_TEXT the instruction "LEFT .4MI", "AHEAD 3.2MI", "TO ROUTE", "U-TURN NOW",
--   KITT_GUIDANCE_DISTANCE_TEXT "3.2MI 7MIN" (along the route, time at the speed along it); all "ARRIVED" at the end
--   For driving (Systems/Auto_Cruise.lua): KITT_GUIDANCE_AIM_NORTH, _EAST (the aim point ahead on the route, in the
--   right-hand lane, map metres),
--   KITT_GUIDANCE_SPEED_LIMIT (m/s, 0 = stop), KITT_GUIDANCE_OFF (m off the route)
local MILE = 1609.344
local TURN_SPAN = 40     -- m: heading changes this close belong to one turn
local TURN_START = 3     -- degrees: smaller changes do not start a turn
local TURN_MIN = 30      -- degrees: a turn from this sum on
local U_TURN = 150       -- degrees: a U-turn from this on
local AHEAD = MILE       -- m: a turn further away shows "AHEAD" and straight on
local NOW = 30           -- m: a turn this close shows "LEFT NOW"
local OFF_ROUTE = 60     -- m: further off, KITT is looked for along the rest of the route
local WRONG_WAY = 120     -- degrees between KITT's heading and the route: "U-TURN NOW"
local LOOK_AHEAD = 50     -- m: the route's direction is towards the point this far ahead on it
local ON_ROUTE = 20       -- m: further off the route, "TO ROUTE" shows the way back
local STRAIGHT = 20       -- degrees: "TO ROUTE" counts as straight on within this
local ARRIVE, ARRIVED_TIME = 30, 10
local UPDATE_TIME = 0.1  -- s
local SPEED_TIME = 5     -- s: the speed for the time left is smoothed over about this
local MIN_SPEED = 1      -- m/s: slower shows "--MIN"
local DIRECTIONS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
-- Driving along the route (Systems/Auto_Cruise.lua): the aim point is AIM_TIME seconds ahead on the route at KITT's
-- speed, AIM_MIN to AIM_MAX metres; the speed limit lets KITT take each curve with at most LATERAL_ACCEL and brake to it,
-- and to a stop STOP_MARGIN before the end, with at most BRAKE_ACCEL. Curvature over CURVE_WINDOW metres.
local AIM_TIME, AIM_MIN, AIM_MAX = 1.0, 8, 40
-- The route is the middle of the road (two-way roads can have lamps there): the aim point is this many metres to the
-- right of it. The road data has no widths: a little to the right, to pass lamps in the middle of wide roads, and
-- still on narrow streets with a wall at the edge. Written to KITT_GUIDANCE_LANE_OFFSET (m) at the mission start and
-- read at every update: Export can change it live.
local LANE_OFFSET = 0.3
local LATERAL_ACCEL, BRAKE_ACCEL = 3.0, 3.0 -- m/s^2
local STOP_MARGIN = 5      -- m
local CURVE_WINDOW = 20    -- m
local HORIZON = 200        -- m ahead checked for the speed limit
local SEARCH_BACK, SEARCH_AHEAD = 20, 200 -- segments around the last position searched first

local function wrap(degrees) return (degrees + 180) % 360 - 180 end

-- Distance for the text display, in miles: ".08MI", ".4MI", "3.2MI", "12MI"
local function miles_text(metres)
    local miles = metres / MILE
    -- The limits are where the rounded value would change its number of digits
    if miles < 0.095 then return (string.format("%.2fMI", miles):gsub("^0", "")) end
    if miles < 0.95 then return (string.format("%.1fMI", miles):gsub("^0", "")) end
    if miles < 9.95 then return string.format("%.1fMI", miles) end
    return string.format("%dMI", math.floor(miles + 0.5))
end

return function(route)
    local M = {}
    local active_param = get_param_handle("KITT_GUIDANCE_ACTIVE")
    local turn_param = get_param_handle("KITT_GUIDANCE_TURN")
    local turn_distance_param = get_param_handle("KITT_GUIDANCE_TURN_DISTANCE")
    local remaining_param = get_param_handle("KITT_GUIDANCE_REMAINING")
    local progress_param = get_param_handle("KITT_GUIDANCE_PROGRESS")
    local text_param = get_param_handle("KITT_GUIDANCE_TEXT")
    local bearing_text_param = get_param_handle("KITT_GUIDANCE_BEARING_TEXT")
    local distance_text_param = get_param_handle("KITT_GUIDANCE_DISTANCE_TEXT")
    local aim = { north = get_param_handle("KITT_GUIDANCE_AIM_NORTH"), east = get_param_handle("KITT_GUIDANCE_AIM_EAST") }
    local speed_limit_param = get_param_handle("KITT_GUIDANCE_SPEED_LIMIT")
    local off_param = get_param_handle("KITT_GUIDANCE_OFF")
    local lane_offset = get_param_handle("KITT_GUIDANCE_LANE_OFFSET")
    lane_offset:set(LANE_OFFSET)
    speed_limit_param:set(0)
    local base_data = get_base_data()
    active_param:set(0)
    text_param:set(" ")

    local version = -1
    local points, along, total, turns = nil, {}, 0, {} -- along[i]: m from the start to point i
    local allowed = {} -- m/s at each point (its curve)
    local segment = 1        -- the segment KITT was on last
    local arrived_at = nil
    local start_total, start_target = 0, nil -- length of the first route to this target (the LED row)
    local route_speed, last_remaining = 0, nil -- m/s along the route, smoothed
    local next_update = 0

    -- Distances along the route and its turns
    local function prepare()
        local points = assert(points)
        along, turns, total, segment = { 0 }, {}, 0, 1
        for i = 2, #points do
            total = total + math.sqrt((points[i].x - points[i - 1].x) ^ 2 + (points[i].y - points[i - 1].y) ^ 2)
            along[i] = total
        end
        -- Allowed speed at each point: the curvature over CURVE_WINDOW (chords before and after it)
        allowed = {}
        local j, k = 1, 1
        for i = 1, #points do
            while j < i and along[i] - along[j + 1] >= CURVE_WINDOW / 2 do j = j + 1 end
            k = math.max(k, i)
            while k < #points and along[k] - along[i] < CURVE_WINDOW / 2 do k = k + 1 end
            allowed[i] = math.huge
            if j < i and k > i then
                local h1 = math.atan2(points[i].y - points[j].y, points[i].x - points[j].x)
                local h2 = math.atan2(points[k].y - points[i].y, points[k].x - points[i].x)
                local curvature = math.abs(math.rad(wrap(math.deg(h2 - h1)))) / ((along[k] - along[j]) / 2)
                if curvature > 1e-4 then allowed[i] = math.sqrt(LATERAL_ACCEL / curvature) end
            end
        end
        -- The LED row counts from the first route to this target: a new route to the same target (KITT left the route)
        -- keeps its length
        local target = points[#points]
        -- A new target: the LED row and the arrival start over (a new route to the same target keeps both; in flying
        -- mode that is every second)
        if not (start_target and start_target.x == target.x and start_target.y == target.y) then
            start_total, arrived_at = total, nil
        end
        start_target, last_remaining = target, nil
        local function heading(i) -- of the segment from point i, degrees clockwise from north
            return math.deg(math.atan2(points[i + 1].y - points[i].y, points[i + 1].x - points[i].x))
        end
        local i = 2
        while i < #points do
            local change = wrap(heading(i) - heading(i - 1))
            if math.abs(change) >= TURN_START then
                local sum, j, peak, peak_change = 0, i, i, 0
                while j < #points and along[j] - along[i] <= TURN_SPAN do
                    local c = wrap(heading(j) - heading(j - 1))
                    sum = sum + c
                    if math.abs(c) > math.abs(peak_change) then peak, peak_change = j, c end
                    j = j + 1
                end
                if math.abs(sum) >= TURN_MIN then
                    turns[#turns + 1] = { at = along[peak], angle = sum }
                    i = j
                else
                    i = i + 1
                end
            else
                i = i + 1
            end
        end
        log.write("KITT.Guidance", log.INFO, string.format("route %.1f km, %d turns", total / 1000, #turns))
    end

    -- KITT on the route: m from its start and m off it. Searches near the last segment, else the rest of the route
    -- ahead.
    local function locate(x, z)
        local points = assert(points)
        local function search(first, last)
            local best, best_d, best_along = nil, math.huge, 0
            for i = math.max(1, first), math.min(#points - 1, last) do
                local a, b = points[i], points[i + 1]
                local dx, dz = b.x - a.x, b.y - a.y
                local len2 = dx * dx + dz * dz
                local t = len2 > 0 and math.max(0, math.min(1, ((x - a.x) * dx + (z - a.y) * dz) / len2)) or 0
                local px, pz = a.x + t * dx, a.y + t * dz
                local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
                if d < best_d then best, best_d, best_along = i, d, along[i] + t * math.sqrt(len2) end
            end
            return best, best_d, best_along
        end
        local i, d, s = search(segment - SEARCH_BACK, segment + SEARCH_AHEAD)
        if not i or d > OFF_ROUTE then
            local i2, d2, s2 = search(segment - SEARCH_BACK, #points - 1)
            if i2 and d2 < d then i, d, s = i2, d2, s2 end
        end
        segment = i or segment
        return s, d
    end

    -- The point s metres along the route (clamped to its ends)
    local function point_at(s)
        local points = assert(points)
        if s <= 0 then return points[1] end
        if s >= total then return points[#points] end
        local lo, hi = 1, #points
        while hi - lo > 1 do
            local mid = math.floor((lo + hi) / 2)
            if along[mid] <= s then lo = mid else hi = mid end
        end
        local len = along[hi] - along[lo]
        local t = len > 0 and (s - along[lo]) / len or 0
        return { x = points[lo].x + t * (points[hi].x - points[lo].x), y = points[lo].y + t * (points[hi].y - points[lo].y) }
    end

    local function show(active, turn, turn_distance, remaining, progress, text, bearing_text, distance_text)
        active_param:set(active)
        turn_param:set(turn)
        turn_distance_param:set(turn_distance)
        remaining_param:set(remaining)
        progress_param:set(progress)
        text_param:set(text)
        bearing_text_param:set(bearing_text)
        distance_text_param:set(distance_text)
    end

    function M.update(now)
        if now < next_update then return end
        next_update = now + UPDATE_TIME
        if route.version ~= version then
            version = route.version
            points = route.points()
            if points and #points >= 2 then prepare() else points = nil end
        end
        if not points then
            start_target, arrived_at = nil, nil -- a later route to the same target starts over
            if active_param:get() ~= 0 then show(0, 0, 0, 0, 0, " ", " ", " ") end
            speed_limit_param:set(0)
            return
        end
        if arrived_at then
            if now - arrived_at >= ARRIVED_TIME then route.clear() end
            return
        end
        local x, _, z = base_data.getSelfCoordinates()
        local s, off = locate(x, z)
        route.driven(segment, point_at(s)) -- the overlay leaves out the part driven
        -- For driving: the aim point ahead, the speed limit, the distance off the route
        local vx, _, vz = base_data.getSelfVelocity()
        local speed = math.sqrt(vx * vx + vz * vz)
        local aim_s = s + math.max(AIM_MIN, math.min(AIM_MAX, AIM_TIME * speed))
        local aim_point, before, after = point_at(aim_s), point_at(aim_s - 5), point_at(aim_s + 5)
        local dn, de = after.x - before.x, after.y - before.y
        local length = math.sqrt(dn * dn + de * de)
        if length > 0.1 then -- to the right of the route's direction: (north, east) turned clockwise
            local offset = lane_offset:get()
            aim_point = { x = aim_point.x - offset * de / length, y = aim_point.y + offset * dn / length }
        end
        aim.north:set(aim_point.x)
        aim.east:set(aim_point.y)
        local limit = math.sqrt(2 * BRAKE_ACCEL * math.max(0, total - s - STOP_MARGIN))
        for i = segment + 1, #points do
            local ahead_m = along[i] - s
            if ahead_m > HORIZON then break end
            if ahead_m > 0 and allowed[i] < math.huge then
                limit = math.min(limit, math.sqrt(allowed[i] ^ 2 + 2 * BRAKE_ACCEL * ahead_m))
            end
        end
        speed_limit_param:set(limit)
        off_param:set(off)
        local remaining = math.max(0, total - s)
        local progress = start_total > 0 and math.max(0, math.min(1, 1 - remaining / start_total)) or 0
        if remaining <= ARRIVE then
            arrived_at = now
            speed_limit_param:set(0)
            show(2, 0, 0, 0, 1, "ARRIVED", "ARRIVED", "ARRIVED")
            return
        end
        -- Speed along the route (the remaining distance shrinking), smoothed, for the time left
        if last_remaining then
            local rate = (last_remaining - remaining) / UPDATE_TIME
            route_speed = route_speed + (rate - route_speed) * (1 - math.exp(-UPDATE_TIME / SPEED_TIME))
        end
        last_remaining = remaining

        local next_turn
        for _, t in ipairs(turns) do
            if t.at > s + 1 then
                next_turn = t
                break
            end
        end
        local distance = next_turn and next_turn.at - s or remaining
        -- KITT's heading against the route: to a point LOOK_AHEAD metres further along it (KITT's true heading;
        -- getHeading runs counter-clockwise)
        local ahead = point_at(s + LOOK_AHEAD)
        local kitt_heading = 360 - math.deg(base_data.getHeading())
        local to_ahead = wrap(math.deg(math.atan2(ahead.y - z, ahead.x - x)) - kitt_heading)
        local a = point_at(s)
        local turn, instruction = 0, nil
        if (not route.direct() and s < along[2]) or off > ON_ROUTE then
            -- Off the road (the piece from KITT's start to the road, or off the route): the way back to it
            if math.abs(to_ahead) > WRONG_WAY then
                turn = 2
            elseif math.abs(to_ahead) > STRAIGHT then
                turn = to_ahead < 0 and -1 or 1
            end
            distance, instruction = 0, "TO ROUTE"
        elseif math.abs(wrap(math.deg(math.atan2(ahead.y - a.y, ahead.x - a.x)) - kitt_heading)) > WRONG_WAY then
            turn, distance, instruction = 2, 0, "U-TURN NOW" -- on the route, the wrong way
        else
            local word = "AHEAD"
            if next_turn and distance <= AHEAD then
                if math.abs(next_turn.angle) >= U_TURN then
                    turn, word = 2, "U-TURN"
                else
                    turn, word = next_turn.angle < 0 and -1 or 1, next_turn.angle < 0 and "LEFT" or "RIGHT"
                end
            end
            instruction = word .. " " .. ((turn ~= 0 and distance < NOW) and "NOW" or miles_text(distance))
        end

        -- Bearing to the target in a straight line, magnetic like KITT's heading display
        local target = points[#points]
        local variation = wrap(math.deg(base_data.getMagneticHeading()) - kitt_heading)
        local bearing = (math.deg(math.atan2(target.y - z, target.x - x)) + variation) % 360
        local bearing_text = string.format("BRG %03d %s", math.floor(bearing + 0.5) % 360,
            DIRECTIONS[math.floor(bearing / 45 + 0.5) % 8 + 1])
        -- Distance along the route and the time left at the speed along it
        local time_text = "--MIN"
        if route_speed > MIN_SPEED then
            local minutes = math.max(1, math.floor(remaining / route_speed / 60 + 0.5))
            time_text = minutes < 100 and string.format("%dMIN", minutes)
                or string.format("%dH%02d", math.floor(minutes / 60), minutes % 60)
        end
        show(1, turn, distance, remaining, progress, instruction, bearing_text, miles_text(remaining) .. " " .. time_text)
    end
    return M
end
