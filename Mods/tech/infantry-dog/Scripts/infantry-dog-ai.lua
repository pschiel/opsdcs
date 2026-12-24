-- Dog AI script for infantry-dog mod: the dog attacks the nearest enemy ground unit.
--
-- Load in SSE (ME MISSION START trigger, DO SCRIPT):
--     dofile(lfs.writedir() .. "Mods/tech/infantry-dog/Scripts/infantry-dog-ai.lua")
-- (needs a desanitized MissionScripting.lua). The last line controls the unit "Ground-1-1";
-- change it for another dog.
--
-- Simulates close combat (bite attack) using GREEN state to move close.
-- Quirks: DCS AI doesn't attack at <2m distance, and waypoint movement unprecise.
-- So we try to get to ~3m distance, then switch to AUTO state to attack.
-- States: home -> approach (GREEN, run to the target) -> attack (AUTO: the AI
-- switches to RED, sits and bites) -> return (GREEN, back home) -> home (RED while no
-- enemy is within searchRadius).

---@class DogOptions
---@field searchRadius number m; enemies farther away are ignored
---@field approachDistance number m from the target where the approach route ends
---@field attackDistance number m; within this distance the dog switches to AUTO and bites
---@field breakOffDistance number m; a target farther away during the attack is chased again
---@field repathDistance number m the target may move before the approach route is updated
---@field homeDistance number m from home that counts as arrived
---@field startDelay number s after Dog:start before the first route; earlier tasks can be ignored
---@field stuckSeconds number s standing still on a route before the route is sent again
---@field debug boolean log every tick to dcs.log ("Dog AI:")

---@class Dog
---@field maxSpeed number maximum speed in km/h
---@field options DogOptions options merged from Dog:new
---@field unitName string name of the controlled unit (set by Dog:new)
---@field unit Unit controlled unit (set by Dog:new)
---@field group Group group of the controlled unit (set by Dog:new)
---@field home vec3 start position (set by Dog:new)
---@field active boolean true while the update loop runs
---@field lastPos? {x: number, z: number, time: number} last sampled position
---@field still number seconds without movement
---@field state? "home"|"approach"|"attack"|"return" current behaviour
---@field target? Unit enemy being attacked
---@field targetPos? vec3 target position when the approach route was set
---@field alarmState? "RED"|"GREEN"|"AUTO" last alarm state set by the script
Dog = {
    maxSpeed = 45, -- Maximum speed in km/h.
    options = {
        searchRadius = 200,
        approachDistance = 3,
        attackDistance = 5,
        breakOffDistance = 10,
        repathDistance = 2,
        homeDistance = 5,
        startDelay = 2,
        stuckSeconds = 3,
        debug = true,
    },
    active = false,
    still = 0,
}

--- Creates a dog AI for a unit.
---@param unitName string name of the unit to control
---@param options? DogOptions|table overrides for Dog.options
---@return Dog
function Dog:new(unitName, options)
    self.unitName = unitName
    self.unit = Unit.getByName(unitName)
    self.group = self.unit:getGroup()
    self.home = self.unit:getPoint()
    self.state = "home"
    self.lastPos = nil
    self.still = 0
    for k, v in pairs(options or {}) do self.options[k] = v end
    self:notice("Instance created for unit " .. unitName)
    return self
end

--- Debug message.
---@param msg string message to display
---@return Dog
function Dog:notice(msg)
    trigger.action.outText("Dog AI: " .. msg, 5)
    env.info("Dog AI: " .. msg)
    return self
end

--- Sets dog alarm state.
--- RED: dog sits, attacks (3m range)
--- GREEN: dog stands, no attack
--- AUTO: automatic RED/GREEN (might be too close for attack if < 2m)
---@param state "RED"|"GREEN"|"AUTO"
---@return Dog
function Dog:alarm(state)
    local value = AI.Option.Ground.val.ALARM_STATE[state]
    self.group:getController():setOption(AI.Option.Ground.id.ALARM_STATE, value)
    self.alarmState = state
    self:notice("Alarm " .. state)
    return self
end

--- Returns safe distance position for a target unit.
---@param target string|Unit unit name or unit
---@param distance number minimum distance from the target
---@return vec2 # horizontal position {x = world x, y = world z}
function Dog:safePos(target, distance)
    local unit ---@type Unit
    if type(target) == "string" then
        unit = assert(Unit.getByName(target), "unit not found: " .. target)
    else
        unit = target
    end
    local targetPos = unit:getPoint()
    local dogPos = self.unit:getPoint()
    local dx, dz = dogPos.x - targetPos.x, dogPos.z - targetPos.z
    local length = math.sqrt(dx * dx + dz * dz)
    if length == 0 then
        local forward = self.unit:getPosition().x
        dx, dz = -forward.x, -forward.z
        length = math.sqrt(dx * dx + dz * dz)
    end
    return {x = targetPos.x + distance * dx / length,
        y = targetPos.z + distance * dz / length}
end

--- Returns nearest enemy unit within a certain distance.
---@param distance? number maximum search distance in m; default 200
---@return Unit? # nearest enemy unit, nil if none found
function Dog:nearestEnemy(distance)
    local enemySide = self.unit:getCoalition() == coalition.side.BLUE
        and coalition.side.RED or coalition.side.BLUE
    local p = self.unit:getPoint()
    local best, bestDistance = nil, distance or 200
    for _, group in ipairs(coalition.getGroups(enemySide, Group.Category.GROUND) or {}) do
        for _, candidate in ipairs(group:getUnits()) do
            if candidate:isExist() and not candidate:isDead() and candidate:getLife() > 0 then
                local q = candidate:getPoint()
                local d = math.sqrt((q.x - p.x)^2 + (q.z - p.z)^2)
                if d < bestDistance then best, bestDistance = candidate, d end
            end
        end
    end
    return best
