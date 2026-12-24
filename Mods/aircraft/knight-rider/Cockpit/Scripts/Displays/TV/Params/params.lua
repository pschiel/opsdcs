-- Tuning parameters on a TV page (Pages/params.lua): every tuning value of KITT by category, changed live until the
-- mission restarts. Center_Console.lua loads it, calls start() in its post_initialize (after every device has written
-- its start values), key(name) for the keypad on this page and update() while a TV shows it.
--   local params = dofile(LockOn_Options.script_path .. "Displays/TV/Params/params.lua")
-- Keys: up and down select a parameter, right and left step it by +1 and -1 steps, W and S by +10 and -10 steps, the
-- ring sets it back to its default (its value at the mission start), E and N show the next and previous category.
-- A step is STEP_PART of the default, rounded to 1, 2 or 5 x 10^n, unless the category gives one; changed values
-- have a "*".
-- Categories: the EFM (efm_settings.lua; new names there land in EFM OTHER), auto cruise (Systems/Auto_Cruise.lua),
-- guidance (Displays/Moving_Map/guidance.lua), lamp levels (light_defs.lua), the TV cameras (Common/camera.lua).
-- For the page: KITT_PARAMS_HEADER (category, its number / count), KITT_PARAMS_LINE_1 .. _<LINES> (it scrolls),
-- KITT_PARAMS_CURSOR (line of the selection), KITT_PARAMS_STATUS (step and default of the selection).
dofile(LockOn_Options.script_path .. "efm_settings.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")

local LINES = 9         -- lines of the list on the page (Pages/params.lua)
local LABEL_LENGTH = 17 -- characters of a name on the page
local VALUE_LENGTH = 9  -- characters of a value
local STEP_PART = 0.01  -- a step: this part of the default ...
local ZERO_STEP = 0.01  -- ... or this when the default is 0
local BIG_STEP = 10     -- steps of W and S

local header_param = get_param_handle("KITT_PARAMS_HEADER")
local cursor_param = get_param_handle("KITT_PARAMS_CURSOR")
local status_param = get_param_handle("KITT_PARAMS_STATUS")
local line_params = {}
for line = 1, LINES do line_params[line] = get_param_handle("KITT_PARAMS_LINE_" .. line) end

local categories = {} -- { name, items = { { label, handle, step, min, max, default, decimals } }, selected, top }
local current = 1

