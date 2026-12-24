-- Goldeneye test fixture: grid of enemy trucks (plus statics, friendly trucks, decoys) around x 5000, z 330000;
-- checks every camera frame against an independent field-of-view calculation, counts markers and getStats().
-- Uses the running Goldeneye with its options (settings zone); loads goldeneye-mission.lua only when Goldeneye
-- is not running. Changes options only when GoldeneyeTestOptions sets them (reveal).
-- Mission (two DO SCRIPT actions at mission start, goldeneye folder in Saved Games/<profile>/Scripts/goldeneye):
--   GoldeneyeBasedir = lfs.writedir() .. "Scripts/goldeneye/"
--   dofile(GoldeneyeBasedir .. "goldeneye-mission.lua")
-- and
--   GoldeneyeTestOptions = { player = true }
--   dofile(GoldeneyeBasedir .. "tests/fixture-recon-pass.lua")
-- Player mode (player = true): no aircraft spawned; a player unit named "GE-Recon-1-1" is checked once it exists.
-- AI mode (Missions/Empty/Caucasus - Empty.miz): spawns AI F-16 GE-Recon-1-1..n-1 8 km south of the grid heading
--   north, recording "Test: vertical + panoramic"; the pass takes about 60 s model time.
-- GoldeneyeTestOptions: { player, payload, agl, speed, reveal = "instant"|"rtb", aircraft, filler, fillerRadius }
-- Results: return GoldeneyeTest.report(); GoldeneyeTest.land() returns the film without landing conditions.

GoldeneyeTest = {}
local T = GoldeneyeTest

local opts = rawget(_G, "GoldeneyeTestOptions") or {}
T.agl = opts.agl or 1000
T.speed = opts.speed or 200
T.payload = opts.payload or "Test: vertical + panoramic"
T.reveal = opts.reveal -- nil: keep Goldeneye's option
T.aircraftCount = opts.aircraft or 1                -- AI mode: recon aircraft side by side, all recording
T.marginDeg = 1.0                                   -- angles within this margin of an edge are not judged
T.marginRange = 25                                  -- ranges within this margin of a limit are not judged

T.frames = {}    -- per mount: { frames, expected, hits, missing = {}, extra = {}, poseDown = { min, max } }
T.seen = {}      -- name -> true when detected in any frame
T.expectedOnce = {} -- name -> true when expected in any frame

local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

------------------------------------------------------------------------------
-- spawning: targets from tests/spawn-targets.lua (once per mission), optional filler, AI recon aircraft

local spawn = rawget(_G, "GoldeneyeSpawn") or dofile(GoldeneyeBasedir .. "tests/spawn-targets.lua")
T.units = spawn.units    -- name -> { role = "grid"|"static"|"blue"|"decoy"|"target", isStatic }
T.center = spawn.center
T.spacing = spawn.spacing
T.half = spawn.half

function T.spawnFiller()
    -- optional load: red filler trucks on a regular 2D grid around the center (not judged)
    local c = T.center
    local filler, fillerRadius = opts.filler or 0, opts.fillerRadius or 20000
    local side = math.ceil(math.sqrt(filler))
    local n = 0
    for i = 0, side - 1 do
        local units = {}
        for j = 0, side - 1 do
            if n >= filler then break end
            n = n + 1
            units[#units + 1] = {
                name = string.format("GE-Fill-%d-%d", i, j),
                type = "Ural-375",
                x = c.x - fillerRadius + (i + 0.5) * 2 * fillerRadius / side,
                y = c.z - fillerRadius + (j + 0.5) * 2 * fillerRadius / side,
                heading = 0,
                skill = "Average",
            }
        end
        if #units > 0 then
            coalition.addGroup(country.id.RUSSIA, Group.Category.GROUND, {
                name = "GE-Fill-" .. i, task = "Ground Nothing", units = units, route = { points = {} },
            })
        end
    end
    T.fillerCount = n
end

