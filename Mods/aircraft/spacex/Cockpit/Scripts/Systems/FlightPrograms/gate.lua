-- Class: avLuaDevice
-- Super Heavy flight program (key A: engage / abort; on the ground the full flight from the
-- countdown, in the air the return from coast).
-- The EFM (EFM/src/aircraft.cpp) owns the physics and per-frame
-- actuators; this device decides what they do. Exchange through cockpit
-- parameters:
--   SH_ST_*  EFM -> Lua: position, velocity, attitude, mass, fuel, air, contacts
--   SH_CMD_* Lua -> EFM: program on/off, engines, throttle, steering mode and
--            target, RCS, grid fins, damping, hold
--   SH_TARGET*, SH_START*, SH_HOVER* mission helper -> Lua: target and start requests (see TARGET below)
--   SH_PHASE / SH_PHASE_ID / SH_PROGRAM_T / SH_STAGE_REQ: published program
--            state (Displays/Telemetry, Systems/Staging.lua, mission helper Scripts/superheavy.lua)
-- Cockpit scripts reload on mission restart: edit, restart, fly.
local device = GetSelf()
local TICK = 0.02
make_default_activity(TICK)

local function handle(name) return get_param_handle(name) end
local function num(h, fallback)
    local v = tonumber(h:get())
    if v == nil then return fallback or 0 end
    return v
end

------------------------------------------------------------------------------
-- Parameters
local ST = {
    time = handle("SH_ST_TIME"), engage = handle("SH_ST_ENGAGE"),
    px = handle("SH_ST_POS_X"), py = handle("SH_ST_POS_Y"), pz = handle("SH_ST_POS_Z"),
    vx = handle("SH_ST_VEL_X"), vy = handle("SH_ST_VEL_Y"), vz = handle("SH_ST_VEL_Z"),
    ux = handle("SH_ST_UP_X"), uy = handle("SH_ST_UP_Y"), uz = handle("SH_ST_UP_Z"),
    ax = handle("SH_ST_AERO_X"), ay = handle("SH_ST_AERO_Y"), az = handle("SH_ST_AERO_Z"),
    quat_ok = handle("SH_ST_QUAT_OK"), mass = handle("SH_ST_MASS"), fuel = handle("SH_ST_FUEL"),
    external = handle("SH_ST_EXTERNAL"), thrust_scale = handle("SH_ST_THRUST_SCALE"),
    density = handle("SH_ST_DENSITY"), q = handle("SH_ST_Q"), body_vy = handle("SH_ST_VY"),
    pitch = handle("SH_ST_PITCH"), loaded = handle("SH_ST_LOADED"), alt = handle("SH_ST_ALT"),
    hdg = handle("SH_ST_HDG"),
}
-- Target and start requests, written by the mission helper Scripts/superheavy.lua (SuperHeavy.setTarget,
-- SuperHeavy.start). Without a target the program returns to where it started (key A) or lands below.
--   SH_TARGET      0 none, 1 land (touchdown), 2 catch (pins on the closed rails, then the EFM hold)
--   SH_TARGET_X/Y/Z  booster origin at the end (world); SH_TARGET_GROUND_Y: height the return guidance
--                  works to (launch pad deck for a catch); SH_TARGET_HDG: tower heading for a catch (rad)
--   SH_START_SEQ / SH_START_PHASE: a new sequence number requests the named start (countdown, coast,
--                  landing, final, hover, auto, abort); the program confirms in SH_START_ACK
--   SH_HOVER_X/Y/Z/HDG: hold point of the hover phase (HDG < -100: keep the current heading)
local TARGET = {
    kind = handle("SH_TARGET"), x = handle("SH_TARGET_X"), y = handle("SH_TARGET_Y"),
    z = handle("SH_TARGET_Z"), ground_y = handle("SH_TARGET_GROUND_Y"), hdg = handle("SH_TARGET_HDG"),
}
local START = {
    seq = handle("SH_START_SEQ"), phase = handle("SH_START_PHASE"), ack = handle("SH_START_ACK"),
    hx = handle("SH_HOVER_X"), hy = handle("SH_HOVER_Y"), hz = handle("SH_HOVER_Z"), hhdg = handle("SH_HOVER_HDG"),
}
-- Flight plan, read at the countdown (SuperHeavy.plan):
--   SH_PLAN_SEP 1 + SH_PLAN_SEP_X/Z: separation point (with the ship): the ascent heads there and MECO
--                comes when it is reached, else at the fuel reserve
--   SH_PLAN_APOGEE: booster alone, lowest apogee above the launch point (m, 0: default)
--   SH_PLAN_RESERVE: fuel floor for MECO (kg, 0: default)
-- Without a separation point the ascent heads along the booster's heading; a booster without the
-- ship heads for its target and cuts off when its impact point reaches it.
local PLAN = {
    sep = handle("SH_PLAN_SEP"), sx = handle("SH_PLAN_SEP_X"), sz = handle("SH_PLAN_SEP_Z"),
    apogee = handle("SH_PLAN_APOGEE"), reserve = handle("SH_PLAN_RESERVE"),
}
local CMD = {
    program = handle("SH_CMD_PROGRAM"), engines = handle("SH_CMD_ENGINES"),
    throttle = handle("SH_CMD_THROTTLE"), steer = handle("SH_CMD_STEER"), tilt = handle("SH_CMD_TILT"),
    dx = handle("SH_CMD_DIR_X"), dy = handle("SH_CMD_DIR_Y"), dz = handle("SH_CMD_DIR_Z"),
    max_rate = handle("SH_CMD_MAX_RATE"), wn = handle("SH_CMD_WN"), rcs = handle("SH_CMD_RCS"),
    fins = handle("SH_CMD_FINS"), damp = handle("SH_CMD_DAMP"),
    yaw_hold = handle("SH_CMD_YAW_HOLD"), yaw = handle("SH_CMD_YAW"), hold = handle("SH_CMD_HOLD"),
    hx = handle("SH_CMD_HOLD_X"), hy = handle("SH_CMD_HOLD_Y"), hz = handle("SH_CMD_HOLD_Z"),
}
-- SH_CMD_ENGINES: engine n lit with bit n (value 2^n), n = engines_nozzles entry - 1: 0-2 centre,
-- 3-12 inner ring, 13-32 outer ring. SH_ENGINES_OVERRIDE (set from outside, e.g. a mission script):
-- a mask > 0 replaces the program's engine choice; 0 (also unset) or negative: the program decides.
local ENGINES_OVERRIDE = handle("SH_ENGINES_OVERRIDE")
-- SH_DBG_1..8: guidance internals for the EFM flight recorder. Catch descent: height above rest, distance
-- to the catch point, commanded sideways acceleration x/z, time-to-go, profile vertical speed, vertical
-- acceleration command, sideways acceleration limit.
local DBG_H = {}
for i = 1, 8 do DBG_H[i] = handle("SH_DBG_" .. i) end
local function DBG(...)
    local values = { ... }
    for i = 1, 8 do DBG_H[i]:set(values[i] or 0) end
end
local OUT = {
    phase = handle("SH_PHASE"), phase_id = handle("SH_PHASE_ID"),
    program_t = handle("SH_PROGRAM_T"), stage = handle("SH_STAGE_REQ"),
}

------------------------------------------------------------------------------
-- Constants (engine and aero values match the EFM model)
local deg = math.pi / 180
local g0 = 9.80665
local engine_thrust = 73500000 / 33
local engine_mass_flow = engine_thrust / (327 * g0)
local axial_area_fins = 120
local normal_lin_clean, normal_lin_fins, axial_area_clean = 128, 200, 64
local cross_area, cross_cd = 630, 1.2
local plume_aero = 0.3

