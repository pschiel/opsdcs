-- Checks every camera mount of every aircraft payload: a target straight along the mount's center line,
-- at a range inside the camera's working range, must be detected by Goldeneye:scan(); a target behind the
-- aircraft must not. Aircraft level, heading north. Also reports the altitude band in which the center of
-- the image hits the ground within range (minDistance..maxDistance times the sine of the depression).
-- Usage: Missions/Empty/Caucasus - Empty.miz running, Goldeneye loaded (GoldeneyeBasedir set, all aircraft),
--   1. run this file; 2. after 2 s: return GoldeneyeGeometry.result
GoldeneyeGeometry = { result = nil }
local G = GoldeneyeGeometry

local center = { x = 5000, z = 330000 } -- flat area, same as fixture-recon-pass.lua
local function spawn(name, type, x, z)
    coalition.addGroup(country.id.RUSSIA, Group.Category.GROUND, {
        name = name, task = "Ground Nothing", route = { points = {} },
        units = { { name = name, type = type, x = x, y = z, heading = 0, skill = "Average" } },
    })
end
spawn("GE-Geo-Target", "T-72B", center.x, center.z)
spawn("GE-Geo-Behind", "T-72B", center.x - 3000, center.z) -- reference only, checked per mount below

local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

function G.run()
    local target = Unit.getByName("GE-Geo-Target")
    local tp = target:getPoint()
    local level = { p = { x = 0, y = 0, z = 0 }, x = { x = 1, y = 0, z = 0 }, y = { x = 0, y = 1, z = 0 }, z = { x = 0, y = 0, z = 1 } }
    local platform = { coalition = coalition.side.BLUE, unitName = "geometry", unitType = "test" }
    local rows, failed, checked = {}, 0, 0
    local types = {}
    for typeName in pairs(Goldeneye.aircraft) do types[#types + 1] = typeName end
    table.sort(types)
    local seen = {}
    for _, typeName in ipairs(types) do
        local aircraft = Goldeneye.aircraft[typeName]
        if not seen[aircraft] then -- sibling types share one table
            seen[aircraft] = true
            for _, payload in ipairs(aircraft.payloads) do
                for index, mount in ipairs(payload.mounts) do
                    local sensor = Goldeneye.sensors[mount.sensor]
                    local row = { aircraft = typeName, payload = payload.name, mount = index, sensor = mount.sensor }
                    rows[#rows + 1] = row
                    if not sensor then
                        row.result = "FAIL: unknown sensor"
                        failed = failed + 1
                    elseif Goldeneye:sensorInfo(sensor) == "elint" then
                        row.result = "skipped (ELINT)"
                    else
                        local pose = Goldeneye:transformPosition(level, mount.position, mount.orientation)
                        local dir = pose.x
                        local depression = math.deg(math.asin(math.max(-1, math.min(1, -dir.y))))
                        row.depression = math.floor(depression * 10 + 0.5) / 10
                        if depression < 1 then
                            row.result = "FAIL: looks at or above the horizon"
                            failed = failed + 1
                        else
                            local minD, maxD = sensor.minDistance or 0, sensor.maxDistance
                            local range = math.min(minD + 0.4 * (maxD - minD), 20000)
                            range = math.max(range, minD + 10)
                            local s = math.sin(math.rad(depression))
                            row.band = string.format("%d-%d m", math.floor(minD * s), math.floor(maxD * s))
                            row.altitude = math.floor(range * s)
                            local p = { x = tp.x - dir.x * range, y = tp.y + 1 - dir.y * range, z = tp.z - dir.z * range }
                            local placed = { p = p, x = pose.x, y = pose.y, z = pose.z }
                            local found = false
                            for _, d in ipairs(Goldeneye:scan(platform, sensor, placed)) do
                                if d.name == "GE-Geo-Target" then found = true end
                            end
                            -- control: the same camera turned 180 deg about its own up axis must not see the target
                            local back = { p = p, x = { x = -pose.x.x, y = -pose.x.y, z = -pose.x.z }, y = pose.y,
                                z = { x = -pose.z.x, y = -pose.z.y, z = -pose.z.z } }
                            local foundBack = false
                            if sensor.horizFOV < 180 then
                                for _, d in ipairs(Goldeneye:scan(platform, sensor, back)) do
                                    if d.name == "GE-Geo-Target" then foundBack = true end
                                end
                            end
                            checked = checked + 1
                            if not found then
                                row.result = "FAIL: target on the center line not detected"
                                failed = failed + 1
                            elseif foundBack then
                                row.result = "FAIL: detected when turned around"
                                failed = failed + 1
                            else
                                row.result = "ok"
                            end
                        end
                    end
                end
            end
        end
    end
    G.result = { checked = checked, failed = failed, rows = rows }
    -- compact view: failures and one line per mount
    local lines = {}
    for _, row in ipairs(rows) do
        lines[#lines + 1] = string.format("%s | %s | #%d %s | dep %s | band %s | %s", row.aircraft, row.payload, row.mount,
            row.sensor, tostring(row.depression or "-"), row.band or "-", row.result)
    end
    G.lines = lines
end

timer.scheduleFunction(function()
    local ok, err = pcall(G.run)
    if not ok then G.result = { error = tostring(err) } end
end, nil, timer.getTime() + 1)
return "payload geometry scheduled"
