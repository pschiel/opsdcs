-- Class: avLuaDevice
-- Center console: the keypad (CODING SPACEMAP), MODE, SET, SYST, INIT, the green and red columns, and which page each
-- TV shows. With power, the buttons and keys glow dim and the keypad has its backlight; a button or key is lit while it
-- is pressed.
-- Active TV (SOI): D (green column) selects the left TV, D1 (red column) the right one; its button stays lit. MODE,
-- SYST and the keypad work on the active TV.
--   C, B, ?, A (left TV) and C1, B1, ?1, R1 (right TV): page presets (PRESETS). SET, then one of them: stores the page
--   that its TV shows on it, for this session.
--   MODE: the next page. SYST: the debug page (Displays/TV/Pages/debug.lua). INIT: both TVs to INIT_PAGES (map left,
--   camera 1 right).
-- Keypad input (ENTRY): a command key, then a number, then OK; CL cancels. # <page> OK: page by its number
-- (Displays/TV/TV_page_list.lua). On a camera page: X, Y, Z <metres> OK: camera position; B, C <percent> OK: brightness,
-- contrast. Without an input, on a camera page (Common/camera.lua): arrows turn it (chase mode: flies around KITT,
-- higher or lower) while held, + and - zoom in and out, the ring goes back to its preset, A switches color and black
-- and white. On the Trajectory Guide, + and - step the angle (Displays/TV/Trajectory/guide.lua) and OK (without an
-- input) switches the TV to black (page 0). On the radar page, + and - zoom in and out (Displays/TV/Radar/scope.lua).
-- On the map page, + and - zoom, the arrows and N, E, S, W move the map, the ring centres it on KITT
-- (Displays/Moving_Map/control.lua); OK plans a route over the roads to the centre of the map, CL clears it
-- (Displays/Moving_Map/route.lua), A plans one to the nearest airbase, B to the next further one; KITT says so
-- (Voice.lua). The guidance along it
-- runs here too (Displays/Moving_Map/guidance.lua).
-- On the music page, the up and down arrows select a song, OK plays it, + and - set the volume, N and E switch to the
-- previous and next playlist (Systems/Music_Player.lua).
-- On the params page (Displays/TV/Params/params.lua), up and down select a tuning value, right and left step it by +1
-- and -1, W and S by +10 and -10, the ring sets its default, E and N switch to the next and previous category.
-- The buttons and keys play DTMF tones (BUTTON_TONES, KEY_TONES; the arrows are silent); OK plays * when the input
-- gave no result.
-- TRAJECTORY GUIDE on the roof console (Roof_Console.lua sends TRAJECTORY_GUIDE): the active TV shows that page. DATA
-- (MUSIC_PAGE): the music page.
--   KITT_TV_LEFT, KITT_TV_RIGHT: page of each TV, 0 = black (start). When the power comes on, the TVs show their TV_TEST
--   page for TV_TEST_TIME, then 0.
--   KITT_TV_LEFT_PAGE, KITT_TV_RIGHT_PAGE: the page shown, 0 without power
--   KITT_TV_LEFT_ZOOM, KITT_TV_RIGHT_ZOOM: 0 to 1 in ZOOM_TIME when a TV starts showing a page of ZOOM_PAGES, else 1
--   KITT_TV_SOI: 1 = left TV active, 2 = right TV
--   KITT_CAM<n>_ACTIVE (cameras 1 to 3): 1 while a TV shows that camera's page
-- While a TV shows the wireframe page, it computes KITT's rotating wireframe (Displays/TV/Wireframe/projection.lua);
-- while one shows the radar page, the sweep and the dots of the radar scope (Displays/TV/Radar/scope.lua).
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")
local camera = dofile(LockOn_Options.script_path .. "Common/camera.lua")

