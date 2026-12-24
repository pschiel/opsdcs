-- Compares world.searchObjects PYRAMID hits against an independent frustum calculation.
-- Run in SSE (opsdcs-api env=sse) on an empty Caucasus mission. First call spawns the grid and returns;
-- call again (after 1 s) to run the poses. Returns per pose: hits, expected, misses and false hits.
-- Result: forward = pos.x, horizontal angle toward pos.z, vertical toward pos.y, length along pos.x; edges are
-- generous by the object's extent (< 1 deg). The vertical limit drifts with the horizontal half angle
-- (stricter for small, wider for large; from about 75 deg the vertical limit is gone), so Goldeneye uses a
-- SPHERE broad phase and its own field-of-view test instead.

GoldeneyePyramidTest = GoldeneyePyramidTest or {}
local T = GoldeneyePyramidTest

T.center = T.center or { x = 5000, z = 330000 } -- flat plain between Krymsk and Krasnodar
T.spacing = 100
T.half = 10                                         -- grid is (2*half+1)^2 units
T.prefix = "GE-Grid"

local function vec(x, y, z) return { x = x, y = y, z = z } end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

--- rotates a and b in their plane (same convention as Goldeneye:applyRotation)
local function rotate(a, b, angle)
    local c, s = math.cos(angle), math.sin(angle)
    local ax, ay, az, bx, by, bz = a.x, a.y, a.z, b.x, b.y, b.z
    a.x, a.y, a.z = c * ax + s * bx, c * ay + s * by, c * az + s * bz
    b.x, b.y, b.z = c * bx - s * ax, c * by - s * ay, c * bz - s * az
end

--- pose from heading (deg, clockwise from north), pitch (deg, up positive), roll (deg, right wing down positive)
local function pose(p, heading, pitch, roll)
    local m = { p = p, x = vec(1, 0, 0), y = vec(0, 1, 0), z = vec(0, 0, 1) }
    rotate(m.x, m.z, math.rad(heading))
    rotate(m.x, m.y, math.rad(pitch))
    rotate(m.y, m.z, math.rad(roll))
    return m
end

--- independent frustum check; returns inside, local x/y/z, horizontal and vertical angle (deg)
local function expected(m, point, length, hh, hv)
    local d = vec(point.x - m.p.x, point.y - m.p.y, point.z - m.p.z)
    local lx, ly, lz = dot(d, m.x), dot(d, m.y), dot(d, m.z)
    local ah = math.deg(math.atan2(lz, lx))
    local av = math.deg(math.atan2(ly, lx))
    local inside = lx > 0 and math.abs(ah) <= math.deg(hh) and math.abs(av) <= math.deg(hv) and lx <= length
    return inside, lx, ly, lz, ah, av
end

function T.spawn()
    local n = 0
    for i = -T.half, T.half do
        local units = {}
        for j = -T.half, T.half do
            n = n + 1
            units[#units + 1] = {
                name = string.format("%s-%d-%d", T.prefix, i, j),
                type = "Ural-375",
                x = T.center.x + i * T.spacing,
                y = T.center.z + j * T.spacing,
                heading = 0,
                skill = "Average",
            }
        end
        coalition.addGroup(country.id.RUSSIA, Group.Category.GROUND, {
            name = string.format("%s-row-%d", T.prefix, i),
            task = "Ground Nothing",
            units = units,
            route = { points = {} },
        })
    end
    T.spawned = true
    return n
end

function T.terrain()
    local minH, maxH = math.huge, -math.huge
    for i = -T.half, T.half do
        for j = -T.half, T.half do
            local h = land.getHeight({ x = T.center.x + i * T.spacing, y = T.center.z + j * T.spacing })
            minH, maxH = math.min(minH, h), math.max(maxH, h)
        end
    end
    return minH, maxH
end

function T.run(cases)
    local ground = land.getHeight({ x = T.center.x, y = T.center.z })
    local results = {}
    for _, c in ipairs(cases) do
        local p = vec(T.center.x + (c.dx or 0), ground + c.alt, T.center.z + (c.dz or 0))
        local m = pose(p, c.heading or 0, c.pitch or -90, c.roll or 0)
        local hh, hv = math.rad(c.hfov / 2), math.rad(c.vfov / 2)
        local hits = {}
        world.searchObjects(Object.Category.UNIT, {
            id = world.VolumeType.PYRAMID,
            params = { pos = m, length = c.length, halfAngleHor = hh, halfAngleVer = hv },
        }, function(object)
            local name = object:getName()
            if name:sub(1, #T.prefix) == T.prefix then hits[name] = object:getPoint() end
            return true
        end)
        local r = { name = c.name, hits = 0, expected = 0, missed = {}, extra = {} }
        for i = -T.half, T.half do
            for j = -T.half, T.half do
                local name = string.format("%s-%d-%d", T.prefix, i, j)
                local unit = Unit.getByName(name)
                if unit then
                    local point = unit:getPoint()
                    local inside, lx, ly, lz, ah, av = expected(m, point, c.length, hh, hv)
                    local hit = hits[name] ~= nil
                    if hit then r.hits = r.hits + 1 end
                    if inside then r.expected = r.expected + 1 end
                    local info = string.format("%s lx=%.0f ah=%.1f av=%.1f", name, lx, ah, av)
                    if inside and not hit and #r.missed < 6 then r.missed[#r.missed + 1] = info end
                    if hit and not inside and #r.extra < 6 then r.extra[#r.extra + 1] = info end
                end
            end
        end
        results[#results + 1] = r
    end
    return results
end

T.cases = {
    -- straight down, 1000 m: ground footprint +-hfov/2 across x? +-vfov/2?
    { name = "down 40x20 hdg0", alt = 1000, pitch = -90, hfov = 40, vfov = 20, length = 5000 },
    { name = "down 40x20 hdg90", alt = 1000, heading = 90, pitch = -90, hfov = 40, vfov = 20, length = 5000 },
    { name = "down 40x20 hdg30 roll20", alt = 1000, heading = 30, pitch = -90, roll = 20, hfov = 40, vfov = 20, length = 5000 },
    -- oblique forward from 2 km south, looking north
    { name = "oblique -30 hdg0", alt = 800, dx = -1500, pitch = -30, hfov = 30, vfov = 20, length = 5000 },
    -- oblique, rolled 90: horizontal/vertical swap
    { name = "oblique -30 roll90", alt = 800, dx = -1500, pitch = -30, roll = 90, hfov = 30, vfov = 20, length = 5000 },
    -- length cut: down from 1000 m with length 1050 (only the centre reaches?)
    { name = "down length1050", alt = 1000, pitch = -90, hfov = 90, vfov = 90, length = 1050 },
    -- wide angle like panoramic sensors (180 deg)
    { name = "down 170x40", alt = 1000, pitch = -90, hfov = 170, vfov = 40, length = 20000 },
}

if not T.spawned then
    local n = T.spawn()
    local minH, maxH = T.terrain()
    return { spawned = n, terrainMin = minH, terrainMax = maxH }
end
return T.run(T.cases)