function T.spawnRecon()
    if opts.player then return end -- player mode: client slot GE-Recon-1-1 of the test mission
    local c = T.center
    local ground = land.getHeight({ x = c.x, y = c.z })
    local alt = ground + T.agl
    local startX, endX = c.x - 8000, c.x + 20000
    -- aircraft k flies 400 m east of aircraft k-1 (k = 1 on the grid center line), group GE-Recon-k, unit GE-Recon-k-1
    for k = 1, T.aircraftCount do
        local z = c.z + (k - 1) * 400
        coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
            name = "GE-Recon-" .. k,
            task = "Reconnaissance",
            units = { {
                name = "GE-Recon-" .. k .. "-1",
                type = "F-16C_50",
                x = startX, y = z, alt = alt, alt_type = "BARO",
                speed = T.speed, heading = 0, psi = 0,
                skill = "High",
                payload = { pylons = {}, fuel = 3249, flare = 0, chaff = 0, gun = 100 },
                callsign = { 1, 1, k, name = "Enfield1" .. k },
            } },
            route = { points = {
                { x = startX, y = z, alt = alt, alt_type = "BARO", speed = T.speed, type = "Turning Point", action = "Turning Point",
                    task = { id = "ComboTask", params = { tasks = {} } } },
                { x = endX, y = z, alt = alt, alt_type = "BARO", speed = T.speed, type = "Turning Point", action = "Turning Point",
                    task = { id = "ComboTask", params = { tasks = {} } } },
            } },
        })
    end
end

------------------------------------------------------------------------------
-- independent expectation (written separately from Goldeneye:inFieldOfView)

--- returns "in", "out" or nil (too close to an edge to judge)
local function judge(sensor, pose, point, panoramic)
    local d = { x = point.x - pose.p.x, y = point.y - pose.p.y, z = point.z - pose.p.z }
    local range = math.sqrt(dot(d, d))
    local f, u, r = dot(d, pose.x), dot(d, pose.y), dot(d, pose.z)
    local mR, mA = T.marginRange, T.marginDeg
    local minD, maxD = sensor.minDistance or 0, sensor.maxDistance
    -- angle margins: distance of the object's angle to each edge, in degrees (positive = inside)
    local a1, a2
    if panoramic then
        a1 = sensor.horizFOV / 2 - math.abs(math.deg(math.atan2(r, f)))
        a2 = sensor.vertFOV / 2 - math.abs(math.deg(math.atan2(u, math.sqrt(f * f + r * r))))
    else
        if f <= 0 then return "out" end
        a1 = sensor.horizFOV / 2 - math.deg(math.atan(math.abs(r) / f))
        a2 = sensor.vertFOV / 2 - math.deg(math.atan(math.abs(u) / f))
    end
    local margins = { range - minD, maxD - range }
    local inside = margins[1] >= 0 and margins[2] >= 0 and a1 >= 0 and a2 >= 0
    local clear = math.abs(margins[1]) > mR and math.abs(margins[2]) > mR and math.abs(a1) > mA and math.abs(a2) > mA
    if inside and clear then return "in" end
    if not inside then
        -- outside by a clear margin on at least one violated limit
        if (margins[1] < -mR) or (margins[2] < -mR) or (a1 < -mA) or (a2 < -mA) then return "out" end
    end
    return nil
end

function T.onFrame(platform, index, frame, pose, detections)
    local mount = platform.payload.mounts[index]
    local sensor = Goldeneye.sensors[mount.sensor]
    local panoramic = Goldeneye:sensorType(sensor).view == "sweep"
    local id = platform.unitName .. " #" .. index
    local stats = T.frames[id]
    if not stats then
        stats = { id = id, platform = platform, index = index, sensor = mount.sensor, frames = 0, expected = 0, hits = 0,
            missing = {}, extra = {}, poseDownMin = 1, poseDownMax = -1 }
        T.frames[id] = stats
    end
    stats.frames = stats.frames + 1
    -- a vertical mount on a level aircraft looks down: pose.x.y close to -1
    stats.poseDownMin = math.min(stats.poseDownMin, -pose.x.y)
    stats.poseDownMax = math.max(stats.poseDownMax, -pose.x.y)

    local hit = {}
    for _, detection in ipairs(detections) do
        hit[detection.name] = true
        T.seen[detection.name] = true
    end
    for name, info in pairs(T.units) do
        local object = info.isStatic and StaticObject.getByName(name) or Unit.getByName(name)
        if object and object:isExist() then
            local verdict = judge(sensor, pose, object:getPoint(), panoramic)
            local enemy = info.role == "grid" or info.role == "static" or info.role == "decoy" or info.role == "target"
            if verdict == "in" and enemy then
                stats.expected = stats.expected + 1
                T.expectedOnce[name] = true
                if hit[name] then stats.hits = stats.hits + 1
                elseif #stats.missing < 8 then stats.missing[#stats.missing + 1] = string.format("f%d %s", frame, name) end
            elseif hit[name] and (verdict == "out" or not enemy) then
                if #stats.extra < 8 then stats.extra[#stats.extra + 1] = string.format("f%d %s (%s)", frame, name, info.role) end
            end
        end
    end
