-- KITT chase camera (GUI hook state, single player): in the external view (F2) it turns the camera smoothly around
-- KITT until it is behind the car again, like the chase camera of a racing game: in a turn it lags and then catches
-- up. Once behind the car (SETTLE) it is idle and leaves the camera to the mouse until the car turns (WAKE).
-- It turns only the horizontal angle around the car; distance, height, pitch and zoom stay as the player sets them.
-- When the player moves the camera (mouse, Num4/Num6, zoom) it lets go and starts again after HOLD_TIME without
-- input, easing in over RAMP_TIME. Standing, reversing, the cockpit and other views stay untouched.
-- Switch: the KITT key "Chase camera - on/off" (Cockpit/Scripts/Systems/Chase_Camera.lua) sets the cockpit argument
-- SWITCH_ARGUMENT; on selects the external view (F2), off the cockpit (F1). It starts off with each mission.
-- Load (also from a hook at the DCS start, e.g. Saved Games Scripts/Hooks/opsdcs-dev-loader.lua):
--   python dcs_control.py lua --env opsdcs --file Mods/aircraft/knight-rider/Scripts/kitt-cam-chase.lua
-- Use: KittChase.cfg.<NAME> = value (live), KittChase.debug = true (dcs.log, KITT.Chase).
-- Stop: KittChase.on = false (it ignores the switch then). Load again: replaces the logic, the settings return to the
-- values below. Mission restart: stays (the hook state lives until DCS exits).

KittChase = KittChase or { on = true }
local S = KittChase
S.cfg = {
    TYPE = "KITT",
    SWITCH_ARGUMENT = 980, -- cockpit argument of the switch (Chase_Camera.lua)
    VIEW_ON = 8,         -- iCommandViewAir (F2)
    VIEW_OFF = 7,        -- iCommandViewCockpit (F1)
    FREQUENCY = 2.5,     -- rad/s: stiffness of the critically damped spring that swings the camera behind the car
    MAX_RATE = 150,      -- deg/s: fastest swing
    SETTLE = 1.0,        -- deg: closer to behind the car, it goes idle (writes nothing, the mouse is free) ...
    WAKE = 2.0,          -- deg: ... until the car's heading changes by more than this
    MIN_SPEED = 2.0,     -- m/s forward: slower or reversing, it does not turn
    MIN_DISTANCE = 3.0,  -- m: closer is the cockpit view
    MAX_DISTANCE = 200,  -- m: farther is another view (map, other objects)
    USER_SPEED = 1.5,    -- m/s: the camera moves this much faster around the car than we turn it -> the player moves it
    USER_FILTER = 0.08,  -- s: smoothing of that speed (frame time jitter)
    HOLD_TIME = 2.0,     -- s without player input until it turns again
    RAMP_TIME = 1.5,     -- s: it eases in after a hold
    LAG = true,          -- the camera pose is one frame behind the car: measure it against the car's previous position
}

local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function rotate(a, c, s) return { x = a.x * c - a.z * s, y = a.y, z = a.x * s + a.z * c } end
local function log_debug(fmt, ...) log.write("KITT.Chase", log.INFO, string.format(fmt, ...)) end

