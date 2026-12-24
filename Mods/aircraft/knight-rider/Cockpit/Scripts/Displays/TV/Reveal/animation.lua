-- Timing of the checkerboard reveal (the cells: Reveal/overlay.lua), for one TV. Systems/Center_Console.lua makes one
-- per TV and calls update(now) every frame.
--   start_in(delay): black at once; after delay seconds the black shrinks away (IN_TIME) with tv-checker-in
--   start_out(): the page shrinks away into black (OUT_TIME) with tv-checker-out; done() is true when it is black
--   stop(): overlay off
-- Writes <TV param>_REVEAL_MODE (1 = in, 2 = out, 0 = off) and <TV param>_REVEAL (progress 1 .. 0).
local IN_TIME, OUT_TIME = 0.77, 0.82 -- s, the lengths of tv-checker-in.ogg and tv-checker-out.ogg

local M = {}

-- name: the TV's parameter name (KITT_TV_LEFT); sounds: { in = sound, out = sound }
function M.new(name, sounds)
    local mode_param = get_param_handle(name .. "_REVEAL_MODE")
    local progress_param = get_param_handle(name .. "_REVEAL")
    mode_param:set(0)
    progress_param:set(1)
    local self = { mode = 0, start = 0, sounded = false }

    function self.start_in(delay)
        self.mode, self.start, self.sounded = 1, get_model_time() + (delay or 0), false
    end

    function self.start_out()
        self.mode, self.start, self.sounded = 2, get_model_time(), false
    end

    function self.stop() self.mode = 0 end

    function self.running() return self.mode ~= 0 end

    function self.done() return self.mode == 2 and get_model_time() - self.start >= OUT_TIME end

    function self.update(now)
        local progress = 1
        if self.mode ~= 0 and now >= self.start then
            if not self.sounded then
                self.sounded = true
                local sound = sounds[self.mode == 1 and "in" or "out"]
                if sound then sound:play_once() end
            end
            progress = math.max(0, 1 - (now - self.start) / (self.mode == 1 and IN_TIME or OUT_TIME))
            if self.mode == 1 and progress == 0 then self.mode = 0 end -- revealed: overlay off
        end
        mode_param:set(self.mode)
        progress_param:set(progress)
    end

    return self
end

return M
