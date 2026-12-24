-- Collect live descriptor bounds without hooking or leaving cargo in the world.
-- Load through opsdcs-api in a running mission, then poll SlingCargoBounds.

local TEST_CARGO_NAME = "Static Cargo Test-1"
local SHAPES_DIR = lfs.writedir() .. "Mods/tech/sling-cargo/Shapes"
local LOG_PREFIX = "[sling-cargo-bounds] "

local function log(message)
    env.info(LOG_PREFIX .. message)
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
                            countryId = countryData.id,
                            x = unit.x,
                            z = unit.y,
                            heading = unit.heading or group.heading or 0,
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

local function discoverTargets()
    local targets = {}
    for filename in lfs.dir(SHAPES_DIR) do
        local typeName = string.match(filename, "^(oc_.+)%.lods$")
        if typeName then
            targets[#targets + 1] = {typeName = typeName, lods = filename}
        end
    end
    table.sort(targets, function(a, b)
        return a.typeName < b.typeName
    end)
    return targets
end

local function registeredCargoData()
    local code = [[
        local rows = {}
        for typeName, descriptor in pairs(Objects or {}) do
            if type(typeName) == "string" and type(descriptor) == "table" then
                rows[#rows + 1] = table.concat({
                    typeName,
                    tostring(descriptor.mass or ""),
                    tostring(descriptor.ShapeName or ""),
                    tostring(descriptor.Name or ""),
                }, "\t")
            end
        end
        return table.concat(rows, "\n")
    ]]
    local text, ok = net.dostring_in("gui", code)
    if ok == false then
        error(text)
    end

    local descriptors = {}
    for line in string.gmatch(text or "", "[^\n]+") do
        local typeName, mass, shapeName, displayName = string.match(
            line,
            "([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)"
        )
        if typeName then
            descriptors[typeName] = {
                mass = tonumber(mass),
                shapeName = shapeName,
                displayName = displayName,
            }
        end
    end
    return descriptors
end

local function copyPoint(point)
    return {x = point.x, y = point.y, z = point.z}
end

local anchor = findAuthoredCargo(TEST_CARGO_NAME)
if not anchor then
    error("authored cargo anchor was not found")
end

local targets = discoverTargets()
local descriptors = registeredCargoData()
local nextUnitId = highestUnitId() + 1

SlingCargoBounds = {
    status = "running",
    total = #targets,
    completed = 0,
    succeeded = 0,
    failed = 0,
    results = {},
}

local function collectNext(_, time)
    local index = SlingCargoBounds.completed + 1
    local target = targets[index]
    if not target then
        SlingCargoBounds.status = "complete"
        log(string.format(
            "complete: %d succeeded, %d failed, %d total",
            SlingCargoBounds.succeeded,
            SlingCargoBounds.failed,
            SlingCargoBounds.total
        ))
        return nil
    end

    local descriptor = descriptors[target.typeName] or {}
    local row = {
        index = index,
        typeName = target.typeName,
        lods = target.lods,
        mass = descriptor.mass,
        shapeName = descriptor.shapeName,
        displayName = descriptor.displayName,
    }
    SlingCargoBounds.results[index] = row

    local objectName = string.format("Sling Cargo Bounds Probe %d", index)
    local ok, cargo = pcall(coalition.addStaticObject, anchor.countryId, {
        name = objectName,
        unitId = nextUnitId,
        type = target.typeName,
        category = "Cargos",
        canCargo = true,
        mass = descriptor.mass or 5000,
        x = anchor.x,
        y = anchor.z,
        heading = anchor.heading,
    })
    nextUnitId = nextUnitId + 1

    if ok and cargo then
        local descOk, desc = pcall(cargo.getDesc, cargo)
        if descOk and desc and desc.box then
            row.box = {
                min = copyPoint(desc.box.min),
                max = copyPoint(desc.box.max),
            }
            row.status = "ok"
            SlingCargoBounds.succeeded = SlingCargoBounds.succeeded + 1
        else
            row.status = "failed"
            row.error = tostring(desc)
            SlingCargoBounds.failed = SlingCargoBounds.failed + 1
        end
        cargo:destroy()
    else
        row.status = "failed"
        row.error = tostring(cargo)
        SlingCargoBounds.failed = SlingCargoBounds.failed + 1
    end

    SlingCargoBounds.completed = index
    if index % 10 == 0 or row.status ~= "ok" then
        log(string.format("progress: %d/%d, latest=%s %s", index, #targets, target.typeName, row.status))
    end
    return time + 0.05
end

log(string.format("starting bounds-only pass for %d cargo types", #targets))
timer.scheduleFunction(collectNext, nil, timer.getTime() + 0.1)
