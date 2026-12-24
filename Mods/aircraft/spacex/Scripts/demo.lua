-- Super Heavy demo start (SSE, single player only): loads the flight program and Mechazilla helpers, switches to
-- the F2 view, sets the camera pose, then starts the full flight with the catch at the nearest tower.
--
-- Load once per mission, e.g. trigger MISSION START -> DO SCRIPT:
--   dofile(lfs.writedir() .. "Mods/aircraft/spacex/Scripts/demo.lua")
-- (needs a desanitized MissionScripting.lua). Commands go to the local cockpit through the SP export-state bridge.

dofile(lfs.writedir() .. "Mods/aircraft/spacex/Scripts/superheavy.lua")
dofile(lfs.writedir() .. "Mods/aircraft/spacex/Scripts/mechazilla.lua")

local VIEW_AIR = 8             -- iCommandViewAir (F2)

-- F2 camera pose, read from a running mission with Export LoGetCameraPosition(): world position (x north, y up,
-- z east) and axes (x = view direction, y = up, z = right). About 316 m from the booster on the pad, looking down at
-- the pad and the tower.
local CAMERA = {
    p = { x = -358532.262, y = 216.107, z = 614668.151 },
    x = { x = 0.30603, y = -0.60505, z = 0.73502 },
    y = { x = 0.23257, y = 0.79619, z = 0.55857 },
    z = { x = -0.92318, y = 0.0, z = 0.38438 },
}

local function command(id)
    net.dostring_in("export", "LoSetCommand(" .. id .. ")")
end

local function set_camera(pose)
    local function v(t) return string.format("{ x = %.6f, y = %.6f, z = %.6f }", t.x, t.y, t.z) end
    net.dostring_in("export", string.format("LoSetCameraPosition({ p = %s, x = %s, y = %s, z = %s })",
        v(pose.p), v(pose.x), v(pose.y), v(pose.z)))
end

-- Runs fn once after delay seconds.
local function after(delay, fn)
    timer.scheduleFunction(function() fn() return nil end, nil, timer.getTime() + delay)
end

command(VIEW_AIR)
after(0.2, function() set_camera(CAMERA) end)

-- Full flight after 5 s, caught by the nearest tower (landing on the pad without one).
after(5.0, function()
    local tower = Mechazilla.nearest()
    SuperHeavy.setTarget(tower and Mechazilla.catch(tower) or nil)
    SuperHeavy.start("countdown")
end)
