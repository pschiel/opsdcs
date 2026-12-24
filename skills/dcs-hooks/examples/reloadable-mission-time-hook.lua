-- Hook example: shows the SSE mission time once per second; its logic file reloads on save, without a DCS restart.
-- Install: this file in Saved Games/DCS/Scripts/Hooks/, reloadable-mission-time-logic.lua in Saved Games/DCS/Scripts/
-- (or set MissionTimeLogicPath before dofile'ing this file from a loader); restart DCS once.
-- While a mission runs, the hook checks the logic file's modification time every second and reloads it after a save;
-- a failed load is logged and the previous implementation keeps running.
-- Callbacks register once (DCS.setUserCallbacks has no remove) and dispatch to the current implementation.
local name = "MissionTimeDemo"
local state = rawget(_G, name)
if not state then
    state = { registrations = 0, generation = 0, running = false, frames = 0 }
    _G[name] = state
end

-- Watcher data lives outside the implementation table, which every reload replaces.
local watch = rawget(_G, name .. "Watch") or {}
_G[name .. "Watch"] = watch
watch.path = rawget(_G, "MissionTimeLogicPath")
    or (lfs.writedir():gsub("\\", "/") .. "Scripts/reloadable-mission-time-logic.lua")

local function loadLogic()
    watch.modified = lfs.attributes(watch.path, "modification")
    local ok, err = pcall(dofile, watch.path)
    if not ok then
        log.write("mission-time-demo", log.ERROR, "logic load failed, previous implementation kept: " .. tostring(err))
    end
end

local function reloadIfChanged()
    local now = DCS.getRealTime()
    if now < (watch.nextCheck or 0) then return end
    watch.nextCheck = now + 1
    local modified = lfs.attributes(watch.path, "modification")
    if modified and modified ~= watch.modified then
        loadLogic()
    end
end

loadLogic()
state = rawget(_G, name)

if state.registrations == 0 then
    local function dispatch(method, ...)
        local current = rawget(_G, name)
        if current and current[method] then
            return current[method](current, ...)
        end
    end

    DCS.setUserCallbacks({
        onMissionLoadEnd = function() return dispatch("onMissionLoadEnd") end,
        onSimulationStart = function() return dispatch("onSimulationStart") end,
        onSimulationStop = function() return dispatch("onSimulationStop") end,
        onSimulationFrame = function()
            reloadIfChanged()
            return dispatch("onSimulationFrame")
        end,
    })
    state.registrations = 1
end

log.info("[mission-time-demo] loaded generation=" .. state.generation
    .. " registrations=" .. state.registrations)
