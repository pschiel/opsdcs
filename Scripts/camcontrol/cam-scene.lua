-- Scene runner for camcontrol (GUI hook state, needs cam-math.lua).
-- A scene is a text file: object definitions, then timed steps. Format: Scripts/camcontrol/README.md.
-- Every camera step is a live function of time (pose relative to moving objects). A step blends in from the
-- previous step over in= seconds while both keep running (in=0: hard cut). Actions (sse) run once.
local V = CamMath
CamScene = CamScene or {}
local S = CamScene

S.dir = S.dir or ""          -- repository folder (with trailing slash), set by camcontrol.lua
S.data = S.data or ""        -- user data folder in Saved Games (scenes, keys, recordings), set by camcontrol.lua
S.steps = S.steps or {}      -- step types by name
S.defaults = { fovTime = 0.8, weaponSize = 3.7, unitSize = 15 }

local function log(msg) _G.log.write("camcontrol", _G.log.INFO, msg) end
local function warn(msg) _G.log.write("camcontrol", _G.log.WARNING, msg) end

---------------------------------------------------------------------------------------------------
-- Parsing
---------------------------------------------------------------------------------------------------

local function vec3(s)
    local x, y, z = s:match("^([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)$")
    if not x then error("expected x,y,z: " .. tostring(s)) end
    return { tonumber(x), tonumber(y), tonumber(z) }
end
S.vec3 = vec3

