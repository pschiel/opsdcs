dofile("Tools.lua")

local host = ED_AudioAPI.createHost(ED_AudioAPI.ContextWorld, "INFANTRY")
local move = ED_AudioAPI.createSource(host, "InfantryDog/Move")
local steps = 0
local stepsPerSound = 2

function onEvent_legsStep(surfType, stop, isRun)
    steps = steps + 1
    if steps % stepsPerSound ~= 0 then return end
    ED_AudioAPI.setSourceGain(move, isRun == 1 and 1.35 or 1)
    ED_AudioAPI.playSourceOnce(move)
end

function onUpdate(params)
    updateHost(host, params)
end
