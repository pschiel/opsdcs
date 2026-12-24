-- Class: avLuaDevice
-- TV: power, channel selector and the old-tube effects for the screen page.
-- FULL-ON VOL (PNT_TV_Power) toggles power on each press and drives the red LED.
-- The channel dial selects the page (channels: indicator/TV_page_list.lua; 0 = static). Browser and discord show
-- static until a window frame is live (CAPTURE_LIVE from the EFM DLL).
-- The native map and camera only render while their channel is shown and the TV is on.
-- Static shows random frames (TV_NOISE_FRAME) and loops the static hiss.
local device = GetSelf()
local main_panel = GetDevice(0)
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local cmd = device_commands.TV

-- TV/Atari mounts sway at start (above 0.001, Systems/Carpet_Animation.lua); one wheel step (0.1) down reaches 0,
-- which holds them.
local INITIAL_CONTRAST = 0.01
-- Channel numbers by name: the position in indicator/TV_page_list.lua; 0 = static.
local CHANNEL = { static = 0 }
for channel, name in ipairs(dofile(LockOn_Options.script_path .. "Displays/TV/indicator/TV_page_list.lua")) do
    CHANNEL[name] = channel
end
local capture_live = get_param_handle("CAPTURE_LIVE") -- EFM DLL: 1 while a window frame shows
local function is_capture_channel(selected)
    return selected == CHANNEL.discord or selected == CHANNEL.browser
end
-- Window capture channels show static until their window capture delivers a frame.
local function is_noise_channel(selected)
    return selected == CHANNEL.static or (is_capture_channel(selected) and capture_live:get() < 0.5)
end

-- Bouncing DVD logo: position 0..1 across the free travel on each
-- axis, a new color on every wall hit (indicator/TV_dvd.lua).
local DVD = dofile(LockOn_Options.script_path .. "Displays/TV/indicator/TV_dvd.lua")
local dvd_x = get_param_handle("TV_DVD_X")
local dvd_y = get_param_handle("TV_DVD_Y")
local dvd_color = get_param_handle("TV_DVD_COLOR")
local dvd = {
    x = 0.37, y = 0.12, dx = 1, dy = 1, color = 0,
    rate_x = DVD.speed / (2 - DVD.width),
    rate_y = DVD.speed / (2 * DVD.aspect - DVD.height),
}

-- Advances one axis; returns the new position, direction and whether it bounced.
local function bounce(position, direction, step)
    position = position + direction * step
    if position >= 1 then return 2 - position, -1, true end
    if position <= 0 then return -position, 1, true end
    return position, direction, false
end

