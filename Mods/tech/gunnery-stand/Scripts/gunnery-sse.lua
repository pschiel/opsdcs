-- gunnery-stand SSE part (mission scripting; needs net.dostring_in to "export", SP).
-- GUN.point(unit, {fwd, up, right})        world point of a body offset
-- GUN.place(unit, {fwd, up, right}, dist, dir)  respawn the player-drivable vehicle "CA Gun" dist m from that point along
--                                          body direction dir (default {1,0,0} = ahead; {0,0,1} = right side), hull aimed at it
-- GUN.burst(n)                             fire (Export 84/85) until "CA Gun-1" ammo dropped by n; GUN.burstState
-- GUN.log                                  hit lines (S_EVENT_HIT by CA Gun-1) with GUN.args values and life
-- GUN.take()                               return and clear GUN.log
GUN = GUN or { log = {}, hits = {} }
GUN.args = GUN.args or { 2006, 1219, 2044 }
-- Gun type to spawn: a GunneryStand-* unit or a stock vehicle with a Combined Arms sight, e.g.
-- "M1043 HMMWV Armament", "M-2 Bradley", "S-60_Type59_Artillery", "ZSU_57_2", "bofors40", "M1_37mm".
-- Not controllable (no CA sight): Flak 18/36/37, KS-19, QF 3.7".
GUN.vehicle = GUN.vehicle or "M1043 HMMWV Armament"

function GUN.point(name, o)
    local u = assert(Unit.getByName(name), "missing unit " .. name)
    local p = u:getPosition()
    return { x = p.p.x + p.x.x * o[1] + p.y.x * o[2] + p.z.x * o[3],
             y = p.p.y + p.x.y * o[1] + p.y.y * o[2] + p.z.y * o[3],
             z = p.p.z + p.x.z * o[1] + p.y.z * o[2] + p.z.z * o[3] }, p
end

function GUN.place(name, o, dist, dir)
    local w, p = GUN.point(name, o)
    dist, dir = dist or 60, dir or { 1, 0, 0 }
    local dx, dz = p.x.x * dir[1] + p.z.x * dir[3], p.x.z * dir[1] + p.z.z * dir[3]
    local l = math.sqrt(dx * dx + dz * dz)
    local g = { x = w.x + dx / l * dist, z = w.z + dz / l * dist }
    local old = Group.getByName("CA Gun")
    if old then old:destroy() end
    coalition.addGroup(country.id.USA, Group.Category.GROUND, {
        name = "CA Gun", task = "Ground Nothing",
        units = { { name = "CA Gun-1", type = GUN.vehicle, skill = "Excellent", playerCanDrive = true,
            x = g.x, y = g.z, heading = math.atan2(w.z - g.z, w.x - g.x) % (2 * math.pi) } },
        route = { points = { { x = g.x, y = g.z, action = "Off Road", speed = 0, type = "Turning Point",
            task = { id = "ComboTask", params = { tasks = {} } } } } },
    })
    return string.format("CA Gun %.0f m ahead of %s point, aim agl %.1f", dist, name,
        w.y - land.getHeight({ x = w.x, y = w.z }))
end

local function argStr(u)
    local o = {}
    for i, a in ipairs(GUN.args) do o[i] = string.format("%d=%.3f", a, u:getDrawArgumentValue(a)) end
    return table.concat(o, " ") .. string.format(" life %.1f", u:getLife())
end
function GUN.state(name)
    local u = Unit.getByName(name)
    return u and argStr(u) or "gone"
end