-- "words key=value ..." -> positional list, named table
local function splitArgs(rest)
    local pos, named = {}, {}
    for tok in rest:gmatch("%S+") do
        local k, v = tok:match("^([%w%-_]+)=(.*)$")
        if k then named[k] = v else pos[#pos + 1] = tok end
    end
    return pos, named
end

-- time: "01:23.5", "23.5", "then", "then+1", "+2", "M.launch+1", "M.impact-3"
local function parseTime(s)
    local m, sec = s:match("^(%d+):([%d%.]+)$")
    if m then return { abs = tonumber(m) * 60 + tonumber(sec) } end
    if s:match("^[%d%.]+$") then return { abs = tonumber(s) } end
    local th, off = s:match("^then([%+%-]?[%d%.]*)$")
    if th then return { after = true, off = tonumber(off) or 0 } end
    if s:match("^%+[%d%.]+$") then return { rel = tonumber(s:sub(2)) } end
    local ev, off2 = s:match("^([%w_]+%.[%w_]+)([%+%-]?[%d%.]*)$")
    if ev then return { event = ev, off = tonumber(off2) or 0 } end
    error("bad time: " .. s)
end

function S.parse(text)
    local sc = { objects = {}, points = {}, keys = {}, lines = {}, header = {} }
    local n = 0
    for raw in (text .. "\n"):gmatch("([^\n]*)\n") do
        n = n + 1
        local line = raw:gsub("#.*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if line ~= "" then
            local ok, err = pcall(function()
                local word, rest = line:match("^(%S+)%s*(.*)$")
                if word == "unit" then
                    local name, unit = rest:match("^(%S+)%s+(.+)$")
                    sc.objects[name] = { kind = "unit", name = name, unit = unit }
                elseif word == "weapon" then
                    local pos, named = splitArgs(rest)
                    -- weapon M from A [nth=1]
                    sc.objects[pos[1]] = { kind = "weapon", name = pos[1], from = pos[3], nth = tonumber(named.nth) or 1,
                        size = tonumber(named.size) }
                elseif word == "point" or word == "key" then
                    -- point A.pylon = A body x,y,z   |   key front = A body x,y,z [dir=..] [fov=..]
                    local name, obj, frame, rest2 = rest:match("^(%S+)%s*=%s*(%S+)%s+(%S+)%s*(.*)$")
                    local pos, named = splitArgs(rest2)
                    local def = { name = name, obj = obj, frame = frame, off = vec3(pos[1]),
                        dir = named.dir and vec3(named.dir), fov = tonumber(named.fov) }
                    if word == "point" then sc.points[name] = def else sc.keys[name] = def end
                elseif word == "mission" or word == "track" or word == "timebase" or word == "fov-time" or word == "keys" then
                    sc.header[word] = rest
                else
                    -- timed line: TIME STEP args
                    local tstr, kind, rest2 = line:match("^(%S+)%s+(%S+)%s*(.*)$")
                    if not tstr then error("expected: TIME STEP ...") end
                    local pos, named = splitArgs(rest2)
                    local def = S.steps[kind]
                    if not def then error("unknown step: " .. kind) end
                    sc.lines[#sc.lines + 1] = { n = n, text = line, time = parseTime(tstr), kind = kind,
                        pos = pos, args = named, rest = rest2, action = def.action }
                end
            end)
            if not ok then error(string.format("line %d: %s (%s)", n, tostring(err):gsub("^.-:%d+: ", ""), line), 0) end
        end
    end
    return sc
end

-- extra keys file (captured key frames): same "key" lines
local function loadKeys(sc, name)
    local f = io.open(S.data .. "keys/" .. name .. ".keys", "r")
    if not f then return end
    local extra = S.parse(f:read("*a"))
    f:close()
    for k, v in pairs(extra.keys) do if not sc.keys[k] then sc.keys[k] = v end end
    for k, v in pairs(extra.points) do if not sc.points[k] then sc.points[k] = v end end
end

---------------------------------------------------------------------------------------------------
-- Objects, references, events
---------------------------------------------------------------------------------------------------

local function findUnit(name)
    for id, o in pairs(Export.LoGetWorldObjects() or {}) do
        if o.UnitName == name or o.Name == name then return id end
    end
end

function S.updateObjects(sc, t)
    local world
    for _, ob in pairs(sc.objects) do
        if ob.kind == "unit" then
            if ob.unit == "self" then
                ob.o = Export.LoGetSelfData()
                ob.id = ob.id or (ob.o and 0)
            else
                if not ob.id then ob.id = findUnit(ob.unit) end
                if ob.id then ob.o = Export.LoGetObjectById(ob.id) end
            end
            if ob.id and not ob.o and not sc.events[ob.name .. ".gone"] then sc.events[ob.name .. ".gone"] = t end
        elseif ob.kind == "weapon" then
            if not ob.id then
                local shooter = sc.objects[ob.from]
                if shooter and shooter.o then
                    world = world or Export.LoGetWorldObjects() or {}
                    for id, o in pairs(world) do
                        if not sc.seen[id] then
                            sc.seen[id] = true
                            if o.Type and o.Type.level1 == 4 and V.len(V.sub(o.Position, shooter.o.Position)) < 60 then
                                ob.count = (ob.count or 0) + 1
                                if ob.count == ob.nth then
                                    ob.id = id
                                    sc.events[ob.name .. ".launch"] = t
                                    log("event " .. ob.name .. ".launch at " .. string.format("%.2f", t - sc.t0))
                                end
                            end
                        end
                    end
                end
            end
            if ob.id then
                ob.o = Export.LoGetObjectById(ob.id)
                if not ob.o and not sc.events[ob.name .. ".impact"] then
                    sc.events[ob.name .. ".impact"] = t
                    log("event " .. ob.name .. ".impact at " .. string.format("%.2f", t - sc.t0))
                end
            end
        end
    end
end

-- Export object table of an object name (nil while unknown or gone)
function S.obj(sc, name)
    local ob = sc.objects[name]
    return ob and ob.o
end

-- world position of a reference: object, point or key; "A|B" = first available
function S.refPos(sc, ref)
    for name in tostring(ref):gmatch("[^|]+") do
        local ob = sc.objects[name]
        if ob and ob.o then return ob.o.Position, name end
        local p = sc.points[name] or sc.keys[name]
        if p then
            local o = S.obj(sc, p.obj)
            if o then return V.toWorld(o, p.off, p.frame), name end
        end
    end
end

-- time to impact of weapon `w` on object `target` from the smoothed closing speed
function S.timeToImpact(sc, w, target, t)
    local wo, to = S.obj(sc, w), S.obj(sc, target)
    if not wo or not to then return nil end
    local key = w .. ">" .. target
    local m = sc.closing[key] or {}
    sc.closing[key] = m
    local d = V.len(V.sub(wo.Position, to.Position))
    if m.d and t > m.t then
        local c = (m.d - d) / (t - m.t)
        m.c = m.c and m.c + (c - m.c) * 0.05 or c
    end
    m.d, m.t = d, t
    if m.c and m.c > 1 then return d / m.c end
end

---------------------------------------------------------------------------------------------------
-- Step types: begin(st, sc, t), pose(st, sc, t, tau) -> pos, dir, fov | nil, duration(st, sc) -> s | nil
---------------------------------------------------------------------------------------------------

local function frameOf(args, default) return args.frame or default end

-- look from a "look=" spec (first available reference): direction, world point, reference name; else nil
local function lookAt(sc, spec, pos)
    if not spec then return nil end
    local p, name = S.refPos(sc, spec)
    if p then return V.norm(V.sub(p, pos)), p, name end
end

-- FOV framing an object: zoom=OBJ:fraction (object size spans that fraction of the view)
local function zoomFov(sc, st, pos)
    local z = st.args.zoom
    if not z then return nil end
    local name, frac = z:match("^([^:]+):([%d%.]+)$")
    local o = S.obj(sc, name)
    if not o then return nil end
    local ob = sc.objects[name]
    local size = tonumber(st.args.size) or ob.size or (ob.kind == "weapon" and S.defaults.weaponSize or S.defaults.unitSize)
    local d = V.len(V.sub(o.Position, pos))
    local fov = math.deg(2 * math.atan(size / (2 * d))) / tonumber(frac)
    return math.max(tonumber(st.args["fov-min"]) or 3, math.min(sc.fov0, fov)), name
end

-- path FILE on OBJ: recorded and smoothed camera flight (tools/smooth_path.py output) in OBJ's body frame
S.steps.path = {
    begin = function(st, sc)
        st.keys = dofile(S.data .. "recordings/" .. st.pos[1] .. ".lua")
        st.on = st.args.on or st.pos[3]
    end,
    duration = function(st) return st.keys and st.keys[#st.keys][1] end,
    pose = function(st, sc, t, tau)
        local o = S.obj(sc, st.on)
        if not o then return nil end
        local k = st.keys
        local f = math.max(1, math.min(#k - 1, tau * 60 + 1))
        local i = math.floor(f)
        local a, b, w = k[i], k[i + 1], f - i
        local function l(j) return a[j] + (b[j] - a[j]) * w end
        return V.toWorld(o, { l(2), l(3), l(4) }), V.norm(V.dirToWorld(o, { l(5), l(6), l(7) }))
    end,
}

-- pose KEY [look=REF|REF] [drift=TAU,MIN toward=REF] [zoom=OBJ:FRAC open-up=S]: camera at a key frame
S.steps.pose = {
    begin = function(st, sc)
        st.key = sc.keys[st.pos[1]] or error("unknown key " .. tostring(st.pos[1]))
        if st.args.drift then
            local tau, min = st.args.drift:match("^([%d%.]+),([%d%.]+)$")
            st.drift = { tau = tonumber(tau), min = tonumber(min) }
        end
    end,
    pose = function(st, sc, t, tau)
        local k = st.key
        local o = S.obj(sc, k.obj)
        if not o then return nil end
        local off = k.off
        if st.drift and st.args.toward then
            -- slide toward a reference point, slowing exponentially, stop at drift MIN m from it
            local tp = S.refPos(sc, st.args.toward)
            if tp then
                local tl = V.toLocal(o, tp, k.frame)
                local d = { off[1] - tl[1], off[2] - tl[2], off[3] - tl[3] }
                local d0 = math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
                local keep = math.min(1, st.drift.min / d0)
                local s = keep + (1 - keep) * math.exp(-tau / st.drift.tau)
                off = { tl[1] + d[1] * s, tl[2] + d[2] * s, tl[3] + d[3] * s }
            end
        end
        local pos = V.toWorld(o, off, k.frame)
        local dir, lp, ln = lookAt(sc, st.args.look, pos)
        if not dir and k.dir then dir = V.norm(V.dirToWorld(o, k.dir, k.frame))
        elseif not dir then dir, lp, ln = V.norm(V.sub(o.Position, pos)), o.Position, k.obj end
        local fov, zname = zoomFov(sc, st, pos)
        if fov and st.args["open-up"] then
            -- last open-up seconds before impact: back to the normal FOV
            local tti = S.timeToImpact(sc, zname, k.obj, t)
            if tti then
                local v = V.smoothstep(1 - tti / tonumber(st.args["open-up"]))
                fov = fov + (sc.fov0 - fov) * v
            end
        end
        return pos, dir, fov or k.fov, lp, ln
    end,
}

-- orbit OBJ from=X,Y,Z rate=DEG/S [laps=N] [delay=S] [spinup=S] [frame=flight] [look=REF]
-- circles OBJ starting at the from= offset; the angle starts after delay= and eases in over spinup=
S.steps.orbit = {
    begin = function(st)
        st.on = st.pos[1]
        st.from = vec3(st.args.from or "-10,1.5,0")
        st.rate = tonumber(st.args.rate or "40")
        st.delay = tonumber(st.args.delay or "0")
        st.spin = tonumber(st.args.spinup or "0")
    end,
    duration = function(st)
        local laps = tonumber(st.args.laps)
        if laps then return st.delay + st.spin / 2 + laps * 360 / math.abs(st.rate) end
    end,
    pose = function(st, sc, t, tau)
        local o = S.obj(sc, st.on)
        if not o then return nil end
        local x = math.max(0, tau - st.delay)
        local deg
        if st.spin <= 0 then deg = st.rate * x
        elseif x < st.spin then deg = st.rate * (x / 2 - st.spin / (2 * math.pi) * math.sin(math.pi * x / st.spin))
        else deg = st.rate * (x - st.spin / 2) end
        local c = st.from
        local r = math.sqrt(c[1] ^ 2 + c[3] ^ 2)
        local az = math.atan2(c[3], c[1]) + math.rad(deg)
        local pos = V.toWorld(o, { r * math.cos(az), c[2], r * math.sin(az) }, frameOf(st.args, "flight"))
        local dir, lp, ln = lookAt(sc, st.args.look or st.on, pos)
        return pos, dir, nil, lp, ln
    end,
}

-- arc OBJ from=KEY to=KEY time=S [delay=S] [look=REF] [turn=REF@FRACTION]
-- eased arc around OBJ (cylindrical, in the keys' frame) from one key to the other; the view stays on look=
-- (default OBJ) and turns to the turn= reference from that fraction of the arc on (fixed turning side)
S.steps.arc = {
    begin = function(st, sc)
        st.on = st.pos[1]
        st.a = sc.keys[st.args.from] or error("unknown key " .. tostring(st.args.from))
        st.b = sc.keys[st.args.to] or error("unknown key " .. tostring(st.args.to))
        st.time = tonumber(st.args.time or "5")
        st.delay = tonumber(st.args.delay or "0")
        st.memo = {}
        if st.args.turn then
            local ref, at = st.args.turn:match("^([^@]+)@([%d%.]+)$")
            st.turnRef, st.turnAt = ref or st.args.turn, tonumber(at) or 0.5
        end
    end,
    duration = function(st) return st.delay + st.time end,
    pose = function(st, sc, t, tau)
        local o = S.obj(sc, st.on)
        if not o then return nil end
        local u = math.max(0, math.min(1, (tau - st.delay) / st.time))
        local w = V.smoothstep(u)
        local a, b = st.a.off, st.b.off
        local ra, rb = math.sqrt(a[1] ^ 2 + a[3] ^ 2), math.sqrt(b[1] ^ 2 + b[3] ^ 2)
        local aa, ab = math.atan2(a[3], a[1]), math.atan2(b[3], b[1])
        local d = (ab - aa + math.pi) % (2 * math.pi) - math.pi
        local r, az = ra + (rb - ra) * w, aa + d * w
        local pos = V.toWorld(o, { r * math.cos(az), a[2] + (b[2] - a[2]) * w, r * math.sin(az) }, st.a.frame)
        local dir, lp, ln = lookAt(sc, st.args.look or st.on, pos)
        if st.turnRef then
            local tw = V.smoothstep((u - st.turnAt) / (1 - st.turnAt))
            local d2 = lookAt(sc, st.turnRef, pos)
            if d2 and tw > 0 then dir, lp, ln = V.blendDir(dir, d2, tw, st.memo), nil, nil end
        end
        return pos, dir, nil, lp, ln
    end,
}

-- end: stop the scene (the camera stays where it is)
S.steps["end"] = { pose = function() return nil end, isEnd = true }

-- sse CODE: run mission-script Lua once (e.g. a fixture's CamFire())
S.steps.sse = {
    action = function(st)
        net.dostring_in("mission", "a_do_script(" .. string.format("%q", st.rest) .. ")")
    end,
}

-- say TEXT: on-screen text (debugging a scene)
S.steps.say = {
    action = function(st)
        net.dostring_in("mission", "a_do_script(" .. string.format("%q", "trigger.action.outText(" ..
            string.format("%q", st.rest) .. ", 5)") .. ")")
    end,
}

---------------------------------------------------------------------------------------------------
-- Runner
---------------------------------------------------------------------------------------------------

-- start time of line i (nil while it depends on something not known yet)
local function startOf(sc, i)
    local ln = sc.lines[i]
    if ln.start then return ln.start end
    local tm = ln.time
    local s
    if tm.abs then
        s = sc.t0 + tm.abs
    elseif tm.event then
        local e = sc.events[tm.event]
        if e then s = e + tm.off end
    elseif tm.rel or tm.after then
        local prev = sc.lines[i - 1]
        local ps = prev and startOf(sc, i - 1)
        if ps and tm.rel then s = ps + tm.rel end
        if ps and tm.after and prev.started then
            local d = S.steps[prev.kind].duration
            local dur = d and d(prev, sc)
            if dur then s = ps + dur + tm.off end
        end
    end
    ln.start = s
    return s
end

function S.start(text, opts)
    opts = opts or {}
    local sc = S.parse(text)
    if sc.header.keys then loadKeys(sc, sc.header.keys) end
    sc.name = opts.name
    sc.timebase = sc.header.timebase or "scene"
    sc.t0 = sc.timebase == "model" and 0 or DCS.getModelTime()
    sc.events, sc.closing, sc.seen = {}, {}, {}
    for id in pairs(Export.LoGetWorldObjects() or {}) do sc.seen[id] = true end
    sc.fov0 = opts.fov or S.fov0 or DCS.getCurrentFOV()
    S.fov0 = sc.fov0
    sc.fovTime = tonumber(sc.header["fov-time"]) or S.defaults.fovTime
    sc.current = nil
    S.scene = sc
    DCS.setCurrentFOV(sc.fov0)
    log(string.format("scene %s started: %d lines", tostring(sc.name), #sc.lines))
    return { lines = #sc.lines, objects = (function() local n = 0 for _ in pairs(sc.objects) do n = n + 1 end return n end)() }
end

function S.stop(reason)
    if S.scene then log("scene stopped: " .. tostring(reason)) end
    S.scene = nil
    return "stopped"
end

-- pos, dir, fov, look point (world, when the step aims at a point), look reference name
local function evalStep(sc, ln, t)
    return S.steps[ln.kind].pose(ln, sc, t, t - ln.start)
end

function S.frame()
    local sc = S.scene
    if not sc then return end
    local t = DCS.getModelTime()
    S.updateObjects(sc, t)

    -- start every line whose time has come, in order
    for i, ln in ipairs(sc.lines) do
        if not ln.started then
            local s = startOf(sc, i)
            if not s or s > t then break end
            ln.started = true
            if ln.action then
                ln.action(ln, sc)
            else
                local def = S.steps[ln.kind]
                if def.begin then def.begin(ln, sc, t) end
                ln.prev = sc.current
                -- a hard cut (in=0 and the position jumps) also cuts the FOV; otherwise the FOV glides
                ln.cut = false
                ln.in_ = tonumber(ln.args["in"] or "0")
                ln.turnIn = tonumber(ln.args["turn-in"] or ln.args["in"] or "0")
                ln.ease = V.ease(ln.args.ease)
                ln.memo = {}
                if not sc.freeCam then
                    Export.LoSetCommand(require("Input").getEnvTable().Actions.iCommandViewFreeJump)
                    sc.freeCam = true
                end
                if ln.in_ == 0 and ln.prev then
                    local a = evalStep(sc, ln.prev, t)
                    local b = evalStep(sc, ln, t)
                    ln.cut = not a or not b or V.len(V.sub(a, b)) > 1
                elseif not ln.prev then
                    ln.cut = true
                end
                -- the view blends from the camera direction at this moment (frozen), unless both steps aim at
                -- the same object: then the view simply keeps aiming at it
                ln.startDir = sc.last and sc.last.dir
                ln.prevLookName = sc.last and sc.last.lookName
                sc.current = ln
                if ln.cut then sc.viewDir = nil end
                if def.isEnd then return S.stop("end at line " .. ln.n) end
                log(string.format("line %d at %.2f: %s", ln.n, t - sc.t0, ln.text))
            end
        end
    end

    local cur = sc.current
    if not cur then return end
    local pos, dir, fov, lookP, lookName = evalStep(sc, cur, t)
    if not pos then return end
    local tau = t - cur.start

    -- blend in from the previous step (still running) over in= seconds
    local prevLook
    if cur.prev and tau < cur.in_ then
        local ppos, _, _, _, pname = evalStep(sc, cur.prev, t)
        if ppos then pos = V.lerp(ppos, pos, cur.ease(tau / cur.in_)) end
        prevLook = pname
    end
    -- aim from the final camera position
    if lookP then dir = V.norm(V.sub(lookP, pos)) end
    if cur.prev and tau < cur.turnIn and cur.startDir then
        if not (lookName and lookName == (prevLook or cur.prevLookName)) then
            dir = V.blendDir(cur.startDir, dir, V.smoothstep(tau / cur.turnIn), cur.memo)
        end
    end

    -- optional view smoothing (smooth=SECONDS) while this step runs
    local sm = tonumber(cur.args.smooth)
    if sm and sm > 0 then
        local dt = t - (sc.viewT or t)
        sc.viewDir = sc.viewDir and V.norm(V.add(sc.viewDir, V.sub(dir, sc.viewDir), 1 - math.exp(-dt / sm))) or dir
        dir = sc.viewDir
    end
    sc.viewT = t

    -- FOV: toward the step's FOV (or the normal one), smoothed; a hard cut also cuts the FOV
    local want = fov or sc.fov0
    local dt = t - (sc.fovT or t)
    if not sc.fov or (cur.cut and not cur.fovCut) then sc.fov, cur.fovCut = want, true
    else sc.fov = sc.fov + (want - sc.fov) * (1 - math.exp(-dt / sc.fovTime)) end
    sc.fovT = t
    if math.abs(sc.fov - DCS.getCurrentFOV()) > 0.01 then DCS.setCurrentFOV(sc.fov) end

    sc.last = { t = t, pos = pos, dir = dir, line = cur.n, lookName = lookName }
    Export.LoSetCameraPosition(V.look(pos, dir))
end

function S.status()
    local sc = S.scene
    if not sc then return { running = false } end
    local ev = {}
    for k, v in pairs(sc.events) do ev[k] = v - sc.t0 end
    return { running = true, t = DCS.getModelTime() - sc.t0, line = sc.current and sc.current.n,
        step = sc.current and sc.current.text, events = ev }
end

return CamScene
