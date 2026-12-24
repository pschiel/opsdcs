-- Live SSE harness for sling-load collision and conversion tests.
-- Load through opsdcs-api after the mission is running and unpaused.

local TEST_CARGO_NAME = "Static Cargo Test-1"
local HELICOPTER_NAME = "Rotary-1-1"

local RADIO_MENU = 179
local RADIO_NEAREST_CARGO = 971 -- F6
local RADIO_FIRST_ITEM = 966 -- F1
local EXTERNAL_CARGO_HOOK = 1633

local OVERHEAD_CONSOLE = 22
local EXTERNAL_CARGO_EQUIPMENT = 31
local EMERGENCY_COVER_COMMAND = 3165
local EMERGENCY_RELEASE_COMMAND = 3167
local EMERGENCY_COVER_ARGUMENT = 554
local EMERGENCY_RELEASE_ARGUMENT = 555
local HOOK_MASTER_COMMAND = 3161
local HOOK_SELECTOR_COMMAND = 3164
local HOOK_MASTER_ARGUMENT = 552
local HOOK_SELECTOR_ARGUMENT = 553
local NORMAL_RELEASE_COVER_COMMAND = 3005
local NORMAL_RELEASE_COMMAND = 3007
local NORMAL_RELEASE_COVER_ARGUMENT = 1281
local NORMAL_RELEASE_ARGUMENT = 1282

local LOG_PREFIX = "[sling-cargo-test] "
local HOOK_DELAY = 0.5
local HOOK_HOLD = 3.0
local RELEASE_DELAY = 1.0
local SPAWN_SETTLE = 2.5
local BETWEEN_CARGO_DELAY = 1.0
local MONITOR_INTERVAL = 0.1
local MAX_HOOKED_SPEED = 0.5
local MAX_HOOKED_TILT = 10.0
local MAX_HOOKED_AGL_CHANGE = 0.5
local MAX_HOOKED_HORIZONTAL_SHIFT = 0.75
local MIN_LIFE_LOSS = 0.5
local HELICOPTER_CLEARANCE = 4.0 -- metres from helicopter origin to cargo footprint
local previousHarness = SlingCargoTest

local Harness = {
    cargoName = TEST_CARGO_NAME,
    helicopterName = HELICOPTER_NAME,
    samples = {},
    spawnCount = 0,
}
SlingCargoTest = Harness

local function highestUnitId()
    local highest = 0
    local function visit(value)
        if type(value) ~= "table" then
            return
        end
        if type(value.unitId) == "number" then
            highest = math.max(highest, value.unitId)
        end
        for _, child in pairs(value) do
            if type(child) == "table" then
                visit(child)
            end
        end
    end
    visit(env.mission.coalition)

    for _, side in pairs({coalition.side.RED, coalition.side.BLUE, coalition.side.NEUTRAL}) do
        for _, object in pairs(coalition.getStaticObjects(side) or {}) do
            highest = math.max(highest, object:getID())
        end
        for category = 0, 3 do
            for _, group in pairs(coalition.getGroups(side, category) or {}) do
                for _, unit in pairs(group:getUnits() or {}) do
                    highest = math.max(highest, unit:getID())
                end
            end
        end
    end
    return highest
end

Harness.nextUnitId = math.max(
    highestUnitId() + 1,
    previousHarness and previousHarness.nextUnitId or 0
)

local function log(message)
    env.info(LOG_PREFIX .. message)
end

local function schedule(delay, label, fn)
    timer.scheduleFunction(function()
        local ok, result = pcall(fn)
        if not ok then
            env.error(LOG_PREFIX .. label .. " failed: " .. tostring(result))
        end
        return nil
    end, nil, timer.getTime() + delay)
end

