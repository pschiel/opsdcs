-- Helpers of the TV pages (Pages/*.lua), loaded by TV_pages.lua after SetScale(FOV). Coordinates in page units:
-- x = -1 (left) to 1 (right), y = -tv.aspect (bottom) to tv.aspect (top).
local tv = {}
tv.aspect = GetAspect()
tv.textures = LockOn_Options.script_path .. "../Resources/IndicationTextures/"
-- Atari-style text screen with the CRT effects: Displays/Common/text_screen.lua
tv.new_screen = dofile(LockOn_Options.script_path .. "Displays/Common/text_screen.lua")

-- Shows element only while parameter is value (default: TV_CHANNEL is channel).
function tv.on_channel(element, channel, parameter)
    element.element_params = { parameter or "TV_CHANNEL" }
    element.controllers = { { "parameter_in_range", 0, channel - 0.1, channel + 0.1 } }
    Add(element)
end

-- Full-page textured picture on a channel.
function tv.picture(name, material, channel, parameter)
    local element = CreateElement "ceTexPoly"
    element.name = name
    element.material = material
    element.vertices = { { -1, tv.aspect }, { 1, tv.aspect }, { 1, -tv.aspect }, { -1, -tv.aspect } }
    element.indices = { 0, 1, 2, 2, 3, 0 }
    element.tex_coords = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
    tv.on_channel(element, channel, parameter)
end

return tv
