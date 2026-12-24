-- Helpers of the TV cameras 1 to 3 (KITT::avCamera<n>, EFM/src/cockpit/camera.cpp): their parameters
-- KITT_CAM<n>_<name>. Camera<n>.lua starts its camera with it; Center_Console.lua moves the camera of the active TV
-- (keypad).
--   local camera = dofile(LockOn_Options.script_path .. "Common/camera.lua")
--   camera.preset(1, "rear")
-- KITT_CAM<n>_IR: 1 = FLIR picture (hot white), 0 = TV picture in color: IR below, read when the mission starts
-- (camera.cpp: switching it during a mission breaks the pictures).
-- Picture on the TVs, live (bake_indicator.cpp): KITT_CAM<n>_COLOR 1 = color, 0 = black and white; _INVERT 1 =
-- negative; _BRIGHTNESS and _CONTRAST 0..1, 0.5 = unchanged.
local camera = {}
camera.PRESETS = dofile(LockOn_Options.script_path .. "Common/camera_presets.lua")
camera.DEFAULTS = { "rear", "front", "front" } -- [camera] = its preset at the start and after a reset
camera.IR = { false, false, true }             -- [camera] = FLIR picture instead of the TV picture
-- Picture of a camera on the TVs, at the start
camera.PICTURE = { COLOR = 1, INVERT = 0, BRIGHTNESS = 0.5, CONTRAST = 0.5 }

function camera.param(number, name)
    return get_param_handle(string.format("KITT_CAM%d_%s", number, name))
end

function camera.get(number, name)
    return camera.param(number, name):get()
end

-- Adds delta to a value, kept between low and high
function camera.change(number, name, delta, low, high)
    local value = camera.get(number, name) + delta
    camera.param(number, name):set(math.max(low, math.min(high, value)))
end

-- True while the camera flies behind the car (chase mode) instead of sitting on it
function camera.chasing(number)
    return camera.get(number, "CHASE_BACK") > 0 or camera.get(number, "CHASE_HEIGHT") > 0
end

-- Moves camera number to the preset name (Common/camera_presets.lua)
function camera.preset(number, name)
    for key, value in pairs(camera.PRESETS[name]) do camera.param(number, key):set(value) end
end

-- Back to its default preset; the picture settings stay
function camera.reset(number)
    camera.preset(number, camera.DEFAULTS[number])
end

-- Starting values of camera number: its default preset, the picture, IR, not active
function camera.start(number)
    camera.reset(number)
    for key, value in pairs(camera.PICTURE) do camera.param(number, key):set(value) end
    camera.param(number, "IR"):set(camera.IR[number] and 1 or 0)
    camera.param(number, "ACTIVE"):set(0)
end

return camera