end

--- Sends dog to a position.
---@param pos vec3|vec2 world position; a vec2 uses y as world z
---@param speed? number speed in km/h; default self.maxSpeed
---@return Dog
function Dog:goto(pos, speed)
    local p = self.unit:getPoint()
    local here = {x = p.x, y = p.z}
    local destination = {x = pos.x, y = pos.z or pos.y}
    local routeSpeed = (speed or self.maxSpeed) / 3.6
    local function waypoint(q)
        return {x = q.x, y = q.y, alt = land.getHeight(q), alt_type = "BARO",
            type = "Turning Point", action = "Off Road", speed = routeSpeed,
            speed_locked = true, ETA_locked = false,
            task = {id = "ComboTask", params = {tasks = {}}}}
    end
    self.group:getController():setTask({id = "Mission", params = {route = {points = {
        waypoint(here), waypoint(destination),
    }}}})
    self.still = 0 -- give the new route time before the stuck check
    self:notice("Moving to position " .. tostring(destination.x) .. ", " .. tostring(destination.y))
    return self
end

--- Sends dog home.
---@return Dog
function Dog:goHome()
    self:goto(self.home)
    return self
end

--- Sends dog to nearest enemy; stays put when no enemy is within 200 m.
---@param speed? number speed in km/h; default self.maxSpeed
---@return Dog
function Dog:goNearest(speed)
    local enemy = self:nearestEnemy()
    if not enemy then return self end
    self:goto(enemy:getPoint(), speed or self.maxSpeed)
    return self
end

--- Activates dog AI.
---@return Dog
function Dog:start()
    self.active = true
    timer.scheduleFunction(function() return self:update() end, {}, timer.getTime() + self.options.startDelay)
    self:notice("Started")
    return self
end

--- Deactivates dog AI.
---@return Dog
function Dog:stop()
    self.active = false
    self:notice("Stopped")
    return self
end

--- Horizontal distance between two positions.
---@param a vec3
---@param b vec3
---@return number
local function distance2d(a, b)
    return math.sqrt((a.x - b.x)^2 + (a.z - b.z)^2)
end

--- True while a unit exists and has life left.
---@param unit? Unit
---@return boolean
local function alive(unit)
    return unit ~= nil and unit:isExist() and unit:getLife() > 0
end

--- Runs to a point in front of the target; GREEN keeps the dog moving instead of fighting.
---@param target Unit
---@return Dog
function Dog:approach(target)
    self.target = target
    self.targetPos = target:getPoint()
    self.state = "approach"
    self:alarm("GREEN")
    self:goto(self:safePos(target, self.options.approachDistance))
    return self
end

--- Calls off the attack and runs home.
---@return Dog
function Dog:retreat()
    self.target, self.targetPos = nil, nil
    self.state = "return"
    self:alarm("GREEN")
    self:goHome()
    return self
end

--- One step of the attack behaviour.
---@param p vec3 dog position
function Dog:think(p)
    local o = self.options
    if self.state == "home" then
        local enemy = self:nearestEnemy(o.searchRadius)
        if enemy then
            self:notice("Target " .. enemy:getName())
            self:approach(enemy)
        elseif self.alarmState ~= "RED" then
            self:alarm("RED") -- guard at home: sits, bites anything that comes close
        end
    elseif self.state == "approach" or self.state == "attack" then
        local target = self.target
        if not alive(target) then
            self:notice("Target down")
            self:retreat()
            return
        end
        ---@cast target Unit
        local q = target:getPoint()
        local d = distance2d(p, q)
        if self.state == "approach" then
            if d <= o.attackDistance then
                self.state = "attack"
                self:alarm("AUTO")
            elseif distance2d(q, self.targetPos) > o.repathDistance then
                self:approach(target)
            elseif self.still > o.stuckSeconds then
                self:notice(string.format("Stuck %.0f s at %.1f m, route again", self.still, d))
                self:approach(target)
            end
        elseif d > o.breakOffDistance then
            self:approach(target)
        end
    elseif self.state == "return" then
        if distance2d(p, self.home) <= o.homeDistance then
            self.state = "home"
            self:notice("Home")
        elseif self.still > o.stuckSeconds then
            self:notice(string.format("Stuck %.0f s on the way home, route again", self.still))
            self:goHome()
        end
    end
end

--- Dog AI update loop.
---@return number? # next call time; nil stops the timer
function Dog:update()
    if not self.active then return end
    local now = timer.getTime()
    if not alive(self.unit) then
        self:notice("Dog down")
        self.active = false
        return
    end
    local p = self.unit:getPoint()
    if self.lastPos and p.x == self.lastPos.x and p.z == self.lastPos.z then
        self.still = self.still + now - self.lastPos.time
    else
        self.still = 0
    end
    self.lastPos = {x = p.x, z = p.z, time = now}
    if self.options.debug then
        local v = self.unit:getVelocity()
        local target = alive(self.target) and self.target or nil
        env.info(string.format("Dog AI: t=%.0f state=%s alarm=%s target=%s dist=%s speed=%.1fkmh still=%.0fs home=%.1fm",
            now, tostring(self.state), tostring(self.alarmState), target and target:getName() or "-",
            target and string.format("%.1fm", distance2d(p, target:getPoint())) or "-",
            math.sqrt(v.x ^ 2 + v.z ^ 2) * 3.6, self.still, distance2d(p, self.home)))
    end
    -- A script error would end the loop; keep the dog running and log it instead.
    local ok, err = pcall(self.think, self, p)
    if not ok then env.error("Dog AI: " .. tostring(err)) end
    return now + 1
end

dog = Dog:new("Ground-1-1"):start()