-- A category: the parameters prefix .. name for each name; options: steps = { [name] = step }, min and max (default
-- 0 and none)
local function category(title, prefix, names, options)
    options = options or {}
    local items = {}
    for _, name in ipairs(names) do
        items[#items + 1] = { label = name, handle = get_param_handle(prefix .. name),
            step = options.steps and options.steps[name], min = options.min or 0, max = options.max or math.huge }
    end
    categories[#categories + 1] = { name = title, items = items, selected = 1, top = 1 }
end

-- EFM (efm_settings.lua), by its sections
local EFM_SECTIONS = {
    { "EFM CHASSIS", { "STALL_RPM", "ASSIST", "TRACTION", "SPIN_GRIP", "TRACTION_CONTROL", "DRIFT_TIME",
        "SLIDE_DRIVE", "DRAG_AREA", "SIDE_AREA", "DOWNFORCE", "ARB_FRONT", "ARB_REAR", "ROLL_DAMPING", "PITCH_DAMPING",
        "ANTI_SQUAT", "LOW_CG", "TOPPLE_GUARD", "TOPPLE_START", "STEER_SPEED", "STEER_GRIP", "YAW_ASSIST", "YAW_MAX_G",
        "BRAKE_REAR", "BRAKE_HELP", "ABS", "AIR_LEVEL", "LAND_CUSHION" } },
    { "EFM FLIGHT", { "WING_AREA", "PITCH_CONTROL", "G_MAX", "G_MIN", "ROLL_RATE", "ROLL_CONTROL", "AIRBRAKE_AREA",
        "AIRBRAKE_G", "WAVE_DRAG" } },
    { "EFM JET", { "AIR_THRUST", "PURSUIT_THRUST", "JET_GROUND", "JET_START_DELAY", "JET_START_TIME",
        "JET_STOP_TIME" } },
    { "EFM TURBO", { "TURBO_DELAY", "TURBO_HEIGHT", "TURBO_ACCEL", "TURBO_SPEED", "TURBO_ROAD_ACCEL",
        "TURBO_ROAD_TIME", "TURBO_LIFT", "TURBO_PITCH", "TURBO_LAND", "TURBO_GUARD" } },
    { "EFM SKI", { "SKI_DELAY", "SKI_ANGLE", "SKI_TIME", "SKI_ROLL", "SKI_PUSH" } },
}
local EFM_STEPS = { ASSIST = 0.1, TRACTION_CONTROL = 1, ABS = 0.05, AIR_LEVEL = 0.1, TURBO_LAND = 0.1 }
local listed = {}
for _, section in ipairs(EFM_SECTIONS) do
    category(section[1], "KITT_EFM_", section[2], { steps = EFM_STEPS })
    for _, name in ipairs(section[2]) do listed[name] = true end
end
local other = {}
for name in pairs(efm_settings) do
    if not listed[name] then other[#other + 1] = name end
end
table.sort(other)
if #other > 0 then category("EFM OTHER", "KITT_EFM_", other, { steps = EFM_STEPS }) end

-- Auto cruise (Auto_Cruise.lua SETTINGS) and the lane of the guidance
category("CRUISE AIR", "KITT_CRUISE_", { "CRUISE_SPEED", "HEADING_GAIN", "BANK_MAX", "ROLL_P", "ROLL_D",
    "ALTITUDE_GAIN", "CLIMB_MAX", "CLIMB_P", "CLIMB_I", "PITCH_MAX", "PITCH_P", "PITCH_I", "PITCH_D", "SPEED_P",
    "SPEED_I" })
category("CRUISE GROUND", "KITT_CRUISE_", { "GROUND_SPEED", "STEER_GAIN", "GAS_P", "GAS_I", "BRAKE_START",
    "BRAKE_P", "STUCK_TIME", "STUCK_SPEED" })
category("GUIDANCE", "KITT_GUIDANCE_", { "LANE_OFFSET" }, { steps = { LANE_OFFSET = 0.05 }, min = -10 })

-- Lamp levels (light_defs.lua), 0..1
local lamps = {}
for name in pairs(lights.LIGHTS) do lamps[#lamps + 1] = name end
table.sort(lamps)
local lamp_steps = {}
for _, name in ipairs(lamps) do lamp_steps[name] = 0.01 end
category("LAMPS", "KITT_LEVEL_", lamps, { steps = lamp_steps, max = 1 })

-- TV cameras (Common/camera.lua, camera.cpp)
local CAMERA_NAMES = { "POS_X", "POS_Y", "POS_Z", "PITCH", "YAW", "FOV", "BRIGHTNESS", "CONTRAST", "COLOR", "INVERT" }
local CAMERA_STEPS = { POS_X = 0.05, POS_Y = 0.05, POS_Z = 0.05, PITCH = 1, YAW = 1, FOV = 1, BRIGHTNESS = 0.01,
    CONTRAST = 0.01, COLOR = 1, INVERT = 1 }
for number = 1, 3 do
    category("CAMERA " .. number, "KITT_CAM" .. number .. "_", CAMERA_NAMES, { steps = CAMERA_STEPS, min = -360 })
end

-- 1, 2 or 5 x 10^n near x
local function nice(x)
    local power = 10 ^ math.floor(math.log10(x))
    local mantissa = x / power
    return (mantissa < 1.5 and 1 or mantissa < 3.5 and 2 or mantissa < 7.5 and 5 or 10) * power
end

local function value_of(item) return tonumber(item.handle:get()) or item.default end

local function text_of(item, value)
    return string.format("%." .. item.decimals .. "f", value)
end

local params = {}

-- Defaults and steps from the values at the mission start
function params.start()
    for _, group in ipairs(categories) do
        for _, item in ipairs(group.items) do
            item.default = tonumber(item.handle:get()) or 0
            item.step = item.step or (item.default ~= 0 and nice(math.abs(item.default) * STEP_PART) or ZERO_STEP)
            item.decimals = math.max(0, math.ceil(-math.log10(item.step) - 1e-9))
        end
    end
end

local function change(item, steps)
    local value = value_of(item) + steps * item.step
    value = math.floor(value / item.step + 0.5) * item.step -- on the grid of the steps
    item.handle:set(math.max(item.min, math.min(item.max, value)))
end

-- A key on the page; true when it did something
function params.key(name)
    local group = categories[current]
    local item = group.items[group.selected]
    if name == "UP" or name == "DOWN" then
        group.selected = math.max(1, math.min(#group.items, group.selected + (name == "DOWN" and 1 or -1)))
    elseif name == "E" or name == "N" then
        current = (current - 1 + (name == "E" and 1 or -1)) % #categories + 1
    elseif not item or not item.default then
        return false
    elseif name == "RIGHT" or name == "LEFT" then
        change(item, name == "RIGHT" and 1 or -1)
    elseif name == "W" or name == "S" then
        change(item, name == "W" and BIG_STEP or -BIG_STEP)
    elseif name == "CENTER" then
        item.handle:set(item.default)
    else
        return false
    end
    return true
end

-- The page: the window of LINES parameters follows the selection (scrolling)
function params.update()
    local group = categories[current]
    if group.selected < group.top then group.top = group.selected end
    if group.selected > group.top + LINES - 1 then group.top = group.selected - LINES + 1 end
    header_param:set(string.format("%s  %d/%d", group.name, current, #categories))
    for line = 1, LINES do
        local item = group.items[group.top + line - 1]
        local text = " "
        if item and item.default then
            local value = value_of(item)
            local mark = math.abs(value - item.default) > item.step * 0.01 and "*" or " "
            text = string.format("%s%-" .. LABEL_LENGTH .. "s%" .. VALUE_LENGTH .. "s", mark,
                item.label:sub(1, LABEL_LENGTH), text_of(item, value):sub(1, VALUE_LENGTH))
        end
        line_params[line]:set(text)
    end
    cursor_param:set(#group.items > 0 and group.selected - group.top + 1 or 0)
    local item = group.items[group.selected]
    status_param:set(item and item.default and
        string.format("STEP %s  DEF %s", text_of(item, item.step), text_of(item, item.default)) or " ")
end

return params
