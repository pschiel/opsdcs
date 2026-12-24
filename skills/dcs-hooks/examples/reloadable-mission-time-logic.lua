-- Logic of reloadable-mission-time-hook.lua; the hook reloads this file when it changes.
-- Builds the next implementation from the previous state and replaces the global.
-- A failed load leaves the previous implementation in place.
local name = "MissionTimeDemo"
local previous = rawget(_G, name)
assert(previous, "load reloadable-mission-time-hook.lua first")

local nextState = {
    registrations = previous.registrations,
    generation = previous.generation + 1,
    running = previous.running,
    frames = previous.frames,
    ticks = previous.ticks or 0,
    lastSecond = nil, -- display the new implementation on the next frame
}

function nextState:onMissionLoadEnd()
    self.running = true
    self.lastSecond = nil
end

function nextState:onSimulationStart()
    self.running = true
    self.lastSecond = nil
end

function nextState:onSimulationStop()
    self.running = false
end

function nextState:onSimulationFrame()
    self.frames = self.frames + 1
    if not self.running then return end

    local time = DCS.getModelTime()
    if type(time) ~= "number" then return end
    local second = math.floor(time)
    if self.lastSecond == second then return end

    -- Mission scripting APIs live in SSE, not in the hook's GUI environment.
    local message = string.format("LIVE mission time: %d s [generation %d]", second, self.generation)
    local script = string.format("trigger.action.outText(%q, 1.2, true); env.info(%q)",
        message, "[mission-time-demo] " .. message)
    net.dostring_in("mission", string.format("a_do_script(%q)", script))
    self.lastSecond = second
    self.ticks = self.ticks + 1
end

_G[name] = nextState
log.info("[mission-time-demo] logic generation=" .. nextState.generation)