local countdown_duration = 10.0    -- A -> T-10 s, ignition at T-0
local ignition_duration = 3.0
local meco_reserve = 450000        -- kg kept for boostback/landing (estimate); SH_PLAN_RESERVE overrides
local alone_reserve = 450000       -- kg, booster alone: lighter landing (3 centre engines in the final descent)
local hop_apogee = 10000           -- m above the launch point: lowest apogee of a booster-only flight
local alone_tilt_rate = 2.0        -- booster alone: tilt table runs this much faster (light, fast climb: a
                                   -- flatter path keeps the apogee and the re-entry speed down)
local return_min_miss = 300        -- m: a smaller predicted miss needs no flip/boostback (straight to coast)
local boostback_fuel = 70000       -- kg: boostback stops here (landing burn reserve)
-- Entry burn (coast, long fast booster-only hops; the normal return never needs it): between
-- entry_high and entry_low while falling, when the predicted landing burn could not stop in time,
-- 13 engines against the velocity until it can, or down to entry_end m/s or the fuel floor.
local entry_high, entry_low = 70000, 25000
local entry_end = 700
local entry_fuel_min = 400000      -- kg kept for the landing
-- Arrival burn (coast, long hops that come in flat): while still above entry_low, once the booster is as
-- close to the target as it needs to brake its horizontal speed (13 engines), it burns against that
-- speed down to arrival_vh_end, so it arrives over the target at a steep angle (fins still steer).
-- Starts only above arrival_vh_start: the normal return after a boostback stays below it.
local arrival_vh_start, arrival_vh_end = 450, 300
local landing_start_max = 25000    -- m above the target: highest landing-burn start
local landing_fuel_max = 400000    -- kg, booster alone: more fuel at MECO leaves it too heavy for the final
                                   -- descent (the landing burn uses ~250 t; 3 centre engines brake 4.4 m/s^2
                                   -- only below ~430 t, ~150 t fuel); a booster-only flight needs a smaller load
local max_q = 25000                -- Pa; ~Flight 2 max-Q
local min_throttle = 0.5
local max_g = 2.4                  -- thrust/weight before MECO
local staging_delay = 3.0          -- MECO -> ship separation
local staging_burn = 5.0           -- 3 centre engines after separation
-- Tilt from vertical (deg) over time since liftoff (s); EFM/tests/ascent_model.py.
local tilt_table = { { 0, 0 }, { 10, 0 }, { 20, 2.3 }, { 40, 11.5 }, { 60, 23.0 }, { 90, 37.9 },
    { 120, 51.7 }, { 150, 60.9 }, { 180, 66.7 } }

-- Landing guidance (EFM/tests/landing_sim.py). Heights above the pad.
local dry_mass = 275000
local switch_speed = 60            -- landing burn -> final descent (13 -> 5 engines) at this sink rate, m/s
local burn_end_h = 500             -- m, landing burn sized to end here
local plan_throttle = 0.85
local short_dist = 20              -- m, burn ends this far short of the pad (approach side)
local tilt_13 = 30 * deg
local tilt_fade = 8 * deg          -- per s: tilt cap = tilt_fade * burn time left
local upright_h = 10               -- m, vertical thrust only below this height
local creep_max, creep_acc, creep_gain = 4.0, 0.15, 0.5
local fin_gain, fin_acc, fin_tgo_min = 1.5, 6.0, 8.0
local fin_alpha = 15 * deg
local fin_steer_y = 45000
local final_decel = 4.4
local final_tilt = 10 * deg
local hover_h = 3.0
local guidance_period = 0.1

