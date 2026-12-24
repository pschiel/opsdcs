---@meta

--- Built-in night-vision-goggles device without own methods.
---@class avNightVisionGoggles: avDevice
avNightVisionGoggles = {}

--- Initial brightness, read when the cockpit loads; example 0.5.
---@type number|nil
brightness = nil

-- Creator example:
-- creators[devices.NVG] = {
--     "avNightVisionGoggles",
--     LockOn_Options.script_path .. "HELMET/NVG.lua",
-- }
--
-- Minimal NVG.lua:
-- brightness = 0.5
-- need_to_be_closed = true

--- Same as avNightVisionGoggles, plus a switch-on warm-up: the image starts black and
--- reaches full brightness after about 1 s. Switch-off is instant.
--- Creator: creators[devices.X] = {"avNightVisionGogglesV2"}, or with the same device script.
---@class avNightVisionGogglesV2: avNightVisionGoggles
avNightVisionGogglesV2 = {}
