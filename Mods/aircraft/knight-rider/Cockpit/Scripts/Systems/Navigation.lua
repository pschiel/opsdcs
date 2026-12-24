-- Class: avLuaDevice
-- Navigation, the left side of the dashboard: the number and the text display with their lamps, GUIDANCE and SYST. RDY.
--   Number display (Common/lcd.lua): KITT_DISPLAY_NUMBER_ON, _SOURCE (0 = sensor: KITT_HEADING, 1 = manual, start),
--   KITT_DISPLAY_NUMBER: shown with one decimal, start 0 = "000.0"
--   Text display: KITT_DISPLAY_TEXT_ON, _SOURCE (0 = sensor: "HEADING NE", 1 = manual, start), KITT_DISPLAY_TEXT: up to
--   10 characters, . , and : share the cell of the character before them. Start "" = blank
--   Lights with power: GUIDANCE and SYST. RDY dim, SYST. RDY lit after the start-up, and the 3 yellow lamps of NUMBER,
--   MESSAGE and GUIDANCE (lamps: each lamp separately controllable). The lamp row stays empty.
-- Start-up: CALIBRATE_AFTER seconds after the power comes on, the text display shows "CALIBRATE"; CALIBRATE_TIME later
-- it is empty again and SYST. RDY lights up. Each step writes the text once, so it can be changed after it.
-- Heading mode: after the start-up, while a TV shows one of HEADING_PAGES (cameras, map; KITT_TV_LEFT_PAGE,
-- KITT_TV_RIGHT_PAGE) and the guidance is not active, both displays switch to their sensor: "HEADING SW" and the
-- heading "123.4". Otherwise back to manual. Only a change of the mode switches, so a source set by hand stays until then.
-- Guidance mode: after the start-up, while KITT follows a route (KITT_GUIDANCE_*, Displays/Moving_Map/guidance.lua), in
-- place of the heading mode. The number display shows the heading (sensor). The text display (manual) one of SCREENS,
-- P AUX on the steering wheel (PAGE) steps through them: the bearing to the target "BRG 245 SW" (at first), the
-- instruction "LEFT .4MI", "AHEAD 3.2MI", "TO ROUTE", "U-TURN NOW", the distance and time left "3.2MI 7MIN"; at the end
-- all "ARRIVED". MESSAGE lamps (above the text) are the turn signal: left, right, middle (straight on), left and right
-- (turn around); they blink within BLINK_DISTANCE of a turn; all three on arrival. GUIDANCE lit. The red lamp row: how
-- far KITT came to the target.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")
local lcd = dofile(LockOn_Options.script_path .. "Common/lcd.lua")

local TEXT_CELLS = 10
local DIRECTIONS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local CALIBRATE_AFTER = 2 -- seconds
local CALIBRATE_TIME = 5  -- seconds

local number = lcd.display("NUMBER", 0, lcd.MANUAL)
local text = lcd.display("TEXT", "", lcd.MANUAL)
local heading = get_param_handle("KITT_HEADING") -- Sensors.lua

-- Heading mode: TV pages by name (Displays/TV/TV_page_list.lua)
local HEADING_PAGES = {}
for index, name in ipairs(dofile(LockOn_Options.script_path .. "Displays/TV/TV_page_list.lua")) do
    if name == "camera1" or name == "camera2" or name == "map" then HEADING_PAGES[index] = true end
end
local tv_pages = { get_param_handle("KITT_TV_LEFT_PAGE"), get_param_handle("KITT_TV_RIGHT_PAGE") }
local heading_mode = false ---@type boolean|nil nil: set the sources again

-- Guidance mode (Displays/Moving_Map/guidance.lua)
local MILE = 1609.344
local BLINK_DISTANCE, BLINK_TIME = 0.1 * MILE, 0.25 -- the MESSAGE lamps blink this close, on and off for BLINK_TIME s
local guidance = {
    active = get_param_handle("KITT_GUIDANCE_ACTIVE"), turn = get_param_handle("KITT_GUIDANCE_TURN"),
    distance = get_param_handle("KITT_GUIDANCE_TURN_DISTANCE"), remaining = get_param_handle("KITT_GUIDANCE_REMAINING"),
    progress = get_param_handle("KITT_GUIDANCE_PROGRESS"),
}
-- Screens of the text display in guidance mode, in the order of P AUX
local SCREENS = { get_param_handle("KITT_GUIDANCE_BEARING_TEXT"), get_param_handle("KITT_GUIDANCE_TEXT"),
    get_param_handle("KITT_GUIDANCE_DISTANCE_TEXT") }
local screen = 1
local guidance_mode = false
local lamps_shown = nil -- the lamp states written last, as text

local function guidance_active() return tools.read(guidance.active, 0, 2) > 0.5 end

local power = false
local power_since = 0 -- model time when the power came on
local calibrating, ready = false, false
-- The yellow lamp groups, each { left, middle, right } from the driver's left: true = on
local LAMPS = {
    { argument = arguments.NAVIGATION.LAMPS_NUMBER },
    { argument = arguments.NAVIGATION.LAMPS_MESSAGE },
    { argument = arguments.NAVIGATION.LAMPS_GUIDANCE },
}
for _, group in ipairs(LAMPS) do group.on = { true, true, true } end

