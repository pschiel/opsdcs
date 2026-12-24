-- Bouncing DVD logo: one tinted copy per color, gated by TV_DVD_COLOR. The quad sits in the top-left corner;
-- TV_DVD_X/Y (0..1, device/TV.lua) move it across the remaining travel. Move offsets are metres (page units x
-- GetScale()). Sizes and colors: TV_dvd.lua.
return function(channel, tv)
    local dvd = dofile(LockOn_Options.script_path .. "Displays/TV/indicator/TV_dvd.lua")
    local travel_x = (2 - dvd.width) * GetScale()
    local travel_y = (2 * tv.aspect - dvd.height) * GetScale()
    for index, color in ipairs(dvd.colors) do
        local logo = CreateElement "ceTexPoly"
        logo.name = "tv_channel_dvd_" .. index
        logo.material = MakeMaterial(tv.textures .. "tv_dvd_logo.png", color)
        logo.vertices = { { -1, tv.aspect }, { -1 + dvd.width, tv.aspect },
            { -1 + dvd.width, tv.aspect - dvd.height }, { -1, tv.aspect - dvd.height } }
        logo.indices = { 0, 1, 2, 2, 3, 0 }
        logo.tex_coords = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
        logo.element_params = { "TV_CHANNEL", "TV_DVD_COLOR", "TV_DVD_X", "TV_DVD_Y" }
        logo.controllers = {
            { "parameter_in_range", 0, channel - 0.1, channel + 0.1 },
            { "parameter_in_range", 1, index - 1.1, index - 0.9 },
            { "move_left_right_using_parameter", 2, travel_x },
            { "move_up_down_using_parameter", 3, -travel_y },
        }
        Add(logo)
    end
end
