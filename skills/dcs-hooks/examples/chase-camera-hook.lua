-- Chase camera follow: GUI hook, copy to Saved Games/DCS/Scripts/Hooks/ and restart DCS.
-- In the external view (F2) it turns the camera smoothly around the player's vehicle until it is behind it again,
-- like the chase camera of a driving game: in a turn the camera lags and then catches up. The camera orbits around
-- the vehicle's vertical axis: distance, height and pitch stay as the player set them (mouse, Num4/Num6, zoom), and
-- turning the camera still works; it swings back afterwards.
-- It runs in the Export state every simulation frame: LoGetSelfData() and LoGetCameraPosition(), then
-- LoSetCameraPosition(). It acts only while the vehicle moves and the camera is between MIN_DISTANCE and
-- MAX_DISTANCE from it, which leaves the cockpit view and the map alone.
-- Switch, any time while a mission runs (the Export state keeps it until the mission ends):
--   python dcs_control.py lua --env export --code "ChaseCamera = false"   -- off; true = on, nil = DEFAULT_ON
--   python dcs_control.py lua --env export --code "ChaseCameraTime = 0.8" -- s until 63% of the way behind
--   python dcs_control.py lua --env export --code "ChaseCameraMinRate = 30" -- deg/s at least

local DEFAULT_ON = true
local TIME = 0.8          -- s until the camera has made 63% of the way behind the vehicle
local MIN_RATE = 30       -- deg/s: the least turn rate, so the end of the swing does not crawl
local MIN_SPEED = 2.0     -- m/s: slower, the camera stays where it is (free orbit around a parked vehicle)
local MIN_DISTANCE = 3.0  -- m: closer is the cockpit view
local MAX_DISTANCE = 200  -- m: farther is another view (map, weapon, other objects)
local TYPES = "nil"       -- Lua table text, e.g. '{ KITT = true }': only these types; "nil" = every vehicle

-- Defines ChaseCameraStep() in the Export state (once per mission: the Export state starts new with each mission)
local DEFINE = string.format([[
function ChaseCameraStep()
local on = ChaseCamera
if on == nil then on = %s end
if not on then return "off" end
local self = LoGetSelfData()
local cam = LoGetCameraPosition()
local now = LoGetModelTime()
if not self or not cam or not cam.p or not cam.x or not now then return "no data" end
local types = %s
if types and not types[self.Name] then return "type" end
local dt = now - (ChaseCameraLast or now)
ChaseCameraLast = now
if dt <= 0 or dt > 0.5 then return "time" end   -- paused, or the first frame
local v = LoGetVectorVelocity()
if not v or math.sqrt(v.x * v.x + v.z * v.z) < %f then return "slow" end

-- Camera around the vehicle (world: x north, y up, z east). Azimuth: atan2(z, x), the same as Heading
local car = self.Position
local rx, rz = cam.p.x - car.x, cam.p.z - car.z
local distance = math.sqrt(rx * rx + rz * rz)
if distance < %f or distance > %f then return "view" end
local behind = self.Heading + math.pi
local diff = (behind - math.atan2(rz, rx) + math.pi) %% (2 * math.pi) - math.pi
-- Exponential (fast while far off, smooth), but at least MIN_RATE, so the last degrees do not crawl
local turn = diff * (1 - math.exp(-dt / (ChaseCameraTime or %f)))
local least = math.rad(ChaseCameraMinRate or %f) * dt
if math.abs(turn) < least then turn = math.max(-math.abs(diff), math.min(math.abs(diff), diff > 0 and least or -least)) end

-- Turn the position and all three axes of the camera by `turn` around the vehicle's vertical axis.
-- LoGetCameraPosition() is the pose of the last frame, one step behind the vehicle: move it on by the vehicle's
-- travel (v x dt), else the camera falls back a little every frame and its distance and height drift.
local c, s = math.cos(turn), math.sin(turn)
local function rotate(a) return { x = a.x * c - a.z * s, y = a.y, z = a.x * s + a.z * c } end
local r = rotate({ x = rx, y = 0, z = rz })
LoSetCameraPosition({ p = { x = car.x + r.x + v.x * dt, y = cam.p.y + v.y * dt, z = car.z + r.z + v.z * dt },
                      x = rotate(cam.x), y = rotate(cam.y), z = rotate(cam.z) })
return "ok"
end
return "defined"
]], tostring(DEFAULT_ON), TYPES, MIN_SPEED, MIN_DISTANCE, MAX_DISTANCE, TIME, MIN_RATE)
local STEP = 'if not ChaseCameraStep then return "missing" end return ChaseCameraStep()'

-- onSimulationFrame runs only while a mission runs. The file can also be loaded into a running hook state, e.g.
-- opsdcs-api: lua --env opsdcs --code "dofile([[<this file>]])"; the callback then adds to that state's callbacks.
DCS.setUserCallbacks({
    onSimulationFrame = function()
        if net.dostring_in("export", STEP) == "missing" then net.dostring_in("export", DEFINE) end
    end,
})

log.write("chase-camera", log.INFO, "loaded")
