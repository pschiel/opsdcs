-- Strike test harness (SSE), reloadable without a mission restart.
-- Runs one configuration on N lanes in parallel (host + object inside + one attacker per lane)
-- and reports the average damage per round.
--   StrikeTest.lanes(10)                         -- lane spots along the Kobuleti runway, 200 m apart
--   StrikeTest.series(n, {runs = {{host = ..., clsid = ..., settings = ..., fuze_label = ...}, ...}})
--   StrikeTest.clear()                           -- removes hosts, inside objects, attackers, wrecks
--   StrikeTest.results                           -- one summary per round
StrikeTest = StrikeTest or {n = 0, objects = {}, results = {}, setups = 0}
local S = StrikeTest

-- Stock statics that coalition.addStaticObject only creates with shape_name and category
-- (without them it returns without error and no object exists).
S.STOCK = {
  [".Command Center"] = {shape = "ComCenter", category = "Fortifications"},
  [".Ammunition depot"] = {shape = "SkladC", category = "Warehouses"},
}

local function lifeOf(name)
  local o = StaticObject.getByName(name) or Unit.getByName(name)
  return o and o:isExist() and o:getLife() or 0
end

-- Lane spots on the runway centre line (airfield surface: objects inside the hosts stand on the floor).
-- Hosts face the side of the runway; attackers come in at right angles to it.
-- offset: metres across the runway (towards the hosts' open front), e.g. 100 for grass next to it.
function S.lanes(n, spacing, offset)
  n, spacing, offset = n or 10, spacing or 200, offset or 0
  S.laneOffset = offset
  local ab = Airbase.getByName("Kobuleti")
  local rw = ab:getRunways()[1]
  local c = rw.course -- runway direction (radians, negative = from north towards west)
  local dx, dz = math.cos(-c), math.sin(-c)
  local p = rw.position
  S.lane = {}
  for i = 1, n do
    local off = (i - (n + 1) / 2) * spacing
    local h = -c + math.pi / 2
    local x, z = p.x + dx * off + math.cos(h) * offset, p.z + dz * off + math.sin(h) * offset
    S.lane[i] = {x = x, z = z, heading = h, surface = land.getSurfaceType({x = x, y = z})}
  end
  return S.lane
end

-- local offsets inside a lane: fwd along the host's open front (+X model), side to the model's left
local function place(lane, fwd, side)
  local fx, fz = math.cos(lane.heading), math.sin(lane.heading)
  local lx, lz = fz, -fx
  return lane.x + fx * fwd + lx * side, lane.z + fz * fwd + lz * side
end

function S.clear()
  for _, name in ipairs(S.objects) do
    local o = StaticObject.getByName(name)
    if o then o:destroy() end
    local g = Group.getByName(name)
    if g then g:destroy() end
  end
  S.objects = {}
  for i = 1, S.n do -- attackers of earlier or aborted rounds
    local g = Group.getByName("StrikeTest-" .. i)
    if g then g:destroy() end
  end
  for _, lane in ipairs(S.lane or {}) do
    -- destroyed statics no longer resolve by name: remove wrecks and craters per lane
    world.removeJunk({id = world.VolumeType.SPHERE,
      params = {point = {x = lane.x, y = land.getHeight({x = lane.x, y = lane.z}), z = lane.z}, radius = 60}})
  end
  S.batch = nil
  return "cleared"
end

-- opts.host: static type; opts.inside: list of {type, fwd, side, heading, unit = true}
-- destroy() takes effect next frame, so the new objects spawn 1 s after clear().
function S.setup(opts)
  S.clear()
  timer.scheduleFunction(function()
    local ok, err = pcall(S.spawn, opts or {})
    if not ok then env.error("[StrikeTest] " .. tostring(err)) end
  end, nil, timer.getTime() + 1)
end

function S.spawn(opts)
  if not S.lane then S.lanes() end
  -- new names per setup: re-adding a static under an existing name keeps the old object
  S.setups = S.setups + 1
  local hostType = opts.host or "StaticsTest-Shelter"
  local inside = opts.inside or {{type = "M-1 Abrams", fwd = 0, side = 8, unit = true}}
  if opts.vehicles then inside = {} end
  S.hostType, S.insideType, S.vehicles = hostType, inside[1] and inside[1].type, opts.vehicles
  for li, lane in ipairs(S.lane) do
    lane.host = string.format("StrikeTest-Host-%d-%d", S.setups, li)
    lane.targets = {lane.host}
    if opts.vehicles then
      -- ground vehicles in a row across the attack direction, 10 m apart; the middle one is the aim point
      local n, units = opts.vehicles, {}
      local mid = math.floor(n / 2) + 1
      local gname = lane.host .. "-G"
      lane.targets = {}
      for i = 1, n do
        local x, z = place(lane, 0, (i - mid) * (opts.vehicleSpacing or 10))
        local name = i == mid and lane.host or string.format("%s-%d", lane.host, i)
        units[i] = {name = name, type = opts.vehicleTypes and opts.vehicleTypes[i] or hostType, x = x, y = z, heading = lane.heading}
        lane.targets[#lane.targets + 1] = name
      end
      local g = coalition.addGroup(country.id.USA, Group.Category.GROUND, {name = gname, task = "Ground Nothing", units = units})
      g:getController():setOnOff(false)
      S.objects[#S.objects + 1] = gname
    else
      local stock = S.STOCK[hostType] or {}
      coalition.addStaticObject(country.id.USA, {name = lane.host, type = hostType, shape_name = stock.shape,
        category = stock.category, x = lane.x, y = lane.z, heading = lane.heading})
      S.objects[#S.objects + 1] = lane.host
    end
    lane.inside = {}
    for i, o in ipairs(inside) do
      local name = string.format("StrikeTest-Inside-%d-%d-%d", S.setups, li, i)
      local x, z = place(lane, o.fwd or 0, o.side or 0)
      local hdg = lane.heading + (o.heading or 0)
      if o.unit then
        local g = coalition.addGroup(country.id.USA, Group.Category.GROUND, {name = name, task = "Ground Nothing",
          units = {{name = name, type = o.type, x = x, y = z, heading = hdg}}})
        g:getController():setOnOff(false) -- otherwise it disperses when attacked and drives out
      else
        coalition.addStaticObject(country.id.USA, {name = name, type = o.type, x = x, y = z, heading = hdg})
      end
      S.objects[#S.objects + 1] = name
      lane.inside[i] = name
    end
  end
end

local function short(t)
  t = tostring(t)
  return t:find("^StaticsTest%-") and t:sub(13) or t
end

-- Close a lane record; when every lane of the batch is closed, report and continue the series.
local function finish(r)
  if r.done then return end
  r.done = true
  -- aimed target (host) and side targets (other vehicles of the lane) separately
  r.host_dmg, r.kills, r.side_dmg, r.side_kills = 0, 0, 0, 0
  for name, before in pairs(r.before) do
    local life = lifeOf(name)
    if name == r.host then
      r.host_dmg, r.kills = before - life, life < 1 and 1 or 0
    else
      r.side_dmg = r.side_dmg + before - life
      if life < 1 then r.side_kills = r.side_kills + 1 end
    end
  end
  r.inside_dmg = r.inside and (r.inside_before - lifeOf(r.inside)) or 0
  local g = Group.getByName(r.group); if g then g:destroy() end
  -- the record's own batch: a bomb from an aborted round must not close the current one
  local b = r.batch
  if b ~= S.batch then return end
  b.open = b.open - 1
  if b.open > 0 then return end
  local n, hits, sh, si, mn, mx, kills, ss, sk = #b.records, 0, 0, 0, math.huge, 0, 0, 0, 0
  for _, x in ipairs(b.records) do
    if (x.hits or 0) > 0 then
      hits = hits + 1
      sh, si, kills = sh + x.host_dmg, si + x.inside_dmg, kills + x.kills
      ss, sk = ss + x.side_dmg, sk + x.side_kills
      mn, mx = math.min(mn, x.host_dmg), math.max(mx, x.host_dmg)
    end
  end
  local res = {host = S.hostType, inside = S.insideType, weapon = b.weapon_name or b.clsid, fuze = b.fuze,
    lanes = n, hits = hits, host_avg = hits > 0 and sh / hits or 0, host_min = hits > 0 and mn or 0,
    host_max = mx, inside_avg = hits > 0 and si / hits or 0, kills = kills, per_lane = b.perLane, life_each = b.lifeEach,
    side_n = n * (b.perLane - 1), side_avg = hits > 0 and b.perLane > 1 and ss / (hits * (b.perLane - 1)) or 0, side_kills = sk}
  S.results[#S.results + 1] = res
  S.lastRecords = b.records
  local msg = string.format("%s on %s (%s)\nHits %d/%d\nHit %s: %.1f avg (%.1f-%.1f) of %.1f",
    tostring(res.weapon), short(res.host), tostring(res.fuze), hits, n, short(res.host), res.host_avg,
    res.host_min, res.host_max, b.lifeEach or 0)
  if S.vehicles then msg = msg .. string.format("\nKilled %d/%d", kills, n) end
  if b.perLane > 1 then
    msg = msg .. string.format("\nSide targets: %.1f avg each, killed %d/%d", res.side_avg, sk, res.side_n)
  end
  if res.inside then msg = msg .. string.format("\nHit %s: %.1f avg", res.inside, res.inside_avg) end
  trigger.action.outText(msg .. "\n-------", 20)
  S.batch = nil
  if S.seriesLeft then timer.scheduleFunction(function() S.nextInSeries() end, nil, timer.getTime() + 0.5) end
end

-- replace the handler on every reload; an old registered handler keeps running its old code
if S.handler then world.removeEventHandler(S.handler) end
do
  S.handler = {}
  function S.handler:onEvent(e)
    local b = S.batch
    if not b then return end
    local ini = e.initiator
    if e.id == world.event.S_EVENT_SHOT and ini then
      local r = b.byUnit[ini:getName()]
      if not r or r.shot then return end
      r.shot = true
      r.shot_t = timer.getTime() - r.spawn_t
      local ip = ini:getPoint()
      r.release_dist = math.sqrt((ip.x - r.host_p.x)^2 + (ip.z - r.host_p.z)^2)
      local d = e.weapon and e.weapon:getDesc() or {}
      if not b.weapon_name then
        b.weapon_name = d.displayName or e.weapon:getTypeName()
        local expl = d.warhead and d.warhead.explosiveMass
        trigger.action.outText(string.format("%d x %s released %s (HE %s kg, fuze %s)", #b.records, ini:getTypeName(),
          b.weapon_name, expl and string.format("%.0f", expl) or "?", tostring(b.fuze)), 20)
      end
      local w = e.weapon
      timer.scheduleFunction(function(_, t)
        if w and w:isExist() then r.impact = w:getPoint(); return t + 0.05 end
        -- settle: cluster submunitions keep falling after the dispenser is gone
        timer.scheduleFunction(function() finish(r) end, nil, timer.getTime() + (b.settle or 1))
      end, nil, timer.getTime() + 0.05)
    elseif e.id == world.event.S_EVENT_HIT and e.target and e.target.getName then
      local r = b.byHost[e.target:getName()]
      if r then
        r.hits = (r.hits or 0) + 1
        local src = ini and ini.getName and ini:getName() or "?"
        r.hitBy = (r.hitBy and r.hitBy .. "," or "") .. (b.byUnit[src] and tostring(b.byUnit[src].lane) or src)
      end
    end
  end
  world.addEventHandler(S.handler)
end

-- One attacker per lane. opts: clsid, settings, fuze_label, dist, alt, speed, stations, weaponType, type
function S.run(opts)
  opts = opts or {}
  local dist, alt, speed = opts.dist or 2500, opts.alt or 800, opts.speed or 220
  local clsid = opts.clsid or "{GBU-31V3B}"
  local b = {records = {}, byUnit = {}, byHost = {}, open = 0, clsid = clsid, fuze = opts.fuze_label or "default", settle = opts.settle}
  S.batch = b
  for li, lane in ipairs(S.lane) do
    local host = StaticObject.getByName(lane.host) or Unit.getByName(lane.host)
    local tp = host:getPoint()
    local hdg = lane.heading -- from behind the host, towards its open front: the bomb lands on the roof
    local sx, sz = tp.x - math.cos(hdg) * dist, tp.z - math.sin(hdg) * dist
    S.n = S.n + 1
    local gname = "StrikeTest-" .. S.n
    local pylons = {}
    for _, st in ipairs(opts.stations or {3}) do pylons[st] = {CLSID = clsid, settings = opts.settings} end
    local r = {batch = b, lane = li, group = gname, unit = gname .. "-1", host = lane.host, host_p = tp, host_before = host:getLife(),
      inside = lane.inside[1], inside_before = lane.inside[1] and lifeOf(lane.inside[1]) or 0}
    b.records[li], b.byUnit[r.unit] = r, r
    r.before = {}
    for _, name in ipairs(lane.targets or {lane.host}) do r.before[name] = lifeOf(name); b.byHost[name] = r end
    b.perLane = #(lane.targets or {lane.host})
    b.lifeEach = b.lifeEach or r.before[lane.host] -- full health of one target (fresh spawn)
    b.open = b.open + 1
    r.spawn_t = timer.getTime()
    local galt = land.getHeight({x = tp.x, y = tp.z}) + alt
    local function wp(x, z) return {x = x, y = z, alt = galt, alt_type = "BARO", speed = speed, type = "Turning Point",
      action = "Turning Point", task = {id = "ComboTask", params = {tasks = {}}}} end
    coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
      name = gname, task = "Ground Attack",
      units = {{name = r.unit, type = opts.type or "F-16C_50", skill = "Excellent", x = sx, y = sz, alt = galt,
        alt_type = "BARO", speed = speed, heading = hdg,
        payload = {fuel = 2500, flare = 0, chaff = 0, gun = 0, pylons = pylons}}},
      route = {points = {wp(sx, sz), wp(tp.x, tp.z)}},
    })
    timer.scheduleFunction(function()
      local ok, err = pcall(function()
        local c = Group.getByName(gname):getController()
        c:setOption(AI.Option.Air.id.ROE, AI.Option.Air.val.ROE.OPEN_FIRE)
        c:setOption(AI.Option.Air.id.REACTION_ON_THREAT, AI.Option.Air.val.REACTION_ON_THREAT.NO_REACTION)
        -- opts.task: "Bombing" (default) or "AttackMapObject"; opts.attackType e.g. "Dive"
        c:setTask({id = opts.task or "Bombing", params = {
          x = tp.x, y = tp.z, weaponType = opts.weaponType or 14, attackType = opts.attackType,
          expend = AI.Task.WeaponExpend.ONE, attackQtyLimit = true, attackQty = 1, groupAttack = false,
          directionEnabled = true, direction = hdg + math.pi,
          altitudeEnabled = opts.attackType == nil, altitude = alt,
        }})
      end)
      if not ok then env.error("[StrikeTest] " .. tostring(err)) end
    end, nil, timer.getTime() + 1)
    -- largest heading deviation before release: a turn means the start was too close
    r.max_turn = 0
    timer.scheduleFunction(function(_, t)
      if r.shot or r.done then return end
      local u = Unit.getByName(r.unit)
      if u then
        local p = u:getPosition()
        local dh = math.abs((math.atan2(p.x.z, p.x.x) - hdg + math.pi) % (2 * math.pi) - math.pi)
        r.max_turn = math.max(r.max_turn, math.deg(dh))
      end
      return t + 0.5
    end, nil, timer.getTime() + 2)
    -- an attacker that never releases closes its lane after 90 s
    timer.scheduleFunction(function() if S.batch == b and not r.shot then finish(r) end end, nil, timer.getTime() + 90)
  end
end

-- n rounds of setup -> attack -> result -> next. opts.runs: one run table per round (cycled),
-- each may carry `host` (static type); opts.run: the same for every round.
function S.series(n, opts)
  S.seriesLeft, S.seriesOpts, S.seriesStart = n, opts or {}, timer.getTime()
  S.seriesRound = 0
  S.nextInSeries()
  return "series of " .. n
end

function S.nextInSeries()
  if not S.seriesLeft or S.seriesLeft <= 0 then
    if S.seriesRound and S.seriesRound > 1 then
      trigger.action.outText(string.format("Series done: %d rounds in %.0f s", S.seriesRound, timer.getTime() - S.seriesStart), 20)
    end
    S.seriesLeft = nil
    return
  end
  S.seriesLeft = S.seriesLeft - 1
  S.seriesRound = S.seriesRound + 1
  local runs = S.seriesOpts.runs
  local ro = runs and runs[(S.seriesRound - 1) % #runs + 1] or S.seriesOpts.run or {}
  -- a run table may carry offset (lanes across the runway); switching clears the old lanes first
  if (ro.offset or 0) ~= (S.laneOffset or 0) then S.clear(); S.lanes(#S.lane, 200, ro.offset or 0) end
  local setup = {}
  for k, v in pairs(S.seriesOpts.setup or {}) do setup[k] = v end
  if ro.host then setup.host = ro.host end
  setup.vehicles, setup.vehicleTypes, setup.vehicleSpacing = ro.vehicles, ro.vehicleTypes, ro.vehicleSpacing
  if ro.inside then setup.inside = ro.inside end -- {} = nothing inside
  S.setup(setup)
  timer.scheduleFunction(function()
    local ok, err = pcall(S.run, ro)
    if not ok then env.error("[StrikeTest] " .. tostring(err)) end
  end, nil, timer.getTime() + 1.5)
end

-- Pylon settings for a tail fuze with the given function delay (s); presets from the GBU-31 loadout data.
local PRESETS = {["{GBU-31}"] = "MDRN_B_A_PGM_TWINWELL", ["{GBU-38}"] = "MDRN_B_A_PGM_TWINWELL", ["{GBU-31V3B}"] = "MDRN_B_A_PGM_HTP"}
function S.fuze(clsid, delay, fuze)
  fuze = fuze or "FMU152AB_LD"
  return {
    NFP_PRESID = PRESETS[clsid], NFP_PRESVER = 2,
    NFP_fuze_type_nose = PRESETS[clsid] == "MDRN_B_A_PGM_TWINWELL" and "EMPTY_NOSE" or nil,
    NFP_fuze_type_tail = fuze,
    ["01_prfx_arm_delay_ctrl_" .. fuze] = 4,
    ["01_prfx_function_delay_ctrl_" .. fuze] = delay,
  }
end

-- per-lane details of the last round
function S.laneReport()
  local out = {}
  for _, r in ipairs(S.lastRecords or {}) do
    local miss = r.impact and math.sqrt((r.impact.x - r.host_p.x)^2 + (r.impact.z - r.host_p.z)^2)
    out[#out + 1] = string.format("lane %d shot=%s at %s s, %s m out, turn %.0f deg | impact=%s m hits=%s by=%s host -%.1f inside -%.1f", r.lane, tostring(r.shot),
      r.shot_t and string.format("%.1f", r.shot_t) or "-", r.release_dist and string.format("%.0f", r.release_dist) or "-", r.max_turn or 0,
      miss and string.format("%.1f", miss) or "-", tostring(r.hits or 0), tostring(r.hitBy), r.host_dmg or -1, r.inside_dmg or -1)
  end
  return out
end

function S.report()
  local out = {}
  for _, x in ipairs(S.results) do
    out[#out + 1] = string.format("%s | %s | %s | hits %d/%d | aimed %.1f (%.1f-%.1f) of %.1f, killed %d/%d%s | %s %.1f",
      short(x.host), tostring(x.weapon), tostring(x.fuze), x.hits, x.lanes, x.host_avg, x.host_min, x.host_max,
      x.life_each or 0, x.kills or 0, x.lanes,
      (x.side_n or 0) > 0 and string.format(" | side %.1f avg each, killed %d/%d", x.side_avg, x.side_kills, x.side_n) or "",
      tostring(x.inside), x.inside_avg)
  end
  return out
end
return "StrikeTest loaded"
