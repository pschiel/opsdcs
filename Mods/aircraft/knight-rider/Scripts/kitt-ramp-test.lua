-- Test of the drive into the F.L.A.G. trailer (mission scripting, SSE, single player): KITT approaches the open ramp
-- at 2 m/s, caps the gas at 15%, brakes inside and checks that it stays level at cargo-floor height for three seconds.
-- Standalone (default): Caucasus, Batumi; it spawns KITT and the trailer itself in a fresh empty mission:
--   python dcs_control.py mission start "Missions/Empty/Caucasus - Empty.miz"
--     --lua Mods/aircraft/knight-rider/Scripts/kitt-ramp-test.lua --unpause
-- Ground variants: a Caucasus mission with the tow rig (a tractor with the trailer attached FROM START, on the
-- Batumi centerline); set KittRampMode = "parked" (default there) or "moving" in SSE before loading this file. In
-- moving mode KittTowSpeed (m/s) sets a speed trial: it paces the rig before closing at 2 m/s.
-- Use: KittRampTest.reverseAfterParking = true in SSE before the car parks: it backs out again.
-- Result: KittRampTest (SSE), KITT_RAMP_TEST lines in dcs.log and the EFM's kitt-suspension.csv.
-- Stop: it ends by itself. Load again: not possible, restart the mission for each trial.
assert(env.mission.theatre == "Caucasus", "Fixture uses the Batumi test site")
assert(not world.getPlayer() and not KittRampTest, "Start a fresh empty single-player mission")
local carName, trailerName = "Ramp test KITT", "Ramp test Dorsey"
-- Batumi centerline; the authored ground pair starts on this same line.
local runway = assert(Airbase.getByName("Batumi")):getRunways()[1]
local heading = -runway.course
local forwardX, forwardZ = math.cos(heading), math.sin(heading)
local x, z = runway.position.x, runway.position.z
local startX, startZ = x-28.25*forwardX, z-28.25*forwardZ
local alt = land.getHeight({x=startX, y=startZ})
local function command(code)
    local reply, err = net.dostring_in("export", code .. "; return 'ok'")
    assert(reply == "ok", tostring(err or "Export bridge unavailable"))
end
command("assert(type(LoSetCommand) == 'function')")
local tractor = Group.getByName("Ramp test General")
local mode = rawget(_G, "KittRampMode") or (tractor and "parked" or "standalone")
local trialSpeed = rawget(_G, "KittTowSpeed")
local towSpeed = trialSpeed or 1.5
assert(type(towSpeed) == "number" and towSpeed > 0 and towSpeed <= 25, "Invalid tow speed")
-- Measure the approach from the kingpin ground projection, independent of
-- the editor placement pivot. The fifth wheel is aft of the tractor center.
local kingpinX = (1323-751.5)*12.192/1321
local fifthWheelX = (1323-1555.5)*12.192/1321
local trailer
if mode == "standalone" or mode == "static" then
    -- Statics stay at arg 0 (closed); use a stationary ground unit for loading.
    local group = assert(coalition.addGroup(country.id.USA, Group.Category.GROUND, {
        name = trailerName, task = "Ground Nothing", units = {{
        name = trailerName, type = "FLAG_Dorsey_Trailer", skill = "Excellent",
        x = x-kingpinX*forwardX, y = z-kingpinX*forwardZ, heading = heading,
        }},
    }))
    trailer = assert(group:getUnit(1))
else
    assert(mode == "parked" or mode == "moving", "Unknown ramp test mode")
    assert(tractor, "Ground modes need the tow rig with its FROM START attachment")
    trailer = assert(Unit.getByName(trailerName))
end
local function waypoint(px, pz, speed)
    return {x=px, y=pz, speed=speed, speed_locked=true, type="Turning Point", action="Off Road",
            task={id="ComboTask", params={tasks={}}}}
