-- KITT's route over the roads (the terrain module's findPathOnRoads) and its overlay on the moving map. Systems/
-- Center_Console.lua loads it: on the map page OK plans a route from KITT to the centre of the map (the cross), CL
-- clears it, A plans one to the nearest airbase, B to the next further one; update(now) while a TV shows the map,
-- tick(now) always. In flying mode (KITT_AIR_MODE, Wings.lua) a route is a straight line from KITT, again every
-- DIRECT_TIME, also after landing (OK, A or B plan one over the roads then). It takes the map's control.lua (zoom and
-- centre):
--   local route = dofile(LockOn_Options.script_path .. "Displays/Moving_Map/route.lua")(map_control)
--   KITT_ROUTE_COUNT: line pieces of the overlay, from where KITT is on the route (driven(), guidance.lua) to its end
--   (0 = no route); KITT_ROUTE_<n>_X1, _Y1, _X2, _Y2: piece n on the page
--   (page units, north up; Displays/TV/Pages/map.lua)
--   KITT_ROUTE_TARGET_X, _Y: the end of the route on the page
local Terrain = require("terrain")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local LINES = 300          -- most line pieces of the overlay (Pages/map.lua makes as many)
local MIN_PIECE = 0.01     -- page units: shorter pieces are joined (more if the route needs more than LINES)
local UPDATE_TIME = 1 / 30 -- s between two updates of the overlay
local AIRBASE_MIN = 1000   -- m: nearer airbases do not count for airbase() (KITT is there)
local DIRECT_TIME = 1.0     -- s: in flying mode the straight line starts at KITT again this often
local SLOW_MS = 100         -- ms: a road search that takes longer is logged as a warning (KITT.Route)

local function distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end