-- Returns the static named `name`, else the first authored cargo static.
local function findAuthoredCargo(name)
    local fallback
    for _, coalitionData in pairs(env.mission.coalition or {}) do
        for _, countryData in pairs(coalitionData.country or {}) do
            local static = countryData.static
            for _, group in pairs(static and static.group or {}) do
                for _, unit in pairs(group.units or {}) do
                    if unit.name == name or (fallback == nil and unit.canCargo) then
                        local found = {
                            name = unit.name,
                            countryId = countryData.id,
                            x = unit.x,
                            z = unit.y,
                            heading = unit.heading or group.heading or 0,
                            type = unit.type,
                            mass = unit.mass,
                        }
                        if unit.name == name then
                            return found
                        end
                        fallback = found
                    end
                end
            end
        end
    end
    return fallback
end

Harness.anchor = findAuthoredCargo(TEST_CARGO_NAME)
if Harness.anchor then
    Harness.cargoName = Harness.anchor.name
end

local function vecLength(v)
    return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
end

function Harness.measure(label, quiet)
    local cargo = StaticObject.getByName(Harness.cargoName)
    local helicopter = Unit.getByName(Harness.helicopterName)
    local sample = {
        label = label,
        time = timer.getTime(),
        cargoName = Harness.cargoName,
        cargoExists = cargo ~= nil and cargo:isExist(),
        helicopterExists = helicopter ~= nil and helicopter:isExist(),
    }

    if sample.cargoExists then
        local point = cargo:getPoint()
        local position = cargo:getPosition()
        local velocity = cargo:getVelocity()
        local terrain = land.getHeight({x = point.x, y = point.z})
        local upY = math.max(-1, math.min(1, position.y.y))
        sample.cargo = {
            unitId = cargo:getID(),
            point = point,
            terrain = terrain,
            originAGL = point.y - terrain,
            tiltDegrees = math.deg(math.acos(upY)),
            speed = vecLength(velocity),
            arg540 = cargo:getDrawArgumentValue(540),
            box = cargo:getDesc().box,
        }
    end

    if sample.helicopterExists then
        sample.helicopter = {
            point = helicopter:getPoint(),
            life = helicopter:getLife(),
            life0 = helicopter:getLife0(),
        }
    end

    if sample.cargo and sample.helicopter then
        local cp = sample.cargo.point
        local hp = sample.helicopter.point
        local dx, dz = cp.x - hp.x, cp.z - hp.z
        sample.relative = {
            horizontal = math.sqrt(dx * dx + dz * dz),
            vertical = cp.y - hp.y,
        }
    end

    Harness.samples[#Harness.samples + 1] = sample
    if quiet then
        return sample
    elseif sample.cargo then
        log(string.format(
            "%s t=%.3f hooked=%.0f originAGL=%.6f tilt=%.4f speed=%.4f distance=%.3f",
            label,
            sample.time,
            sample.cargo.arg540,
            sample.cargo.originAGL,
            sample.cargo.tiltDegrees,
            sample.cargo.speed,
            sample.relative and sample.relative.horizontal or -1
        ))
    else
        log(string.format("%s t=%.3f cargo missing", label, sample.time))
    end
    return sample
end

local function sendMissionCommands(commands)
    local code = ""
    for _, command in ipairs(commands) do
        code = code .. "a_set_command(" .. command .. ");"
    end
    local result, ok = net.dostring_in("mission", code)
    if ok == false then
        error(result)
    end
end

local function setCockpitValue(device, argument, command, value)
    local code = string.format([[
        local panel = GetDevice(0)
        local before = panel:get_argument_value(%d)
        local value = %g
        if math.abs(before - value) > 0.01 then
            GetDevice(%d):performClickableAction(%d, value, false)
        end
        return string.format("%%g,%%g", before, value)
    ]], argument, value, device, command)
    local result, ok = net.dostring_in("export", code)
    if ok == false then
        error(result)
    end
    return result
end

function Harness.selectNearestCargo()
    sendMissionCommands({RADIO_MENU, RADIO_NEAREST_CARGO, RADIO_FIRST_ITEM})
    log("selected nearest cargo through radio menu")
end

function Harness.hook()
    sendMissionCommands({EXTERNAL_CARGO_HOOK})
    log("sent iCommandExtCargoHook")
end

local function resetReleaseControls()
    local master = setCockpitValue(
        OVERHEAD_CONSOLE,
        HOOK_MASTER_ARGUMENT,
        HOOK_MASTER_COMMAND,
        0.1
    )
    local selector = setCockpitValue(
        OVERHEAD_CONSOLE,
        HOOK_SELECTOR_ARGUMENT,
        HOOK_SELECTOR_COMMAND,
        0
    )
    local normalRelease = setCockpitValue(
        EXTERNAL_CARGO_EQUIPMENT,
        NORMAL_RELEASE_ARGUMENT,
        NORMAL_RELEASE_COMMAND,
        0
    )
    local normalCover = setCockpitValue(
        EXTERNAL_CARGO_EQUIPMENT,
        NORMAL_RELEASE_COVER_ARGUMENT,
        NORMAL_RELEASE_COVER_COMMAND,
        0
    )
    local emergencyRelease = setCockpitValue(
        OVERHEAD_CONSOLE,
        EMERGENCY_RELEASE_ARGUMENT,
        EMERGENCY_RELEASE_COMMAND,
        0
    )
    local emergencyCover = setCockpitValue(
        OVERHEAD_CONSOLE,
        EMERGENCY_COVER_ARGUMENT,
        EMERGENCY_COVER_COMMAND,
        0
    )
    log(string.format(
        "reset release controls master=%s selector=%s normal=%s/%s emergency=%s/%s",
        tostring(master),
        tostring(selector),
        tostring(normalRelease),
        tostring(normalCover),
        tostring(emergencyRelease),
        tostring(emergencyCover)
    ))
end

local function armNormalReleaseControls()
    local master = setCockpitValue(
        OVERHEAD_CONSOLE,
        HOOK_MASTER_ARGUMENT,
        HOOK_MASTER_COMMAND,
        0.2
    )
    local selector = setCockpitValue(
        OVERHEAD_CONSOLE,
        HOOK_SELECTOR_ARGUMENT,
        HOOK_SELECTOR_COMMAND,
        0.4
    )
    log("armed normal release controls master=" .. tostring(master) .. " selector=" .. tostring(selector))
end

function Harness.selectAndHook(delay)
    resetReleaseControls()
    Harness.selectNearestCargo()
    schedule(delay or 0.5, "hook", function()
        Harness.hook()
        Harness.measure("hook-command")
    end)
end

function Harness.emergencyRelease(coverDelay)
    local cover = setCockpitValue(
        OVERHEAD_CONSOLE,
        EMERGENCY_COVER_ARGUMENT,
        EMERGENCY_COVER_COMMAND,
        1
    )
    log("opened emergency release cover " .. tostring(cover))
    Harness.measure("cover-command")
    schedule(coverDelay or 1.0, "emergency release", function()
        local release = setCockpitValue(
            OVERHEAD_CONSOLE,
            EMERGENCY_RELEASE_ARGUMENT,
            EMERGENCY_RELEASE_COMMAND,
            1
        )
        log("pressed emergency release " .. tostring(release))
        Harness.measure("release-command")
    end)
end

function Harness.normalRelease(coverDelay)
    local delay = coverDelay or 1.0
    armNormalReleaseControls()
    local cover = setCockpitValue(
        EXTERNAL_CARGO_EQUIPMENT,
        NORMAL_RELEASE_COVER_ARGUMENT,
        NORMAL_RELEASE_COVER_COMMAND,
        1
    )
    log("opened normal release cover " .. tostring(cover))
    Harness.measure("cover-command")
    schedule(math.max(0, delay - 0.1), "normal release rearm", armNormalReleaseControls)
    schedule(delay, "normal release", function()
        local release = setCockpitValue(
            EXTERNAL_CARGO_EQUIPMENT,
            NORMAL_RELEASE_ARGUMENT,
            NORMAL_RELEASE_COMMAND,
            1
        )
        log("pressed normal release " .. tostring(release))
        Harness.measure("release-command")
        schedule(0.2, "normal release reset", function()
            setCockpitValue(
                EXTERNAL_CARGO_EQUIPMENT,
                NORMAL_RELEASE_ARGUMENT,
                NORMAL_RELEASE_COMMAND,
                0
            )
        end)
    end)
end

function Harness.destroyCargo()
    local cargo = StaticObject.getByName(Harness.cargoName)
    if cargo and cargo:isExist() then
        cargo:destroy()
        log("destroyed " .. Harness.cargoName)
        return true
    end
    log("cargo already absent: " .. Harness.cargoName)
    return false
end

-- Anchor position, moved away from the helicopter until the cargo footprint
-- keeps HELICOPTER_CLEARANCE from the helicopter origin. `reachX`/`reachZ` are
-- the largest model-origin extents along the cargo's forward and lateral axes.
local function spawnPoint(reachX, reachZ)
    local x, z = Harness.anchor.x, Harness.anchor.z
    local helicopter = Unit.getByName(Harness.helicopterName)
    if not reachX or not reachZ or not helicopter then
        return x, z
    end
    local h = helicopter:getPoint()
    local dx, dz = x - h.x, z - h.z
    local distance = math.sqrt(dx * dx + dz * dz)
    if distance <= 0 then
        return x, z
    end
    -- Footprint extent toward the helicopter for the authored heading.
    local heading = Harness.anchor.heading
    local ux, uz = dx / distance, dz / distance
    local along = math.abs(ux * math.cos(heading) + uz * math.sin(heading))
    local across = math.abs(-ux * math.sin(heading) + uz * math.cos(heading))
    local required = along * reachX + across * reachZ + HELICOPTER_CLEARANCE
    if distance >= required then
        return x, z
    end
    local scale = required / distance
    return h.x + dx * scale, h.z + dz * scale
end

function Harness.respawnCargo(typeName, mass, reachX, reachZ)
    if not Harness.anchor then
        error("authored cargo anchor was not found")
    end
    local spawnX, spawnZ = spawnPoint(reachX, reachZ)
    Harness.destroyCargo()
    Harness.spawnCount = Harness.spawnCount + 1
    Harness.cargoName = string.format("Sling Cargo Test %d", Harness.spawnCount)
    local cargoName = Harness.cargoName
    local cargoType = typeName or Harness.anchor.type
    local cargoMass = mass or Harness.anchor.mass
    local cargoUnitId = Harness.nextUnitId
    Harness.nextUnitId = Harness.nextUnitId + 1
    Harness.lastSpawnUnitId = cargoUnitId
    schedule(1.0, "respawn", function()
        local cargo = coalition.addStaticObject(Harness.anchor.countryId, {
            name = cargoName,
            unitId = cargoUnitId,
            type = cargoType,
            category = "Cargos",
            canCargo = true,
            mass = cargoMass,
            x = spawnX,
            y = spawnZ,
            heading = Harness.anchor.heading,
        })
        if not cargo then
            error("coalition.addStaticObject did not return the cargo")
        end
        log(string.format(
            "spawned %s id=%d type=%s at x=%.6f z=%.6f",
            cargoName,
            cargoUnitId,
            cargoType,
            spawnX,
            spawnZ
        ))
        schedule(0.5, "post-spawn measurement", function()
            Harness.measure("spawn-settled")
        end)
    end)
    return cargoName
end

-- Spawns one cargo and keeps it hooked for visual inspection (no release).
function Harness.spawnAndHook(typeName, mass, reachX, reachZ)
    local cargoName = Harness.respawnCargo(typeName, mass, reachX, reachZ)
    schedule(SPAWN_SETTLE, "inspect hook", function()
        Harness.selectAndHook(0.5)
    end)
    return cargoName
end

function Harness.runCycle(onComplete)
    Harness.samples = {}
    Harness.cycleId = (Harness.cycleId or 0) + 1
    local cycle = {
        id = Harness.cycleId,
        completed = false,
        monitoring = true,
        helicopterHit = false,
    }
    Harness.activeCycle = cycle

    local initial = Harness.measure("initial")
    cycle.initial = initial
    cycle.initialCargoPoint = initial.cargo and initial.cargo.point
    cycle.initialCargoAGL = initial.cargo and initial.cargo.originAGL
    cycle.initialHelicopterLife = initial.helicopter and initial.helicopter.life

    local function completeCycle(ok, reason)
        if cycle.completed then
            return
        end
        cycle.completed = true
        cycle.monitoring = false
        cycle.ok = ok
        cycle.reason = reason
        Harness.cycleOutcome = cycle
        if onComplete then
            onComplete(cycle)
        end
    end

    local function scheduleCycle(delay, label, fn)
        schedule(delay, label, function()
            if Harness.activeCycle ~= cycle or cycle.completed then
                return
            end
            fn()
        end)
    end

    local function abortCycle(reason, sample)
        if cycle.completed then
            return
        end
        cycle.lastSample = sample
        log("SAFETY ABORT: " .. reason)
        local ok, releaseError = pcall(Harness.emergencyRelease, 0)
        if not ok then
            log("safety emergency release failed: " .. tostring(releaseError))
        end
        completeCycle(false, reason)
    end

    timer.scheduleFunction(function(_, time)
        if Harness.activeCycle ~= cycle or cycle.completed or not cycle.monitoring then
            return nil
        end

        local sample = Harness.measure("hook-monitor", true)
        cycle.lastSample = sample
        if not sample.helicopterExists then
            cycle.helicopterHit = true
            abortCycle("helicopter missing during hooked hold", sample)
            return nil
        end

        if cycle.initialHelicopterLife and sample.helicopter then
            local lifeLoss = cycle.initialHelicopterLife - sample.helicopter.life
            cycle.helicopterLifeLoss = math.max(cycle.helicopterLifeLoss or 0, lifeLoss)
            if lifeLoss >= MIN_LIFE_LOSS then
                cycle.helicopterHit = true
                abortCycle(string.format("helicopter lost %.1f life during hooked hold", lifeLoss), sample)
                return nil
            end
        end

        if not sample.cargoExists or not sample.cargo then
            abortCycle("cargo disappeared during hooked hold", sample)
            return nil
        end

        local cargo = sample.cargo
        local initialPoint = cycle.initialCargoPoint
        local dx = initialPoint and cargo.point.x - initialPoint.x or 0
        local dz = initialPoint and cargo.point.z - initialPoint.z or 0
        local horizontalShift = math.sqrt(dx * dx + dz * dz)
        local aglChange = cycle.initialCargoAGL and math.abs(cargo.originAGL - cycle.initialCargoAGL) or 0
        cycle.maxCargoSpeed = math.max(cycle.maxCargoSpeed or 0, cargo.speed)
        cycle.maxCargoTilt = math.max(cycle.maxCargoTilt or 0, cargo.tiltDegrees)
        cycle.maxCargoAGLChange = math.max(cycle.maxCargoAGLChange or 0, aglChange)
        cycle.maxCargoHorizontalShift = math.max(cycle.maxCargoHorizontalShift or 0, horizontalShift)

        local reason
        if cargo.speed > MAX_HOOKED_SPEED then
            reason = string.format("cargo speed %.3f m/s during hooked hold", cargo.speed)
        elseif cargo.tiltDegrees > MAX_HOOKED_TILT then
            reason = string.format("cargo tilt %.3f degrees during hooked hold", cargo.tiltDegrees)
        elseif aglChange > MAX_HOOKED_AGL_CHANGE then
            reason = string.format("cargo AGL changed %.3f m during hooked hold", aglChange)
        elseif horizontalShift > MAX_HOOKED_HORIZONTAL_SHIFT then
            reason = string.format("cargo shifted %.3f m during hooked hold", horizontalShift)
        end
        if reason then
            abortCycle(reason, sample)
            return nil
        end
        return time + MONITOR_INTERVAL
    end, nil, timer.getTime() + HOOK_DELAY + MONITOR_INTERVAL)

    Harness.selectAndHook(HOOK_DELAY)
    scheduleCycle(2.0, "hooked measurement", function()
        Harness.measure("hooked-settling")
    end)
    scheduleCycle(HOOK_DELAY + HOOK_HOLD - RELEASE_DELAY, "pre-release measurement", function()
        cycle.monitoring = false
        Harness.measure("hooked-before-release")
        Harness.normalRelease(RELEASE_DELAY)
    end)
    scheduleCycle(HOOK_DELAY + HOOK_HOLD + 1.0, "released measurement", function()
        Harness.measure("released-settling")
    end)
    scheduleCycle(HOOK_DELAY + HOOK_HOLD + 3.0, "final measurement", function()
        local final = Harness.measure("released-final")
        if cycle.initialHelicopterLife and final.helicopter then
            local lifeLoss = cycle.initialHelicopterLife - final.helicopter.life
            cycle.helicopterLifeLoss = math.max(cycle.helicopterLifeLoss or 0, lifeLoss)
            cycle.helicopterHit = cycle.helicopterHit or lifeLoss >= MIN_LIFE_LOSS
        elseif not final.helicopterExists then
            cycle.helicopterHit = true
        end
        resetReleaseControls()
        log("automatic cycle complete")
        completeCycle(true, "hooked hold and normal release completed")
    end)
    log("automatic cycle scheduled")
end

local function evaluateCycle(samples)
    local initial = samples[1]
    local final = samples[#samples]
    if not initial or not initial.cargoExists then
        return false, "cargo missing at cycle start"
    end
    if not final or not final.cargoExists then
        return false, "cargo missing after release"
    end
    if not final.helicopterExists then
        return false, "helicopter missing after release"
    end
    if final.cargo.tiltDegrees > 1.0 then
        return false, string.format("final tilt %.3f degrees", final.cargo.tiltDegrees)
    end
    if final.cargo.speed > 0.1 then
        return false, string.format("final speed %.3f m/s", final.cargo.speed)
    end
    local aglChange = math.abs(final.cargo.originAGL - initial.cargo.originAGL)
    if aglChange > 0.05 then
        return false, string.format("origin AGL changed %.3f m", aglChange)
    end
    return true, "stable after hook/release"
end

function Harness.stopSeries()
    Harness.seriesStopRequested = true
    log("cargo test series will stop after the current cargo")
end

function Harness.runSeries(cargos)
    if Harness.seriesRunning then
        error("a cargo test series is already running")
    end
    if type(cargos) ~= "table" or #cargos == 0 then
        error("runSeries requires a non-empty cargo list")
    end

    Harness.seriesRunning = true
    Harness.seriesStopRequested = false
    Harness.seriesResults = {}
    Harness.seriesProgress = {
        status = "running",
        index = 0,
        total = #cargos,
        passed = 0,
        failed = 0,
    }
    local index = 0

    local function runNext()
        if Harness.seriesStopRequested then
            Harness.seriesRunning = false
            Harness.seriesProgress.status = "stopped"
            resetReleaseControls()
            log(string.format("cargo test series stopped after %d/%d", index, #cargos))
            return
        end

        index = index + 1
        local entry = cargos[index]
        if not entry then
            Harness.seriesRunning = false
            Harness.seriesProgress.status = "complete"
            log(string.format(
                "cargo test series complete: %d passed, %d failed, %d total",
                Harness.seriesProgress.passed,
                Harness.seriesProgress.failed,
                #Harness.seriesResults
            ))
            return
        end

        local cargo = type(entry) == "string" and {typeName = entry} or entry
        if type(cargo) ~= "table" or type(cargo.typeName) ~= "string" then
            error(string.format("invalid cargo entry at index %d", index))
        end

        local result = {
            index = index,
            typeName = cargo.typeName,
            mass = cargo.mass or Harness.anchor.mass,
            status = "preparing",
        }
        Harness.seriesResults[index] = result
        Harness.seriesProgress.index = index
        Harness.seriesProgress.typeName = cargo.typeName
        Harness.seriesProgress.status = "running"
        local helicopter = Unit.getByName(Harness.helicopterName)
        local lifeBeforeSpawn = helicopter and helicopter:getLife()
        result.cargoName = Harness.respawnCargo(cargo.typeName, result.mass, cargo.reachX, cargo.reachZ)
        -- `progress` (e.g. "12/78") overrides the series counter when a host runs one cargo per series.
        local progress = cargo.progress or string.format("%d/%d", index, #cargos)
        log(string.format("series %s preparing %s", progress, cargo.typeName))
        trigger.action.outText(string.format("Cargo test %s: %s", progress, cargo.typeName), 20, true)

        schedule(SPAWN_SETTLE, "series cycle", function()
            local spawned = StaticObject.getByName(result.cargoName)
            if not spawned or not spawned:isExist() then
                result.status = "failed"
                result.reason = "cargo failed to spawn"
                result.completedAt = timer.getTime()
                Harness.seriesProgress.failed = Harness.seriesProgress.failed + 1
                log(string.format("series %d/%d failed: %s", index, #cargos, result.reason))
                schedule(BETWEEN_CARGO_DELAY, "next cargo", runNext)
                return
            end

            result.status = "testing"
            Harness.runCycle(function(cycleOutcome)
                result.samples = Harness.samples
                result.cycleOutcome = cycleOutcome
                result.completedAt = timer.getTime()
                if cycleOutcome and not cycleOutcome.ok then
                    result.passed = false
                    result.reason = cycleOutcome.reason
                else
                    result.passed, result.reason = evaluateCycle(result.samples)
                    if result.passed and cycleOutcome and cycleOutcome.helicopterHit then
                        result.passed = false
                        result.reason = string.format(
                            "helicopter lost %.1f life",
                            cycleOutcome.helicopterLifeLoss or 0
                        )
                    end
                end
                -- Spawn contact damages the helicopter before the hooked-hold monitor starts.
                local heli = Unit.getByName(Harness.helicopterName)
                local lifeLoss = lifeBeforeSpawn and (lifeBeforeSpawn - (heli and heli:getLife() or 0)) or 0
                if lifeLoss > 0 and cycleOutcome then
                    cycleOutcome.helicopterHit = true
                    cycleOutcome.helicopterLifeLoss = math.max(cycleOutcome.helicopterLifeLoss or 0, lifeLoss)
                    if result.passed then
                        result.passed = false
                        result.reason = string.format("helicopter lost %.2f life during cycle", lifeLoss)
                    end
                end
                result.status = result.passed and "passed" or "failed"
                local countKey = result.passed and "passed" or "failed"
                Harness.seriesProgress[countKey] = Harness.seriesProgress[countKey] + 1
                log(string.format(
                    "series %d/%d %s: %s (%s)",
                    index,
                    #cargos,
                    result.status,
                    result.typeName,
                    result.reason
                ))
                schedule(BETWEEN_CARGO_DELAY, "next cargo", runNext)
            end)
        end)
    end

    runNext()
    return true
end

function Harness.runSeriesFile(path)
    if type(path) ~= "string" or path == "" then
        error("runSeriesFile requires a manifest path")
    end
    local cargos = dofile(path)
    return Harness.runSeries(cargos)
end

-- run-cargo-validation.py sets SlingCargoTestAutoRun = false before loading.
if rawget(_G, "SlingCargoTestAutoRun") ~= false then
    Harness.runCycle()
end
