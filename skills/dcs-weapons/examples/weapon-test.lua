-- Weapon test (SSE): spawns shooter and target in a set geometry, tracks every weapon fired, repeats, reports.
-- Run in "Missions/Empty/Caucasus - Empty.miz", single player. Reloadable: injecting it again stops the running test and keeps the results.
--   python skills/dcs/scripts/dcs_control.py mission start "Missions/Empty/Caucasus - Empty.miz" --lua skills/dcs-weapons/examples/weapon-test.lua --unpause
--   python skills/dcs/scripts/dcs_control.py lua --code "return WeaponTest.start('rocket')"
--   python skills/dcs/scripts/dcs_control.py lua --code "return WeaponTest.report()"
--
-- AI tests:  WeaponTest.start(preset, overrides): presets rocket, sam, aam, bomb, torpedo. Overrides are merged into
--            the preset, nested tables too:
--              WeaponTest.start("aam", {label = "AIM-120B", repeats = 20, dist = 20000, aspect = 180,
--                shooter = {pylons = {[1] = {CLSID = "{C8E06185-7CD6-4C90-959F-044679E90751}"}}},
--                target = {chaff = 60, flare = 60, countermeasures = true}})
--            A merge cannot remove a key: pylons = {[1] = false} empties a preset pylon.
-- Seat:      WeaponTest.seat("aim7") spawns an airborne DebugMod with that store and seats the player (stores:
--            WeaponTest.stores). Options: {alt, speed, type, pylons}. stop() and clear() keep this aircraft.
-- Player:    WeaponTest.player({dist = 15000, aspect = 180, up = 0}) spawns an air target ahead of the player and records
--            the player's shots until WeaponTest.stop(). Ground target: {ground = true, dist = 8000}.
--            Every new call replaces the target. {own = true} only records shots and spawns nothing.
-- Laser:     WeaponTest.laser(1688) keeps a laser spot on the current target (source: the player, else the shooter);
--            WeaponTest.laser(false) removes it.
-- Results:   WeaponTest.report() one line per shot; WeaponTest.summary() per label; WeaponTest.results full records;
--            WeaponTest.state(); WeaponTest.stop(); WeaponTest.clear() also deletes the results.
--
-- Recorded per shot: launch distance, altitude and speed, the weapon's own target at launch and at the last sample
-- (Weapon.getTarget; nil does not prove that the weapon has no target), top speed, flight time, flown distance, closest
-- distance to the target centre, hits, life lost by the target. With trackStep (s) also the flight path in record.track.
-- The closest distance uses the relative motion between samples (one per frame, at most every 0.02 s) and a last sample
-- at the hit event. A weapon that explodes after its last sample was closer than reported, by at most about "step":
-- the relative movement between its last two samples (15-30 m for a fast missile). Compare fuze distances only with that.
-- Guns do not create S_EVENT_SHOT weapons per round: use Mods/tech/gunnery-stand for shells.

WeaponTest = WeaponTest or { results = {}, serial = 0 }
local T = WeaponTest
if T.stop then T.stop() end

local SAMPLE = 0.02   -- s between weapon samples
local PREFIX = "WeaponTest-"
local LAND = { x = -323000, z = 635600 } -- flat land near Kobuleti
local SEA = { x = -339100, z = 580950 }  -- Black Sea, deep enough for ships

