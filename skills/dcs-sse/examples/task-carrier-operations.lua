-- "Missions/Empty/Caucasus - Empty.miz": a CVN-75 holds at WP1 while a KC-135 flies carrier recovery tanker duty.
-- Task types: ComboTask, ShipHoldPoint, Tanker, RecoveryTanker.
-- LAST WPT is disabled; the carrier's WP2 remains beyond its hold point.

local carrierName = "Task Carrier Hold"
local tankerName = "Task Carrier Recovery Tanker"
local carrierPoints = {
    { x = -348858.80280696, y = 613456.54223287, speed = 0 },
    { x = -348196.50759341, y = 613436.77727660, speed = 13.88888 },
    { x = -342426.63104599, y = 613511.63004182, speed = 13.88888 },
}
local tankerStart = { x = -349782.94080119, y = 612615.65767978 }

assert(not (Group.getByName(carrierName) and Group.getByName(carrierName):isExist()),
    "Restart the mission before reinjecting the carrier fixture")
assert(not (Group.getByName(tankerName) and Group.getByName(tankerName):isExist()),
    "Restart the mission before reinjecting the carrier fixture")

local function waypoint(point, altitude, speed)
    return {
        x = point.x, y = point.y, alt = altitude, alt_type = "BARO", speed = speed,
        action = "Turning Point", type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

local shipRoute = { points = {} }
for i, point in ipairs(carrierPoints) do
    shipRoute.points[i] = waypoint(point, 0, point.speed)
end
shipRoute.points[2].task.params.tasks[1] = {
    id = "ShipHoldPoint", params = {}, number = 1, enabled = true, auto = false,
}

local carrier = assert(coalition.addGroup(country.id.USA, Group.Category.SHIP, {
    name = carrierName, task = "Nothing", route = shipRoute,
    units = { {
        name = carrierName .. "-1", type = "CVN_75", skill = "Average",
        x = carrierPoints[1].x, y = carrierPoints[1].y,
        speed = 0, heading = 6.2533510408822,
    } },
}), "Unable to spawn carrier")

local tankerPoint = waypoint(tankerStart, 2000, 219.44444444444)
tankerPoint.task.params.tasks[1] = {
    id = "Tanker", params = {}, number = 1, enabled = true, auto = true,
}
tankerPoint.task.params.tasks[2] = {
    id = "RecoveryTanker", number = 2, enabled = true, auto = false,
    params = {
        groupId = carrier:getID(), speed = 136.11111111111, altitude = 2000,
        lastWptIndexFlag = false, lastWptIndexFlagChangedManually = false,
        lastWptIndex = 3, targetTypes = { "Ships" },
    },
}

local tanker = assert(coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
    name = tankerName, task = "Refueling",
    units = { {
        name = tankerName .. "-1", type = "KC-135", skill = "Veteran",
        x = tankerStart.x, y = tankerStart.y,
        alt = 2000, alt_type = "BARO", speed = 219.44444444444, heading = 0,
        payload = { fuel = 90700, flare = 0, chaff = 0, gun = 100, pylons = {} },
    } },
    route = { points = { tankerPoint } },
}), "Unable to spawn recovery tanker")

env.info(string.format("[task-carrier-operations] carrier=%d tanker=%d hold=WP1 recovery altitude=2000 speed=136.1",
    carrier:getID(), tanker:getID()))