-- Pages: number by name, the position in Displays/TV/TV_page_list.lua
local PAGE_LIST = dofile(LockOn_Options.script_path .. "Displays/TV/TV_page_list.lua")
local PAGE = {}
for number, name in ipairs(PAGE_LIST) do PAGE[name] = number end
-- Power-up of the TVs: when the power comes on, each shows this page for TV_TEST_TIME seconds, then 0
local TV_TEST = { LEFT = PAGE.laser, RIGHT = PAGE.grid }
local TV_TEST_TIME = 2.0
-- Pages that zoom in when a TV starts showing them (PASSIVE LASER RESTRAINT), in ZOOM_TIME seconds
local ZOOM_PAGES = { [PAGE.laser] = true }
local ZOOM_TIME = 1.0
local wireframe = dofile(LockOn_Options.script_path .. "Displays/TV/Wireframe/projection.lua")
local radar_scope = dofile(LockOn_Options.script_path .. "Displays/TV/Radar/scope.lua")
local map_control = dofile(LockOn_Options.script_path .. "Displays/Moving_Map/control.lua")
local map_route = dofile(LockOn_Options.script_path .. "Displays/Moving_Map/route.lua")(map_control)
local guidance = dofile(LockOn_Options.script_path .. "Displays/Moving_Map/guidance.lua")(map_route)
-- Pages with the checkerboard reveal (Displays/TV/Reveal/): entering one, the TV goes black at once and reveals the
-- page delay seconds later; leaving one, the page shrinks away into black first, then the next page comes
local REVEAL_PAGES = { [PAGE.bars] = { delay = 1.0 }, [PAGE.trajectory] = { delay = 0.5 } }
local reveal = dofile(LockOn_Options.script_path .. "Displays/TV/Reveal/animation.lua")
local REVEAL_SOUND_AT = { 0.7, -0.15, 0.385 } -- metres from the driver's eyes (forward, up, right): the TVs
local trajectory = dofile(LockOn_Options.script_path .. "Displays/TV/Trajectory/guide.lua")
local params_page = dofile(LockOn_Options.script_path .. "Displays/TV/Params/params.lua")
-- Camera pages: [page] = camera number
local CAMERA_PAGES = { [PAGE.camera1] = 1, [PAGE.camera2] = 2, [PAGE.camera3] = 3 }

-- Camera control while a key is held, per second
local TURN_RATE = 40    -- degrees: camera on the car, pan and tilt
local ORBIT_RATE = 60   -- degrees: chase mode, around KITT
local CLIMB_RATE = 15   -- metres: chase mode, higher or lower
local ZOOM_RATE = 1.0   -- the field of view shrinks or grows by e^(ZOOM_RATE x seconds)
local FOV_MIN, FOV_MAX = 5, 120
local HEIGHT_MAX = 300

local BUTTONS = device_commands.CENTER_CONSOLE.BUTTONS
local KEYS = device_commands.CENTER_CONSOLE.KEYS
local BUTTON_NAME, KEY_NAME = {}, {} -- [command] = name
for name, command in pairs(BUTTONS) do BUTTON_NAME[command] = name end
for name, command in pairs(KEYS) do KEY_NAME[command] = name end

-- Each TV: the page that is selected, the one it shows, its zoom (0..1), and the button that makes it active
local TVS = {}
for index, side in ipairs({ "LEFT", "RIGHT" }) do
    local name = "KITT_TV_" .. side
    TVS[side] = { index = index, selected = get_param_handle(name), shown = get_param_handle(name .. "_PAGE"),
        zoom = get_param_handle(name .. "_ZOOM"), page = 0, zoom_since = nil, soi_button = index == 1 and "D" or "D1" }
    TVS[side].selected:set(0)
end
local soi_param = get_param_handle("KITT_TV_SOI")

-- INIT: both TVs at once
local INIT_PAGES = { LEFT = PAGE.map, RIGHT = PAGE.camera1 }

