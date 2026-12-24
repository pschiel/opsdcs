-- Goldeneye test targets: spawns enemy and friendly ground units and statics at Mission Editor zones.
-- Add more spawns at the end of this file.
-- Mission: DO SCRIPT at mission start, after goldeneye-mission.lua:
--   dofile(lfs.writedir() .. "Scripts/goldeneye/tests/spawn-targets.lua")
-- Zones: "spawn-1" truck grid, "spawn-2" small group. Without a zone (Missions/Empty/Caucasus - Empty.miz)
-- spawn-1 uses x 5000, z 330000 (flat plain between Krymsk and Krasnodar) and spawn-2 is skipped.
-- GoldeneyeSpawn.units (name -> { role, isStatic }) is read by tests/fixture-recon-pass.lua.
if GoldeneyeSpawn then return GoldeneyeSpawn end -- spawn once per mission

GoldeneyeSpawn = { units = {} }
local S = GoldeneyeSpawn

--- center of a Mission Editor zone, or nil
local function zoneCenter(name)
    local zone = trigger.misc.getZone(name)
    return zone and { x = zone.point.x, z = zone.point.z } or nil
end

local function addGround(countryId, groupName, units)
    local group = coalition.addGroup(countryId, Group.Category.GROUND, {
        name = groupName, task = "Ground Nothing", units = units, route = { points = {} },
    })
    -- hold fire: targets must not shoot at the recon aircraft
    if group then
        group:getController():setOption(AI.Option.Ground.id.ROE, AI.Option.Ground.val.ROE.WEAPON_HOLD)
    end
end

local function unit(name, type, x, z, role)
    S.units[name] = { role = role }
    return { name = name, type = type, x = x, y = z, heading = 0, skill = "Average" }
end

------------------------------------------------------------------------------
-- spawn-1: 9x9 red truck grid (one group per row, 250 m spacing), 3 red statics between the columns,
-- 5 blue trucks inside the grid (never detected), 10 red decoys 3 km east and west (outside the test sensors)

S.center = zoneCenter("spawn-1") or { x = 5000, z = 330000 }
S.spacing = 250
S.half = 4 -- grid is (2*half+1)^2 trucks
do
    local c, spacing = S.center, S.spacing
    local truckTypes = { "Ural-375", "GAZ-66", "UAZ-469", "KAMAZ Truck", "ZIL-131 KUNG" }
    for i = -S.half, S.half do
        local units = {}
        for j = -S.half, S.half do
            units[#units + 1] = unit(string.format("GE-Red-%d-%d", i, j), truckTypes[(i + j) % #truckTypes + 1],
                c.x + i * spacing, c.z + j * spacing, "grid")
        end
        addGround(country.id.RUSSIA, "GE-Red-row-" .. i, units)
    end
    for k = -1, 1 do
        local name = "GE-Static-" .. k
        coalition.addStaticObject(country.id.RUSSIA, { name = name, type = "Ural-375", x = c.x + k * spacing,
            y = c.z + spacing / 2, heading = 0 })
        S.units[name] = { role = "static", isStatic = true }
    end
    local blue = {}
    for k = -2, 2 do
        blue[#blue + 1] = unit("GE-Blue-" .. k, "M 818", c.x + k * spacing, c.z - spacing / 2, "blue")
    end
    addGround(country.id.USA, "GE-Blue", blue)
    local decoys = {}
    for k = -2, 2 do
        for _, side in ipairs({ -1, 1 }) do
            decoys[#decoys + 1] = unit(string.format("GE-Decoy-%d-%d", k, side), "Ural-375", c.x + k * 500,
                c.z + side * 3000, "decoy")
        end
    end
    addGround(country.id.RUSSIA, "GE-Decoys", decoys)
end

------------------------------------------------------------------------------
-- spawn-2: one red group of 3 vehicles (tank, IFV, AAA) 30 m apart

do
    local c = zoneCenter("spawn-2")
    if c then
        addGround(country.id.RUSSIA, "GE-Spawn2", {
            unit("GE-Spawn2-1", "T-72B", c.x, c.z, "target"),
            unit("GE-Spawn2-2", "BMP-2", c.x + 30, c.z, "target"),
            unit("GE-Spawn2-3", "ZSU-23-4 Shilka", c.x - 30, c.z, "target"),
        })
    end
end

return GoldeneyeSpawn
