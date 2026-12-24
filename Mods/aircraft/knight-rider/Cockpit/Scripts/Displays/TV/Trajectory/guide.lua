-- Trajectory Guide (the page: Pages/trajectory.lua): the launch angle. Systems/Center_Console.lua loads it, calls
-- step() for + and - on the keypad while the active TV shows the page, and update(dt) every frame.
--   KITT_TRAJECTORY_ANGLE: the selected angle in degrees, one of ANGLES (DEFAULT at mission start)
--   KITT_TRAJECTORY_ROTATION: rotation of KITT's silhouette on the page in radians, counterclockwise from the
--   ground line: it turns at TURN_RATE to the chart line of the selected angle (LINES)
local M = {}

M.ANGLES = { 0, 10, 20, 30, 45, 60, 75, 80 }
M.DEFAULT = 20
-- Angle of each chart line on the picture in degrees: some are off their label, the 75° line is drawn at 70°.
-- Measured by Cockpit/Resources/IndicationTextures/build_trajectory_guide.py.
local LINES = { [0] = 0, [10] = 10.2, [20] = 19.9, [30] = 29.2, [45] = 43.6, [60] = 59.1, [75] = 70.2, [80] = 80.1 }
local TURN_RATE = 120 -- degrees per second

local angle_param = get_param_handle("KITT_TRAJECTORY_ANGLE")
local rotation_param = get_param_handle("KITT_TRAJECTORY_ROTATION")

local index = 1
for i, angle in ipairs(M.ANGLES) do
    if angle == M.DEFAULT then index = i end
end
local rotation = LINES[M.DEFAULT] -- degrees, shown
angle_param:set(M.DEFAULT)
rotation_param:set(math.rad(rotation))

-- The next angle up (direction 1) or down (-1); false at the end of the list
function M.step(direction)
    local next_index = index + direction
    if not M.ANGLES[next_index] then return false end
    index = next_index
    angle_param:set(M.ANGLES[index])
    return true
end

function M.update(dt)
    local target = LINES[M.ANGLES[index]]
    if rotation == target then return end
    local step = TURN_RATE * dt
    rotation = math.abs(target - rotation) <= step and target or rotation + (target > rotation and step or -step)
    rotation_param:set(math.rad(rotation))
end

return M