-- dist: m, shooter to target. heading: deg, direction from shooter to target. aspect: deg, target heading relative to
-- it (0 = flies away, 180 = head-on, 90 = crossing to the right). alt: m above sea level. shots: weapons per round.
-- settle: s to wait after the last weapon. timeout: s per round. weaponType: task mask (Weapon.flag values).
T.presets = {
  rocket = {
    label = "BM-13 M-13", place = LAND, dist = 7000, heading = 35, shots = 16, timeout = 180, task = "FireAtPoint",
    weaponType = 52613349374, -- as in Mods/tech/bm-13/Missions/QuickStart/BM-13 - Caucasus - M-13 Attack Demo.miz
    shooter = { kind = "ground", type = "BM-13", country = "RUSSIA" },
    target = { kind = "ground", type = "Ural-375", country = "USA" },
  },
  sam = {
    label = "Missile Stand SAM", place = LAND, dist = 14000, heading = 0, aspect = 180, shots = 1, timeout = 150,
    shooter = { kind = "ground", type = "MissileStand-SAM", country = "USA" },
    target = { kind = "air", type = "MiG-29A", country = "RUSSIA", alt = 2000, speed = 200 },
  },
  aam = {
    label = "Debug Mod AAM", place = LAND, dist = 6000, heading = 0, aspect = 0, shots = 1, timeout = 120,
    task = "AttackGroup",
    shooter = { kind = "air", type = "DebugMod-Weapons", country = "USA", alt = 5000, speed = 250, mission = "CAP",
      pylons = { [1] = { CLSID = "{DEBUGMOD_AAM}" } } },
    target = { kind = "air", type = "MiG-29A", country = "RUSSIA", alt = 5000, speed = 220 },
  },
  bomb = {
    label = "Mk-82", place = LAND, dist = 8000, heading = 35, shots = 1, timeout = 180, task = "Bombing",
    weaponType = 2032, -- unguided bombs
    shooter = { kind = "air", type = "DebugMod-Weapons", country = "USA", alt = 1500, speed = 220,
      mission = "Ground Attack", pylons = { [2] = { CLSID = "{BCE4E030-38E9-423E-98ED-24BE3DA87C32}" } } },
    target = { kind = "ground", type = "Ural-375", country = "RUSSIA" },
  },
  torpedo = { -- needs [VWV] P4 Torpedo Boat; fires at 4000 m, not at 1500 m. Torpedoes run on for a long time: end with stop()
    label = "P4 torpedo", place = SEA, dist = 4000, heading = 0, aspect = 90, shots = 1, timeout = 300,
    task = "AttackGroup", weaponType = 4294967296, -- torpedoes
    shooter = { kind = "ship", type = "P4", country = "RUSSIA", speed = 5 },
    target = { kind = "ship", type = "ELNYA", country = "USA", speed = 0 },
  },
}

-- Debug Mod stores for WeaponTest.seat: CLSID and stations (1, 4 = rails, 2, 3 = ejectors).
local OUTER, INNER = { 1, 4 }, { 2, 3 }
T.stores = {
  aim9 = { "{6CEB49FC-DED8-4DED-B053-E1F033FF72D3}", OUTER },
  aim7 = { "{8D399DDA-FF81-4F14-904D-099B34FE7918}", OUTER },
  aim120 = { "{C8E06185-7CD6-4C90-959F-044679E90751}", OUTER },
  r27r = { "{9B25D316-0434-4954-868F-D51DB1A38DF0}", OUTER },
  r27t = { "{88DAC840-9F75-4531-8689-B46E64E42E53}", OUTER },
  apkws = { "{LAU-131 - 7 AGR-20A}", OUTER },
  agm65d = { "{444BA8AE-82A7-4345-842E-76154EFCCA46}", OUTER },
  agm65e = { "{F16A4DE0-116C-4A71-97F0-2CF85B0313EF}", OUTER },
  agm45 = { "{AGM_45A}", OUTER },
  agm88 = { "{B06DD79A-F21E-4EB9-BD9D-AB3844618C9C}", OUTER },
  mk82 = { "{BCE4E030-38E9-423E-98ED-24BE3DA87C32}", INNER },
  ter = { "{TER_9A_3*MK-82}", INNER },
  gbu12 = { "{DB769D48-67D7-42ED-A2BE-108D566C8B1E}", INNER },
  gbu38 = { "{GBU-38}", INNER },
  agm84 = { "{AGM_84D}", INNER },
}

------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------

local function log(text) env.info("[weapon-test] " .. text) end

local function merge(base, over)
  local out = {}
  for k, v in pairs(base or {}) do out[k] = type(v) == "table" and merge(v) or v end
  for k, v in pairs(over or {}) do
    if type(v) == "table" and type(out[k]) == "table" then out[k] = merge(out[k], v)
    else out[k] = type(v) == "table" and merge(v) or v end
  end
  return out
end

