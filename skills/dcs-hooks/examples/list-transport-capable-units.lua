-- Run in the GUI/hook environment. The script logs a CSV-formatted listing of
-- currently loaded transport-capable units and returns both rows and text:
-- local rows, text = dofile("list-transport-capable-units.lua")

local troopMassKg = 90
local databaseGroups = {
    Cars = "Ground",
    Helicopters = "Helicopter",
    Planes = "Plane",
    Ships = "Ship",
}

local function csv(value)
    local text = tostring(value or "")
    if text:find('[,\n"]') then
        return '"' .. text:gsub('"', '""') .. '"'
    end
    return text
end

local rows = {}
local emittedTypes = {}

local function collect(value, groupName, seen)
    if type(value) ~= "table" or seen[value] then
        return
    end
    seen[value] = true

    local cargo = value.InternalCargo
    local capacity = cargo and tonumber(cargo.maximalCapacity or cargo.nominalCapacity)
    if type(value.type) == "string" and capacity and capacity > 0 and not emittedTypes[value.type] then
        emittedTypes[value.type] = true
        rows[#rows + 1] = {
            group = groupName,
            typeName = value.type,
            displayName = value.DisplayName or value.Name or value.type,
            capacity = capacity,
        }
    end

    for _, child in pairs(value) do
        collect(child, groupName, seen)
    end
end

for databaseName, groupName in pairs(databaseGroups) do
    collect(db.Units[databaseName], groupName, {})
end

table.sort(rows, function(left, right)
    if left.group == right.group then
        return left.typeName < right.typeName
    end
    return left.group < right.group
end)

local output = { "group,type,display_name,capacity_kg,max_troops" }
for _, row in ipairs(rows) do
    output[#output + 1] = string.format(
        "%s,%s,%s,%s,%d",
        csv(row.group),
        csv(row.typeName),
        csv(row.displayName),
        csv(row.capacity),
        math.floor(row.capacity / troopMassKg)
    )
end

local text = table.concat(output, "\n")
log.write("transport-capacity", log.INFO, text)
return rows, text