-- One simulation frame. S.state keeps the last frame: time, car and camera position, our turn and spring rate.
function S.frame()
    local cfg = S.cfg
    local self = S.on and Export.LoGetSelfData()
    -- The switch: its change selects the view; off, the camera is left alone
    local panel = self and self.Name == cfg.TYPE and Export.GetDevice(0)
    local switch = panel and panel:get_argument_value(cfg.SWITCH_ARGUMENT) > 0.5 or false
    if switch ~= (S.switch or false) then
        S.switch = switch
        Export.LoSetCommand(switch and cfg.VIEW_ON or cfg.VIEW_OFF)
        log.write("KITT.Chase", log.INFO, switch and "on" or "off")
    end
    if not switch then self = nil end
    local cam = Export.LoGetCameraPosition()
    local now = Export.LoGetModelTime()
    if not self or self.Name ~= cfg.TYPE or not cam or not cam.p or not cam.x or not now then
        S.state = nil
        return
    end
    local car = { x = self.Position.x, y = self.Position.y, z = self.Position.z }
    local last = S.state
    local state = { t = now, car = car, cam = { x = cam.p.x, y = cam.p.y, z = cam.p.z }, rate = 0, turn = 0,
                    user = last and last.user or 0, hold = last and last.hold or -1e9 }
    if last and now <= last.t then return end -- paused: keep the last frame
    S.state = state
    if not last or now - last.t > 0.5 then return end
    local dt = now - last.t

    -- The camera relative to the car (world: x north, y up, z east); with LAG against the car's previous position
    local base = cfg.LAG and last.car or car
    local rel = { x = cam.p.x - base.x, y = cam.p.y - base.y, z = cam.p.z - base.z }
    local distance = math.sqrt(rel.x * rel.x + rel.z * rel.z)
    if distance < cfg.MIN_DISTANCE or distance > cfg.MAX_DISTANCE then return end

    -- Player input: how far the camera moved around the car beyond our own turn of the last frame
    local last_rel = { x = last.cam.x - (cfg.LAG and (last.base or last.car) or last.car).x, y = 0,
                       z = last.cam.z - (cfg.LAG and (last.base or last.car) or last.car).z }
    local expected = rotate(last_rel, math.cos(last.turn), math.sin(last.turn))
    local moved = math.sqrt((rel.x - expected.x) ^ 2 + (rel.z - expected.z) ^ 2) / dt
    local k = 1 - math.exp(-dt / cfg.USER_FILTER)
    state.user = state.user + (moved - state.user) * k
    state.base = base
    if state.user > cfg.USER_SPEED then state.hold = now end

    -- Spring towards behind the car, only while it drives forward and the player leaves the camera alone
    local v = Export.LoGetVectorVelocity() or { x = 0, y = 0, z = 0 }
    local heading = self.Heading
    local forward = v.x * math.cos(heading) + v.z * math.sin(heading)
    local diff = wrap(heading + math.pi - math.atan2(rel.z, rel.x))
    -- Idle once the camera is within SETTLE of behind the car: it writes nothing, the mouse is free. Only the car's
    -- turn by more than WAKE since then wakes it (not the player moving the camera).
    state.idle = last.idle
    if state.idle and math.abs(wrap(heading - state.idle)) > math.rad(cfg.WAKE) then state.idle = nil end
    if not state.idle and math.abs(diff) < math.rad(cfg.SETTLE) then state.idle = heading end
    local since = now - state.hold - cfg.HOLD_TIME
    if since > 0 and forward >= cfg.MIN_SPEED and not state.idle then
        local w = cfg.FREQUENCY * math.min(1, since / cfg.RAMP_TIME)
        local limit = math.rad(cfg.MAX_RATE)
        local rate = last.rate + (w * w * diff - 2 * w * last.rate) * dt
        state.rate = math.max(-limit, math.min(limit, rate))
        state.turn = state.rate * dt
    end

    if S.debug and now - (S.logged or 0) >= 0.5 then
        S.logged = now
        log_debug("dist %.1f behind %+.1f deg rate %+.1f deg/s user %.2f m/s hold %.1f s fwd %.1f",
                  distance, math.deg(diff), math.deg(state.rate), state.user, math.max(0, -since), forward)
    end
    if state.turn == 0 then return end

    -- Turn the camera position and all three axes by `turn` around the car's vertical axis
    local c, s = math.cos(state.turn), math.sin(state.turn)
    local r = rotate(rel, c, s)
    Export.LoSetCameraPosition({ p = { x = car.x + r.x, y = car.y + rel.y, z = car.z + r.z },
                                 x = rotate(cam.x, c, s), y = rotate(cam.y, c, s), z = rotate(cam.z, c, s) })
end

-- Register once per DCS run; the callback calls the current KittChase.frame, so a reload replaces the logic
if not S.registered then
    S.registered = true
    DCS.setUserCallbacks({
        onSimulationFrame = function()
            local ok, err = pcall(KittChase.frame)
            if not ok and KittChase.error ~= err then
                KittChase.error = err
                log.write("KITT.Chase", log.ERROR, tostring(err))
            end
        end,
        onSimulationStop = function() KittChase.state, KittChase.switch = nil, nil end,
    })
end
S.state, S.error, S.switch = nil, nil, nil
log.write("KITT.Chase", log.INFO, "loaded")
return "KITT chase camera loaded"