-- Method call that returns nil on an error (objects can vanish between two calls).
local function try(object, method, ...)
  if not object then return nil end
  local ok, value = pcall(function(...) return object[method](object, ...) end, ...)
  return ok and value or nil
end

local function alive(object) return try(object, "isExist") and true or false end
local function sub(a, b) return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z } end
local function len(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function ground(x, z) return land.getHeight({ x = x, y = z }) end

-- Shortest distance to the origin on the segment a-b (relative positions at two samples).
local function segmentDistance(a, b)
  local d = sub(b, a)
  local dd = dot(d, d)
  local t = dd > 0 and math.max(0, math.min(1, -dot(a, d) / dd)) or 0
  return len({ x = a.x + d.x * t, y = a.y + d.y * t, z = a.z + d.z * t })
end

local function later(delay, fn)
  local generation = T.generation
  timer.scheduleFunction(function()
    if generation ~= T.generation then return end -- stopped or reloaded
    local ok, err = pcall(fn)
    if not ok then
      env.error("[weapon-test] " .. tostring(err))
      T.error = tostring(err)
      T.stop()
    end
  end, nil, timer.getTime() + delay)
end

------------------------------------------------------------------------------
-- Spawning
------------------------------------------------------------------------------

local function waypoint(x, z, alt, speed, kind)
  return { x = x, y = z, alt = alt, alt_type = "BARO", speed = speed, speed_locked = true, type = "Turning Point",
    action = kind == "ground" and "Off Road" or "Turning Point",
    task = { id = "ComboTask", params = { tasks = {} } } }
end

local CATEGORY = { air = Group.Category.AIRPLANE, ground = Group.Category.GROUND, ship = Group.Category.SHIP }

-- u: {kind, type, country, alt, speed, pylons, chaff, flare, fuel, skill, mission}; heading in radians
local function spawn(role, u, x, z, heading)
  T.serial = T.serial + 1
  local name = PREFIX .. role .. "-" .. T.serial -- a new name every time
  local unit = { name = name .. "-1", type = u.type, skill = u.skill or "Excellent", x = x, y = z, heading = heading }
  local data = { name = name, units = { unit } }
  local speed, alt = u.speed or 0, 0
  if u.kind == "air" then
    alt, speed = u.alt or 5000, u.speed or 220
    unit.alt, unit.alt_type, unit.speed = alt, "BARO", speed
    local pylons = {}
    for station, store in pairs(u.pylons or {}) do
      if store then pylons[station] = store end
    end
    unit.payload = { fuel = u.fuel or 3000, chaff = u.chaff or 0, flare = u.flare or 0, gun = 0, pylons = pylons }
    data.task = u.mission or "Nothing"
  else
    data.task = u.kind == "ground" and "Ground Nothing" or nil
  end
  local far = u.kind == "air" and 150000 or 20000
  data.route = { points = { waypoint(x, z, alt, speed, u.kind) } }
  if speed > 0 then
    data.route.points[2] = waypoint(x + math.cos(heading) * far, z + math.sin(heading) * far, alt, speed, u.kind)
  end
  local countryId = assert(country.id[u.country], "unknown country " .. tostring(u.country))
  assert(coalition.addGroup(countryId, CATEGORY[u.kind], data), "spawn failed: " .. tostring(u.type))
  T.spawned[#T.spawned + 1] = name
  return name
end

local function firstUnit(groupName)
  local units = try(Group.getByName(groupName), "getUnits")
  return units and units[1] or nil
end

-- A spawned unit can be missing for a moment or forever (unknown type): wait up to 5 s.
local function whenReady(names, fn, tries)
  tries = tries or 0
  for _, name in ipairs(names) do
    if not firstUnit(name) then
      assert(tries < 10, "unit did not spawn (type or mod missing?): " .. name)
      return later(0.5, function() whenReady(names, fn, tries + 1) end)
    end
  end
  later(1, fn) -- tasks need 1 s after the spawn
end

local function removeSpawned()
  for _, name in ipairs(T.spawned or {}) do
    local group = Group.getByName(name)
    if group then group:destroy() end
  end
  T.spawned = {}
end

local function setPassive(unit, u)
  local controller = try(try(unit, "getGroup"), "getController")
  if not controller then return end
  if u.kind == "air" then
    local id, val = AI.Option.Air.id, AI.Option.Air.val
    controller:setOption(id.ROE, val.ROE.WEAPON_HOLD)
    -- Without countermeasures the target flies straight. With them it may use chaff and flares without evading.
    controller:setOption(id.REACTION_ON_THREAT, u.countermeasures and val.REACTION_ON_THREAT.PASSIVE_DEFENCE
      or val.REACTION_ON_THREAT.NO_REACTION)
    controller:setOption(id.FLARE_USING, u.countermeasures and val.FLARE_USING.AGAINST_FIRED_MISSILE
      or val.FLARE_USING.NEVER)
    controller:setOption(id.ECM_USING, val.ECM_USING.NEVER_USE)
  elseif u.kind == "ground" then
    controller:setOnOff(false) -- otherwise it drives away when attacked
  else
    controller:setOption(AI.Option.Naval.id.ROE, AI.Option.Naval.val.ROE.WEAPON_HOLD)
  end
end

local function setShooter(o, shooter, target)
  local kind = o.shooter.kind
  local controller = shooter:getGroup():getController()
  if kind == "air" then
    local id, val = AI.Option.Air.id, AI.Option.Air.val
    controller:setOption(id.ROE, val.ROE.OPEN_FIRE)
    controller:setOption(id.REACTION_ON_THREAT, val.REACTION_ON_THREAT.NO_REACTION)
    if o.missileAttack then controller:setOption(id.MISSILE_ATTACK, o.missileAttack) end
  elseif kind == "ground" then
    local id, val = AI.Option.Ground.id, AI.Option.Ground.val
    controller:setOption(id.ROE, val.ROE.OPEN_FIRE)
    controller:setOption(id.ALARM_STATE, val.ALARM_STATE.RED)
  else
    controller:setOption(AI.Option.Naval.id.ROE, AI.Option.Naval.val.ROE.OPEN_FIRE)
  end
  -- Without a task the shooter engages by itself (SAM).
  local p = target:getPoint()
  if o.task == "FireAtPoint" then
    controller:pushTask({ id = "FireAtPoint", params = { x = p.x, y = p.z, zoneRadius = 0, expendQtyEnabled = true,
      expendQty = o.shots, weaponType = o.weaponType, alt_type = 1, templateId = "", counterbattaryRadius = 0 } })
  elseif o.task == "Bombing" then
    controller:pushTask({ id = "Bombing", params = { x = p.x, y = p.z, weaponType = o.weaponType, expend = "One",
      attackQtyLimit = true, attackQty = 1, groupAttack = false, attackType = o.attackType,
      altitudeEnabled = true, altitude = o.shooter.alt } })
  elseif o.task == "AttackGroup" then
    controller:pushTask({ id = "AttackGroup", params = { groupId = target:getGroup():getID(),
      weaponType = o.weaponType, expend = o.expend, attackQtyLimit = false, groupAttack = false } })
  elseif o.task then
    error("unknown task " .. tostring(o.task))
  end
end

------------------------------------------------------------------------------
-- Weapon tracking
------------------------------------------------------------------------------

local function targetName(weapon)
  local target = try(weapon, "getTarget")
  return target and (try(target, "getName") or try(target, "getTypeName")) or nil
end

-- Compares the weapon with the test target and stores its state.
local function sample(shot, now)
  local w, r = shot.weapon, shot.record
  local p = try(w, "getPoint")
  if not p then return end
  local v = try(w, "getVelocity")
  local speed = v and len(v) or 0
  r.top_speed = math.max(r.top_speed, speed)
  r.flight_time = now - r.time
  if shot.last then r.flown = r.flown + len(sub(p, shot.last)) end
  shot.last = p
  r.end_point = p
  local tp = alive(shot.target) and try(shot.target, "getPoint") or shot.fixed
  if tp then
    local rel = sub(p, tp)
    local d = shot.rel and segmentDistance(shot.rel, rel) or len(rel)
    if shot.rel and now > shot.sampled then r.step = len(sub(rel, shot.rel)) end
    shot.sampled = now
    if not r.closest or d < r.closest then r.closest, r.closest_time = d, now - r.time end
    shot.rel = rel
    if shot.target_kind ~= "air" then shot.fixed = tp end -- a destroyed ground target keeps its place
  end
  if now >= shot.next_target then -- getTarget is slower and changes rarely
    shot.next_target = now + 0.2
    local name = targetName(w)
    if name ~= r.end_target then
      r.target_changes = r.target_changes + 1
      r.end_target = name
    end
  end
  if T.options.trackStep and now >= shot.next_track then
    shot.next_track = now + T.options.trackStep
    r.track[#r.track + 1] = { t = now - r.time, x = p.x, y = p.y, z = p.z, speed = speed,
      dist = shot.rel and len(shot.rel) or nil }
  end
end

local function newShot(weapon, shooter, now)
  local target = T.target
  local tp, sp = try(target, "getPoint"), try(shooter, "getPoint")
  local sv = try(shooter, "getVelocity")
  local first = targetName(weapon)
  local record = {
    label = T.options.label, round = T.round, time = now,
    weapon = try(weapon, "getTypeName") or "?", shooter = try(shooter, "getTypeName") or "?",
    launch_dist = tp and sp and len(sub(tp, sp)) or nil,
    launch_alt = sp and sp.y or nil, launch_speed = sv and len(sv) or nil,
    launch_target = first, end_target = first, target_changes = 0,
    test_target = try(target, "getName"),
    top_speed = 0, flight_time = 0, flown = 0, hits = 0,
    laser = T.spot and T.spotCode or nil,
    life_before = try(target, "getLife"),
  }
  if T.options.trackStep then record.track = {} end
  local shot = { weapon = weapon, id = weapon.id_, record = record, target = target,
    fixed = T.targetKind ~= "air" and tp or nil, -- a destroyed air target has no position to compare with
    target_kind = T.targetKind, shooter = try(shooter, "getName"), sampled = now, next_target = now + 0.2, next_track = now }
  T.live[#T.live + 1] = shot
  T.shots = T.shots + 1
  T.results[#T.results + 1] = record
  sample(shot, now)
  log(string.format("shot %d: %s from %s, target %s", #T.results, record.weapon, record.shooter, tostring(first)))
end

local function finishShot(shot)
  local r = shot.record
  r.done = true
  if r.hits > 0 and r.test_target then
    later(0.5, function() -- damage can follow the hit event
      local life = alive(shot.target) and try(shot.target, "getLife") or 0
      r.life_lost = r.life_before and r.life_before - life or nil
    end)
  end
  log(string.format("end: %s closest %s m, %d hits", r.weapon, r.closest and string.format("%.1f", r.closest) or "-", r.hits))
end

-- The hit event can come after the weapon's last sample: keep finished shots for 2 s.
local function findShot(event)
  local id = event.weapon and event.weapon.id_
  local name = try(event.initiator, "getName")
  local best
  for _, list in ipairs({ T.live, T.recent }) do
    for _, shot in ipairs(list) do
      if id and shot.id == id then return shot end
      -- fallback without a weapon ID: only when a single weapon of this shooter is possible
      if not id and shot.shooter == name then
        if best then return nil end
        best = shot
      end
    end
  end
  return best
end

if T.handler then world.removeEventHandler(T.handler) end
T.handler = {}
function T.handler:onEvent(event)
  if not T.running then return end
  local ok, err = pcall(function()
    if event.id == world.event.S_EVENT_SHOT and event.weapon and event.initiator then
      if try(event.initiator, "getName") == T.shooterName then
        newShot(event.weapon, event.initiator, timer.getTime())
      end
    elseif event.id == world.event.S_EVENT_HIT then
      local shot = findShot(event)
      if shot then
        if not shot.ended then -- the weapon can still have a position here
          local before = shot.last
          sample(shot, timer.getTime())
          shot.record.hit_sample = shot.last ~= before or nil
        end
        local hit = try(event.target, "getName")
        if hit and hit == shot.record.test_target then
          shot.record.hits = shot.record.hits + 1
        else
          shot.record.other_hits = (shot.record.other_hits or 0) + 1
        end
      end
    end
  end)
  if not ok then env.error("[weapon-test] event: " .. tostring(err)) end
end
world.addEventHandler(T.handler)

------------------------------------------------------------------------------
-- Laser spot
------------------------------------------------------------------------------

local function removeSpot()
  if T.spot then try(T.spot, "destroy") end
  T.spot, T.spotSource = nil, nil
end

local function updateSpot()
  if not T.spotCode then return end
  local target = T.target
  local source = world.getPlayer() or (T.shooterName and Unit.getByName(T.shooterName))
  local p = alive(target) and try(target, "getPoint")
  if not (p and source and alive(source)) then return removeSpot() end
  p.y = p.y + 1 -- above the ground, on the target
  local sourceName = source:getName()
  if T.spot and T.spotSource == sourceName then
    T.spot:setPoint(p)
  else
    removeSpot()
    T.spot = Spot.createLaser(source, { x = 0, y = 1, z = 0 }, p, T.spotCode)
    T.spotSource = sourceName
  end
end

-- code: number (e.g. 1688) or false. Needs a running test; the next rounds keep it.
function T.laser(code)
  T.spotCode = code or nil
  removeSpot()
  if not T.spotCode then return "laser off" end
  updateSpot()
  return T.spot and ("laser " .. T.spotCode .. " from " .. T.spotSource) or "laser waits for a target and a source"
end

------------------------------------------------------------------------------
-- Rounds
------------------------------------------------------------------------------

local function endRound(reason)
  local o = T.options
  log(string.format("%s round %d: %s, %d shots", o.label, T.round, reason, T.shots))
  if T.shots == 0 then
    T.results[#T.results + 1] = { label = o.label, round = T.round, no_shot = true, done = true }
  end
  T.roundOpen = false
  later(1, function() -- after the life check of finishShot
    removeSpot()
    T.target, T.shooterName = nil, nil
    removeSpawned()
    if T.round < o.repeats then
      later(2, T.nextRound) -- destroyed groups leave the mission first
    else
      T.running = false
      trigger.action.outText(T.summary(), 30)
      log("done")
    end
  end)
end

local function tick(generation, now)
  if generation ~= T.generation or not T.running then return nil end
  local ok, err = pcall(function()
    for i = #T.live, 1, -1 do
      local shot = T.live[i]
      if alive(shot.weapon) then
        sample(shot, now)
      else
        table.remove(T.live, i)
        shot.ended = now
        T.recent[#T.recent + 1] = shot
        T.lastEnd = now
      end
    end
    for i = #T.recent, 1, -1 do
      if now - T.recent[i].ended > 2 then finishShot(table.remove(T.recent, i)) end
    end
    if now >= (T.nextSpot or 0) then
      T.nextSpot = now + 0.1
      updateSpot()
    end
    if T.roundOpen and not T.options.player then
      local idle = #T.live == 0 and #T.recent == 0
      if T.shots >= T.options.shots and idle and now - T.lastEnd > T.options.settle then
        endRound("complete")
      elseif now - T.roundStart > T.options.timeout and idle then
        endRound("timeout") -- weapons still in the air are tracked to their end first
      end
    end
  end)
  if not ok then
    env.error("[weapon-test] " .. tostring(err))
    T.error = tostring(err)
    T.stop()
    return nil
  end
  return now + SAMPLE
end

local function begin(options)
  T.stop()
  T.error = nil
  T.options, T.running, T.round = options, true, 0
  timer.scheduleFunction(tick, T.generation, timer.getTime() + SAMPLE)
end

function T.nextRound()
  local o = T.options
  T.round, T.shots, T.lastEnd = T.round + 1, 0, 0
  local h = math.rad(o.heading)
  local x, z = o.place.x, o.place.z
  local tx, tz = x + math.cos(h) * o.dist, z + math.sin(h) * o.dist
  local targetGroup = spawn("target", o.target, tx, tz, h + math.rad(o.aspect))
  local shooterGroup = spawn("shooter", o.shooter, x, z, h)
  whenReady({ targetGroup, shooterGroup }, function()
    local target, shooter = firstUnit(targetGroup), firstUnit(shooterGroup)
    assert(target and shooter, "a unit was lost right after the spawn")
    T.target, T.targetKind, T.shooterName = target, o.target.kind, shooter:getName()
    setPassive(target, o.target)
    setShooter(o, shooter, target)
    T.roundStart, T.roundOpen = timer.getTime(), true
  end)
end

function T.start(preset, overrides)
  local base = assert(T.presets[preset], "unknown preset " .. tostring(preset))
  local o = merge({ repeats = 1, aspect = 0, settle = 1 }, merge(base, overrides))
  begin(o)
  later(0.5, T.nextRound)
  return string.format("started %s, %d rounds", o.label, o.repeats)
end

-- Single player only. Over land near Kobuleti, heading north.
function T.seat(store, options)
  local s = assert(T.stores[store], "unknown store " .. tostring(store))
  local o = merge({ type = "DebugMod", alt = 4000, speed = 220 }, options)
  T.stop()
  local pylons = o.pylons
  if not pylons then
    pylons = {}
    for _, station in ipairs(s[2]) do pylons[station] = { CLSID = s[1] } end
  end
  T.serial = T.serial + 1
  local name = PREFIX .. "player-" .. T.serial
  assert(coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
    name = name, task = "Nothing",
    route = { points = { waypoint(LAND.x, LAND.z, o.alt, o.speed, "air") } },
    units = { { name = name, type = o.type, skill = "Player", x = LAND.x, y = LAND.z, alt = o.alt, alt_type = "BARO",
      speed = o.speed, heading = 0, payload = { fuel = 4000, chaff = 0, flare = 0, gun = 0, pylons = pylons } } },
  }), "spawn failed: " .. o.type)
  local previous = T.playerGroup -- not in T.spawned: stop() must not remove the player's aircraft
  T.playerGroup = name
  if previous then
    later(2, function()
      local player, group = world.getPlayer(), Group.getByName(previous)
      if group and player and player:getName() == name then group:destroy() end -- only after the seat change
    end)
  end
  return "seat " .. name .. " with " .. store
end

-- Air target: dist m ahead along the player's heading, side m to the right, up m relative to the player, aspect,
-- speed, type. Ground target (ground = true): dist, side, type. The target belongs to the enemy of the player.
function T.player(options)
  local player = assert(world.getPlayer(), "no player aircraft")
  local o = merge({ label = "player", dist = 15000, side = 0, up = 0, aspect = 180, player = true }, options)
  begin(o)
  T.shots, T.round, T.lastEnd = 0, 1, 0
  T.shooterName = player:getName()
  if o.own then return "recording shots of " .. T.shooterName end
  later(0.5, function()
    local pos = player:getPosition()
    local h = math.atan2(pos.x.z, pos.x.x)
    local x = pos.p.x + math.cos(h) * o.dist - math.sin(h) * o.side
    local z = pos.p.z + math.sin(h) * o.dist + math.cos(h) * o.side
    local enemy = player:getCoalition() == coalition.side.BLUE and "RUSSIA" or "USA"
    local u
    if o.ground then
      local surface = land.getSurfaceType({ x = x, y = z })
      assert(surface ~= land.SurfaceType.WATER and surface ~= land.SurfaceType.SHALLOW_WATER, "target point is on water")
      u = { kind = "ground", type = o.type or "Ural-375", country = enemy }
    else
      u = { kind = "air", type = o.type or "MiG-29A", country = enemy, speed = o.speed or 200,
        alt = math.max(pos.p.y + o.up, ground(x, z) + 300), chaff = o.chaff, flare = o.flare,
        countermeasures = o.countermeasures }
    end
    local name = spawn("target", u, x, z, h + math.rad(o.aspect))
    whenReady({ name }, function()
      T.target, T.targetKind = firstUnit(name), u.kind
      setPassive(T.target, u)
      trigger.action.outText("WeaponTest: target ready, " .. u.type, 10)
    end)
  end)
  return "target " .. (o.ground and "on the ground" or "in the air") .. " for " .. T.shooterName
end

function T.stop()
  T.generation = (T.generation or 0) + 1 -- cancels every pending timer
  for _, list in ipairs({ T.live or {}, T.recent or {} }) do
    for _, shot in ipairs(list) do
      shot.record.done = true
      -- Still flying: a weapon that passed its closest point 10 s ago counts as a finished miss.
      local r = shot.record
      local passed = r.closest_time and r.flight_time - r.closest_time >= 10
      r.aborted = (not shot.ended and not passed) or nil
    end
  end
  removeSpot()
  removeSpawned()
  T.running, T.roundOpen, T.target, T.shooterName = false, false, nil, nil
  T.live, T.recent, T.nextSpot = {}, {}, nil
  return "stopped"
end

function T.clear()
  T.stop()
  T.results, T.spotCode = {}, nil
  return "cleared"
end

------------------------------------------------------------------------------
-- Reports
------------------------------------------------------------------------------

local function num(value, format) return value and string.format(format or "%.0f", value) or "-" end

function T.state()
  return { running = T.running, label = T.options and T.options.label, round = T.round, shots = T.shots,
    live = #T.live, results = #T.results, laser = T.spot and T.spotCode or false, error = T.error,
    target = T.target and try(T.target, "getName") or nil }
end

function T.report()
  local out = {}
  for i, r in ipairs(T.results) do
    if r.no_shot then
      out[i] = string.format("%d %s #%d | no shot", i, r.label, r.round)
    else
      out[i] = string.format("%d %s #%d | %s | launch %s m, alt %s m, %s m/s | target %s -> %s (%d changes) | top %s m/s,"
        .. " %s s, %s m | closest %s m (step %s%s) | hits %d, other %d, life lost %s%s%s",
        i, r.label, r.round, r.weapon, num(r.launch_dist), num(r.launch_alt), num(r.launch_speed),
        tostring(r.launch_target), tostring(r.end_target), r.target_changes, num(r.top_speed),
        num(r.flight_time, "%.1f"), num(r.flown), num(r.closest, "%.1f"), num(r.step, "%.1f"),
        r.hit_sample and ", hit sample" or "", r.hits, r.other_hits or 0,
        num(r.life_lost, "%.1f"), r.laser and (" | laser " .. r.laser) or "",
        r.aborted and " | aborted" or (r.done and "" or " | flying"))
    end
  end
  return out
end

-- Per label: shots, shots that hit, rounds without a shot, mean/min/max of the closest distance.
-- Aborted and flying shots are not counted.
function T.summary()
  local order, groups = {}, {}
  for _, r in ipairs(T.results) do
    local g = groups[r.label]
    if not g then
      g = { shots = 0, hit = 0, none = 0, n = 0, sum = 0, min = math.huge, max = 0, speed = 0, dist = 0, nd = 0 }
      groups[r.label] = g
      order[#order + 1] = r.label
    end
    if r.no_shot then
      g.none = g.none + 1
    elseif r.done and not r.aborted then
      g.shots = g.shots + 1
      if r.hits > 0 then g.hit = g.hit + 1 end
      g.speed = math.max(g.speed, r.top_speed)
      if r.launch_dist then g.dist, g.nd = g.dist + r.launch_dist, g.nd + 1 end
      if r.closest then
        g.n, g.sum = g.n + 1, g.sum + r.closest
        g.min, g.max = math.min(g.min, r.closest), math.max(g.max, r.closest)
      end
    end
  end
  local lines = {}
  for _, label in ipairs(order) do
    local g = groups[label]
    lines[#lines + 1] = string.format("%s: %d shots, %d hit, %d rounds without shot | mean launch %s m | top %s m/s"
      .. " | closest mean %s, min %s, max %s m", label, g.shots, g.hit, g.none,
      g.nd > 0 and num(g.dist / g.nd) or "-", g.shots > 0 and num(g.speed) or "-",
      g.n > 0 and num(g.sum / g.n, "%.1f") or "-", g.n > 0 and num(g.min, "%.1f") or "-",
      g.n > 0 and num(g.max, "%.1f") or "-")
  end
  return #lines > 0 and table.concat(lines, "\n") or "no results"
end

T.stop()
return "WeaponTest loaded"
