-- Feature checks without flying: information categories and range degradation, ELINT (radar on/off),
-- terrain masking, static object types, BDA (destroyed unit), realism presets, persistence.
-- Synthetic camera poses through Goldeneye:scan(); each check reports ok/FAIL with details.
-- Usage: Missions/Empty/Caucasus - Empty.miz running, Goldeneye loaded (GoldeneyeBasedir set),
--   1. run this file; 2. after about 15 s: return GoldeneyeFeatures.result
GoldeneyeFeatures = { result = nil, checks = {} }
local F = GoldeneyeFeatures
local center = { x = 5000, z = 330000 }
local BLUE = { coalition = coalition.side.BLUE, unitName = "features", unitType = "test" }

local function check(name, ok, details)
    F.checks[#F.checks + 1] = { name = name, result = ok and "ok" or "FAIL", details = details }
end

local function ground(name, type, x, z, opts)
    coalition.addGroup(country.id.RUSSIA, Group.Category.GROUND, {
        name = name, task = "Ground Nothing", route = { points = {} },
        units = { { name = name, type = type, x = x, y = z, heading = 0, skill = "Excellent" } },
    })
    if opts and opts.alarm then
        local group = Group.getByName(name)
        if group then group:getController():setOption(AI.Option.Ground.id.ALARM_STATE, opts.alarm) end
    end
end

--- camera pose looking along dir (unit vector) from point p; up vector built from world up
local function poseLooking(p, dir)
    local up = { x = 0, y = 1, z = 0 }
    if math.abs(dir.y) > 0.99 then up = { x = 1, y = 0, z = 0 } end
    -- right = dir x up, then up = right x dir
    local r = { x = dir.y * up.z - dir.z * up.y, y = dir.z * up.x - dir.x * up.z, z = dir.x * up.y - dir.y * up.x }
    local n = math.sqrt(r.x * r.x + r.y * r.y + r.z * r.z)
    r = { x = r.x / n, y = r.y / n, z = r.z / n }
    local u = { x = r.y * dir.z - r.z * dir.y, y = r.z * dir.x - r.x * dir.z, z = r.x * dir.y - r.y * dir.x }
    return { p = p, x = dir, y = u, z = r }
end

local function above(point, height)
    return poseLooking({ x = point.x, y = point.y + height, z = point.z }, { x = 0, y = -1, z = 0 })
end

local function scanFor(sensorName, pose, wanted)
    local sensor = Goldeneye.sensors[sensorName]
    for _, d in ipairs(Goldeneye:scan(BLUE, sensor, pose)) do
        if d.name == wanted then
            Goldeneye:qualify(d, sensor, Goldeneye:sensorInfo(sensor))
            return d
        end
    end
    return nil
end

--- a target in a valley and a ridge between it and the camera (searched in the Caucasus mountains)
local function findRidge()
    for x = -270000, -200000, 3000 do
        for z = 640000, 760000, 3000 do
            local t = { x = x, y = land.getHeight({ x = x, y = z }), z = z }
            if land.getSurfaceType({ x = x, y = z }) == land.SurfaceType.LAND then
                for _, dz in ipairs({ 2500, -2500 }) do
                    local mz = z + dz
                    local m = land.getHeight({ x = x, y = mz })
                    if m > t.y + 500 then return t, { x = x, y = m, z = mz }, dz end
                end
            end
        end
    end
end

function F.setup()
    -- information and degradation: one truck on flat ground
    ground("GE-F-Truck", "Ural-375", center.x, center.z)
    -- ELINT: SA-6 search/track radar with radar on (alarm red) and off (alarm green)
    ground("GE-F-RadarOn", "Kub 1S91 str", center.x + 8000, center.z, { alarm = 2 })
    ground("GE-F-RadarOff", "Kub 1S91 str", center.x + 8000, center.z + 3000, { alarm = 1 })
    -- statics of different kinds around a second point
    F.statics = {}
    for i, type in ipairs({ "Ural-375", "Hangar A", "Comms tower M", "FARP Ammo Dump Coating", "Tank", ".Command Center", "Bunker", "Shelter" }) do
        local name = "GE-F-Static-" .. i
        pcall(coalition.addStaticObject, country.id.RUSSIA, { name = name, type = type, x = center.x - 6000 + i * 60, y = center.z, heading = 0 })
        F.statics[#F.statics + 1] = { name = name, type = type }
    end
    -- BDA: a truck destroyed before the scan (its wreck stays a unit with life 0)
    ground("GE-F-Wreck", "Ural-375", center.x + 300, center.z)
    timer.scheduleFunction(function()
        local wreck = Unit.getByName("GE-F-Wreck")
        if wreck then trigger.action.explosion(wreck:getPoint(), 800) end
    end, nil, timer.getTime() + 2)
    -- terrain masking
    F.ridgeTarget, F.ridgeTop, F.ridgeDz = findRidge()
    if F.ridgeTarget then ground("GE-F-Valley", "T-72B", F.ridgeTarget.x, F.ridgeTarget.z) end
end

function F.run()
    local truck = Unit.getByName("GE-F-Truck"):getPoint()
    -- 1. information categories and degradation (KS-87B: 1524-3048 m, degradation from 1829 m)
    local near = scanFor("KS-87B", above(truck, 1600), "GE-F-Truck")
    local far = scanFor("KS-87B", above(truck, 2800), "GE-F-Truck")
    check("photo near: high, exact type, status, no error", near and near.info == "high" and near.status ~= nil and near.error == 0,
        near and string.format("info %s, status %s, error %d", near.info, tostring(near.status), near.error))
    check("photo far: low, no status, position error", far and far.info == "low" and far.status == nil and far.error > 0,
        far and string.format("info %s, status %s, error %d m, class %s", far.info, tostring(far.status), far.error, far.className))
    local ir = scanFor("AAD-5", above(truck, 500), "GE-F-Truck")
    check("IR line scanner: low (class only)", ir and ir.info == "low", ir and ("info " .. ir.info .. ", class " .. ir.className))
    local slarSensor = Goldeneye.sensors["Raphael-TH"]
    check("SLAR: group", Goldeneye:sensorInfo(slarSensor) == "group", Goldeneye:sensorInfo(slarSensor))

    -- 2. ELINT: ASTAC sphere, only the radiating unit
    local radarOn = Unit.getByName("GE-F-RadarOn")
    local onActive = radarOn and select(1, radarOn:getRadar())
    local radarOff = Unit.getByName("GE-F-RadarOff")
    local offActive = radarOff and select(1, radarOff:getRadar())
    local astac = Goldeneye.sensors["ASTAC"]
    local found = {}
    for _, d in ipairs(Goldeneye:scan(BLUE, astac, above(radarOn:getPoint(), 5000))) do found[d.name] = true end
    check("ELINT: radar on found, radar off not, truck not", found["GE-F-RadarOn"] == (onActive and true or nil)
        and not found["GE-F-RadarOff"] and not found["GE-F-Truck"],
        string.format("getRadar on=%s off=%s; found on=%s off=%s truck=%s", tostring(onActive), tostring(offActive),
            tostring(found["GE-F-RadarOn"]), tostring(found["GE-F-RadarOff"]), tostring(found["GE-F-Truck"])))

    -- 3. terrain masking: camera beyond the ridge, line to the target passes 150 m below the ridge top
    if F.ridgeTarget then
        local t, m = Unit.getByName("GE-F-Valley"):getPoint(), F.ridgeTop
        local s = { x = t.x, y = t.y + (m.y - 150 - t.y) * 2, z = t.z + F.ridgeDz * 2 }
        local d = { x = t.x - s.x, y = t.y - s.y, z = t.z - s.z }
        local n = math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
        local hidden = scanFor("CA-200-LOROP", poseLooking(s, { x = d.x / n, y = d.y / n, z = d.z / n }), "GE-F-Valley")
        local s2 = { x = t.x, y = t.y + 4000, z = t.z + F.ridgeDz * 2 }
        local d2 = { x = t.x - s2.x, y = t.y - s2.y, z = t.z - s2.z }
        local n2 = math.sqrt(d2.x * d2.x + d2.y * d2.y + d2.z * d2.z)
        local visible = scanFor("CA-200-LOROP", poseLooking(s2, { x = d2.x / n2, y = d2.y / n2, z = d2.z / n2 }), "GE-F-Valley")
        check("terrain masking: hidden behind ridge, visible from above", hidden == nil and visible ~= nil,
            string.format("ridge %d m above target; hidden found=%s, from 4000 m found=%s", math.floor(m.y - t.y),
                tostring(hidden ~= nil), tostring(visible ~= nil)))
    else
        check("terrain masking", false, "no ridge found")
    end

    -- 4. statics: each spawned static type is found by a vertical photo from 2000 m
    local detail = {}
    local allFound = true
    for _, s in ipairs(F.statics) do
        local object = StaticObject.getByName(s.name)
        if object then
            local d = scanFor("KS-87B", above(object:getPoint(), 2000), s.name)
            if not d then allFound = false end
            detail[#detail + 1] = string.format("%s: %s", s.type, d and (d.className .. ", " .. tostring(d.status)) or "NOT FOUND")
        else
            detail[#detail + 1] = s.type .. ": not spawned"
        end
    end
    check("static object types detected", allFound, table.concat(detail, "; "))

    -- 5. BDA: the destroyed truck is still found by the scan and reported "Destroyed"
    local wreck = scanFor("KS-87B", above(truck, 1700), "GE-F-Wreck")
    check("BDA: destroyed truck found, status Destroyed", wreck and wreck.status == "Destroyed",
        wreck and string.format("info %s, status %s", wreck.info, tostring(wreck.status)) or "NOT FOUND")

    -- 6. realism presets
    local saved = {}
    for k, v in pairs(Goldeneye.options) do saved[k] = v end
    local presets = {}
    for _, name in ipairs({ "arcade", "intermediate", "simulation" }) do
        Goldeneye.options.realism = name
        Goldeneye:applyZoneOptions()
        local o = Goldeneye.options
        presets[name] = string.format("auto %s, engineOff %s, dev %d, mount %d", tostring(o.autoReturnFilm),
            tostring(o.returnRequiresEngineOff), o.developmentTime, o.payloadSelectTime)
    end
    for k, v in pairs(saved) do Goldeneye.options[k] = v end
    check("realism presets", presets.arcade == "auto true, engineOff false, dev 0, mount 5"
        and presets.intermediate == "auto false, engineOff true, dev 60, mount 60"
        and presets.simulation == "auto false, engineOff true, dev 1200, mount 300",
        presets.arcade .. " | " .. presets.intermediate .. " | " .. presets.simulation)

    -- 7. persistence: reveal the truck, save, clear, load into a merge, compare
    local side = coalition.side.BLUE
    if not near then
        check("persistence", false, "no detection to save (photo near failed)")
    elseif io and lfs then
        near.time, near.sensor, near.platform = timer.getTime(), "KS-87B", "features"
        near.stamp = Goldeneye:timestamp(near.time)
        Goldeneye:reveal(side, near)
        local stamp, time = near.stamp, near.time
        Goldeneye:saveIntel("goldeneye-features-test.json")
        Goldeneye:clearIntel(side)
        Goldeneye:loadIntel("goldeneye-features-test.json", { merge = true })
        local loaded = Goldeneye.intel[side] and Goldeneye.intel[side][near.key]
        os.remove(lfs.writedir() .. "goldeneye-features-test.json")
        -- same mission: the time derived from the stamp equals the original time
        check("persistence keeps type, status, stamp and time", loaded and loaded.displayName == near.displayName
            and loaded.status == near.status and loaded.stamp == stamp and math.abs(loaded.time - time) < 0.01,
            loaded and string.format("%s, %s, %s, time %.1f (was %.1f)", loaded.displayName, tostring(loaded.status),
                Goldeneye:dtg(loaded.stamp), loaded.time, time) or "not loaded")
        Goldeneye:clearIntel(side)
    else
        check("persistence", false, "needs io and lfs")
    end

    local failed = 0
    for _, c in ipairs(F.checks) do if c.result ~= "ok" then failed = failed + 1 end end
    F.result = { failed = failed, checks = F.checks }
end

F.setup()
-- radars need some seconds to switch on
timer.scheduleFunction(function()
    local ok, err = pcall(F.run)
    if not ok then F.result = { error = tostring(err), checks = F.checks } end
end, nil, timer.getTime() + 10)
return "features scheduled"
