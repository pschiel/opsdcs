-- SSE fixture (Caucasus, Missions/Empty/Caucasus - Empty.miz): shooter CAM-A (F-16C, one AIM-120C on
-- station 3, left wing) and target CAM-T (Su-25) 15 km ahead, both flying north, weapons hold.
-- CamFire() makes CAM-A attack CAM-T; the AI launched about 10 s after the call in the tests.
-- Run again to respawn both.
--   python dcs_control.py mission start "Missions/Empty/Caucasus - Empty.miz" --lua Scripts/camcontrol/fixtures/fixture-missile-shot.lua --unpause
--   python dcs_control.py lua --code "return CamFire()"
local AIM120C = "{C8E06185-7CD6-4C90-959F-044679E90751}"

local function spawn(name, ctry, typ, x, y, alt, speed, pylons)
    local old = Group.getByName(name)
    if old and old:isExist() then old:destroy() end
    local desc = Unit.getDescByName(typ)
    local function wp(px) return { x = px, y = y, alt = alt, alt_type = "BARO", speed = speed,
        action = "Turning Point", type = "Turning Point", task = { id = "ComboTask", params = { tasks = {} } } } end
    return coalition.addGroup(ctry, Group.Category.AIRPLANE, {
        name = name, task = "CAP",
        units = { { name = name, type = typ, skill = "Excellent", x = x, y = y, alt = alt, alt_type = "BARO",
            speed = speed, heading = 0,
            payload = { fuel = desc.fuelMassMax, flare = 60, chaff = 60, gun = 100, pylons = pylons or {} } } },
        route = { points = { wp(x), wp(x + 200000) } },
    })
end

local x0, y0 = -310000, 635600
local a = spawn("CAM-A", country.id.USA, "F-16C_50", x0, y0, 4000, 220, { [3] = { CLSID = AIM120C } })
local t = spawn("CAM-T", country.id.RUSSIA, "Su-25", x0 + 15000, y0 + 300, 4200, 160)
for _, g in ipairs({ a, t }) do
    local c = g:getController()
    c:setOption(AI.Option.Air.id.ROE, AI.Option.Air.val.ROE.WEAPON_HOLD)
    c:setOption(AI.Option.Air.id.REACTION_ON_THREAT, AI.Option.Air.val.REACTION_ON_THREAT.NO_REACTION)
end

function CamFire()
    local c = Group.getByName("CAM-A"):getController()
    c:setOption(AI.Option.Air.id.ROE, AI.Option.Air.val.ROE.WEAPON_FREE)
    c:setTask({ id = "AttackUnit", params = { unitId = Unit.getByName("CAM-T"):getID() } })
    return "fire"
end

-- CamFire() after `seconds` (the launch follows about 10 s later)
function CamFireIn(seconds)
    timer.scheduleFunction(function() CamFire() end, nil, timer.getTime() + seconds)
    return "fire in " .. seconds .. " s"
end
return "spawned"