-- Labels: dark without power, else GUIDANCE dim and SYST. RDY dim until the start-up is done
local function show()
    local light = lights.NAVIGATION
    tools.set(arguments.NAVIGATION.LABEL_GUIDANCE, power and (guidance_mode and light.GUIDANCE or light.GUIDANCE_DIM) or 0)
    tools.set(arguments.NAVIGATION.LABEL_SYST_RDY, power and (ready and light.SYST_RDY or light.SYST_RDY_DIM) or 0)
    for _, group in ipairs(LAMPS) do tools.set_lamps(group.argument, power and group.on or {}) end
    if not guidance_mode then tools.set(arguments.NAVIGATION.ROW, 0) end
end

-- The lamps in guidance mode (MESSAGE: the turn signal), else all on; written only on a change
local function guidance_lamps(now)
    local message = { true, true, true }
    if guidance_mode then
        local active = math.floor(tools.read(guidance.active, 0, 2) + 0.5)
        local turn = math.floor(tools.read(guidance.turn, -1, 2) + 0.5)
        local distance = guidance.distance:get()
        if active == 2 then
            message = { true, true, true }
        elseif turn == 2 then
            message = { true, false, true } -- turn around
        else
            message = { turn == -1, turn == 0, turn == 1 }
        end
        if active == 1 and turn ~= 0 and distance <= BLINK_DISTANCE and math.floor(now / BLINK_TIME) % 2 == 1 then
            message = { false, false, false }
        end
    end
    LAMPS[2].on = message
    local key = ""
    for _, group in ipairs(LAMPS) do
        for i = 1, 3 do key = key .. (group.on[i] and "1" or "0") end
    end
    if key ~= lamps_shown then
        lamps_shown = key
        show()
    end
end

function SetCommand(command, value)
    if command == device_commands.NAVIGATION.PAGE then -- P AUX: the next screen of the guidance
        if value > 0 then screen = screen % #SCREENS + 1 end
        return
    end
    if command ~= device_commands.POWER then return end
    power = value > 0
    power_since = get_model_time()
    if calibrating then text.value:set("") end -- power off while it calibrates
    calibrating, ready = false, false
    number.power, text.power = power, power
    show()
end

-- The displays follow the heading every frame, and the start-up runs here
make_default_activity(0.012)

function update()
    local since = get_model_time() - power_since
    if power and not calibrating and not ready and since >= CALIBRATE_AFTER then
        calibrating = true
        text.value:set("CALIBRATE")
    end
    if calibrating and since >= CALIBRATE_AFTER + CALIBRATE_TIME then
        calibrating, ready = false, true
        text.value:set("")
        show()
    end

    -- Heading mode: on a camera or the map without guidance
    local on_page = false
    for _, page in ipairs(tv_pages) do
        if HEADING_PAGES[math.floor(page:get() + 0.5)] then on_page = true end
    end
    local guiding = power and ready and guidance_active()
    if guiding ~= guidance_mode then
        guidance_mode = guiding
        if not guiding then -- the route ended: the manual text back to empty, the sources as without guidance
            text.value:set("")
            heading_mode = nil
        end
        show()
    end
    local mode = power and ready and on_page and not guiding
    if mode ~= heading_mode then
        heading_mode = mode
        local source = mode and lcd.SENSOR or lcd.MANUAL
        number.source:set(source)
        text.source:set(source)
    end
    if guiding then -- the heading on the number display, the screen on the text display
        number.source:set(lcd.SENSOR)
        text.source:set(lcd.MANUAL)
        text.value:set(tostring(SCREENS[screen]:get()))
        tools.set(arguments.NAVIGATION.ROW, tools.read(guidance.progress, 0, 1))
    end
    if power then guidance_lamps(get_model_time()) end

    if number:testing() then
        lcd.show("NUMBER", "88#", 3) -- # = all segments and the decimal point
        lcd.show("NUMBER_MARKS", "", 3)
        lcd.show("TENTHS", "8", 1)
        lcd.show("TEXT", "##########", TEXT_CELLS) -- # = all segments and marks
        lcd.show("TEXT_MARKS", "", TEXT_CELLS)
    else
        local degrees = tools.read(heading, 0, 360)
        -- Four digits: three cells, then the tenths after the decimal point of the third cell
        local value = number:read(math.floor(degrees * 10 + 0.5) % 3600 / 10)
        local digits, points = lcd.split_marks(lcd.number_text(value, "%05.1f"))
        lcd.show("NUMBER", digits, 3)
        lcd.show("NUMBER_MARKS", (points:gsub("[^.]", " ")), 3)
        lcd.show("TENTHS", digits:sub(4), 1)
        local direction = DIRECTIONS[math.floor(degrees / 45 + 0.5) % 8 + 1]
        local characters, marks = lcd.split_marks(tostring(text:read("HEADING " .. direction)):upper())
        lcd.show("TEXT", characters, TEXT_CELLS)
        lcd.show("TEXT_MARKS", marks, TEXT_CELLS)
    end
    local light = lights.NAVIGATION
    number:glow(light.LCD_NUMBER, light.LCD_NUMBER_UNLIT, "NUMBER", "TENTHS")
    text:glow(light.LCD_TEXT, light.LCD_TEXT_UNLIT, "TEXT")
end