end

------------------------------------------------------------------------------

function T.load()
    if not (Goldeneye and Goldeneye.isRunning) then
        Goldeneye = nil
        dofile(GoldeneyeBasedir .. "goldeneye-mission.lua")
    end
    if T.reveal then Goldeneye.options.reveal = T.reveal end
    Goldeneye.onFrame = T.onFrame
end

T.platforms = {}

function T.startRecording()
    for k = 1, T.aircraftCount do
        local unit = Unit.getByName("GE-Recon-" .. k .. "-1")
        if not unit then
            T.error = "recon unit not found: GE-Recon-" .. k .. "-1"
            return
        end
        local platform = Goldeneye:addPlatform(unit, { menu = false })
        if not platform then
            T.error = "platform not added: GE-Recon-" .. k .. "-1"
            return
        end
        T.platforms[#T.platforms + 1] = platform
        Goldeneye:selectPayload(platform, T.payload, { immediate = true })
        for index in ipairs(platform.mounts) do
            Goldeneye:setRecording(platform, index, true)
        end
    end
    T.platform = T.platforms[1]
end

--- "Return film" without the landing conditions (reveal = "rtb" develops the film), all recon aircraft
function T.land()
    for _, platform in ipairs(T.platforms) do Goldeneye:returnFilm(platform, { force = true }) end
end

function T.report()
    if opts.player and not T.platform then T.attachPlayer() end -- MP: the client joins after the fixture
    local unit = Unit.getByName("GE-Recon-1-1")
    local result = { reveal = Goldeneye.options.reveal, realism = Goldeneye.options.realism, error = T.error, mounts = {}, aircraftCount = T.aircraftCount, filler = T.fillerCount }
    if unit then
        local p = unit:getPoint()
        result.aircraft = string.format("x-center=%.0f lateral=%.0f agl=%.0f", p.x - T.center.x, p.z - T.center.z,
            p.y - land.getHeight({ x = p.x, y = p.z }))
        result.passed = p.x > T.center.x + T.half * T.spacing + 3000
    end
    local ids = {}
    for id in pairs(T.frames) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local stats = T.frames[id]
        local state = stats.platform.mounts[stats.index]
        result.mounts[#result.mounts + 1] = {
            id = id,
            sensor = stats.sensor,
            frames = stats.frames,
            framesLeft = state.framesLeft,
            expected = stats.expected,
            hits = stats.hits,
            missing = stats.missing,
            extra = stats.extra,
            lookDown = string.format("%.3f..%.3f", stats.poseDownMin, stats.poseDownMax),
        }
    end
    local byRole, expectedOnce, seenNotExpected = {}, 0, {}
    for name, info in pairs(T.units) do
        if T.seen[name] then byRole[info.role] = (byRole[info.role] or 0) + 1 end
        if T.expectedOnce[name] then expectedOnce = expectedOnce + 1 end
    end
    result.detectedByRole = byRole
    result.expectedOnce = expectedOnce
    local pending = 0
    for _, platform in ipairs(T.platforms) do
        for _ in pairs(platform.pending) do pending = pending + 1 end
    end
    if #T.platforms == 0 and T.platform then
        for _ in pairs(T.platform.pending) do pending = pending + 1 end
    end
    result.pending = pending
    local marks = 0
    for _, mark in ipairs(world.getMarkPanels() or {}) do
        if mark.idx and mark.idx > Goldeneye.options.markerIdBase then marks = marks + 1 end
    end
    result.markers = marks
    result.stats = Goldeneye:getStats()
    return result
end

------------------------------------------------------------------------------

--- player mode: Goldeneye adds the seated player on S_EVENT_BIRTH; payload and REC go through the F10 menu
function T.attachPlayer()
    local unit = Unit.getByName("GE-Recon-1-1")
    T.platform = unit and Goldeneye:platformByUnit(unit) or nil
    return T.platform ~= nil
end

T.load()
T.spawnFiller()
T.spawnRecon()
if opts.player then
    timer.scheduleFunction(function() T.attachPlayer() end, nil, timer.getTime() + 1)
else
    timer.scheduleFunction(function()
        local ok, err = pcall(T.startRecording)
        if not ok then T.error = tostring(err) end
    end, nil, timer.getTime() + 1.5)
end
return "fixture spawned"
