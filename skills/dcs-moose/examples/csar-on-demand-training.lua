-- On-demand CSAR training (MOOSE CSAR). F10 "SAR Training" spawns a downed pilot
-- around AIRBASE; CSAR's own F10 "CSAR" menu handles beacon, smoke and pickup.
-- Runs in an empty mission; creates its own pilot template and MASH drop-off.
--
-- Mission Editor setup:
--  * MISSION START: DO SCRIPT FILE this script (loads local MOOSE if not loaded)
--  * Beacon: ONCE trigger, false condition, SOUND TO COUNTRY beacon.ogg (embeds it where CSAR expects it)
--  * Cold-start helos: F10 appears once a radio has power

local SIDE, COUNTRY = coalition.side.BLUE, country.id.USA
local TEMPLATE = "Downed Pilot"
local AIRBASE = "Kobuleti"
local MIN_DIST, MAX_DIST = 4000, 10000 -- m from AIRBASE
local MIN_BRG, MAX_BRG = 30, 150 -- deg true; inland for Kobuleti

if not _DATABASE then
  dofile(lfs.writedir() .. [[Scripts/MOOSE_INCLUDE/Moose_Include_Static/Moose_.lua]])
end

-- Pilot template; replaces a late-activated editor group. SPAWN needs the template and a GROUP wrapper.
if not _DATABASE.Templates.Groups[TEMPLATE] then
  _DATABASE:_RegisterGroupTemplate({
    name = TEMPLATE,
    lateActivation = true,
    task = "Ground Nothing",
    route = { points = { { x = 0, y = 0, type = "Turning Point", action = "Off Road", speed = 0,
      task = { id = "ComboTask", params = { tasks = {} } } } } },
    units = { { name = TEMPLATE .. "-1", type = "Soldier M4", skill = "Excellent",
      x = 0, y = 0, heading = 0, playerCanDrive = false } },
  }, SIDE, Group.Category.GROUND, COUNTRY, TEMPLATE)
  _DATABASE:AddGroup(TEMPLATE)
end

-- Drop-off: land within FARPRescueDistance (500 m) of a "MASH*" zone/group/static,
-- or of an airbase/FARP owned by SIDE. Airbases are neutral in an empty mission.
local base = assert(Airbase.getByName(AIRBASE), "Unknown airbase: " .. AIRBASE):getPoint()
ZONE_RADIUS:New("MASH " .. AIRBASE, { x = base.x, y = base.z }, 500)

local csar = CSAR:New(SIDE, TEMPLATE, "Rescue")
csar.useprefix = false -- any helo of SIDE can rescue
csar.immortalcrew = true
csar.autosmoke = true
csar:__Start(5)

local count = 0
local function spawnPilot()
  for _ = 1, 20 do
    local brg = math.rad(math.random(MIN_BRG, MAX_BRG))
    local dist = math.random(MIN_DIST, MAX_DIST)
    local p = { x = base.x + math.cos(brg) * dist, y = base.z + math.sin(brg) * dist }
    if land.getSurfaceType(p) == land.SurfaceType.LAND then
      count = count + 1
      csar:SpawnCSARAtZone(ZONE_RADIUS:New("SAR_" .. count, p, 500, true), SIDE, "Pilot " .. count, true)
      return
    end
  end
  MESSAGE:New("No land point found, try again", 10):ToCoalition(SIDE)
end

local root = MENU_COALITION:New(SIDE, "SAR Training")
MENU_COALITION_COMMAND:New(SIDE, "Spawn downed pilot", root, spawnPilot)
env.info("csar-on-demand-training: ready")
