-- gunnery-stand hook part: aims and fires the player-controlled Combined Arms vehicle gun from the
-- GUI/hook state through Export.LoSetCommand. Load with dofile in the opsdcs-api hook state; re-running
-- reloads the logic, the frame callback is registered once.
--
-- CAGUN.aim({x,y,z}, opts)  closed-loop aim at a world point; feedback = gunner camera (LoGetCameraPosition),
--                           inputs = rate axes 2033 (+ right) / 2034 (+ up). opts: k, max, min, tol (deg)
-- CAGUN.aimState            "aiming" | "done after N frames, err h p" | "timeout ..."
-- CAGUN.hold(cmd, frames, release, value)  send cmd (with value) every frame, then release once
-- CAGUN.fire(frames)        84 held, then 85
-- CAGUN.turret(dir, frames) RotateTurret{Left,Right,Up,Down}Pressed held, then Released
local prev = rawget(_G, "CAGUN")
local G = { registered = prev and prev.registered or false, queue = {} }
local TURRET = { left = { 1637, 1654 }, right = { 1638, 1655 }, up = { 1639, 1656 }, down = { 1640, 1657 } }

function G.hold(cmd, frames, release, value)
    G.queue[#G.queue + 1] = { cmd = cmd, left = frames, release = release, value = value }
    return #G.queue
end
function G.fire(frames) return G.hold(84, frames, 85) end
function G.turret(dir, frames) local t = TURRET[dir] return G.hold(t[1], frames, t[2]) end
function G.axis(cmd, value, frames) return G.hold(cmd, frames or 30, nil, value) end

function G.aim(pt, opts)
    opts = opts or {}
    G.aimT = { pt = pt, k = opts.k or 0.3, max = opts.max or 0.6, min = opts.min or 0.12, tol = opts.tol or 0.05,
        ok = 0, frames = 0 }
    G.aimState = "aiming"
    return "aiming"
end

local function wrap(a) return (a + 180) % 360 - 180 end
function G.aimErr()
    local c = Export.LoGetCameraPosition()
    local p = G.aimT.pt
    local dx, dy, dz = p.x - c.p.x, p.y - c.p.y, p.z - c.p.z
    local tH, tP = math.deg(math.atan2(dz, dx)), math.deg(math.atan2(dy, math.sqrt(dx * dx + dz * dz)))
    local cH, cP = math.deg(math.atan2(c.x.z, c.x.x)), math.deg(math.asin(c.x.y))
    return wrap(tH - cH), tP - cP
end

function G.aimFrame()
    local a = G.aimT
    local eh, ep = G.aimErr()
    a.frames = a.frames + 1
    if math.abs(eh) < a.tol and math.abs(ep) < a.tol then a.ok = a.ok + 1 else a.ok = 0 end
    if a.ok >= 20 or a.frames > 4000 then
        Export.LoSetCommand(2033, 0)
        Export.LoSetCommand(2034, 0)
        G.aimState = string.format("%s after %d frames, err %.3f %.3f", a.ok >= 20 and "done" or "timeout", a.frames, eh, ep)
        G.aimT = nil
        return
    end
    -- proportional rate with dead-zone compensation (axis values below ~0.06 do not move the turret)
    local function cmd(e)
        if math.abs(e) < a.tol then return 0 end
        local v = math.max(-a.max, math.min(a.max, a.k * e))
        if math.abs(v) < a.min then v = e > 0 and a.min or -a.min end
        return v
    end
    Export.LoSetCommand(2033, cmd(eh))
    Export.LoSetCommand(2034, cmd(ep))
end

function G.frame()
    if G.aimT then G.aimFrame() return end
    local q = G.queue[1]
    if not q then return end
    if q.left > 0 then
        if q.value then Export.LoSetCommand(q.cmd, q.value) else Export.LoSetCommand(q.cmd) end
        q.left = q.left - 1
    else
        if q.release then Export.LoSetCommand(q.release) end
        table.remove(G.queue, 1)
    end
end

_G.CAGUN = G
if not G.registered then
    DCS.setUserCallbacks({ onSimulationFrame = function() local g = rawget(_G, "CAGUN") if g then g.frame() end end })
    G.registered = true
end
return "CAGUN loaded"