-- Page presets: [button] = its TV and its page (nil = empty), for this session
local PRESETS = {
    C = { tv = "LEFT", page = PAGE.map }, B = { tv = "LEFT", page = PAGE.camera1 },
    QUESTION = { tv = "LEFT", page = PAGE.radar }, A = { tv = "LEFT", page = 0 },
    C1 = { tv = "RIGHT", page = PAGE.map }, B1 = { tv = "RIGHT", page = PAGE.camera2 },
    QUESTION_1 = { tv = "RIGHT", page = PAGE.radar }, R1 = { tv = "RIGHT", page = 0 }, -- A, R1: black (page 0)
}
-- Tones (Sounds/sdef/KITT/DTMF, dtmf_<tone>_norm; star = *, hash = #). A DTMF tone has the low pitch of its row and
-- the high pitch of its column on a phone pad (1 2 3 A / 4 5 6 B / 7 8 9 C / * 0 # D): keys that belong together get
-- tones of one row, in different columns. OK plays OK_TONE when the input gave a result, else ERROR_TONE.
local BUTTON_TONES = { D = "1", C = "2", B = "3", QUESTION = "5", A = "6", D1 = "1", C1 = "2", B1 = "3",
    QUESTION_1 = "5", R1 = "6", MODE = "7", SET = "8", SYST = "9", INIT = "0" }
local KEY_TONES = { ["0"] = "0", ["1"] = "1", ["2"] = "2", ["3"] = "3", ["4"] = "4", ["5"] = "5", ["6"] = "6",
    ["7"] = "7", ["8"] = "8", ["9"] = "9", HASH = "hash", DOT = "5", PLUS = "2", MINUS = "1", CLEAR = "C",
    X = "1", Y = "2", Z = "3", N = "4", E = "5", S = "6", W = "B",
    CENTER = "0", A = "A", B = "B", C = "C", D = "D" } -- the arrows are silent (held to move a camera)
local OK_TONE, ERROR_TONE = "1", "star"
local TONES_AT = { 0.5, -0.45, 0.385 } -- metres from the driver's eyes (forward, up, right): the center console

-- Keypad input: the command keys and what OK does with the number
local ENTRY_KEYS = { HASH = "page", X = "POS_X", Y = "POS_Y", Z = "POS_Z", B = "BRIGHTNESS", C = "CONTRAST" }
local ENTRY_CHARACTERS = { ["0"] = "0", ["1"] = "1", ["2"] = "2", ["3"] = "3", ["4"] = "4", ["5"] = "5", ["6"] = "6",
    ["7"] = "7", ["8"] = "8", ["9"] = "9", DOT = ".", MINUS = "-" }

local power = false
local test_until = nil   -- model time when the TV power-up ends, nil = none running
local soi = "LEFT"
local set_armed = false  -- SET was pressed: the next preset button stores its TV's page
local entry = nil        -- { command, text } while a keypad input runs
local pressed = {}       -- [button name] = true while pressed
local held = {}          -- [key name] = true while pressed
local sounds = {}        -- [tone] = its sound
local last_time = get_model_time()

local function play(tone)
    if tone and sounds[tone] then sounds[tone]:play_once() end
end

local function lights_of_buttons()
    if not power then return end
    local light = lights.CENTER_CONSOLE
    for name, argument in pairs(arguments.CENTER_CONSOLE.BUTTON_LIGHTS) do
        local lit = pressed[name] or name == TVS[soi].soi_button or (name == "SET" and set_armed)
        tools.set(argument, lit and light.BUTTON or light.BUTTON_DIM)
    end
end

-- Music page: keys and the command (and value) for the music player (Music_Player.lua)
local MUSIC_KEYS = { UP = { device_commands.MUSIC_PLAYER.SELECT, -1 }, DOWN = { device_commands.MUSIC_PLAYER.SELECT, 1 },
    PLUS = { device_commands.MUSIC_PLAYER.VOLUME, 1 }, MINUS = { device_commands.MUSIC_PLAYER.VOLUME, -1 },
    N = { device_commands.MUSIC_PLAYER.PLAYLIST, -1 }, E = { device_commands.MUSIC_PLAYER.PLAYLIST, 1 } }
-- KITT's voice (Voice.lua): a line about a new route
local route_airbase = get_param_handle("KITT_VOICE_ROUTE_AIRBASE") -- name of the airbase for ROUTE_TO_AIRBASE
local function voice(command)
    local device = GetDevice(devices.VOICE)
    if device then device:SetCommand(command, 1) end
end

local function music(command, value)
    local player = GetDevice(devices.MUSIC_PLAYER)
    if player then player:SetCommand(command, value) end
end

local function show(side, page)
    test_until = nil -- ends the power-up of the TVs
    TVS[side].selected:set(page)
end

-- Camera number on the active TV, or nil
local function soi_camera()
    return CAMERA_PAGES[TVS[soi].page]
end

-- The input: OK runs it. True when it gave a result.
local function run_entry(input)
    local command, value = input.command, tonumber(input.text)
    if not value then return false end
    if command == "page" then
        if value ~= math.floor(value) or value < 0 or value > #PAGE_LIST then return false end
        show(soi, value)
        return true
    end
    local number = soi_camera()
    if not number then return false end
    if command == "BRIGHTNESS" or command == "CONTRAST" then
        camera.param(number, command):set(math.max(0, math.min(1, value / 100)))
    else
        camera.param(number, command):set(value)
    end
    return true
end

local function button(name)
    local preset = PRESETS[name]
    if set_armed then
        set_armed = false
        if preset then
            preset.page = TVS[preset.tv].page
            return
        end
        if name == "SET" then return end -- pressed again: cancelled
    end
    if name == "D" then
        soi = "LEFT"
    elseif name == "D1" then
        soi = "RIGHT"
    elseif preset then
        if preset.page then show(preset.tv, preset.page) end
    elseif name == "MODE" then
        show(soi, TVS[soi].page % #PAGE_LIST + 1)
    elseif name == "SET" then
        set_armed = true
    elseif name == "SYST" then
        show(soi, PAGE.debug)
    elseif name == "INIT" then
        for side, page in pairs(INIT_PAGES) do show(side, page) end
    end
end

local function key(name)
    set_armed = false
    if name == "OK" then
        local input = entry
        entry = nil
        if not input and TVS[soi].page == PAGE.map then -- a route to the centre of the map
            local planned = map_route.set()
            play(planned and OK_TONE or ERROR_TONE)
            if planned then voice(device_commands.VOICE.PLOT_COURSE) end
            return
        end
        if not input and TVS[soi].page == PAGE.music then -- plays the selected song
            music(device_commands.MUSIC_PLAYER.PLAY_SELECTED, 1)
            play(OK_TONE)
            return
        end
        if not input and TVS[soi].page == PAGE.trajectory then -- closes the Trajectory Guide: black page
            show(soi, 0)
            play(OK_TONE)
            return
        end
        play(input and run_entry(input) and OK_TONE or ERROR_TONE)
        return
    end
    play(KEY_TONES[name])
    if entry then
        if ENTRY_CHARACTERS[name] then
            entry.text = entry.text .. ENTRY_CHARACTERS[name]
            return
        elseif name == "CLEAR" then
            entry = nil
            return
        end
    end
    -- Map page: A to the nearest airbase, B to the next further one (before the entry keys: on the map B is no entry)
    if TVS[soi].page == PAGE.map and (name == "A" or name == "B") then
        local airbase = map_route.airbase(name == "B")
        if airbase then
            route_airbase:set(airbase ~= "" and airbase or " ")
            voice(device_commands.VOICE.ROUTE_TO_AIRBASE)
        else
            play(ERROR_TONE)
        end
        return
    end
    if ENTRY_KEYS[name] then
        entry = { command = ENTRY_KEYS[name], text = "" }
        return
    end
    if TVS[soi].page == PAGE.trajectory and (name == "PLUS" or name == "MINUS") then
        trajectory.step(name == "PLUS" and 1 or -1)
        return
    end
    if TVS[soi].page == PAGE.radar and (name == "PLUS" or name == "MINUS") then
        radar_scope.zoom(name == "PLUS" and -1 or 1) -- + zooms in: a shorter range
        return
    end
    if TVS[soi].page == PAGE.map and name == "CLEAR" then
        map_route.clear()
        return
    end

    if TVS[soi].page == PAGE.map and map_control.key(name) then return end
    if TVS[soi].page == PAGE.music and MUSIC_KEYS[name] then
        music(MUSIC_KEYS[name][1], MUSIC_KEYS[name][2])
        return
    end
    if TVS[soi].page == PAGE.params and params_page.key(name) then return end
    local number = soi_camera()
    if not number then return end
    if name == "CENTER" then
        camera.reset(number)
    elseif name == "A" then
        camera.param(number, "COLOR"):set(camera.get(number, "COLOR") > 0.5 and 0 or 1)
    end
end

-- The held keys move the camera of the active TV
local function move_camera(dt)
    local number = soi_camera()
    if not number or entry then return end
    local x = (held.RIGHT and 1 or 0) - (held.LEFT and 1 or 0)
    local y = (held.UP and 1 or 0) - (held.DOWN and 1 or 0)
    local zoom = (held.PLUS and 1 or 0) - (held.MINUS and 1 or 0)
    if camera.chasing(number) then
        if x ~= 0 then camera.param(number, "CHASE_YAW"):set((camera.get(number, "CHASE_YAW") + x * ORBIT_RATE * dt) % 360) end
        if y ~= 0 then camera.change(number, "CHASE_HEIGHT", y * CLIMB_RATE * dt, 0, HEIGHT_MAX) end
    else
        if x ~= 0 then camera.param(number, "YAW"):set((camera.get(number, "YAW") + x * TURN_RATE * dt) % 360) end
        if y ~= 0 then camera.change(number, "PITCH", -y * TURN_RATE * dt, -89, 89) end
    end
    if zoom ~= 0 then
        local fov = camera.get(number, "FOV") * math.exp(-zoom * ZOOM_RATE * dt)
        camera.param(number, "FOV"):set(math.max(FOV_MIN, math.min(FOV_MAX, fov)))
    end
end

function post_initialize()
    params_page.start() -- every device has written its start values by now
    local tv_host = create_sound_host("KITT_TV_REVEAL", "3D", REVEAL_SOUND_AT[1], REVEAL_SOUND_AT[2], REVEAL_SOUND_AT[3])
    local reveal_sounds = { ["in"] = tv_host:create_sound("KITT/tv-checker-in"),
        out = tv_host:create_sound("KITT/tv-checker-out") }
    for side, tv in pairs(TVS) do tv.reveal = reveal.new("KITT_TV_" .. side, reveal_sounds) end
    local host = create_sound_host("KITT_CENTER_TONES", "3D", TONES_AT[1], TONES_AT[2], TONES_AT[3])
    for _, tones in ipairs({ BUTTON_TONES, KEY_TONES, { OK_TONE, ERROR_TONE } }) do
        for _, tone in pairs(tones) do
            if not sounds[tone] then sounds[tone] = host:create_sound("KITT/DTMF/dtmf_" .. tone .. "_norm") end
        end
    end
end

function SetCommand(command, value)
    if command == device_commands.POWER then
        power = value > 0
        set_armed, entry, pressed, held = false, nil, {}, {}
        -- TV power-up: the test pages now, back to 0 in update()
        test_until = power and get_model_time() + TV_TEST_TIME or nil
        for side, tv in pairs(TVS) do tv.selected:set(power and TV_TEST[side] or 0) end
        tools.set(arguments.CENTER_CONSOLE.BUTTON_LIGHTS, power and lights.CENTER_CONSOLE.BUTTON_DIM or 0)
        tools.set(arguments.CENTER_CONSOLE.KEY_LIGHTS, power and lights.CENTER_CONSOLE.KEY_DIM or 0)
        tools.set(arguments.CENTER_CONSOLE.KEYPAD, power and lights.CENTER_CONSOLE.KEYPAD or 0)
        lights_of_buttons()
    elseif command == device_commands.CENTER_CONSOLE.TRAJECTORY_GUIDE and power then
        show(soi, PAGE.trajectory)
    elseif command == device_commands.CENTER_CONSOLE.MUSIC_PAGE and power then
        show(soi, PAGE.music)
    elseif BUTTON_NAME[command] and power then
        local name = BUTTON_NAME[command]
        pressed[name] = value > 0 or nil
        if value > 0 then
            play(BUTTON_TONES[name])
            button(name)
        end
        lights_of_buttons()
    elseif KEY_NAME[command] and power then
        local name = KEY_NAME[command]
        local light = lights.CENTER_CONSOLE
        tools.set(arguments.CENTER_CONSOLE.KEY_LIGHTS[name], value > 0 and light.KEY or light.KEY_DIM)
        held[name] = value > 0 or nil
        if value > 0 then
            key(name)
            lights_of_buttons() -- a key cancels SET
        end
    end
end

-- The TVs show the selected page while there is power; Export can select it at any time. Every frame for the zoom
-- and the camera keys.
make_default_activity(0.012)

function update()
    local now = get_model_time()
    local dt = math.min(0.1, now - last_time)
    last_time = now
    if test_until and now >= test_until then
        test_until = nil
        for _, tv in pairs(TVS) do tv.selected:set(0) end
    end
    local shown = {} -- [page] = true while a TV shows it
    for _, tv in pairs(TVS) do
        local page = power and math.floor(tools.read(tv.selected, 0, 99) + 0.5) or 0
        local function switch()
            tv.page = page
            tv.zoom_since = ZOOM_PAGES[page] and now or nil
            if REVEAL_PAGES[page] and tv.reveal then tv.reveal.start_in(REVEAL_PAGES[page].delay) end
        end
        if not tv.reveal then
            if page ~= tv.page then switch() end
        elseif not power then
            tv.reveal.stop()
            if page ~= tv.page then switch() end
        elseif tv.reveal.done() then -- out finished: now the new page (with its own reveal, if it has one)
            tv.reveal.stop()
            switch()
        elseif page ~= tv.page and not (tv.reveal.mode == 2) then
            if REVEAL_PAGES[tv.page] then tv.reveal.start_out() else
                tv.reveal.stop()
                switch()
            end
        end
        if tv.reveal then tv.reveal.update(now) end
        tv.shown:set(tv.page) -- during an out the old page stays until it is black
        tv.zoom:set(tv.zoom_since and math.min(1, (now - tv.zoom_since) / ZOOM_TIME) or 1)
        shown[tv.page] = true
    end
    soi_param:set(TVS[soi].index)
    if shown[PAGE.wireframe] then wireframe.update(now) end
    if shown[PAGE.radar] then radar_scope.update(now) end
    if shown[PAGE.params] then params_page.update() end
    map_control.active(shown[PAGE.map])
    if shown[PAGE.map] then
        map_control.update()
        map_route.update(now)
    end
    map_route.tick(now)
    guidance.update(now)
    trajectory.update(dt)
    for page, number in pairs(CAMERA_PAGES) do camera.param(number, "ACTIVE"):set(shown[page] and 1 or 0) end
    if power then move_camera(dt) end
end