local function update_dvd(dt)
    local hit_x, hit_y
    dvd.x, dvd.dx, hit_x = bounce(dvd.x, dvd.dx, dvd.rate_x * dt)
    dvd.y, dvd.dy, hit_y = bounce(dvd.y, dvd.dy, dvd.rate_y * dt)
    if hit_x or hit_y then
        dvd.color = (dvd.color + math.random(1, #DVD.colors - 1)) % #DVD.colors
    end
    dvd_x:set(dvd.x)
    dvd_y:set(dvd.y)
    dvd_color:set(dvd.color)
end
-- Aircraft-local mounts (x forward, y up, z right), angles and FOV in degrees.
-- flir = true renders the FLIR technique (CAM_FLIR) instead of the TV scene.
local CAMERA_PRESETS = {
    [CHANNEL.flir_camera] = { x = 2.0, y = -1.0, z = 0.0, pitch = 30.0, yaw = 0.0, fov = 10.0, flir = true },
    [CHANNEL.forward_camera] = { x = 4.5, y = 0.0, z = 0.0, pitch = 0.0, yaw = 0.0, fov = 65.0 },
    -- World pose captured from /camera-position, in DCS x/y/z and degrees.
    [CHANNEL.fixed_camera] = {
        world = true, x = -317807.62909774, y = 39.893193779395, z = 636605.68565658,
        forward = { -0.64398351045229, -0.12313619424837, -0.75506470976438 },
        up = { -0.079905779104779, 0.99238978111729, -0.093688786947156 },
        right = { 0.76085498272089, 0.0, -0.64892194851831 },
        fov = 41.337993621826,
    },
}
local NOISE_FRAMES = 64 -- 16 atlas cells x 4 mirrorings (indicator/Pages/static.lua)
-- Screen centre in cockpit coordinates relative to the cockpit EDM origin
-- (Views.lua CockpitLocalPoint): x forward, y up, z right.
local SCREEN_POSITION = { 0.38, -0.85, 1.217 }
local UPDATE_STEP = 0.03
local ROLL_PERIOD = 7.0 -- seconds for the bright band to travel down the screen
local power = get_param_handle("TV_POWER")
local flicker = get_param_handle("TV_FLICKER") -- opacity of a black layer over the picture
local roll = get_param_handle("TV_ROLL")       -- band position 0..1, top to bottom
local contrast = get_param_handle("TV_CONTRAST")   -- CONTRAST knob 0..1
local fine_tune = get_param_handle("TV_FINE_TUNE") -- lower dial 0..1
local channel = get_param_handle("TV_CHANNEL")     -- upper dial 0..9
local capture_source = get_param_handle("CAPTURE_SOURCE") -- 0 pattern, 1 Discord, 2 Browser
local capture_visible = get_param_handle("TV_CAPTURE_VISIBLE") -- one hooked TV element for both channels
local map_active = get_param_handle("MAP_ACTIVE") -- read by FlyingCarpet::avMap
local cam_active = get_param_handle("CAM_ACTIVE") -- read by FlyingCarpet::avCamera
local cam_world_fixed = get_param_handle("CAM_WORLD_FIXED")
local cam_flir = get_param_handle("CAM_FLIR")
local world_position = {
    x = get_param_handle("CAM_WORLD_X"),
    y = get_param_handle("CAM_WORLD_Y"),
    z = get_param_handle("CAM_WORLD_Z"),
}
local world_axes = {
    forward = { get_param_handle("CAM_WORLD_FORWARD_X"), get_param_handle("CAM_WORLD_FORWARD_Y"), get_param_handle("CAM_WORLD_FORWARD_Z") },
    up = { get_param_handle("CAM_WORLD_UP_X"), get_param_handle("CAM_WORLD_UP_Y"), get_param_handle("CAM_WORLD_UP_Z") },
    right = { get_param_handle("CAM_WORLD_RIGHT_X"), get_param_handle("CAM_WORLD_RIGHT_Y"), get_param_handle("CAM_WORLD_RIGHT_Z") },
}
local camera_params = {
    x = get_param_handle("CAM_POS_X"),
    y = get_param_handle("CAM_POS_Y"),
    z = get_param_handle("CAM_POS_Z"),
    pitch = get_param_handle("CAM_PITCH_DEG"),
    yaw = get_param_handle("CAM_YAW_DEG"),
    fov = get_param_handle("CAM_FOV_DEG"),
}
local noise_frame = get_param_handle("TV_NOISE_FRAME") -- static atlas frame 0..63
local noise_active = get_param_handle("TV_NOISE_ACTIVE") -- static image gate (power is masked separately)
local pressed = false
local static_sound
local static_playing = false

local function set_camera_preset(preset)
    if preset.world then
        world_position.x:set(preset.x)
        world_position.y:set(preset.y)
        world_position.z:set(preset.z)
        for _, axis in ipairs({ "forward", "up", "right" }) do
            for i, handle in ipairs(world_axes[axis]) do handle:set(preset[axis][i]) end
        end
        camera_params.fov:set(preset.fov)
    else
        for name, handle in pairs(camera_params) do handle:set(preset[name]) end
    end
    cam_world_fixed:set(preset.world and 1 or 0)
    cam_flir:set(preset.flir and 1 or 0)
end

device:listen_command(cmd.POWER)
device:listen_command(cmd.CONTRAST)
device:listen_command(cmd.FINE_TUNE)
device:listen_command(cmd.CHANNEL)
make_default_activity(UPDATE_STEP)

-- Static picture and hiss; channels 8/9 change with capture availability.
local function update_noise()
    local noise = is_noise_channel(channel:get())
    noise_active:set(noise and 1 or 0)
    local hiss = power:get() > 0.5 and noise
    if static_sound and hiss ~= static_playing then
        if hiss then static_sound:play_continue() else static_sound:stop() end
        static_playing = hiss
    end
    return noise
end

-- Enables the picture source and sound of the current channel.
local function update_sources()
    local on = power:get() > 0.5
    local selected = channel:get()
    capture_source:set(selected == CHANNEL.discord and 1 or (selected == CHANNEL.browser and 2 or 0))
    capture_visible:set(is_capture_channel(selected) and 1 or 0)
    map_active:set((on and selected == CHANNEL.moving_map) and 1 or 0)
    local preset = CAMERA_PRESETS[selected]
    if preset then set_camera_preset(preset) end
    cam_active:set((on and preset ~= nil) and 1 or 0)
    update_noise()
end

local function set_power(on)
    power:set(on and 1 or 0)
    main_panel:set_argument_value(arguments.TV.LED, on and 1 or 0)
    update_sources()
end

function post_initialize()
    local host = create_sound_host("TV_SET", "3D", SCREEN_POSITION[1], SCREEN_POSITION[2], SCREEN_POSITION[3])
    static_sound = host:create_sound("FlyingCarpet/TVStaticNoise")
    capture_source:set(0) -- channel selection sets the capture source
    set_camera_preset(CAMERA_PRESETS[CHANNEL.flir_camera])
    local fixed = CAMERA_PRESETS[CHANNEL.fixed_camera]
    world_position.x:set(fixed.x)
    world_position.y:set(fixed.y)
    world_position.z:set(fixed.z)
    for _, axis in ipairs({ "forward", "up", "right" }) do
        for i, handle in ipairs(world_axes[axis]) do handle:set(fixed[axis][i]) end
    end
    cam_world_fixed:set(0)
    set_power(false) -- the TV starts switched off
    contrast:set(INITIAL_CONTRAST)
    main_panel:set_argument_value(arguments.TV.CONTRAST, INITIAL_CONTRAST)
end

function SetCommand(command, value)
    if command == cmd.CONTRAST then
        contrast:set(value)
        return
    elseif command == cmd.FINE_TUNE then
        fine_tune:set(value)
        return
    elseif command == cmd.CHANNEL then
        channel:set(math.floor(value * 10 + 0.5) % 10)
        update_sources()
        return
    end
    if command ~= cmd.POWER then return end
    local down = value > 0.5
    if down and not pressed then
        set_power(power:get() < 0.5)
    end
    pressed = down
end

-- Tube flicker: a few percent of random dimming with rare deeper dips.
function update()
    local dim = 0.02 + math.random() * 0.04
    if math.random() < 0.01 then dim = dim + 0.12 end
    flicker:set(dim)
    roll:set((roll:get() + UPDATE_STEP / ROLL_PERIOD) % 1)
    if channel:get() == CHANNEL.dvd then update_dvd(UPDATE_STEP) end
    if update_noise() then
        -- A different frame every update: repeating one looks like the static froze.
        local frame = math.random(0, NOISE_FRAMES - 2)
        if frame >= noise_frame:get() then frame = frame + 1 end
        noise_frame:set(frame)
    end
end

need_to_be_closed = false
