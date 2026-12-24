-- KITT wall (mission scripting, SSE, single player): spawns the wall DISTANCE metres in front of the player, across
-- the player's heading, as a static object, and blows it up when the player drives at it: as soon as the player is
-- TRIGGER_DISTANCE from the wall face (in front of the opening; checked every frame), small explosions behind the
-- wall, one per row of pieces, destroy it. The opening has no collision, so the player drives on through the hole into
-- the room.
-- Returns the static's name. dcs.log lines "KITT Wall:" show the blast (player distance and height) and the end of
-- the watcher.
-- Load (spawns the wall):
--   python dcs_control.py lua --env sse --file Mods/aircraft/knight-rider/Scripts/kitt-fx-wall.lua
-- Stop: the watcher ends with the blast or when the wall is gone. Load again: replaces the wall and its watcher.
-- Mission restart: gone.
local DISTANCE = 25         -- metres in front of the player
local TRIGGER_DISTANCE = 2  -- metres from the player's origin to the wall face
local OPENING_HALF = 2.2    -- metres from the middle of the wall: half the width of the opening (build_kitt_wall.py)
local BLAST_POWER = 0.5     -- trigger.action.explosion, each blast; 2 x 0.3 left the wall (Life 1) at 0.11
local BLAST_BEHIND = 0.6    -- metres behind the wall (away from the player)
local BLAST_HEIGHTS = { 0.7, 2.0 } -- one blast per row of pieces, metres up
local CHECK_INTERVAL = 0.001 -- seconds: shorter than a frame, so the watcher runs every frame
local NAME = "KITT Wall"
local RAMP_NAME = "KITT Wall Ramp" -- invisible jump ramp, same origin and heading as the wall

local player = assert(world.getPlayer(), "no player")
local position = player:getPosition()
local heading = math.atan2(position.x.z, position.x.x)
local x = position.p.x + position.x.x * DISTANCE
local z = position.p.z + position.x.z * DISTANCE

for _, name in ipairs({ NAME, RAMP_NAME }) do
    local existing = StaticObject.getByName(name)
    if existing then existing:destroy() end
end

coalition.addStaticObject(country.id.USA, {
    name = NAME,
    type = "KITT_Wall",
    x = x,
    y = z,
    heading = heading,
})
coalition.addStaticObject(country.id.USA, {
    name = RAMP_NAME,
    type = "KITT_Wall_Ramp",
    x = x,
    y = z,
    heading = heading,
})

-- Watcher: one per spawn (KITT_WALL_RUN), it ends with the explosion or when the wall is gone
KITT_WALL_RUN = (KITT_WALL_RUN or 0) + 1
local run = KITT_WALL_RUN

-- Uses the model time, not the scheduled time it gets: that only grows by CHECK_INTERVAL per call and falls behind
local function watch()
    local now = timer.getTime()
    local wall = StaticObject.getByName(NAME)
    if run ~= KITT_WALL_RUN or not wall or not wall:isExist() then
        env.info(string.format("KITT Wall: watcher %d ends (%s)", run,
            run ~= KITT_WALL_RUN and "replaced" or "wall gone or destroyed"))
        return nil
    end
    local driver = world.getPlayer()
    if not driver then return now + CHECK_INTERVAL end
    local w, p = wall:getPosition(), driver:getPoint()
    local dx, dz = p.x - w.p.x, p.z - w.p.z
    local ahead = -(dx * w.x.x + dz * w.x.z) -- distance in front of the wall face, on the player's side
    local side = dx * w.z.x + dz * w.z.z
    -- ahead is measured from the middle of the wall; its face is half the thickness (0.25 m) closer
    if ahead > 0 and ahead - 0.25 <= TRIGGER_DISTANCE and math.abs(side) <= OPENING_HALF then
        env.info(string.format("KITT Wall: blast, player %.2f m from the face, %.2f m to the side, %.2f m up",
            ahead - 0.25, side, p.y - w.p.y))
        for _, height in ipairs(BLAST_HEIGHTS) do
            trigger.action.explosion({ x = w.p.x + w.x.x * BLAST_BEHIND, y = w.p.y + height,
                z = w.p.z + w.x.z * BLAST_BEHIND }, BLAST_POWER)
        end
        return nil
    end
    return now + CHECK_INTERVAL
end
timer.scheduleFunction(watch, nil, timer.getTime() + CHECK_INTERVAL)

return NAME
