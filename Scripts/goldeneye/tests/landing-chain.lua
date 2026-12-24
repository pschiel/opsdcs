-- Full film chain with an AI F-5E: recon pass over a red convoy, "Return film" refused in the air, real
-- landing at Kobuleti, automatic return after S_EVENT_LAND (autoReturnFilm), development time, markers.
-- Usage: Missions/Empty/Caucasus - Empty.miz running, Goldeneye loaded (GoldeneyeBasedir set);
--   run this file, then accelerate time (about 6 min model time) and read: return GoldeneyeLanding.report()
GoldeneyeLanding = { events = {}, notes = {} }
local L = GoldeneyeLanding

local base
for _, airbase in ipairs(world.getAirbases() or {}) do
    if airbase:getName() == "Kobuleti" then base = airbase end
end
local bp = base:getPoint()
-- the empty mission's airbases are neutral: make Kobuleti blue so it counts as a friendly base
-- (auto capture would set an empty base back to neutral)
pcall(base.autoCapture, base, false)
local okCoalition = pcall(base.setCoalition, base, coalition.side.BLUE)
L.notes[#L.notes + 1] = "Kobuleti coalition: " .. tostring(base:getCoalition()) .. (okCoalition and "" or " (setCoalition failed)")

-- approach from the north-east along the runway direction, convoy 12 km before the base
local dir = { x = -0.6, z = -0.8 } -- flight direction (unit vector), towards the base
local start = { x = bp.x - dir.x * 30000, z = bp.z - dir.z * 30000 }
local convoy = { x = bp.x - dir.x * 12000, z = bp.z - dir.z * 12000 }
local units = {}
for i = 1, 5 do
    units[i] = { name = "GE-L-Convoy-" .. i, type = "Ural-375", x = convoy.x + i * 30, y = convoy.z, heading = 0, skill = "Average" }
end
coalition.addGroup(country.id.RUSSIA, Group.Category.GROUND, { name = "GE-L-Convoy", task = "Ground Nothing", units = units, route = { points = {} } })

local alt = 1500
coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
    name = "GE-L-Recon", task = "Reconnaissance",
    units = { { name = "GE-L-Recon", type = "F-5E-3", x = start.x, y = start.z, alt = alt, alt_type = "BARO", speed = 180,
        heading = math.atan2(dir.z, dir.x), psi = 0, skill = "High",
        payload = { pylons = {}, fuel = 2000, flare = 0, chaff = 0, gun = 100 }, callsign = { 1, 1, 1, name = "Enfield11" } } },
    route = { points = {
        { x = start.x, y = start.z, alt = alt, alt_type = "BARO", speed = 180, type = "Turning Point", action = "Turning Point",
            task = { id = "ComboTask", params = { tasks = {} } } },
        { x = convoy.x + dir.x * 4000, y = convoy.z + dir.z * 4000, alt = alt, alt_type = "BARO", speed = 180, type = "Turning Point",
            action = "Turning Point", task = { id = "ComboTask", params = { tasks = {} } } },
        { x = bp.x, y = bp.z, alt = 0, alt_type = "RADIO", speed = 80, type = "Land", action = "Landing",
            airdromeId = base:getID(), task = { id = "ComboTask", params = { tasks = {} } } },
    } },
})

L.handler = { onEvent = function(_, e)
    local name = e.initiator and e.initiator.getName and e.initiator:getName()
    if name == "GE-L-Recon" then
        for key, id in pairs(world.event) do
            if id == e.id then L.events[#L.events + 1] = string.format("%d %s", math.floor(e.time), key) end
        end
    end
end }
world.addEventHandler(L.handler)

Goldeneye.options.reveal = "rtb"
Goldeneye.options.autoReturnFilm = true
Goldeneye.options.returnRequiresEngineOff = false
Goldeneye.options.developmentTime = 60

timer.scheduleFunction(function()
    local unit = Unit.getByName("GE-L-Recon")
    L.platform = Goldeneye:addPlatform(unit, { menu = false })
    Goldeneye:selectPayload(L.platform, "Vertical", { immediate = true })
    Goldeneye:setRecording(L.platform, 1, true)
end, nil, timer.getTime() + 1)

-- after the pass, still in the air: Return film must be refused
timer.scheduleFunction(function()
    local p = L.platform
    L.airRefused = p and Goldeneye:returnFilm(p, { silent = true }) == nil
    L.airBlocker = p and Goldeneye:returnFilmBlocker(p)
    local pending = 0
    for _ in pairs(p and p.pending or {}) do pending = pending + 1 end
    L.pendingAfterPass = pending
end, nil, timer.getTime() + 140)

function L.report()
    local marks = {}
    for _, mark in ipairs(world.getMarkPanels() or {}) do
        if mark.idx and mark.idx > Goldeneye.options.markerIdBase then marks[#marks + 1] = mark.text end
    end
    local unit = Unit.getByName("GE-L-Recon")
    local v = unit and unit:getVelocity()
    return {
        time = math.floor(timer.getTime()),
        baseCoalition = base:getCoalition(),
        notes = L.notes,
        events = L.events,
        airRefused = L.airRefused, airBlocker = L.airBlocker, pendingAfterPass = L.pendingAfterPass,
        onGround = unit and not unit:inAir(), speed = v and math.floor(math.sqrt(v.x * v.x + v.z * v.z)),
        developments = #Goldeneye.developments,
        development = Goldeneye.developments[1] and math.floor(Goldeneye.developments[1].doneTime - timer.getTime()),
        markers = marks,
    }
end
return "landing chain started"
