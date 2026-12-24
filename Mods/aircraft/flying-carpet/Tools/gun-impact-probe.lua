-- Flying Carpet gun impact probe (mission scripting environment).
-- Inject with: dcs_control.py lua --file gun-impact-probe.lua
-- Tracks the player's gun rounds until they disappear, estimates their ground impact,
-- and compares it with the sight line (fixed eye point through the front sight ring).
-- Query results with: return CarpetGunProbe.report()

if CarpetGunProbe and CarpetGunProbe.stop then CarpetGunProbe.stop() end

local P = {
    -- body frame, DCS axes (x forward, y up, z right), meters
    eye = { x = 0.8986, y = 1.4477, z = -0.4296 },   -- CockpitLocalPoint + snap view 13 trans + EyePoint
    sight = { x = 1.9900, y = 1.0630, z = -0.4096 }, -- front sight ring center
    dt = 0.02,
    searchRadius = 6000,
    markers = true,
}

local tracked, impacts, nextMark = {}, {}, 9100
local running = true

local function add(a, b) return { x = a.x + b.x, y = a.y + b.y, z = a.z + b.z } end
local function sub(a, b) return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z } end
local function mul(a, s) return { x = a.x * s, y = a.y * s, z = a.z * s } end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function len(a) return math.sqrt(dot(a, a)) end
local function norm(a) local l = len(a); return mul(a, 1 / l) end

local function toWorld(pos, v) -- body vector -> world vector
    return add(add(mul(pos.x, v.x), mul(pos.y, v.y)), mul(pos.z, v.z))
end

local function toBodyAngles(pos, w) -- world direction -> body elevation/azimuth in degrees (azimuth + = right)
    local fx, fy, fz = dot(w, pos.x), dot(w, pos.y), dot(w, pos.z)
    return math.deg(math.atan2(fy, math.sqrt(fx * fx + fz * fz))), math.deg(math.atan2(fz, fx))
end

local function sightRay(pos)
    local origin = add(pos.p, toWorld(pos, P.eye))
    local dir = norm(toWorld(pos, sub(P.sight, P.eye)))
    return origin, dir
end

local function player() return world.getPlayer() end

local function mark(text, p)
    if not P.markers then return end
    nextMark = nextMark + 1
    trigger.action.markToAll(nextMark, text, p, true)
end

local function tick(_, t)
    if not running then return nil end
    local u = player()
    if not u then return t + 0.5 end
    local pos = u:getPosition()
    local seen = {}
    world.searchObjects(Object.Category.WEAPON, { id = world.VolumeType.SPHERE, params = { point = pos.p, radius = P.searchRadius } }, function(o)
        local name = o.id_ -- shells share one name; the object id is unique
        local launcher = o.getLauncher and o:getLauncher()
        if launcher and launcher.getName and launcher:getName() == u:getName() or not launcher then
            seen[name] = true
            local rec = tracked[name]
            if not rec then
                -- first sighting: store the sight line and carpet pose at (approximately) fire time
                local origin, dir = sightRay(pos)
                local aim = land.getIP(origin, dir, 20000)
                rec = { born = t, pose = pos, eyeWorld = origin, sightDir = dir, aim = aim, type = o:getTypeName() }
                tracked[name] = rec
            end
            rec.p, rec.v, rec.last = o:getPoint(), o:getVelocity(), t
        end
        return true
    end)
    for name, rec in pairs(tracked) do
        if not seen[name] then
            tracked[name] = nil
            local speed = len(rec.v)
            local hit = speed > 1 and land.getIP(rec.p, norm(rec.v), speed * P.dt * 4 + 30) or nil
            local r = { type = rec.type, flight = rec.last - rec.born, aim = rec.aim }
            if not hit then
                -- round expired in the air: continue it ballistically (gravity only, no drag)
                local p, v, h = rec.p, rec.v, 0.05
                for _ = 1, 4000 do
                    local np = { x = p.x + v.x * h, y = p.y + v.y * h - 4.905 * h * h, z = p.z + v.z * h }
                    v = { x = v.x, y = v.y - 9.81 * h, z = v.z }
                    if np.y <= land.getHeight({ x = np.x, y = np.z }) then hit = np; r.extrapolated = true; break end
                    p = np
                end
            end
            if hit then
                r.impact = hit
                local e1, a1 = toBodyAngles(rec.pose, rec.sightDir)
                local e2, a2 = toBodyAngles(rec.pose, norm(sub(hit, rec.eyeWorld)))
                r.errElevDeg, r.errAzDeg = e2 - e1, a2 - a1 -- + = round lands above / right of the sight
                if rec.aim then r.missM = len(sub(hit, rec.aim)) end
                r.slantM = len(sub(hit, rec.eyeWorld))
            else
                r.lost = true -- self-destructed in the air or left the search radius
                r.lastP = rec.p
            end
            impacts[#impacts + 1] = r
        end
    end
    return t + P.dt
end

local M = {}

function M.stop() running = false end

function M.clear() impacts = {} end

function M.report(n)
    local out = { count = #impacts, shots = {} }
    local se, sa, sm, k = 0, 0, 0, 0
    local cx, cy, cz, ax, ay, az, ka = 0, 0, 0, 0, 0, 0, 0
    for i = math.max(1, #impacts - (n or 40) + 1), #impacts do
        local r = impacts[i]
        if r.impact then
            k = k + 1
            if r.extrapolated then out.extrapolated = (out.extrapolated or 0) + 1 else out.groundHits = (out.groundHits or 0) + 1 end
            se, sa = se + r.errElevDeg, sa + r.errAzDeg
            sm = sm + (r.missM or 0)
            cx, cy, cz = cx + r.impact.x, cy + r.impact.y, cz + r.impact.z
            if r.aim then ka = ka + 1; ax, ay, az = ax + r.aim.x, ay + r.aim.y, az + r.aim.z end
        end
        out.shots[#out.shots + 1] = r
    end
    if k > 0 then
        out.meanErrElevDeg, out.meanErrAzDeg, out.meanMissM = se / k, sa / k, sm / k
        out.meanImpact = { x = cx / k, y = cy / k, z = cz / k }
        if ka > 0 then out.meanAim = { x = ax / ka, y = ay / ka, z = az / ka } end
    end
    return out
end

function M.markLast()
    local r = M.report()
    if r.meanImpact then mark(string.format("impact mean (%d rounds)", r.count), r.meanImpact) end
    if r.meanAim then mark("sight line", r.meanAim) end
    return r
end

-- sight-line ground point for the current pose, without firing
function M.aimNow()
    local u = player()
    if not u then return nil end
    local pos = u:getPosition()
    local origin, dir = sightRay(pos)
    local e, a = toBodyAngles(pos, dir)
    return { sightElevDeg = e, sightAzDeg = a, aim = land.getIP(origin, dir, 20000), eye = origin }
end

M.params = P
CarpetGunProbe = M
timer.scheduleFunction(tick, nil, timer.getTime() + P.dt)
return M.aimNow()
