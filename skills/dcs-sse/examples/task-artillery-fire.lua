-- Run in "Missions/Empty/Caucasus - Empty.miz". An M-109 fires six rounds at enemy trucks 7.4 km away.
-- Task types: ComboTask, FireAtPoint.
-- The current M-109 descriptor lists ThreatRangeMin=30 m and ThreatRange=22 km;
-- these are descriptor bounds, not a guarantee of a hit at every distance.

local gunPoint = { x = -323000, y = 635600 }
local targetPoint = { x = -317000, y = 640000 }
local gunName = "Task Artillery M-109"
local targetName = "Task Artillery Trucks"

local function destroyExistingGroup(name)
    local group = Group.getByName(name)
    if group and group:isExist() then group:destroy() end
end

local function routePoint(point)
    return {
        x = point.x, y = point.y, action = "Off Road", speed = 0,
        type = "Turning Point", task = { id = "ComboTask", params = { tasks = {} } },
    }
end

destroyExistingGroup(gunName)
destroyExistingGroup(targetName)

local trucks = {}
for index = 1, 3 do
    trucks[index] = {
        name = targetName .. "-" .. index,
        type = "Ural-375", skill = "Excellent",
        x = targetPoint.x, y = targetPoint.y + (index - 2) * 25,
        heading = math.pi,
    }
end

assert(coalition.addGroup(country.id.RUSSIA, Group.Category.GROUND, {
    name = targetName, task = "Ground Nothing", units = trucks,
    route = { points = { routePoint(targetPoint) } },
}), "Unable to spawn target trucks")

local gunGroup = assert(coalition.addGroup(country.id.USA, Group.Category.GROUND, {
    name = gunName, task = "Ground Nothing",
    units = {{
        name = gunName .. "-1", type = "M-109", skill = "Excellent",
        x = gunPoint.x, y = gunPoint.y, heading = 0,
    }},
    route = { points = { routePoint(gunPoint) } },
}), "Unable to spawn M-109")

local function assignFireMission()
    local controller = gunGroup:getController()
    controller:setOption(AI.Option.Ground.id.ROE, AI.Option.Ground.val.ROE.OPEN_FIRE)
    controller:setOption(AI.Option.Ground.id.ALARM_STATE, AI.Option.Ground.val.ALARM_STATE.RED)
    controller:pushTask({
        id = "FireAtPoint",
        params = {
            x = targetPoint.x, y = targetPoint.y,
            zoneRadius = 0, -- aim at the center of the truck group
            expendQtyEnabled = true, expendQty = 6,
            weaponType = 805306368, -- ME weaponTable.conventionalShell: conventional gun shells
            alt_type = 1, templateId = "", counterbattaryRadius = 0,
        },
    })
    env.info(string.format(
        "[task-artillery-fire] %s assigned FireAtPoint on %s (%.1f km, six rounds)",
        gunName, targetName,
        math.sqrt((gunPoint.x - targetPoint.x)^2 + (gunPoint.y - targetPoint.y)^2) / 1000
    ))
end

-- Allow the newly spawned AI group to finish initializing before assigning its task.
timer.scheduleFunction(assignFireMission, nil, timer.getTime() + 15)

local shots = 0
world.addEventHandler({
    onEvent = function(_, event)
        if not event or not event.initiator then return end
        if event.id == world.event.S_EVENT_SHOT and event.initiator:getName() == gunName .. "-1" then
            shots = shots + 1
            env.info("[task-artillery-fire] M-109 fired round " .. shots)
        elseif event.id == world.event.S_EVENT_DEAD then
            local name = event.initiator:getName()
            if name and name:sub(1, #targetName) == targetName then
                env.info("[task-artillery-fire] target destroyed: " .. name)
            end
        end
    end,
})