-- Catch (one table: run_catch stays below Lua 5.1's 60-upvalue limit).
-- The final descent ends at rest height: catch pins on the closed rails.
-- The booster centres over the catch point all the way down. The
-- arms start closing (phase catch_close -> tower GREEN) when the predicted
-- time to rest equals their close time; when the height stops changing the
-- EFM hold takes the booster where it is and the engines stop (caught).
local K = {
    tgo_min = 6.0,        -- s, time-to-go floor of the lateral guidance (gains 6/tgo^2, 4/tgo)
    swing_in = 25.0,      -- m: the landing burn aims at the gate's ground position (= gate_out)
    -- Gate (run_catch): sink vertically onto a point in front of and above the arms, slow down there, then
    -- one diagonal into the catch. catch_sim.py (gate mode), demo and east approach states: tilt toward
    -- the tower up to ~10 deg after G, counter-tilt up to ~8 deg before the arms, caught ~0.7 m off,
    -- touchdown ~0.5 m/s, ignition -> catch ~36 s.
    gate_out = 25.0,      -- m out along the tower heading (open side)
    gate_h = 100.0,       -- m above rest height
    gate_v = 14.0,        -- m/s down at the gate; below, even deceleration to rest (8 m/s: ~20 s, too slow)
    gate_f = 0.7,         -- sideways move takes this fraction of the time from the gate to rest
    gate_lead = 1.0,      -- s, reference lead (tilt-to-force lag)
    gate_kp = 0.05, gate_kv = 0.4, -- 1/s^2, 1/s: feedback on the reference
    arms_h = 5.0,         -- (unused by the gate approach)
    damp_h = 5.0,         -- m above rest height: below, calm attitude loop (wn 1) ...
    kd_low = 0.6,         -- 1/s ... with this gain
    tilt_min = 5 * deg,   -- tilt allowance at rest height (10 deg above 20 m)
    arms_time = 8.0,      -- s, tower toggle_alarm_state_interval (open <-> closed)
    lead = 4.0,           -- s, arms start when time_to_rest <= arms_time + lead; the
                          -- estimate runs ~18 % long (t_rest 10.6 s -> caught 8.7 s later)
    physical_catch = true, -- TEMPORARY test: no EFM hold at the catch; the pins rest on the arm shells
    hang_damp = 3.0,      -- SH_CMD_DAMP while hanging in the arms (~critical for the pendulum about the pins)
    rest_h = 0.5,         -- m: capture within this of rest height ...
    rest_v = 0.3,         -- m/s ... below this vertical speed ...
    settle = 0.3,         -- s ... for this long
    kexp = 0.7,           -- 1/s, exponential end of the descent profile. catch_sim.py: 0.5 creeps (last 35 m
                          -- 6.7 s), 1.5 hits the rails at ~3 m/s (DCS: 3.2 m/s, bounced); 0.7: 0.6 m/s, 4.8 s
    profile_tail = 2 * final_decel / 0.7 ^ 2, -- m, sqrt -> kexp exponential profile switch (2 * final_decel / kexp^2)
}

-- Phase ids (SH_PHASE_ID; the EFM logs them by these numbers).
local MANUAL, IGNITION, ASCENT, MECO, STAGING, FLIP, BOOSTBACK, COAST, LANDING, FINAL, DONE, COUNTDOWN =
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11
-- Catch: final -> catch_close -> caught. Hover: the EFM hold at the SH_HOVER point.
local HOVER, CATCH_CLOSE, CAUGHT = 12, 13, 14
local PHASE_NAME = { [0] = "manual", "ignition", "ascent", "meco", "staging", "flip",
    "boostback", "coast", "landing", "final", "done", "countdown", "hover", "catch_close", "caught" }
-- Phases a start request can enter (SH_START_PHASE); "auto" and "abort" are handled separately.
local START_PHASE = { countdown = COUNTDOWN, flip = FLIP, boostback = BOOSTBACK, coast = COAST, landing = LANDING,
    final = FINAL, hover = HOVER }

------------------------------------------------------------------------------
-- Vectors {x, y, z}
local function V(x, y, z) return { x = x, y = y, z = z } end
local function add(a, b) return V(a.x + b.x, a.y + b.y, a.z + b.z) end
local function sub(a, b) return V(a.x - b.x, a.y - b.y, a.z - b.z) end
local function mul(a, s) return V(a.x * s, a.y * s, a.z * s) end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function len(a) return math.sqrt(dot(a, a)) end
local function unit(a)
    local l = len(a)
    if l > 1e-9 then return mul(a, 1 / l) end
    return V(0, 1, 0)
end
local function horiz(a) return V(a.x, 0, a.z) end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function log_line(text) log.info("[super-heavy] " .. text) end

------------------------------------------------------------------------------
-- State
local S = {}            -- vehicle state from the EFM, refreshed each tick
local phase = MANUAL
local phase_time, program_time = 0, 0
local liftoff_time = -1
local stage_request = false
local pad = V(0, 0, 0)
local outbound = V(1, 0, 0)
local tilt_command = 0
-- Ascent plan, set at the countdown: az = horizontal unit direction of the ascent, launch = start
-- position, sep = separation point or nil, alone = no ship (booster-only flight), apogee/reserve.
local ascent = { az = V(1, 0, 0), launch = V(0, 0, 0), sep = nil, alone = false, apogee = 0, reserve = 0 }
local miss0 = V(1, 0, 0)  -- predicted miss when the flip started (boostback ends when it turns around)
local entry = { burning = false, next_check = 0, feasible = true, arriving = false }
local final_five, final_switch_at = true, 0 -- final descent on 5 engines, time of the last switch (final_engines)
local last_engage = nil
local start_time = nil
local last_time = nil
local now = 0
local next_guidance, next_guide_log = 0, 0
local coast_accel = V(0, 0, 0)
local burn_throttle_cmd, burn_t_left, burn_t_stamp = 0.85, 10, 0
local density_ratio = 1
---@class GateCatch
---@field rest {x: number, y: number, z: number} position where the booster comes to rest
---@field hdg number tower heading (rad)
---@field hold? {x: number, y: number, z: number} hold position once caught
---@field g_t0? number time the booster crossed the gate height
---@field g_r0? {x: number, y: number, z: number} sideways offset from the catch point there

---@type GateCatch?
local catch = nil       -- set while a catch is planned (catch_from, at the start of the final descent)
local catch_stable = 0  -- s inside the hover tolerances
---@class GateHover
---@field point {x: number, y: number, z: number} hold point (booster origin, world)
---@field hdg number heading in the hold (rad)

---@type GateHover?
local hover = nil       -- set while the hover phase holds

-- Commands handed to the EFM.
local C = { program = 0, engines = 0, throttle = 0, steer = 0, tilt = 0,
    dir = V(0, 1, 0), max_rate = 0.12, wn = 0.5, rcs = 0, fins = 0, damp = 1,
    yaw_hold = 0, yaw = 0, hold = 0, hold_pos = V(0, 0, 0) }

local function read_state()
    S.pos = V(num(ST.px), num(ST.py), num(ST.pz))
    S.vel = V(num(ST.vx), num(ST.vy), num(ST.vz))
    S.up = V(num(ST.ux), num(ST.uy, 1), num(ST.uz))
    S.aero = V(num(ST.ax), num(ST.ay), num(ST.az))
    S.quat_ok = num(ST.quat_ok) > 0.5
    S.mass = math.max(num(ST.mass, 1), 1)
    S.fuel = num(ST.fuel)
    S.external = num(ST.external)
    S.thrust_scale = num(ST.thrust_scale, 1)
    S.density = num(ST.density, 1.225)
    S.q = num(ST.q)
    S.body_vy = num(ST.body_vy)
    S.pitch = num(ST.pitch)
    S.loaded = num(ST.loaded)
    S.alt = num(ST.alt)
    S.hdg = num(ST.hdg)
end

-- Target from the mission helper, or nil: kind "land" or "catch", end point, ground point for the guidance.
local function read_target()
    local kind = num(TARGET.kind)
    if kind < 0.5 then return nil end
    local p = V(num(TARGET.x), num(TARGET.y), num(TARGET.z))
    return { kind = kind > 1.5 and "catch" or "land", point = p,
        ground = V(p.x, num(TARGET.ground_y, p.y), p.z), hdg = num(TARGET.hdg) }
end

-- Catch plan of a catch target, or nil. Pins are symmetric, so the booster may
-- face the tower heading or its opposite: take the nearer one.
local function catch_from(t)
    if not (t and t.kind == "catch") then return nil end
    local hdg = t.hdg
    local function diff(a) return math.abs(math.atan2(math.sin(a - S.hdg), math.cos(a - S.hdg))) end
    if diff(hdg + math.pi) < diff(hdg) then hdg = hdg + math.pi end
    return { rest = t.point, hdg = hdg }
end

-- Ground point the return guidance works to: the target's, else the start position.
local function home_point()
    local t = read_target()
    return t and t.ground or S.pos
end

local function write_commands()
    CMD.program:set(C.program)
    local override = num(ENGINES_OVERRIDE, 0)
    CMD.engines:set(override > 0 and override or C.engines)
    CMD.throttle:set(C.throttle)
    CMD.steer:set(C.steer)
    CMD.tilt:set(C.tilt)
    CMD.dx:set(C.dir.x)
    CMD.dy:set(C.dir.y)
    CMD.dz:set(C.dir.z)
    CMD.max_rate:set(C.max_rate)
    CMD.wn:set(C.wn)
    CMD.rcs:set(C.rcs)
    CMD.fins:set(C.fins)
    CMD.damp:set(C.damp)
    CMD.yaw_hold:set(C.yaw_hold)
    CMD.yaw:set(C.yaw)
    CMD.hold:set(C.hold)
    CMD.hx:set(C.hold_pos.x)
    CMD.hy:set(C.hold_pos.y)
    CMD.hz:set(C.hold_pos.z)
    OUT.phase:set(PHASE_NAME[phase])
    OUT.phase_id:set(phase)
    OUT.program_t:set(program_time - countdown_duration)
    OUT.stage:set(stage_request and 1 or 0)
end

------------------------------------------------------------------------------
-- Atmosphere and aero (same model as the EFM)
local function isa_density(y)
    local h = math.max(0, y)
    local t, p
    if h < 11000 then t = 288.15 - 0.0065 * h; p = 101325 * (t / 288.15) ^ 5.25588
    elseif h < 20000 then t = 216.65; p = 22632.1 * math.exp(-(h - 11000) / 6341.62)
    elseif h < 32000 then t = 216.65 + 0.001 * (h - 20000); p = 5474.89 * (t / 216.65) ^ -34.1632
    elseif h < 47000 then t = 228.65 + 0.0028 * (h - 32000); p = 868.019 * (t / 228.65) ^ -12.2011
    else t = 270.65; p = 110.906 * math.exp(-(h - 47000) / 7922.26) end
    return p / (287.053 * t)
end
local function predict_density(y) return density_ratio * isa_density(y) end

-- Aero force for air velocity v and thrust axis u (unit).
local function aero_force(v, u, rho, fins)
    local v_ax = dot(v, u)
    local v_cr = sub(v, mul(u, v_ax))
    local r = 0.5 * rho
    local axial = fins and axial_area_fins or axial_area_clean
    local lin = fins and normal_lin_fins or normal_lin_clean
    return add(mul(u, -r * axial * math.abs(v_ax) * v_ax),
        mul(v_cr, -r * (lin * math.abs(v_ax) + cross_cd * cross_area * len(v_cr))))
end

------------------------------------------------------------------------------
-- Predictions (scalar loops for speed)

-- Retrograde 13-engine burn (thrust against the velocity) until the sink rate
-- reaches switch_speed. Returns end position, velocity and burn duration.
local function predict_retro(p, v, m, thr)
    local thrust = engine_thrust * S.thrust_scale * 13 * thr
    local flow = engine_mass_flow * 13 * thr
    local step = 0.1
    local px, py, pz, vx, vy, vz = p.x, p.y, p.z, v.x, v.y, v.z
    local t = 0
    while -vy > switch_speed and py > pad.y and t < 60 do
        local s = math.sqrt(vx * vx + vy * vy + vz * vz)
        local a = (thrust + 0.5 * plume_aero * predict_density(py) * s * s * axial_area_fins) / m
        local k = a / s * step
        vx, vy, vz = vx - vx * k, vy - vy * k, vz - vz * k
        vy = vy - g0 * step
        px, py, pz = px + vx * step, py + vy * step, pz + vz * step
        m = math.max(dry_mass, m - flow * step)
        t = t + step
    end
    return { p = V(px, py, pz), v = V(vx, vy, vz), t = t, t_start = 0 }
end

-- Throttle 0.4..1 whose retro burn ends at burn_end_h.
local function burn_throttle(m)
    local function end_h(thr) return predict_retro(S.pos, S.vel, m, thr).p.y - pad.y end
    local lo, hi = 0.4, 1.0
    if end_h(hi) < burn_end_h then return hi end
    if end_h(lo) > burn_end_h then return lo end
    for _ = 1, 8 do
        local mid = 0.5 * (lo + hi)
        if end_h(mid) < burn_end_h then lo = mid else hi = mid end
    end
    return 0.5 * (lo + hi)
end

-- Unpowered fall (engines first, fins out) until a planned retro burn would
-- end at burn_end_h, then that burn: burn-end state, duration t, start t_start.
local function predict_landing(m)
    local px, py, pz, vx, vy, vz = S.pos.x, S.pos.y, S.pos.z, S.vel.x, S.vel.y, S.vel.z
    local step = 0.5
    local t1 = 0
    for _ = 1, 2000 do
        if py <= pad.y then break end
        if vy < 0 and py - pad.y < landing_start_max then
            local e = predict_retro(V(px, py, pz), V(vx, vy, vz), m, plan_throttle)
            e.t_start = t1
            if e.p.y - pad.y < burn_end_h then return e end
        end
        local s = math.sqrt(vx * vx + vy * vy + vz * vz)
        local k = -0.5 * predict_density(py) * s * axial_area_fins / m
        vx, vy, vz = vx + vx * k * step, vy + (vy * k - g0) * step, vz + vz * k * step
        px, py, pz = px + vx * step, py + vy * step, pz + vz * step
        t1 = t1 + step
    end
    return { p = V(px, py, pz), v = V(vx, vy, vz), t = 0, t_start = t1 }
end

-- Thrust axis whose aero acceleration perpendicular to v is a_n.
local function fin_axis(a_n, v, m)
    local back = mul(unit(v), -1)
    local target = len(a_n)
    if target < 1e-6 then return back end
    local n = mul(a_n, 1 / target)
    local function lateral(alpha)
        local u = add(mul(back, math.cos(alpha)), mul(n, math.sin(alpha)))
        return dot(aero_force(v, u, S.density, true), n) / m
    end
    local sign = lateral(fin_alpha) > 0 and 1 or -1
    local lo, hi = -fin_alpha, fin_alpha
    for _ = 1, 30 do
        local mid = 0.5 * (lo + hi)
        if lateral(sign * mid) < target then lo = mid else hi = mid end
    end
    local alpha = sign * 0.5 * (lo + hi)
    return add(mul(back, math.cos(alpha)), mul(n, math.sin(alpha)))
end

-- Aim point of the landing burn: short of the pad on the approach side.
-- For a catch the burn ends K.swing_in m out on the open side; the final descent swings it in above the arms.
local aim_short = short_dist
local function burn_aim() return add(pad, mul(outbound, aim_short)) end

-- 3-engine phase horizontal acceleration: monotonic creep onto the pad.
local function creep_lateral(h, a_max)
    local d, v = horiz(sub(S.pos, pad)), horiz(S.vel)
    local dist = len(d)
    local a = mul(v, -1)
    if h >= hover_h + 2 then
        local speed = math.min(creep_max, math.sqrt(2 * creep_acc * dist))
        local v_target = dist > 1e-3 and mul(d, -speed / dist) or V(0, 0, 0)
        a = mul(sub(v_target, v), creep_gain)
    end
    a = sub(a, horiz(S.aero))
    local l = len(a)
    if l > a_max then a = mul(a, a_max / l) end
    return a
end

-- Impact point (horizontal) of an unpowered fall with drag.
local function predicted_impact_drag()
    local px, py, pz, vx, vy, vz = S.pos.x, S.pos.y, S.pos.z, S.vel.x, S.vel.y, S.vel.z
    local m = S.mass
    local step = 0.5
    for _ = 1, 1600 do
        if py <= pad.y then break end
        local rho = 1.225 * math.exp(-math.max(0, py) / 8500)
        local s = math.sqrt(vx * vx + vy * vy + vz * vz)
        local k = -0.5 * rho * s * axial_area_fins / m
        vx, vy, vz = vx + vx * k * step, vy + (vy * k - g0) * step, vz + vz * k * step
        px, py, pz = px + vx * step, py + vy * step, pz + vz * step
    end
    return V(px, pad.y, pz)
end

local function table_tilt(t)
    local n = #tilt_table
    if t <= tilt_table[1][1] then return tilt_table[1][2] * deg end
    for i = 2, n do
        if t <= tilt_table[i][1] then
            local f = (t - tilt_table[i - 1][1]) / (tilt_table[i][1] - tilt_table[i - 1][1])
            return (tilt_table[i - 1][2] + f * (tilt_table[i][2] - tilt_table[i - 1][2])) * deg
        end
    end
    return tilt_table[n][2] * deg
end

------------------------------------------------------------------------------
-- Command helpers
-- Whole rings as an engine mask: centre bits 0-2 (7), inner 3-12 (2^13 - 2^3), outer 13-32 (2^33 - 2^13).
local function set_engines(center, inner, outer)
    C.engines = (center and 7 or 0) + (inner and 8184 or 0) + (outer and 8589926400 or 0)
end
-- Landing stages: the 3 centre engines; 5 = the 3 centre plus the opposite inner pair, nozzles 5 and 12
-- (bits 4 and 11), whose midpoint lies on the centre engines' centroid.
local ENGINES_3, ENGINES_5 = 7, 7 + 16 + 2048
local function steer_to(d, max_rate, wn)
    C.steer, C.dir, C.max_rate, C.wn = 2, unit(d), max_rate or 0.12, wn or 0.5
end

local function set_phase(next_phase)
    phase = next_phase
    phase_time = 0
    next_guidance = 0
    coast_accel = V(0, 0, 0)
    log_line(string.format("program %s t=%.1f h=%.0f fuel=%.0f mass=%.0f vy=%.1f tilt=%.1f",
        PHASE_NAME[next_phase], program_time, S.alt, S.fuel, S.mass, S.body_vy, -S.pitch / deg))
    -- Phase-wide actuator settings.
    -- catch_close is the last part of the powered final descent.
    local returning = (next_phase >= FLIP and next_phase <= FINAL) or next_phase == CATCH_CLOSE
    -- EFM hold: caught in the arms, or hovering at the SH_HOVER point.
    local catching = next_phase == CAUGHT or next_phase == HOVER
    if next_phase == FINAL then
        catch = catch_from(read_target())
        catch_stable = 0
        final_five, final_switch_at = true, now
        if catch then
            log_line(string.format("program catch planned: rest=(%.1f,%.1f,%.1f) hdg=%.1f",
                catch.rest.x, catch.rest.y, catch.rest.z, catch.hdg / deg))
        end
    end
    if next_phase ~= HOVER then hover = nil end
    C.rcs = returning and 1 or 0
    C.fins = (next_phase == COAST or next_phase == LANDING or next_phase == FINAL
        or next_phase == CATCH_CLOSE) and 1 or 0
    -- Hanging in the arms (physical catch): strong EFM attitude damping stands in for the clamping arms.
    C.damp = (next_phase == CAUGHT and K.physical_catch) and K.hang_damp or ((returning or catching) and 0 or 1)
    -- TEMPORARY test (K.physical_catch): caught means engines off, the arm collision shells carry it.
    C.hold = (catching and not (next_phase == CAUGHT and K.physical_catch)) and 1 or 0
    C.yaw_hold = (((next_phase == FINAL or next_phase == CATCH_CLOSE) and catch) or catching) and 1 or 0
    if catch then C.yaw = catch.hdg end
    if hover then
        C.yaw, C.hold_pos = hover.hdg, hover.point
    end
    if next_phase == MANUAL or next_phase == DONE then
        C.program, C.steer = 0, 0
    else
        C.program = 1
    end
end

local function on_ground() return S.loaded >= 1 end

-- Coast toward the target. The landing-burn aim point lies on the approach side; for a catch on the
-- tower's open side (tower +X, in front of the arms), so the last metres run along the arms, not
-- across them.
local function enter_coast()
    local t = read_target()
    if t and t.kind == "catch" then
        outbound = V(math.cos(t.hdg), 0, math.sin(t.hdg))
    else
        local away = horiz(sub(S.pos, pad))
        outbound = len(away) > 1 and unit(away) or V(1, 0, 0)
    end
    entry.burning, entry.next_check, entry.feasible, entry.arriving = false, 0, true, false
    aim_short = (t and t.kind == "catch") and K.swing_in or short_dist
    set_phase(COAST)
end

-- After MECO/staging or a start in the air: flip and boostback move the predicted impact point onto
-- the target in any direction; a small miss goes straight to coast.
local function enter_return(first_phase)
    local miss = horiz(sub(predicted_impact_drag(), pad))
    log_line(string.format("program return: predicted miss %.0f m, target %.0f m away, fuel %.0f",
        len(miss), len(horiz(sub(S.pos, pad))), S.fuel))
    if len(miss) < return_min_miss or S.fuel < boostback_fuel then
        enter_coast()
    else
        miss0 = miss
        set_phase(first_phase or FLIP)
    end
end

-- Full flight from the countdown; the return goes to the target, else back to the start position.
local function start_countdown()
    program_time = 0
    liftoff_time = -1
    stage_request = false
    catch = nil
    pad = home_point()
    -- Ascent plan: toward the separation point (with the ship), toward the target (booster alone),
    -- else along the booster's heading (body +X, clockwise from north: x north, z east).
    ascent.launch = S.pos
    ascent.alone = S.external <= 0
    ascent.sep = nil
    ascent.apogee = num(PLAN.apogee) > 0 and num(PLAN.apogee) or hop_apogee
    ascent.reserve = num(PLAN.reserve) > 0 and num(PLAN.reserve) or (ascent.alone and alone_reserve or meco_reserve)
    local toward = nil
    if not ascent.alone and num(PLAN.sep) > 0.5 then
        ascent.sep = V(num(PLAN.sx), S.pos.y, num(PLAN.sz))
        toward = ascent.sep
    elseif ascent.alone then
        toward = pad
    end
    local d = toward and horiz(sub(toward, S.pos)) or V(0, 0, 0)
    ascent.az = len(d) > 1000 and unit(d) or V(math.cos(S.hdg), 0, math.sin(S.hdg))
    log_line(string.format("program plan: %s az=%.1f sep=%s target_dist=%.0f m reserve=%.0f apogee=%.0f",
        ascent.alone and "booster alone" or "with ship", math.deg(math.atan2(ascent.az.z, ascent.az.x)),
        ascent.sep and string.format("(%.0f,%.0f) %.0f m", ascent.sep.x, ascent.sep.z, len(horiz(sub(ascent.sep, S.pos))))
            or "none", len(horiz(sub(pad, S.pos))), ascent.reserve, ascent.apogee))
    set_engines(false, false, false)
    C.throttle, C.steer = 0, 0
    set_phase(COUNTDOWN)
end

-- Direct start of a return phase (flip, boostback, coast, landing, final) or the hover, from the
-- current state.
local function start_return(next_phase)
    if not S.quat_ok then
        log_line("program: quaternion convention unknown, no return")
        return
    end
    local t = read_target()
    if next_phase ~= HOVER and not t then
        log_line("program: no target, " .. PHASE_NAME[next_phase] .. " not started")
        return
    end
    program_time = countdown_duration -- T+0 at the start
    liftoff_time = program_time
    stage_request = false
    catch = nil
    if t then
        pad = t.ground
        -- Landing-burn aim point lies this side of the target.
        local away = horiz(sub(S.pos, pad))
        outbound = len(away) > 1 and unit(away) or V(1, 0, 0)
    end
    if next_phase == HOVER then
        local hdg = num(START.hhdg, -999)
        hover = { point = V(num(START.hx), num(START.hy), num(START.hz)), hdg = hdg < -100 and S.hdg or hdg }
        log_line(string.format("program hover at (%.1f,%.1f,%.1f) hdg=%.1f",
            hover.point.x, hover.point.y, hover.point.z, hover.hdg / deg))
    end
    if next_phase == FLIP or next_phase == BOOSTBACK then
        enter_return(next_phase)
    elseif next_phase == COAST then
        enter_coast()
    else
        set_phase(next_phase)
    end
end

-- Key A: abort a running program; else on the ground the full flight, in the air the return.
local function engage_program()
    if phase ~= MANUAL and phase ~= DONE then
        -- Abort: hand control back to the pilot with engines as they are.
        set_phase(MANUAL)
        return
    end
    if on_ground() then start_countdown() else start_return(FLIP) end
end

-- Start request from the mission helper (SH_START_PHASE).
local function handle_start(name)
    log_line("program start request: " .. tostring(name))
    if name == "abort" then
        if phase ~= MANUAL then set_phase(MANUAL) end
    elseif name == "auto" then
        if on_ground() then start_countdown() else start_return(FLIP) end
    elseif name == "countdown" then
        start_countdown()
    elseif START_PHASE[name] then
        start_return(START_PHASE[name])
    else
        log_line("program: unknown start " .. tostring(name))
    end
end

------------------------------------------------------------------------------
-- Return phases
-- Catch phases: final descent to rest height (arms close on the way), then
-- the EFM hold.
-- Predicted time until the descent profile comes to rest from height h above
-- rest: sqrt(2 a h) braking down to K.profile_tail, then K.kexp exponential
-- until K.rest_h.
local function time_to_rest(h)
    local tail = K.profile_tail
    local t = math.log(math.max(math.min(h, tail), K.rest_h) / K.rest_h) / K.kexp
    if h > tail then
        t = t + (math.sqrt(2 * final_decel * h) - math.sqrt(2 * final_decel * tail)) / final_decel
    end
    return t
end

-- Final-descent engines for a thrust need (N): 5 engines until the 3 centre engines carry the need with
-- margin, then 3; back to 5 only while the 3 are saturated and the booster is clearly faster than its
-- profile (slow = target minus actual vertical speed, > 0 when too fast). 5 engines at minimum throttle
-- give less thrust than 3 at full, so either stage covers the need around a switch; each stage holds
-- at least 2 s.
local function final_engines(need, slow)
    local t3 = engine_thrust * S.thrust_scale * 3
    if now - final_switch_at >= 2 then
        if final_five and need < 0.85 * t3 then
            final_five, final_switch_at = false, now
            log_line(string.format("program final: 3 engines (need %.1f MN)", need / 1e6))
        elseif not final_five and need > 0.98 * t3 and slow > 4 then
            final_five, final_switch_at = true, now
            log_line(string.format("program final: 5 engines (need %.1f MN, %.1f m/s fast)", need / 1e6, slow))
        end
    end
    C.engines = final_five and ENGINES_5 or ENGINES_3
    C.throttle = clamp(need / (final_five and t3 * 5 / 3 or t3), 0.4, 1)
end

local function run_catch(dt)
    if not catch then return end -- callers check catch first
    local m = S.mass
    if phase == FINAL or phase == CATCH_CLOSE then
        -- Same profile as the pad landing (final_engines), ending at rest at rest height; tower heading
        -- held (yaw hold).
        local d, v = horiz(sub(S.pos, catch.rest)), horiz(S.vel)
        local dist = len(d)
        local he = S.pos.y - catch.rest.y
        -- Gate G: K.gate_out m out on the open side, K.gate_h m above rest height. Above G it sinks
        -- vertically onto G and slows to K.gate_v; from G a minimum-jerk move in time carries it
        -- diagonally into the catch point (small tilt toward the tower, counter-tilt before the arms) while
        -- the vertical speed falls evenly from gate_v to rest.
        local gh, gv = K.gate_h, K.gate_v
        local a2 = gv * gv / (2 * gh)
        local vd, t_rest
        if he > gh then
            vd = -math.sqrt(gv * gv + 2 * final_decel * (he - gh))
            t_rest = (-vd - gv) / final_decel + 2 * gh / gv
        elseif he > 0 then
            vd = -math.min(math.sqrt(2 * a2 * he), K.kexp * he)
            t_rest = math.sqrt(2 * he / a2)
        else
            vd = math.min(1, -0.5 * he)
            t_rest = 0
        end
        local av = math.max(0.3 * g0, g0 + 2.5 * (vd - S.vel.y))
        local tilt = he > K.damp_h and final_tilt or K.tilt_min
        local ah
        local tgo = 0
        if he > gh then
            -- Onto G: time-to-go guidance, offset to G and sideways speed zero when it reaches gate_v.
            tgo = math.max(K.tgo_min, (-S.vel.y - gv) / final_decel)
            local e = sub(d, mul(outbound, K.gate_out))
            ah = sub(mul(e, -6 / (tgo * tgo)), mul(v, 4 / tgo))
        else
            -- From G: minimum-jerk reference from where it crossed gate_h to the catch point over
            -- gate_f * (time gate_h -> rest), referenced K.gate_lead s ahead (the sideways force follows
            -- the tilt ~1 s late), feedforward plus soft feedback.
            if not catch.g_t0 then catch.g_t0, catch.g_r0 = now, d end
            local T = K.gate_f * 2 * gh / gv
            local tau = clamp((now - catch.g_t0 + K.gate_lead) / T, 0, 1)
            local q = tau ^ 3 * (10 - 15 * tau + 6 * tau * tau)
            local q1 = 30 * tau * tau * (1 - tau) ^ 2 / T
            local q2 = 60 * tau * (1 - tau) * (1 - 2 * tau) / (T * T)
            local r_ref, v_ref = mul(catch.g_r0, 1 - q), mul(catch.g_r0, -q1)
            ah = add(mul(catch.g_r0, -q2), add(mul(sub(r_ref, d), K.gate_kp), mul(sub(v_ref, v), K.gate_kv)))
        end
        ah = sub(ah, horiz(S.aero))
        local a_max = av * math.tan(tilt)
        if len(ah) > a_max then ah = mul(ah, a_max / len(ah)) end
        DBG(he, dist, ah.x, ah.z, tgo, vd, av, a_max)
        local acc = V(ah.x, av, ah.z)
        final_engines(m * len(acc), vd - S.vel.y)
        -- wn 2: with wn 1 the tilt follows the sideways command ~2 s late and every correction overshoots
        -- (catch_sim.py). In the last metres (only braking) wn 2 swings the gimbals back and forth
        -- around the small braking command; wn 1 there.
        steer_to(acc, 0.3, he <= K.damp_h and 1.0 or 2.0)
        if phase == FINAL and t_rest <= K.arms_time + K.lead then
            log_line(string.format("program catch arms close: he=%.1f vy=%.2f t_rest=%.1f s", he, S.vel.y, t_rest))
            set_phase(CATCH_CLOSE)
        end
        -- Rest: height no longer changing. Remaining sideways drift is
        -- stopped by the hold (critically damped, < 0.5 m overshoot at 1 m/s).
        local still = math.abs(he) < K.rest_h and math.abs(S.vel.y) < K.rest_v
        catch_stable = still and catch_stable + dt or 0
        if now >= next_guide_log then
            next_guide_log = now + 1
            log_line(string.format("guide catch he=%.1f dist=%.1f vy=%.2f vh=%.2f t_rest=%.1f hdg=%.1f/%.1f throttle=%.2f",
                he, dist, S.vel.y, len(v), t_rest, S.hdg / deg, catch.hdg / deg, C.throttle))
        end
        if catch_stable >= K.settle then
            -- The arms hold the booster where it stopped, pins at rail height.
            catch.hold = V(S.pos.x, catch.rest.y, S.pos.z)
            C.hold_pos = catch.hold
            log_line(string.format("program caught: pos=(%.2f,%.2f,%.2f) off_axis=%.2f he=%.2f vy=%.2f hdg=%.1f arms=%.1f s ago",
                S.pos.x, S.pos.y, S.pos.z, dist, he, S.vel.y, S.hdg / deg,
                phase == CATCH_CLOSE and phase_time or -1))
            set_phase(CAUGHT)
        end
    elseif phase == CAUGHT then
        -- The EFM hold carries the booster; engines off.
        C.steer = 0
        set_engines(false, false, false)
        C.throttle = 0
        C.hold_pos = catch.hold
    end
end

-- Flip and boostback (own function: run_return is at Lua 5.1's 60-upvalue limit). The burn pushes the
-- predicted impact point onto the target from any side: thrust against the miss, a little nose-down
-- to brake the climb. It ends when the miss has turned around against its direction at the flip,
-- is small, or the fuel reaches the landing reserve.
local function run_boost()
    local boostback_down = 0.1
    if phase == FLIP then
        -- Turn at 0.2 rad/s on the centre engines at minimum throttle: their gimbals give the torque, and
        -- the thrust along the changing axis is mostly lost, so keep it small and the turn short.
        set_engines(true, false, false)
        C.throttle = 0.4
        local d = unit(add(unit(mul(miss0, -1)), V(0, -boostback_down, 0)))
        steer_to(d, 0.2, 0.8)
        if dot(S.up, d) > math.cos(10 * deg) or phase_time > 30 then set_phase(BOOSTBACK) end
    else
        -- Fine control near the end: the impact point moves kilometres per second at full thrust, so
        -- below 20 km of miss only the 3 centre engines burn, and the throttle follows the miss.
        local miss = horiz(sub(predicted_impact_drag(), pad))
        local coarse = len(miss) > 20000
        set_engines(true, coarse, false)
        C.throttle = clamp(len(miss) / (coarse and 30000 or 3000), 0.4, 1)
        steer_to(unit(add(mul(miss, -1), V(0, -boostback_down * len(miss), 0))))
        if now >= next_guide_log then
            next_guide_log = now + 1
            log_line(string.format("guide boostback miss=%.0f fuel=%.0f", len(miss), S.fuel))
        end
        if dot(miss, miss0) <= 0 or len(miss) < 50 or S.fuel < boostback_fuel then
            log_line(string.format("program boostback end: miss %.0f m, fuel %.0f", len(miss), S.fuel))
            set_engines(false, false, false)
            C.throttle = 0
            enter_coast()
        end
    end
end

-- Final descent onto a land target (own function: run_return is at Lua 5.1's 60-upvalue limit): thrust
-- vector = desired acceleration + gravity, creeping onto the target; touchdown on the first loaded post.
local function run_final_land(h, m)
    local hp = math.max(0, h)
    local he = math.max(0, h - hover_h)
    local vd = -math.max(1, math.min(math.sqrt(2 * final_decel * he), 1 + 0.5 * he))
    local av = math.max(0.3 * g0, g0 + 2.5 * (vd - S.vel.y))
    local tilt = hp > 60 and final_tilt or math.max(3 * deg, final_tilt * hp / 60)
    local ah = h < upright_h and V(0, 0, 0) or creep_lateral(h, av * math.tan(tilt))
    local acc = V(ah.x, av, ah.z)
    final_engines(m * len(acc), vd - S.vel.y)
    steer_to(acc, 0.3, 1.0)
    if S.loaded >= 1 then
        set_engines(false, false, false)
        C.throttle = 0
        log_line(string.format("program touchdown vy=%.1f vh=%.1f miss=%.0f m",
            S.vel.y, len(horiz(S.vel)), len(horiz(sub(S.pos, pad)))))
        set_phase(DONE)
    end
end

local function run_return(dt)
    local h = S.pos.y - pad.y
    local m = S.mass
    if phase == COAST then
        set_engines(false, false, false)
        C.throttle = 0
        if S.pos.y > fin_steer_y or S.vel.y > 0 then
            -- One continuous turn against the velocity expected at reentry, also while still climbing
            -- below fin_steer_y (following the climbing velocity turned the booster the long way round).
            -- Climbing below entry_h, the descent at this height mirrors the climb.
            local entry_h = 40000
            local fall = math.max(0, S.pos.y - entry_h)
            local v_down = math.sqrt(math.max(S.vel.y * S.vel.y + 2 * g0 * fall, 0))
            local vy = (S.vel.y < 0 or fall > 0) and -v_down or -S.vel.y
            steer_to(mul(V(S.vel.x, vy, S.vel.z), -1))
        else
            -- Grid fins: impact-point steering on the predicted end of the burn.
            if S.vel.y < 0 and now >= next_guidance then
                next_guidance = now + guidance_period
                local e = predict_landing(m)
                local miss = horiz(sub(e.p, burn_aim()))
                local t1 = math.max(fin_tgo_min, e.t_start)
                coast_accel = mul(miss, -fin_gain / (0.5 * t1 * t1 + 0.5 * t1 * e.t))
                local l = len(coast_accel)
                if l > fin_acc then coast_accel = mul(coast_accel, fin_acc / l) end
                if now >= next_guide_log then
                    next_guide_log = now + 1
                    log_line(string.format(
                        "guide coast h=%.0f pad_dist=%.0f miss=%.0f burn_end_h=%.0f a_fin=%.2f aoa=%.1f",
                        h, len(horiz(sub(S.pos, pad))), len(miss), e.p.y - pad.y, len(coast_accel),
                        math.acos(clamp(dot(S.up, mul(unit(S.vel), -1)), -1, 1)) / deg))
                end
            end
            local a = S.vel.y < 0 and coast_accel or V(0, 0, 0)
            local vu = unit(S.vel)
            steer_to(fin_axis(sub(a, mul(vu, dot(a, vu))), S.vel, m), 0.3, 1.0)
        end
        -- Landing-burn start: a planned retro burn from now would end at burn_end_h.
        -- 25000 = landing_start_max (literal: run_return is at the 60-upvalue limit)
        if S.vel.y < 0 and h < 25000
            and predict_retro(S.pos, S.vel, m, plan_throttle).p.y - pad.y < burn_end_h then
            set_phase(LANDING)
        end
    elseif phase == LANDING then
        -- 13 engines: ZEM/ZEV onto the aim point, tilt capped to what can be
        -- rotated out before the end; throttle closes the loop on burn-end height.
        set_engines(true, true, false)
        if now >= next_guidance then
            next_guidance = now + guidance_period
            burn_throttle_cmd = burn_throttle(m)
            burn_t_left = predict_retro(S.pos, S.vel, m, burn_throttle_cmd).t
            burn_t_stamp = now
        end
        C.throttle = burn_throttle_cmd
        local t_rem = math.max(0, burn_t_left - (now - burn_t_stamp))
        local acc = engine_thrust * S.thrust_scale * 13 * burn_throttle_cmd / m
        local a_max = acc * math.sin(math.min(tilt_13, tilt_fade * t_rem))
        -- Time-to-go floor and attitude loop (wn 2) together decide how the burn hands over to the final
        -- descent. catch_sim.py from DCS recorder states (angled returns and straight falls): floor 4.5 s
        -- with wn 2 left <= 1.6 m at arm height; floor 2 s ended with sideways speed, 6 s (with wn 1)
        -- ended ~27 m short on angled returns, tilted backwards.
        local tz = math.max(4.5, t_rem)
        local d, v = horiz(sub(S.pos, burn_aim())), horiz(S.vel)
        local a = sub(sub(mul(d, -6 / (tz * tz)), mul(v, 4 / tz)), horiz(S.aero))
        if len(a) > a_max then a = mul(a, a_max / len(a)) end
        steer_to(V(a.x, math.sqrt(math.max(0, acc * acc - dot(a, a))), a.z), 0.3, 2.0)
        if now >= next_guide_log then
            next_guide_log = now + 0.5
            log_line(string.format(
                "guide burn h=%.0f pad_dist=%.0f aim_dist=%.0f vh=%.1f vy=%.1f throttle=%.2f t_left=%.1f a=%.1f",
                h, len(horiz(sub(S.pos, pad))), len(d), len(v), S.vel.y, burn_throttle_cmd, t_rem, len(a)))
        end
        if -S.vel.y < switch_speed or h < 150 then set_phase(FINAL) end
    elseif catch and (phase == FINAL or phase >= CATCH_CLOSE) then
        run_catch(dt)
    elseif phase == FINAL then
        run_final_land(h, m)
    end
end

-- Hover: the EFM hold carries the booster at the hover point; the centre engines burn for the look
-- (thrust is not applied in the hold, fuel is used). Own function: run_return is at Lua 5.1's
-- 60-upvalue limit.
local function run_hover()
    if not hover then return end
    C.steer = 0
    set_engines(true, false, false)
    C.throttle = 0.4
    C.hold_pos, C.yaw = hover.point, hover.hdg
end

-- Thrust axis tilted from vertical toward the ascent azimuth.
local function ascent_dir(tilt)
    return V(math.sin(tilt) * ascent.az.x, math.cos(tilt), math.sin(tilt) * ascent.az.z)
end

-- MECO due: fuel at the reserve; with the ship, the separation point reached (the staging delay
-- still carries it on); booster alone, the planned apogee reached and the impact point at the target.
local function meco_due()
    if S.fuel <= ascent.reserve then return "fuel reserve" end
    local v_h = len(horiz(S.vel))
    if ascent.sep then
        local down = dot(horiz(sub(S.pos, ascent.launch)), ascent.az)
        if down + v_h * (staging_delay + 2) >= len(horiz(sub(ascent.sep, ascent.launch))) then
            return string.format("separation point (downrange %.0f m)", down)
        end
    elseif ascent.alone and now >= next_guidance then
        next_guidance = now + 1
        local h = S.pos.y - ascent.launch.y
        if h + math.max(0, S.vel.y) ^ 2 / (2 * g0) >= ascent.apogee then
            local reach = dot(horiz(sub(predicted_impact_drag(), ascent.launch)), ascent.az)
            local wanted = dot(horiz(sub(pad, ascent.launch)), ascent.az)
            if reach >= wanted - 500 then
                return string.format("impact point at the target (%.0f / %.0f m)", reach, wanted)
            end
        end
    end
    return nil
end

-- Countdown to staging (own function: upvalue limit).
local function run_ascent(dt)
    local since_liftoff = liftoff_time < 0 and 0 or program_time - liftoff_time
    if phase == COUNTDOWN then
        set_engines(false, false, false)
        C.throttle = 0
        if phase_time >= countdown_duration then set_phase(IGNITION) end
    elseif phase == IGNITION then
        -- Staggered start: centre, inner ring, outer ring; throttle ramps up.
        set_engines(true, phase_time >= 0.5, phase_time >= 1.0)
        C.throttle = math.min(1, phase_time / ignition_duration)
        steer_to(V(0, 1, 0))
        if phase_time >= ignition_duration then set_phase(ASCENT) end
    elseif phase == ASCENT then
        set_engines(true, true, true)
        -- Throttle down so dynamic pressure stays near max_q; thrust/weight <= max_g.
        local q_throttle = S.q > max_q and 1 - 2 * (S.q - max_q) / max_q or 1
        local full = engine_thrust * S.thrust_scale * 33
        local g_throttle = full > 0 and max_g * g0 * S.mass / full or 1
        local target = clamp(math.min(q_throttle, g_throttle), min_throttle, 1)
        C.throttle = C.throttle + clamp(target - C.throttle, -0.2 * dt, 0.2 * dt)
        tilt_command = table_tilt(since_liftoff * (ascent.alone and alone_tilt_rate or 1))
        steer_to(ascent_dir(tilt_command))
        local why = meco_due()
        if why then
            log_line(string.format("program meco: %s, pos=(%.0f,%.0f,%.0f) vel=(%.0f,%.0f,%.0f) fuel=%.0f",
                why, S.pos.x, S.pos.y, S.pos.z, S.vel.x, S.vel.y, S.vel.z, S.fuel))
            if ascent.alone and S.fuel > landing_fuel_max then
                log_line(string.format("program warning: %.0f t fuel at MECO, over %.0f t: too heavy for the "
                    .. "final descent; load about %.0f t less", S.fuel / 1000, landing_fuel_max / 1000,
                    (S.fuel - landing_fuel_max) / 1000))
            end
            set_phase(MECO)
        end
    elseif phase == MECO then
        -- Most Engines Cut-Off: 30 engines stop, 3 centre engines continue.
        set_engines(true, false, false)
        C.throttle = 0.5
        steer_to(ascent_dir(tilt_command))
        if ascent.alone and phase_time >= 1 then
            -- No ship: straight into the return.
            set_engines(false, false, false)
            C.throttle = 0
            enter_return()
        elseif phase_time >= staging_delay then
            stage_request = true
            set_phase(STAGING)
        end
    elseif phase == STAGING then
        set_engines(true, false, false)
        C.throttle = 0.5
        steer_to(ascent_dir(tilt_command))
        -- The released store has no engines: keep burning until it is gone.
        if S.external <= 0 or phase_time >= staging_burn then
            set_engines(false, false, false)
            C.throttle = 0
            stage_request = false
            log_line(string.format("program separation: pos=(%.0f,%.0f,%.0f) vel=(%.0f,%.0f,%.0f) fuel=%.0f",
                S.pos.x, S.pos.y, S.pos.z, S.vel.x, S.vel.y, S.vel.z, S.fuel))
            enter_return()
        end
    end
end

-- Arrival burn during coast: true while it burns. Brakes the horizontal speed so the booster arrives over
-- the target steeply; a cross-track term keeps it on the target line.
local function run_arrival()
    local h = S.pos.y - pad.y
    local vh = horiz(S.vel)
    local speed = len(vh)
    local to_target = horiz(sub(pad, S.pos))
    local along = speed > 1 and dot(to_target, mul(vh, 1 / speed)) or 0
    local thrust = engine_thrust * S.thrust_scale * 13
    local a_h = thrust / S.mass
    local stop = speed * speed / (2 * a_h)
    local go
    if entry.arriving then
        go = speed > arrival_vh_end and h > entry_low and S.fuel > entry_fuel_min and along > 0
    else
        go = speed > arrival_vh_start and h > entry_low and h < entry_high and S.fuel > entry_fuel_min
            and along > 0 and along <= stop * 1.1
    end
    if go ~= entry.arriving then
        log_line(string.format("program arrival burn %s: h=%.0f vh=%.0f vy=%.0f along=%.0f stop=%.0f fuel=%.0f",
            go and "start" or "end", h, speed, S.vel.y, along, stop, S.fuel))
        entry.arriving = go
        if not go then
            set_engines(false, false, false)
            C.throttle = 0
        end
    end
    if not go then return false end
    set_engines(true, true, false)
    C.throttle = 1
    -- Against the horizontal velocity, plus the cross-track error toward the target line.
    local u = mul(vh, 1 / speed)
    local cross = sub(to_target, mul(u, along))
    steer_to(add(mul(u, -1), mul(cross, 1 / math.max(along, 1000))), 0.3, 1.0)
    return true
end

-- Entry burn during coast: true while it burns (then run_return is skipped for the tick).
local function run_entry()
    local h = S.pos.y - pad.y
    if S.vel.y >= 0 or h > entry_high or h < entry_low then
        if entry.burning then log_line(string.format("program entry burn end: h=%.0f speed=%.0f fuel=%.0f",
            h, len(S.vel), S.fuel)) end
        entry.burning = false
        return false
    end
    if now >= entry.next_check then
        entry.next_check = now + 0.5
        local e = predict_landing(S.mass)
        entry.feasible = e.t > 0 and e.p.y - pad.y >= 0
    end
    local go = not entry.feasible and len(S.vel) > entry_end and S.fuel > entry_fuel_min
    if go ~= entry.burning then
        log_line(string.format("program entry burn %s: h=%.0f speed=%.0f fuel=%.0f", go and "start" or "end",
            h, len(S.vel), S.fuel))
        entry.burning = go
        if not go then
            set_engines(false, false, false)
            C.throttle = 0
        end
    end
    if not go then return false end
    set_engines(true, true, false)
    C.throttle = 1
    steer_to(mul(S.vel, -1), 0.3, 1.0)
    return true
end

local function run_program(dt)
    phase_time = phase_time + dt
    if liftoff_time < 0 and S.body_vy > 1 then
        liftoff_time = program_time
        log_line("program liftoff")
    end
    if phase == COUNTDOWN or phase <= STAGING then
        run_ascent(dt)
    elseif phase == FLIP or phase == BOOSTBACK then
        run_boost()
    elseif phase == HOVER then
        run_hover()
    elseif phase == COAST and (run_arrival() or run_entry()) then
        return -- arrival or entry burn this tick
    else
        run_return(dt)
    end
end

------------------------------------------------------------------------------
function post_initialize()
    phase = MANUAL
    C.program, C.engines, C.throttle, C.steer = 0, 0, 0, 0
    last_engage, start_time, last_time = nil, nil, nil
    write_commands()
end

function update()
    local t = get_model_time()
    local dt = last_time and math.max(0, t - last_time) or 0
    last_time = t
    now = t
    read_state()
    density_ratio = clamp(S.density / math.max(1e-9, isa_density(S.alt)), 0.8, 1.25)

    -- Key A counter (SH_ST_ENGAGE). The EFM keeps counting across missions and
    -- publishes a frame or more after this device starts: take the value as
    -- the baseline for the first second, and again whenever it drops.
    local engage = num(ST.engage)
    if start_time == nil then start_time = t end
    if last_engage == nil or t - start_time < 1.0 or engage < last_engage then
        last_engage = engage
    elseif engage > last_engage then
        last_engage = engage
        engage_program()
    end

    -- Start request from the mission helper: a new sequence number, confirmed in SH_START_ACK.
    -- Not in the first second, while the EFM state is not published yet.
    local seq = num(START.seq)
    if t - start_time >= 1.0 and seq > 0 and seq ~= num(START.ack) then
        START.ack:set(seq)
        handle_start(START.phase:get())
    end

    if phase ~= MANUAL then program_time = program_time + dt end
    if phase ~= MANUAL and phase ~= DONE and dt > 0 then run_program(dt) end
    write_commands()
end

need_to_be_closed = false
