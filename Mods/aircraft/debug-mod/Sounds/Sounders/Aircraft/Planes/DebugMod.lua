-- Aircraft sounder probe. Sounder print output may not reach dcs.log.
-- Set audibleProbe = true, deploy and restart DCS to run the tone test.
-- Quiet cockpit tones encode onUpdate state. No _G is available.
-- 220: alive; 440/880: thrust_1/turbPower_1; 330/660: thrust_2/turbPower_2;
-- 550: APU_RPM; 770: coreRPM_1; 990: fanRPM_1; 1100: flame_1.

local updates = 0
local audibleProbe = false
local callbackProbe = false
local callbackSequence = ""
local callbackCode
local callbackSources
local callbackDestroy
if callbackProbe then
    local callbackHost = ED_AudioAPI.createHost(ED_AudioAPI.ContextCockpit2D, "debugModCallbackProbe")
    callbackSources = {
        ICU = ED_AudioAPI.createSource(callbackHost, "DebugMod/SounderThrust"),
        CIU = ED_AudioAPI.createSource(callbackHost, "DebugMod/SounderTurbine"),
        CU = ED_AudioAPI.createSource(callbackHost, "DebugMod/SounderThrust2"),
        IU = ED_AudioAPI.createSource(callbackHost, "DebugMod/SounderTurbine2"),
        U = ED_AudioAPI.createSource(callbackHost, "DebugMod/SounderAlive"),
        UIC = ED_AudioAPI.createSource(callbackHost, "DebugMod/SounderFlame"),
        other = ED_AudioAPI.createSource(callbackHost, "DebugMod/SounderCore"),
    }
    callbackDestroy = ED_AudioAPI.createSource(callbackHost, "DebugMod/SounderFan")
end
local alive, thrust, turbine, thrust2, turbine2, apu, flame, core, fan
if audibleProbe then
    local host = ED_AudioAPI.createHost(ED_AudioAPI.ContextCockpit2D, "debugModSounderProbe")
    alive = ED_AudioAPI.createSource(host, "DebugMod/SounderAlive")
    thrust = ED_AudioAPI.createSource(host, "DebugMod/SounderThrust")
    turbine = ED_AudioAPI.createSource(host, "DebugMod/SounderTurbine")
    thrust2 = ED_AudioAPI.createSource(host, "DebugMod/SounderThrust2")
    turbine2 = ED_AudioAPI.createSource(host, "DebugMod/SounderTurbine2")
    apu = ED_AudioAPI.createSource(host, "DebugMod/SounderAPU")
    flame = ED_AudioAPI.createSource(host, "DebugMod/SounderFlame")
    core = ED_AudioAPI.createSource(host, "DebugMod/SounderCore")
    fan = ED_AudioAPI.createSource(host, "DebugMod/SounderFan")
end

local function gain(value)
    if type(value) ~= "number" or value < 0 then return 0 end
    if value > 1 then return 1 end
    return value
end

local function emit(message)
    if type(pcall) ~= "function" then return end
    local line = "[DebugMod sounder] " .. message
    if type(print) == "function" then pcall(print, line) end
    if type(log) == "table" and type(log.info) == "function" then
        pcall(log.info, line)
    end
    if type(env) == "table" and type(env.info) == "function" then
        pcall(env.info, line)
    end
    if type(io) == "table" and type(io.open) == "function"
        and type(lfs) == "table" and type(lfs.writedir) == "function" then
        local ok, root = pcall(lfs.writedir)
        if ok and type(root) == "string" then
            local opened, file = pcall(io.open, root .. "/Logs/debug-mod-sounder.log", "a")
            if opened and file then
                pcall(file.write, file, line .. "\n")
                pcall(file.close, file)
            end
        end
    end
end

emit("created; ED_AudioAPI=" .. type(ED_AudioAPI))

function onInit(params)
    if callbackProbe then callbackSequence = callbackSequence .. "I" end
    emit("onInit params=" .. type(params))
end

