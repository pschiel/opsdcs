-- Inject into SSE with dcs_control.py mission start/restart --lua <this file>,
-- or dcs_control.py lua --file <this file> while a mission is running.
-- Logs to Saved Games/DCS/Logs/dcs.log without io/package/desanitization.
if _G.superHeavyProbe then
    _G.superHeavyProbe.active = false
end

local probe = { active = true, started = timer.getTime(), last_time = nil, last_vy = nil }
_G.superHeavyProbe = probe
local period = 0.5
local duration = 240

env.info("SH_PROBE START time_s,agl_m,msl_m,vy_mps,ay_mps2,horizontal_mps,fuel_fraction,arg600,arg601,arg630")
trigger.action.outText("SuperHeavy probe logging to dcs.log for " .. duration .. " s", 5)

local function sample(state, now)
    if not state.active or _G.superHeavyProbe ~= state then
        return nil
    end
    if now - state.started > duration then
        env.info("SH_PROBE STOP")
        return nil
    end
    local unit = world.getPlayer() or Unit.getByName("Aerial-1-1")
    if unit and unit:isExist() and unit:getTypeName() == "SuperHeavy" then
        local point = unit:getPoint()
        local velocity = unit:getVelocity()
        local ground = land.getHeight({ x = point.x, y = point.z })
        local dt = state.last_time and (now - state.last_time) or 0
        local ay = dt > 0 and (velocity.y - state.last_vy) / dt or 0
        state.last_time, state.last_vy = now, velocity.y
        env.info(string.format("SH_PROBE %.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.4f,%.3f,%.3f,%.3f",
            now - state.started, point.y - ground, point.y, velocity.y, ay,
            math.sqrt(velocity.x * velocity.x + velocity.z * velocity.z),
            unit:getFuel() or -1,
            unit:getDrawArgumentValue(600) or 0,
            unit:getDrawArgumentValue(601) or 0,
            unit:getDrawArgumentValue(630) or 0))
    end
    return now + period
end

timer.scheduleFunction(sample, probe, timer.getTime() + period)