end
assert(coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
    name = carName, task = "Nothing", route = {points = {{
        x = startX, y = startZ, alt = alt, alt_type = "BARO", speed = 0,
        type = "TakeOffGround", action = "From Ground Area",
        task = {id = "ComboTask", params = {tasks = {}}},
    }}}, units = {{
        name = carName, type = "KITT", skill = "Player", heading = heading,
        x = startX, y = startZ, alt = alt, alt_type = "BARO", speed = 0,
        payload = {fuel = 100, flare = 0, chaff = 0, gun = 0, pylons = {}},
    }},
}))

local start = timer.getTime()
local state = {phase = "seat", mode=mode, furthest = -28.25, reverseAfterParking = false}
KittRampTest = state
local lastProgress = start
local function finish(result)
    state.result = result
    state.phase = "finished"
    local car = world.getPlayer()
    if car and car:getName() == carName then
        command("LoSetCommand(3017,0); LoSetCommand(3020,-1)")
    end
    env.info("KITT_RAMP_TEST result: " .. result)
end
local function dot(v, axis)
    return v.x*axis.x + v.y*axis.y + v.z*axis.z
end
local previousPoint, previousTime
local function step(now)
    local car = world.getPlayer()
    if not car or car:getName() ~= carName then
        if state.phase ~= "seat" or now-start > 15 then finish("player seat unavailable") end
        return
    end
    local carPose, frame = car:getPosition(), trailer:getPosition()
    local p = carPose.p
    local q = {x=frame.p.x+kingpinX*frame.x.x, y=frame.p.y+kingpinX*frame.x.y,
               z=frame.p.z+kingpinX*frame.x.z}
    local delta = {x=p.x-q.x, y=p.y-q.y, z=p.z-q.z}
    local along, height, lateral = dot(delta,frame.x), dot(delta,frame.y), dot(delta,frame.z)
    local speed = dot(car:getVelocity(), frame.x)
    if tractor then
        local truck = tractor:getUnit(1):getPosition()
        state.trailerUp = frame.y.y
        -- FROM START can leave the trailer inverted until towing physics takes
        -- its first moving step. Never let KITT enter the ramp in that pose.
        if state.trailerUp < 0.95 and (mode=="parked" or state.phase=="drive" or state.phase=="park") then
            finish("attached trailer is not upright")
            return
        end
        local dx = truck.p.x + fifthWheelX*truck.x.x - q.x - 0.01*frame.x.x
        local dz = truck.p.z + fifthWheelX*truck.x.z - q.z - 0.01*frame.x.z
        state.hitchError = math.sqrt(dx*dx+dz*dz)
        if previousPoint and now>previousTime then
            state.trailerSpeed = ((q.x-previousPoint.x)*frame.x.x+(q.z-previousPoint.z)*frame.x.z)/(now-previousTime)
        end
        previousPoint, previousTime = q, now
        speed = speed - (state.trailerSpeed or 0)
        state.trailerTravel = (q.x-x)*forwardX + (q.z-z)*forwardZ
    end
    state.x, state.y, state.z, state.speed = along, height, lateral, speed
    env.info(string.format("KITT_RAMP_TEST %.3f,%s,%.4f,%.4f,%.4f,%.3f,%.4f,%.4f,%.4f,%.4f,%.4f",
        now,state.phase,along,height,lateral,speed,dot(carPose.x,frame.y),
        car:getDrawArgumentValue(964),car:getDrawArgumentValue(965),
        car:getDrawArgumentValue(966),car:getDrawArgumentValue(967)))
    if state.phase == "seat" and now-start >= 2 then
        trailer:getGroup():getController():setOption(AI.Option.Ground.id.ALARM_STATE, AI.Option.Ground.val.ALARM_STATE.RED)
        if tractor then assert(state.hitchError<0.3,"fifth wheel not attached: "..state.hitchError) end
        assert(math.abs(lateral)<0.20 and math.abs(along+28.25)<0.5 and dot(carPose.x,frame.x)>0.999,
               "spawn alignment outside tolerance")
        command("GetDevice(11):performClickableAction(3107,1,false)")
        state.phase, state.powerAt = "power", now
    elseif state.phase == "power" and now-state.powerAt >= 3 then
        assert(trailer:getDrawArgumentValue(600) > 0.99, "Trailer ramp did not deploy")
        if mode=="moving" then
            local p0=tractor:getUnit(1):getPoint()
            tractor:getController():setTask({id="Mission",params={route={points={
                waypoint(p0.x,p0.z,towSpeed), waypoint(p0.x+900*forwardX,p0.z+900*forwardZ,towSpeed),
            }}}})
        end
        command("GetDevice(17):performClickableAction(3021,0,false); LoSetCommand(3017,0)")
        state.phase, lastProgress = mode=="moving" and "pace" or "drive", now
    elseif state.phase == "pace" then
        -- Hold the starting gap while the AI accelerates. A capped AI speed must not
        -- be reported as a successful test at the requested speed.
        local closing = math.max(-1, math.min(2, (-28.25-along)*0.45))
        command(string.format("LoSetCommand(3020,%.4f)", math.max(-0.2, math.min(0.65, (closing-speed)*0.55))))
        if state.trailerUp>0.95 and math.abs(state.trailerSpeed-towSpeed)<math.max(0.45,towSpeed*0.1) and math.abs(along+28.25)<1 then
            state.pacedSince = state.pacedSince or now
            if now-state.pacedSince>2 then state.phase, lastProgress, state.driveAt = "drive", now, now end
        else
            state.pacedSince = nil
        end
        if now-start>55 then finish("could not establish tow speed and gap") end
    elseif state.phase == "drive" then
        if mode=="moving" and along>=-16.5 and not state.entryTowSpeed then
            state.entryTowSpeed, state.entryClosingSpeed = state.trailerSpeed, speed
        end
        if along > state.furthest + 0.1 then state.furthest, lastProgress = along, now end
        if tractor and state.hitchError>0.4 then finish("lost trailer")
        elseif math.abs(lateral)>0.45 then finish("outside approach lane")
        elseif along > -8.5 and height > 0.70 then
            command("LoSetCommand(3020,-1)")
            state.phase, state.parkAt = "park", now
        elseif now-lastProgress > 5 then finish("stalled")
        elseif now-(state.driveAt or start) > 50 then finish("timeout")
        else
            -- Same speed target and pedal limit for every collision variant.
            local pedal = math.max(-0.2, math.min(0.15, (2.0-speed)*0.35))
            command(string.format("LoSetCommand(3020,%.4f)", pedal))
        end
    elseif state.phase == "park" and now-state.parkAt >= 3 then
        if mode=="moving" and (state.trailerTravel<5 or state.trailerSpeed<0.5) then
            finish("trailer did not tow through loading")
        elseif math.abs(speed)>0.1 or math.abs(height-0.858)>0.08 or math.abs(dot(carPose.x,frame.y))>0.05 then
            finish("did not settle on cargo floor")
        elseif state.reverseAfterParking then
            command("GetDevice(17):performClickableAction(3021,-1,false)")
            state.phase = "reverse"
        else
            finish("parked on cargo floor")
        end
    elseif state.phase == "reverse" then
        if math.abs(lateral)>0.45 then finish("outside return lane")
        elseif along < -21 and math.abs(height)<0.18 then finish("parked on floor and reversed to ground")
        elseif now-state.parkAt > 35 then finish("reverse timed out")
        else
            local pedal = math.max(-0.4, math.min(0.15, (1.5+speed)*0.45))
            command(string.format("LoSetCommand(3020,%.4f)", pedal))
        end
    end
end
timer.scheduleFunction(function(_, now)
    local ok, err = pcall(step, now)
    if not ok then
        env.error("KITT_RAMP_TEST " .. tostring(err))
        pcall(finish, tostring(err))
        return
    end
    if state.phase ~= "finished" then return now+0.05 end
end, nil, start+0.05)
return "KITT ramp fixture armed"
