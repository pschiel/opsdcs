-- camcontrol loader for the GUI hook state (needs opsdcs-api for remote control).
-- Load from a hook (e.g. the dev loader) or reload at any time:
--   python dcs_control.py lua --env opsdcs --code "return dofile([[<repo>/Scripts/camcontrol/camcontrol.lua]])"
-- Registers one frame callback once; reloading replaces the modules it calls.
local base = rawget(_G, "CamcontrolBasedir")
if not base and debug and debug.getinfo then base = debug.getinfo(1, "S").source:match("^@(.*[/\\])") end
base = assert(base, "set CamcontrolBasedir"):gsub("\\", "/")
dofile(base .. "cam-math.lua")
dofile(base .. "cam-scene.lua")
dofile(base .. "cam-record.lua")

-- User data in Saved Games: camcontrol/scenes, camcontrol/keys, camcontrol/recordings
local data = lfs.writedir():gsub("\\", "/") .. "camcontrol/"
for _, dir in ipairs({ "", "scenes", "keys", "recordings" }) do lfs.mkdir(data .. dir) end
CamScene.dir, CamScene.data = base, data

Cam = Cam or {}
Cam.dir, Cam.data = base, data

-- Run scenes/NAME.scene from Saved Games, else the example in the repository (the mission must be running)
function Cam.run(name)
    local f = io.open(data .. "scenes/" .. name .. ".scene", "r") or io.open(base .. "scenes/" .. name .. ".scene", "r")
    assert(f, "no scene " .. name)
    local text = f:read("*a")
    f:close()
    return CamScene.start(text, { name = name })
end

function Cam.stop() return CamScene.stop("stop") end

if not _G.CamFrameRegistered then
    _G.CamFrameRegistered = true
    DCS.setUserCallbacks({
        onSimulationFrame = function()
            for _, fn in ipairs({ CamScene and CamScene.frame, CamRecord and CamRecord.frame }) do
                local ok, err = pcall(fn)
                if not ok then
                    log.write("camcontrol", log.ERROR, tostring(err))
                    if fn == CamScene.frame then CamScene.stop("error") end
                end
            end
        end,
        onSimulationStop = function() if CamScene then CamScene.stop("simulation stop") end end,
    })
end

log.write("camcontrol", log.INFO, "loaded from " .. base .. ", data in " .. data)
return "camcontrol loaded"