function onEvent_cockpitCreate()
    if callbackProbe then callbackSequence = callbackSequence .. "C" end
    emit("onEvent_cockpitCreate")
end

function onEvent_cockpitDestroy()
    if callbackProbe then
        callbackSequence = callbackSequence .. "D"
        ED_AudioAPI.setSourceGain(callbackDestroy, 0.5)
        ED_AudioAPI.playSourceOnce(callbackDestroy)
    end
    emit("onEvent_cockpitDestroy")
end

function onUpdate(params)
    updates = updates + 1
    if callbackProbe then
        if updates == 1 then callbackSequence = callbackSequence .. "U" end
        if updates >= 120 and updates % 120 == 0 then
            local source = callbackSources[callbackSequence] or callbackSources.other
            if source ~= callbackCode then
                if callbackCode then ED_AudioAPI.stopSource(callbackCode) end
                ED_AudioAPI.setSourceGain(source, 0.2)
                ED_AudioAPI.playSourceLooped(source)
                callbackCode = source
            end
        end
    end
    if updates == 1 and audibleProbe then
        ED_AudioAPI.setSourceGain(alive, 0.12)
        ED_AudioAPI.setSourceGain(thrust, 0)
        ED_AudioAPI.setSourceGain(turbine, 0)
        ED_AudioAPI.setSourceGain(thrust2, 0)
        ED_AudioAPI.setSourceGain(turbine2, 0)
        ED_AudioAPI.setSourceGain(apu, 0)
        ED_AudioAPI.setSourceGain(flame, 0)
        ED_AudioAPI.setSourceGain(core, 0)
        ED_AudioAPI.setSourceGain(fan, 0)
        ED_AudioAPI.playSourceLooped(alive)
        ED_AudioAPI.playSourceLooped(thrust)
        ED_AudioAPI.playSourceLooped(turbine)
        ED_AudioAPI.playSourceLooped(thrust2)
        ED_AudioAPI.playSourceLooped(turbine2)
        ED_AudioAPI.playSourceLooped(apu)
        ED_AudioAPI.playSourceLooped(flame)
        ED_AudioAPI.playSourceLooped(core)
        ED_AudioAPI.playSourceLooped(fan)
    end
    if updates == 1 then
        emit("first onUpdate params=" .. type(params))
        if type(params) == "table" and type(pairs) == "function" then
            local count = 0
            for key, value in pairs(params) do
                count = count + 1
                if count > 80 then
                    emit("parameter dump truncated at 80 keys")
                    break
                end
                emit("param " .. tostring(key) .. "=" .. tostring(value))
            end
        end
    end
    if audibleProbe and type(params) == "table" then
        ED_AudioAPI.setSourceGain(thrust, 0.5 * gain(params.thrust_1))
        ED_AudioAPI.setSourceGain(turbine, 0.5 * gain(params.turbPower_1))
        ED_AudioAPI.setSourceGain(thrust2, 0.5 * gain(params.thrust_2))
        ED_AudioAPI.setSourceGain(turbine2, 0.5 * gain(params.turbPower_2))
        ED_AudioAPI.setSourceGain(apu, 0.5 * gain(params.APU_RPM))
        ED_AudioAPI.setSourceGain(flame, 0.3 * gain(params.flame_1))
        ED_AudioAPI.setSourceGain(core, 0.5 * gain(params.coreRPM_1))
        ED_AudioAPI.setSourceGain(fan, 0.5 * gain(params.fanRPM_1))
    end
    if updates == 1 or updates % 120 == 0 then
        if type(params) == "table" then
            emit("update=" .. updates
                .. " coreRPM_1=" .. tostring(params.coreRPM_1)
                .. " fanRPM_1=" .. tostring(params.fanRPM_1)
                .. " thrust_1=" .. tostring(params.thrust_1)
                .. " turbPower_1=" .. tostring(params.turbPower_1)
                .. " flame_1=" .. tostring(params.flame_1))
        end
    end
end