if not GUN.eh then
    GUN.eh = {}
    function GUN.eh:onEvent(e)
        pcall(function()
            -- every non-hit event whose initiator is a watched unit (GUN.watch[name] = true)
            if e.id ~= world.event.S_EVENT_HIT and e.initiator and e.initiator.getName then
                local n = e.initiator:getName()
                if GUN.watch and GUN.watch[n] then
                    GUN.log[#GUN.log + 1] = string.format("%6.1f %s event %d", timer.getTime(), n, e.id)
                end
                return
            end
            if e.id ~= world.event.S_EVENT_HIT or not (e.target and e.target.getName) then return end
            if not (e.initiator and e.initiator.getName and e.initiator:getName() == "CA Gun-1") then return end
            local n = e.target:getName()
            GUN.hits[n] = (GUN.hits[n] or 0) + 1
            GUN.log[#GUN.log + 1] = string.format("%6.1f %s hit %d: %s", timer.getTime(), n, GUN.hits[n], argStr(e.target))
        end)
    end
    world.addEventHandler(GUN.eh)
end
function GUN.take() local l = GUN.log GUN.log = {} return l end

-- Spawn times (S_EVENT_BIRTH) per unit name: units take no damage for ~27.6 s after spawning.
GUN.spawnT = GUN.spawnT or {}
if GUN.birthEh then world.removeEventHandler(GUN.birthEh) end
GUN.birthEh = {}
function GUN.birthEh:onEvent(e)
    if e.id ~= world.event.S_EVENT_BIRTH or not e.initiator then return end
    pcall(function() GUN.spawnT[e.initiator:getName()] = timer.getTime() end)
end
world.addEventHandler(GUN.birthEh)

-- Shot tracker: follows each shell of CA Gun-1 (S_EVENT_SHOT) and logs its first and last position in the
-- body frame of GUN.trackTarget (fwd, up, right), plus flight time. Shells that S_EVENT_SHOT does not report
-- (machine-gun bursts use SHOOTING_START) are not tracked.
local function body(target, p)
    local u = Unit.getByName(target)
    if not u then return "?" end
    local q = u:getPosition()
    local d = { x = p.x - q.p.x, y = p.y - q.p.y, z = p.z - q.p.z }
    local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
    return string.format("%.1f,%.1f,%.1f", dot(d, q.x), dot(d, q.y), dot(d, q.z))
end
if GUN.shotEh then world.removeEventHandler(GUN.shotEh) end  -- reload replaces the handler
do
    GUN.shotEh = {}
    function GUN.shotEh:onEvent(e)
        if e.id ~= world.event.S_EVENT_SHOT or not e.weapon then return end
        local ok, n = pcall(function() return e.initiator:getName() end)
        if not ok or n ~= "CA Gun-1" then return end
        local w, t0 = e.weapon, timer.getTime()
        local typeName = w:getTypeName() or "?"  -- the object is gone when the shell ends
        local first = w:getPoint()
        local last = first
        local function poll()
            if w:isExist() then last = w:getPoint() return timer.getTime() + 0.01 end
            local tgt = GUN.trackTarget or "GT1-1"
            GUN.log[#GUN.log + 1] = string.format("%6.1f shell %s: start %s end %s (target frame, %.2f s)", timer.getTime(),
                typeName, body(tgt, first), body(tgt, last), timer.getTime() - t0)
        end
        timer.scheduleFunction(poll, nil, timer.getTime() + 0.01)
    end
    world.addEventHandler(GUN.shotEh)
end

local function ammo()
    local u = Unit.getByName("CA Gun-1")
    local c = 0
    for _, s in ipairs(u and u:getAmmo() or {}) do c = c + (s.count or 0) end
    return c
end
-- GUN.burstTimeout (s, default 5; heavy guns need ~ shot_delay * n + 5): give up after it.
-- Single-shot guns fire one round per trigger press, so the trigger is re-pressed every 1.5 s without a new round.
function GUN.burst(n)
    local start, t0 = ammo(), timer.getTime()
    local last, lastT = start, t0
    GUN.burstState = { want = n, done = false }
    net.dostring_in("export", "LoSetCommand(84)")
    local function poll()
        local now, left = timer.getTime(), ammo()
        local fired = start - left
        if left ~= last then last, lastT = left, now end
        if fired < n and now - lastT > 1.5 then
            net.dostring_in("export", "LoSetCommand(85)")
            net.dostring_in("export", "LoSetCommand(84)")
            lastT = now
        end
        if fired >= n or now - t0 > (GUN.burstTimeout or 5) then
            net.dostring_in("export", "LoSetCommand(85)")
            GUN.burstState = { want = n, done = true, fired = fired }
            return
        end
        return timer.getTime() + 0.01
    end
    timer.scheduleFunction(poll, nil, timer.getTime() + 0.01)
    return start
end
return "GUN loaded"