return function(control)
    local M = { LINES = LINES }
    local base_data = get_base_data()
    local air_mode = get_param_handle("KITT_AIR_MODE") -- Wings.lua: 1 in flying mode (wings open)
    local was_flying = nil -- flying mode at the last tick()
    local next_direct = 0
    local count_param = get_param_handle("KITT_ROUTE_COUNT")
    -- The target for other devices (Systems/Auto_Cruise.lua): KITT_ROUTE_ACTIVE 1 with a route, and the target in map
    -- metres north and east
    local target_params = { active = get_param_handle("KITT_ROUTE_ACTIVE"),
        north = get_param_handle("KITT_ROUTE_TARGET_NORTH"), east = get_param_handle("KITT_ROUTE_TARGET_EAST") }
    target_params.active:set(0)
    local target_x = get_param_handle("KITT_ROUTE_TARGET_X")
    local target_y = get_param_handle("KITT_ROUTE_TARGET_Y")
    local lines = {}
    for n = 1, LINES do
        local name = string.format("KITT_ROUTE_%03d", n)
        lines[n] = { get_param_handle(name .. "_X1"), get_param_handle(name .. "_Y1"), get_param_handle(name .. "_X2"),
            get_param_handle(name .. "_Y2") }
    end
    count_param:set(0)

    local route = nil -- { { x = north, y = east }, ... } in map metres, KITT to the target
    local target = nil -- { x, y } of the route
    local direct = false -- the route is a straight line (flying mode), without a piece from KITT to the road
    local function publish()
        target_params.active:set(target and 1 or 0)
        if target then
            target_params.north:set(target.x)
            target_params.east:set(target.y)
        end
    end
    local next_update = 0
    local from_index, from_point = 1, nil -- where KITT is on the route (guidance.lua): the overlay starts there
    M.version = 0      -- counts new and cleared routes (guidance.lua)

    -- Plans the route from KITT to the point tx (north), tz (east): in flying mode (or straight) a straight line, else
    -- over the roads. False without a route.
    local function plan(tx, tz, straight)
        local x, _, z = base_data.getSelfCoordinates()
        if straight or tools.is_on(air_mode) then
            route, target, direct = { { x = x, y = z }, { x = tx, y = tz } }, { x = tx, y = tz }, true
            from_index, from_point = 1, nil
            publish()
            M.version = M.version + 1
            next_update = 0
            return true
        end
        -- The search runs in the simulation frame: its time (real, not model time) shows if it holds DCS up
        local started = os.clock()
        local ok, path = pcall(Terrain.findPathOnRoads, "roads", x, z, tx, tz)
        local ms = (os.clock() - started) * 1000
        if ms > SLOW_MS then
            local away = distance({ x = x, y = z }, { x = tx, y = tz }) / 1000
            log.write("KITT.Route", log.WARNING,
                string.format("findPathOnRoads took %.0f ms (to %.0f %.0f, %.1f km away)", ms, tx, tz, away))
        end
        if not ok or type(path) ~= "table" or #path < 2 then
            log.write("KITT.Route", log.INFO, string.format("no route to %.0f %.0f: %s (%.0f ms)", tx, tz,
                tostring(path), ms))
            return false
        end
        -- From KITT itself (also off the road), along the roads, to the target itself
        route, direct = { { x = x, y = z } }, false
        for _, point in ipairs(path) do route[#route + 1] = { x = point.x, y = point.y } end
        route[#route + 1] = { x = tx, y = tz } -- the target itself, also off the road
        local length = 0
        for i = 2, #route do length = length + distance(route[i], route[i - 1]) end
        log.write("KITT.Route", log.INFO,
            string.format("route to %.0f %.0f: %d points, %.1f km, %.0f ms", tx, tz, #route, length / 1000, ms))
        target = { x = tx, y = tz }
        from_index, from_point = 1, nil
        publish()
        M.version = M.version + 1
        next_update = 0
        return true
    end

    -- A route to the centre of the map, then the map centres on KITT again. False without a route.
    function M.set()
        local x, _, z = base_data.getSelfCoordinates()
        local north, east = control.offset()
        if not plan(x + north, z + east) then return false end
        control.recenter()
        return true
    end

    -- A route to an airbase of the map (not one closer than AIRBASE_MIN: KITT is there), then the map centres on KITT.
    -- next_one false: the nearest; true: the next further one than the airbase of the last call (the nearest without
    -- one, or once the route goes elsewhere; the straight line of the flying mode, planned anew to the same target,
    -- does not count). Its name (display_name), or nil without a route (after the last one, the next call starts with
    -- the nearest again).
    local airbase_order, airbase_index, airbase_target = nil, 0, nil
    function M.airbase(next_one)
        local same = target and airbase_target and target.x == airbase_target.x and target.y == airbase_target.y
        if not next_one or not same or not airbase_order then -- start over with the nearest
            local x, _, z = base_data.getSelfCoordinates()
            airbase_order, airbase_index = {}, 0
            for _, airdrome in pairs(get_terrain_related_data("Airdromes") or {}) do
                local point = airdrome.reference_point
                if point then
                    local d = math.sqrt((point.x - x) ^ 2 + (point.y - z) ^ 2)
                    if d >= AIRBASE_MIN then airbase_order[#airbase_order + 1] = { airdrome = airdrome, distance = d } end
                end
            end
            table.sort(airbase_order, function(a, b) return a.distance < b.distance end)
        end
        while airbase_index < #airbase_order do
            airbase_index = airbase_index + 1
            local airdrome = airbase_order[airbase_index].airdrome
            if plan(airdrome.reference_point.x, airdrome.reference_point.y) then
                airbase_target = target
                control.recenter()
                return airdrome.display_name or ""
            end
        end
        airbase_order = nil -- none left: the next call starts with the nearest again
        return nil
    end


    function M.clear()
        route, target = nil, nil
        publish()
        M.version = M.version + 1
        count_param:set(0)
    end

    -- KITT is at point (x north, y east) on the piece from route point index: the part driven is not drawn
    function M.driven(index, point) from_index, from_point = index, point end

    -- Every frame (Center_Console.lua): when flying mode starts, the route becomes a straight line to the same target;
    -- a straight line follows KITT (every DIRECT_TIME), also after landing: no road search then (it holds DCS up for a
    -- second or more), OK, A or B plan one over the roads
    function M.tick(now)
        local flying = tools.is_on(air_mode)
        if not target then
            was_flying = flying
            return
        end
        if flying and not was_flying and was_flying ~= nil then
            log.write("KITT.Route", log.INFO, "flying mode: straight line")
            plan(target.x, target.y, true)
        elseif direct and now >= next_direct then
            plan(target.x, target.y, true)
        end
        if direct and now >= next_direct then next_direct = now + DIRECT_TIME end
        was_flying = flying
    end

    function M.active() return route ~= nil end
    function M.points() return route end
    function M.direct() return direct end

    -- The overlay: the route on the page, joined into at most LINES pieces
    function M.update(now)
        if now < next_update then return end
        next_update = now + UPDATE_TIME
        if not route then
            count_param:set(0)
            return
        end
        local x, _, z = base_data.getSelfCoordinates()
        local north, east = control.offset()
        local cx, cz, half = x + north, z + east, control.half_width()
        local page = {}
        local function on_page(point) return { (point.y - cz) / half, (point.x - cx) / half } end
        if from_point then page[1] = on_page(from_point) end
        for i = from_point and from_index + 1 or 1, #route do page[#page + 1] = on_page(route[i]) end
        if #page < 2 then
            count_param:set(0)
            return
        end
        local min_piece, pieces = MIN_PIECE, nil
        repeat
            pieces = {}
            local last = page[1]
            for i = 2, #page do
                local p = page[i]
                if i == #page or math.abs(p[1] - last[1]) + math.abs(p[2] - last[2]) >= min_piece then
                    pieces[#pieces + 1] = { last[1], last[2], p[1], p[2] }
                    last = p
                end
            end
            min_piece = min_piece * 2
        until #pieces <= LINES
        for n, piece in ipairs(pieces) do
            for k = 1, 4 do lines[n][k]:set(piece[k]) end
        end
        count_param:set(#pieces)
        target_x:set(page[#page][1])
        target_y:set(page[#page][2])
    end

    return M
end
