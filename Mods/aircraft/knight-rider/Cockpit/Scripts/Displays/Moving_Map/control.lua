-- Zoom and panning of the moving map (EFM/src/cockpit/moving_map.cpp), north up. Systems/Center_Console.lua loads it:
-- on the map page, + and - zoom, the arrows move the map a STEP of its size, N, E, S, W a whole PAGE, the ring
-- (CENTER) centres it on KITT again. The centre stays at its offset from KITT while KITT moves.
--   KITT_MAP_ACTIVE: 1 while a TV shows the map (active())
--   KITT_MAP_VOLUME_METERS: size of the map (ZOOMS)
--   KITT_MAP_OFFSET_X, _Z: the centre of the map, m north and east of KITT
--   KITT_MAP_KITT_X, _Y, _ROTATION, _MIRROR: KITT's symbol on the map page (update(), while a TV shows the map): where
--   KITT is (page units), turned to its heading: the side view faces right (east); heading west it is mirrored (1), so
--   it turns at most 90 degrees either way and never stands on its roof
local ZOOMS = { 2500, 5000, 10000, 20000, 50000, 100000, 200000 } -- KITT_MAP_VOLUME_METERS
local DEFAULT_ZOOM = 3
local STEP = 0.1 -- arrows: part of the map size
local PAGE = 1.0 -- N, E, S, W: part of the map size
-- Half the page width in metres, as part of KITT_MAP_VOLUME_METERS: how the native map scales (overlays, route.lua)
local HALF_WIDTH = 0.5

local M = {}

local active_param = get_param_handle("KITT_MAP_ACTIVE")
local volume_param = get_param_handle("KITT_MAP_VOLUME_METERS")
local offset_x = get_param_handle("KITT_MAP_OFFSET_X")
local offset_z = get_param_handle("KITT_MAP_OFFSET_Z")
local zoom_index = DEFAULT_ZOOM
local base_data = get_base_data()
local kitt = { x = get_param_handle("KITT_MAP_KITT_X"), y = get_param_handle("KITT_MAP_KITT_Y"),
    rotation = get_param_handle("KITT_MAP_KITT_ROTATION"), mirror = get_param_handle("KITT_MAP_KITT_MIRROR") }
active_param:set(0)
volume_param:set(ZOOMS[zoom_index])
offset_x:set(0)
offset_z:set(0)

-- step: -1 = in (smaller map), 1 = out. False at the end of ZOOMS.
function M.zoom(step)
    local next_index = zoom_index + step
    if not ZOOMS[next_index] then return false end
    zoom_index = next_index
    volume_param:set(ZOOMS[zoom_index])
    return true
end

-- Moves the centre by north and east, in parts of the map size
local function move(north, east)
    local size = ZOOMS[zoom_index]
    offset_x:set(offset_x:get() + north * size)
    offset_z:set(offset_z:get() + east * size)
end

-- Arrow keys: UP, DOWN, LEFT, RIGHT
local ARROWS = { UP = { 1, 0 }, DOWN = { -1, 0 }, LEFT = { 0, -1 }, RIGHT = { 0, 1 } }
-- Page keys: N, E, S, W
local PAGES = { N = { 1, 0 }, S = { -1, 0 }, W = { 0, -1 }, E = { 0, 1 } }

-- A key on the map page; true when it did something
function M.key(name)
    if name == "PLUS" or name == "MINUS" then return M.zoom(name == "PLUS" and -1 or 1) end
    if name == "CENTER" then
        M.recenter()
        return true
    end
    local arrow, page = ARROWS[name], PAGES[name]
    if arrow then move(arrow[1] * STEP, arrow[2] * STEP) end
    if page then move(page[1] * PAGE, page[2] * PAGE) end
    return arrow ~= nil or page ~= nil
end

function M.active(on) active_param:set(on and 1 or 0) end

-- The centre of the map, m north and east of KITT
function M.offset() return offset_x:get(), offset_z:get() end

-- Centres the map on KITT again
function M.recenter()
    offset_x:set(0)
    offset_z:set(0)
end

-- Metres from the middle to the left or right edge of the page
function M.half_width() return ZOOMS[zoom_index] * HALF_WIDTH end

-- KITT's symbol: where KITT is on the page, and its turn (true heading; getHeading runs counter-clockwise)
function M.update()
    local half = M.half_width()
    kitt.x:set(-offset_z:get() / half)
    kitt.y:set(-offset_x:get() / half)
    local heading = (360 - math.deg(base_data.getHeading())) % 360
    local west = heading > 180
    kitt.mirror:set(west and 1 or 0)
    kitt.rotation:set(math.rad((west and 270 or 90) - heading))
end

return M
