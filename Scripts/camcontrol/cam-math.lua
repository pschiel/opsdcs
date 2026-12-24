-- Vector, frame and easing helpers for camcontrol (GUI hook state).
-- World axes: x north, y up, z east. Local offsets and directions are {forward, up, right}.
CamMath = CamMath or {}
local V = CamMath

function V.vec(x, y, z) return { x = x, y = y, z = z } end
function V.add(a, b, s) s = s or 1 return { x = a.x + b.x * s, y = a.y + b.y * s, z = a.z + b.z * s } end
function V.sub(a, b) return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z } end
function V.scale(a, s) return { x = a.x * s, y = a.y * s, z = a.z * s } end
function V.dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
function V.len(a) return math.sqrt(V.dot(a, a)) end
function V.norm(a)
    local n = V.len(a)
    if n < 1e-9 then return { x = 1, y = 0, z = 0 } end
    return { x = a.x / n, y = a.y / n, z = a.z / n }
end
function V.cross(a, b) return { x = a.y * b.z - a.z * b.y, y = a.z * b.x - a.x * b.z, z = a.x * b.y - a.y * b.x } end
function V.lerp(a, b, w) return V.add(a, V.sub(b, a), w) end

-- Axes of an Export object (Heading/Pitch/Bank). Export's PositionAsMatrix is broken; this basis matches
-- SSE Unit:getPosition(). frame: "body" (heading, pitch, bank), "flight" (heading, pitch), "heading", "world".
function V.basis(o, frame)
    frame = frame or "body"
    if frame == "world" then return V.vec(1, 0, 0), V.vec(0, 1, 0), V.vec(0, 0, 1) end
    local h = o.Heading
    local p = (frame == "body" or frame == "flight") and o.Pitch or 0
    local b = frame == "body" and (o.Bank or 0) or 0
    local ch, sh, cp, sp, cb, sb = math.cos(h), math.sin(h), math.cos(p), math.sin(p), math.cos(b), math.sin(b)
    local x = { x = ch * cp, y = sp, z = sh * cp }
    local r0 = { x = -sh, y = 0, z = ch }
    local u0 = { x = -ch * sp, y = cp, z = -sh * sp }
    local z = { x = r0.x * cb - u0.x * sb, y = r0.y * cb - u0.y * sb, z = r0.z * cb - u0.z * sb }
    local y = { x = u0.x * cb + r0.x * sb, y = u0.y * cb + r0.y * sb, z = u0.z * cb + r0.z * sb }
    return x, y, z
end

-- local {fwd, up, right} -> world point / vector, and back
function V.toWorld(o, off, frame)
    local bx, by, bz = V.basis(o, frame)
    return V.add(V.add(V.add(o.Position, bx, off[1]), by, off[2]), bz, off[3])
end
function V.dirToWorld(o, d, frame)
    local bx, by, bz = V.basis(o, frame)
    return V.add(V.add(V.scale(bx, d[1]), by, d[2]), bz, d[3])
end
function V.toLocal(o, p, frame)
    local bx, by, bz = V.basis(o, frame)
    local d = V.sub(p, o.Position)
    return { V.dot(d, bx), V.dot(d, by), V.dot(d, bz) }
end
function V.dirToLocal(o, d, frame)
    local bx, by, bz = V.basis(o, frame)
    return { V.dot(d, bx), V.dot(d, by), V.dot(d, bz) }
end

-- Camera pose looking along fwd with a level horizon (world up)
function V.look(p, fwd)
    local x = V.norm(fwd)
    local z = V.norm(V.cross(x, { x = 0, y = 1, z = 0 }))
    return { p = p, x = x, y = V.cross(z, x), z = z }
end

function V.smoothstep(x)
    x = math.max(0, math.min(1, x))
    return x * x * (3 - 2 * x)
end

-- 0..1 progress for 0..1 time: cosine-ramped speed, the ramps take `ramp` of the time each (hard
-- acceleration / braking for small values), integrated. Cached per ramp value.
local profiles = {}
function V.rampProfile(ramp)
    if profiles[ramp] then return profiles[ramp] end
    local n, v, total = 400, {}, 0
    for i = 1, n do
        local u = (i - 0.5) / n
        local s = 1
        if u < ramp then s = 0.5 - 0.5 * math.cos(math.pi * u / ramp)
        elseif u > 1 - ramp then s = 0.5 - 0.5 * math.cos(math.pi * (1 - u) / ramp) end
        v[i], total = s, total + s
    end
    local w, sum = { 0 }, 0
    for i = 1, n do sum = sum + v[i] / total w[i + 1] = sum end
    local f = function(u)
        if u <= 0 then return 0 elseif u >= 1 then return 1 end
        local x = u * n + 1
        local i = math.floor(x)
        return w[i] + (w[i + 1] - w[i]) * (x - i)
    end
    profiles[ramp] = f
    return f
end

-- Easing by name: "linear", "smooth" (smoothstep), "ramp:0.2"
function V.ease(name)
    name = name or "smooth"
    if name == "linear" then return function(u) return math.max(0, math.min(1, u)) end end
    local r = name:match("^ramp:([%d%.]+)$")
    if r then return V.rampProfile(tonumber(r)) end
    return V.smoothstep
end

-- Direction blend as heading/pitch angles: a 180 deg change turns around the vertical axis instead of
-- flipping. `memo` (a table) keeps the turning side from frame to frame.
function V.blendDir(a, b, w, memo)
    local function hp(d) return math.atan2(d.z, d.x), math.asin(math.max(-1, math.min(1, d.y))) end
    local ha, pa = hp(a)
    local hb, pb = hp(b)
    local dh = (hb - ha + math.pi) % (2 * math.pi) - math.pi
    if memo then
        if memo.dh then dh = dh + 2 * math.pi * math.floor((memo.dh - dh) / (2 * math.pi) + 0.5) end
        memo.dh = dh
    end
    local h, p = ha + dh * w, pa + (pb - pa) * w
    return { x = math.cos(h) * math.cos(p), y = math.sin(p), z = math.sin(h) * math.cos(p) }
end

return CamMath
