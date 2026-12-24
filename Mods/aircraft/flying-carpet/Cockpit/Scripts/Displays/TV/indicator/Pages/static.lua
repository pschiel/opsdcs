-- Static, a layer over every channel, not a channel page: shown while TV_NOISE_ACTIVE (device/TV.lua: channel 0, and
-- 8/9 until a window frame is live). One cell of a 4 x 4 atlas at a time, also mirrored horizontally, vertically or
-- both, so 16 cells give 64 distinct frames. TV_NOISE_FRAME picks the frame: cell = frame % 16, mirroring =
-- floor(frame / 16) (bit 0 horizontal, bit 1 vertical). State 0 uses tex_coords; states 1..63 use state_tex_coords.
-- Atlas: Cockpit/Resources/IndicationTextures/build_tv_noise.py.
local CELLS = 4

local function cell_uv(frame)
    local cells = CELLS * CELLS
    local cell = frame % cells
    local mirror = math.floor(frame / cells)
    local size = 1 / CELLS
    local u0 = (cell % CELLS) * size
    local v0 = math.floor(cell / CELLS) * size
    local u1, v1 = u0 + size, v0 + size
    if mirror % 2 == 1 then u0, u1 = u1, u0 end
    if mirror >= 2 then v0, v1 = v1, v0 end
    return { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }
end

return function(tv)
    local noise = CreateElement "ceTexPoly"
    noise.name = "tv_channel_noise"
    noise.material = MakeMaterial(tv.textures .. "tv_noise.png", { 255, 255, 255, 255 })
    noise.vertices = { { -1, tv.aspect }, { 1, tv.aspect }, { 1, -tv.aspect }, { -1, -tv.aspect } }
    noise.indices = { 0, 1, 2, 2, 3, 0 }
    noise.tex_coords = cell_uv(0)
    local states = {}
    for frame = 1, 4 * CELLS * CELLS - 1 do states[frame] = cell_uv(frame) end
    noise.state_tex_coords = states
    noise.element_params = { "TV_NOISE_ACTIVE", "TV_NOISE_FRAME" }
    noise.controllers = {
        { "parameter_in_range", 0, 0.9, 1.1 },
        { "change_texture_state_using_parameter", 1 },
    }
    Add(noise)
end
