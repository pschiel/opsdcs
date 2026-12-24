-- Class: avLuaDevice
-- Red bars of the voice box: they grow from the middle with the volume of the voice. Formulas: kitt-voicebox/index.html,
-- see the README. Cells and glow: build_kitt_dash_lights.py. One level moves all three bars, the two side bars are the
-- same. Every cell has its own brightness and afterglow. The buttons beside it (AIR, OIL, S1, S2, P1 to P4) light up in
-- the startup sequence of Electrics.lua.
-- KITT_VOICE: level 0..1, used when no sequence plays.
-- KITT_VOICE_PLAY: text with a sequence of "level seconds" pairs, which starts at once and replaces the one before:
--   get_param_handle("KITT_VOICE_PLAY"):set("1 1, 0.3 0.3, 0 0.2, 0.5 0.3")
-- Every pair is one spike: the bars jump to the level and fall again at once. The seconds are the time from the start
-- of this spike to the start of the next one: "1 3" is one spike, then nothing until the 3 seconds are over.
-- The commas are optional. Level 0 is a pause. "stop" ends the sequence, "demo" plays DEMO. The device clears the
-- text when it has read it, so the same sequence can be played again.
-- KITT_VOICE_*: the settings below, they can be changed while a sequence plays.
-- KITT_VOICE_MANUAL: 1 = do not write the cells (they change every frame), so you can set their arguments yourself.
-- Voice lines (../voice_lines.lua, written by Sounds/Sources/make_voice_lines.py): the sound and its voice box sequence
-- start together; several lines play one after the other (say). Only with power.
--   VOICE PROJECTION on the roof console (Roof_Console.lua sends device_commands.VOICE.PROJECTION): PROJECTION_LINE,
--   LINE_DELAY seconds after the press.
--   Airbases: on the ground within AIRBASE_ENTER metres of an airbase of the map, "arriving at" and its name; past
--   AIRBASE_LEAVE, "departing from" and its name. The map's airbases come from the terrain; an airbase speaks only with
--   a line airbases/<map>/<airbase> (names in lower case, other characters as "-", like the .ogg files). At most one
--   airbase announcement per AIRBASE_COOLDOWN seconds; at a ground start KITT only notes where he is (an air start:
--   the first landing at an airbase is an arrival).
--   KITT_VOICE_AIRBASES: airbases of the map that have a line; KITT_VOICE_AIRBASE_NEAREST: the nearest and its distance
--   (for checking).
--   Contacts report: 6RM on the steering wheel (Wheel.lua sends device_commands.VOICE.CONTACTS), CONTACTS_DELAY seconds
--   later (KITT_VOICE_CONTACTS_STATE: 1 while waiting, 2 while speaking; the 6RM lamps), reports the air
--   contacts of the radar (Sensors/Radar.lua), from the lines contacts/*: "I'm detecting an aircraft, twelve miles, to
--   the left, closing", or with several "I'm detecting three contacts, the nearest, ...", or "no contacts". Friendly
--   returns do not count. KITT_VOICE_CONTACTS: the last report as text (for checking).
need_to_be_closed = false

local VOICE_LINES = dofile(LockOn_Options.script_path .. "voice_lines.lua")
local PROJECTION_LINE = "i-am-kitt"
local LINE_DELAY = 1.0   -- seconds from the press to the line
local ROUTE_DELAY = 0.5  -- seconds from a new route (map page) to its line, after the key tone
local route_airbase = get_param_handle("KITT_VOICE_ROUTE_AIRBASE") -- Center_Console.lua: the airbase of the route
local sounds = {}        -- line name = sound
local pending = {}       -- lines to play: { name, at = model time }, in order
local contacts_report    -- function, below
local CONTACTS_DELAY = 1.0 -- s from the 6RM press to the report
local contacts_at = nil  -- model time of the pending report, nil = none
local speaking_until = 0 -- model time when the last line of the report ends
-- KITT_VOICE_CONTACTS_STATE: 0 = idle, 1 = waiting for the report, 2 = speaking it (Wheel.lua: the 6RM lamps)
local contacts_state = get_param_handle("KITT_VOICE_CONTACTS_STATE")
contacts_state:set(0)

-- Airbases
local AIRBASE_ENTER, AIRBASE_LEAVE = 2000, 3200 -- metres from the airbase's reference point
local AIRBASE_GROUND = 1                        -- metres above the ground (radar altitude): on the ground
local AIRBASE_COOLDOWN = 60                     -- seconds between two airbase announcements
local AIRBASE_CHECK = 1.0                       -- seconds between two checks
local START_SETTLE = 5                          -- model seconds: on the ground by then = a ground start
local ARRIVING, DEPARTING = "arriving-at", "departing-from"
local airbases = {}      -- of this map, with a line: { line, x, z }
local at_airbase = nil   -- the airbase KITT is at, nil = none
local airbase_checked = false
local next_airbase_check = 0
local last_airbase_announcement = -math.huge
local base_data = get_base_data()
local nearest_param = get_param_handle("KITT_VOICE_AIRBASE_NEAREST") -- "<line> <metres> m", for checking

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

-- Parameter KITT_VOICE_<name>: start value, min, max. Times in seconds, until 95% of the change is done.
local SETTINGS = {
    ATTACK = { start = 0.035, min = 0, max = 5 },     -- the level rises
    PEAK = { start = 0.08, min = 0.01, max = 5 },     -- sequence: total time of a spike before it falls, with the rise
    FALL = { start = 0.15, min = 0, max = 5 },        -- the level falls
    AFTERGLOW = { start = 0.1, min = 0, max = 5 },    -- a cell gets darker, after the level; 0 = none
    EMPHASIS = { start = 1.8, min = 1, max = 3 },     -- how much longer the center bar is than the side bars
    SIDE_START = { start = 0.1, min = 0, max = 1 },   -- the side bars are dark up to this level
    SIDE_LEVEL = { start = 0.75, min = 0, max = 2 },  -- brightness of the side bars, compared with the center bar
    FALLOFF = { start = 2, min = 0, max = 10 },       -- how much darker the cells get to the ends of a bar, 0 = all the same
    GAMMA = { start = 1.3, min = 0.2, max = 5 },      -- dim cells: above 1 = darker, below 1 = brighter
    BRIGHTNESS = { start = lights.VOICE.CELL, min = 0, max = 1 }, -- argument of a full cell; the glass takes much light
    LOOP = { start = 0, min = 0, max = 1 },           -- 1 = repeat the sequence, to try settings
    -- Voice lines: seconds from the end of one line to the next of one announcement ("departing from" and the name);
    -- below 0 the next starts earlier, against the delay before DCS starts a sound
    LINE_GAP = { start = -0.1, min = -1, max = 2 },
    -- Contacts report: the same from a number to "mile"/"miles" (they belong together), and from "mile"/"miles" to the
    -- direction
    MILES_GAP = { start = -0.2, min = -1, max = 2 },
    AFTER_MILES_GAP = { start = -0.2, min = -1, max = 2 },
    -- The same from "setting a route to" to the airbase name
    AFTER_ROUTE_TO_GAP = { start = -0.2, min = -1, max = 2 },
}
-- Rhythm of the demo in kitt-voicebox/index.html
local DEMO = "0.8 0.21, 0.32 0.145, 0.95 0.26, 0 0.095, 0.68 0.15, 0.86 0.21, 0 0.39, 0.61 0.18, 0.93 0.12, "
    .. "0.52 0.24, 0.85 0.13, 0 0.53, 0.89 0.19, 0.35 0.11, 0.72 0.17, 0.96 0.29, 0 0.44"

local CELL_ATTACK = 0.015 -- a cell gets brighter: time until 63% of the change is done; short, for the spikes
local MAX_STEP = 0.01     -- longest time step, so that the bars look the same at a low frame rate
local CELLS = #arguments.VOICE.CENTER -- cells from the middle to each end

local voice_level = get_param_handle("KITT_VOICE")
local play = get_param_handle("KITT_VOICE_PLAY")
local manual = get_param_handle("KITT_VOICE_MANUAL")
voice_level:set(0)
play:set("")

local handles, settings = {}, {}
for name, setting in pairs(SETTINGS) do
    handles[name] = get_param_handle("KITT_VOICE_" .. name)
    handles[name]:set(setting.start)
end

local power = false
local light_test = get_param_handle("KITT_LIGHT_TEST") -- Electrics.lua: all cells full
local center, side = {}, {} -- brightness of the cells, 0..1
for i = 1, CELLS do center[i], side[i] = 0, 0 end

local level = 0
local sequence = nil     -- list of { level, seconds }, nil = nothing plays
local index, left = 1, 0 -- current pair and its remaining seconds
local peak = 0           -- remaining seconds until its spike falls
local last_time = get_model_time()

-- Name as in the voice lines: lower case, other characters as "-"
local function slug(text)
    return (tostring(text):lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", ""))
end

-- The airbases of this map that have a line. The lines are named after the theatre ID (Terrain.GetTerrainConfig("id"),
-- e.g. "GermanyCW"); get_terrain_related_data("name") is nil on Cold War Germany.
local Terrain = require("terrain")
local map_slug = "" -- the map's name as in the lines (airbases/<map>/<airbase>)
local function load_airbases()
    local ok, id = pcall(Terrain.GetTerrainConfig, "id")
    map_slug = slug(ok and id or get_terrain_related_data("name") or "")
    for _, airdrome in pairs(get_terrain_related_data("Airdromes") or {}) do
        local line = "airbases/" .. map_slug .. "/" .. slug(airdrome.display_name or "")
        local point = airdrome.reference_point
        if VOICE_LINES[line] and point then airbases[#airbases + 1] = { line = line, x = point.x, z = point.y } end
    end
    get_param_handle("KITT_VOICE_AIRBASES"):set(#airbases)
    log.write("KITT.Voice", log.INFO, string.format("airbase lines: airbases/%s/, %d airbases with a line", map_slug,
        #airbases))
end

function post_initialize()
    load_airbases()
    -- Sounds for the lines outside airbases/, and for the airbases of this map only (all maps have hundreds)
    local host = create_sound_host("KITT_VOICE", "2D", 0, 0, 0)
    for name, line in pairs(VOICE_LINES) do
        if not name:find("^airbases/") then sounds[name] = host:create_sound(line.sound) end
    end
    for _, airbase in ipairs(airbases) do sounds[airbase.line] = host:create_sound(VOICE_LINES[airbase.line].sound) end
end

-- Seconds from the end of one line (previous) to the start of the next (name): MILES_GAP before "mile"/"miles",
-- AFTER_MILES_GAP after them, AFTER_ROUTE_TO_GAP after "setting a route to", else LINE_GAP
local MILES = { ["contacts/mile"] = true, ["contacts/miles"] = true }
local function gap_between(previous, name)
    local setting = MILES[name] and "MILES_GAP" or MILES[previous] and "AFTER_MILES_GAP"
        or previous == "setting-a-route-to" and "AFTER_ROUTE_TO_GAP" or "LINE_GAP"
    return tools.read(handles[setting], SETTINGS[setting].min, SETTINGS[setting].max)
end

-- Plays the lines one after the other, the first delay seconds from now
local function say(names, delay)
    local at = get_model_time() + (delay or 0)
    local previous = nil
    for _, name in ipairs(names) do
        if VOICE_LINES[name] then
            if previous then at = at + VOICE_LINES[previous].length + gap_between(previous, name) end
            pending[#pending + 1] = { name = name, at = at }
            previous = name
        end
    end
end

-- The cells are dark without power; a voice line plays only with power
function SetCommand(command, value)
    if command == device_commands.POWER then
        power = value > 0
        if not power then
            pending, contacts_at = {}, nil
            contacts_state:set(0)
        end
    elseif command == device_commands.VOICE.PROJECTION and power and value > 0 then
        say({ PROJECTION_LINE }, LINE_DELAY)
    elseif command == device_commands.VOICE.PLOT_COURSE and power and value > 0 then
        say({ "plotting-a-course" }, ROUTE_DELAY)
    elseif command == device_commands.VOICE.ROUTE_TO_AIRBASE and power and value > 0 then
        -- The airbase by name, if it has a line on this map
        local line = "airbases/" .. map_slug .. "/" .. slug(route_airbase:get())
        say(sounds[line] and { "setting-a-route-to", line } or { "navigating-to-nearest-airbase" }, ROUTE_DELAY)
    elseif command == device_commands.VOICE.CONTACTS and power and value > 0 and #pending == 0 and not contacts_at then
        contacts_at = get_model_time() + CONTACTS_DELAY
        contacts_state:set(1)
    end
end

-- Contacts report ----------------------------------------------------------------------------------------------------
local radar_returns = dofile(LockOn_Options.script_path .. "Sensors/radar_returns.lua")
local MILE = 1609.344            -- m
local NUMBERS = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 25, 30, 40, 50 }
local CLOSING, CLOSING_FAST = -30, -200 -- m/s range rate
local MOVING_AWAY = 30
-- Directions from the nose, clockwise, 45 degrees each
local DIRECTIONS = { "ahead", "ahead-to-the-right", "to-the-right", "behind-us-to-the-right", "behind-us",
    "behind-us-to-the-left", "to-the-left", "ahead-to-the-left" }
local report_param = get_param_handle("KITT_VOICE_CONTACTS")

-- Aircraft from the radar returns, nearest first, without friendlies (Sensors/radar_returns.lua)
local function radar_contacts() return radar_returns.aircraft(false) end

-- Lines for the distance: "less than a mile", "one mile", "<n> miles" (n rounded to the nearest recorded number)
local function distance_lines(range)
    local miles = range / MILE
    if miles < 1 then return { "contacts/less-than-a-mile" } end
    local best = NUMBERS[1]
    for _, n in ipairs(NUMBERS) do
        if math.abs(n - miles) < math.abs(best - miles) then best = n end
    end
    return { "contacts/" .. best, best == 1 and "contacts/mile" or "contacts/miles" }
end

contacts_report = function()
    local aircraft = radar_contacts()
    local lines
    if #aircraft == 0 then
        lines = { "contacts/no-contacts" }
    else
        local nearest = aircraft[1]
        if #aircraft == 1 then
            lines = { "contacts/im-detecting", "contacts/an-aircraft" }
        else
            local count = #aircraft <= 5 and (#aircraft .. "-contacts") or "multiple-contacts"
            lines = { "contacts/im-detecting", "contacts/" .. count, "contacts/the-nearest" }
        end
        for _, line in ipairs(distance_lines(nearest.range)) do lines[#lines + 1] = line end
        local sector = math.floor(((math.deg(nearest.azimuth) % 360) + 22.5) / 45) % 8 + 1
        lines[#lines + 1] = "contacts/" .. DIRECTIONS[sector]
        local rate = nearest.rate
        if rate and rate < CLOSING_FAST then lines[#lines + 1] = "contacts/closing-fast"
        elseif rate and rate < CLOSING then lines[#lines + 1] = "contacts/closing"
        elseif rate and rate > MOVING_AWAY then lines[#lines + 1] = "contacts/moving-away" end
    end
    report_param:set((table.concat(lines, " "):gsub("contacts/", "")))
    say(lines)
    local last = pending[#pending]
    speaking_until = last and last.at + VOICE_LINES[last.name].length or 0
end

-- Arriving at or departing from an airbase, at most once per AIRBASE_COOLDOWN and not while KITT speaks
local function announce(first, airbase, now)
    if now - last_airbase_announcement < AIRBASE_COOLDOWN or #pending > 0 then return end
    last_airbase_announcement = now
    say({ first, airbase.line })
end

local function check_airbases(now)
    if now < next_airbase_check or #airbases == 0 then return end
    next_airbase_check = now + AIRBASE_CHECK
    local x, _, z = base_data.getSelfCoordinates()
    local function distance(airbase) return math.sqrt((airbase.x - x) ^ 2 + (airbase.z - z) ^ 2) end
    local on_ground = base_data.getRadarAltitude() <= AIRBASE_GROUND
    -- At the start only note where KITT is, once he stands on the ground (the first START_SETTLE seconds he can still
    -- be above it). Still in the air after them: an air start, the first landing at an airbase is an arrival.
    local first = false
    if not airbase_checked then
        if not on_ground and now < START_SETTLE then return end
        first = on_ground
        airbase_checked = true
    end
    local nearest, nearest_distance = nil, math.huge
    for _, airbase in ipairs(airbases) do
        local d = distance(airbase)
        if d < nearest_distance then nearest, nearest_distance = airbase, d end
    end
    nearest_param:set(nearest and string.format("%s %.0f m", nearest.line, nearest_distance) or "")
    if at_airbase then
        if distance(at_airbase) > AIRBASE_LEAVE then
            if power and not first then announce(DEPARTING, at_airbase, now) end
            at_airbase = nil
        end
        return
    end
    if not on_ground then return end
    for _, airbase in ipairs(airbases) do
        if distance(airbase) < AIRBASE_ENTER then
            at_airbase = airbase
            if power and not first then announce(ARRIVING, airbase, now) end
            return
        end
    end
end

-- Returns the list of pairs, or nil if the text is wrong.
local function parse(text)
    local numbers, pairs_list = {}, {}
    for word in text:gmatch("[^%s,;]+") do
        local number = tonumber(word)
        if not number or not (number >= 0 and number < math.huge) then return nil end
        numbers[#numbers + 1] = number
    end
    if #numbers == 0 or #numbers % 2 ~= 0 then return nil end
    for i = 1, #numbers, 2 do
        if numbers[i + 1] > 0 then
            pairs_list[#pairs_list + 1] = { math.min(1, numbers[i]), numbers[i + 1] }
        end
    end
    return #pairs_list > 0 and pairs_list or nil
end

local function start_pair(new_sequence, i)
    sequence, index, left, peak = new_sequence, i, new_sequence[i][2], settings.PEAK
end

-- Starts a new sequence from KITT_VOICE_PLAY, and clears it
local function read_sequence()
    local text = tostring(play:get() or "") -- DCS returns text that is a number as a number
    if text == "" or text == "0" then return end
    play:set("")
    if text == "stop" then
        sequence = nil
        return
    end
    local new = parse(text == "demo" and DEMO or text)
    if not new then
        print_message_to_user("KITT_VOICE_PLAY needs pairs of level and seconds: " .. text:sub(1, 60))
        return
    end
    start_pair(new, 1)
end

-- Part of a change that is done after dt
local function part(dt, time)
    return time > 0 and 1 - math.exp(-dt / time) or 1
end

local function move_cells(cells, strength, width, dt)
    for i = 1, CELLS do
        local distance = (i - 0.5) / CELLS
        local target = strength * math.exp(-settings.FALLOFF * (distance / width) ^ 2)
        local time = target > cells[i] and CELL_ATTACK or settings.AFTERGLOW / 3
        cells[i] = cells[i] + (target - cells[i]) * part(dt, time)
    end
end

local function move(target, dt)
    local time = target > level and settings.ATTACK or settings.FALL
    level = level + (target - level) * part(dt, time / 3)
    local width = 0.12 + 0.83 * level
    move_cells(center, level, width, dt)
    move_cells(side, math.max(0, level - settings.SIDE_START) * settings.SIDE_LEVEL, width / settings.EMPHASIS, dt)
end

-- Splits the time at the end of every peak and pair, so that long sequences stay in sync with their sound.
local function advance(dt)
    while dt > 0 do
        local step = math.min(dt, MAX_STEP)
        if sequence then
            step = math.min(step, left)
            if peak > 0 then step = math.min(step, peak) end
            move(peak > 0 and sequence[index][1] or 0, step)
            left = left - step
            peak = peak - step
            if left <= 0 then
                if index < #sequence then
                    start_pair(sequence, index + 1)
                elseif settings.LOOP >= 0.5 then
                    start_pair(sequence, 1)
                else
                    sequence = nil
                end
            end
        else
            move(tools.read(voice_level, 0, 1), step)
        end
        dt = dt - step
    end
end

-- The cells move every frame
make_default_activity(0.01)

function update()
    local now = get_model_time()
    local dt = now - last_time
    last_time = now
    check_airbases(now)
    -- Contacts report: CONTACTS_DELAY after 6RM; KITT_VOICE_CONTACTS_STATE for the lamps
    if contacts_at and now >= contacts_at then
        contacts_at = nil
        if power then
            contacts_report()
            contacts_state:set(2)
        else
            contacts_state:set(0)
        end
    elseif not contacts_at and contacts_state:get() > 1.5 and now >= speaking_until then
        contacts_state:set(0)
    end
    if pending[1] and now >= pending[1].at then -- the sound and its sequence (read_sequence below starts it this frame)
        local name = table.remove(pending, 1).name
        if sounds[name] then
            sounds[name]:play_once()
            play:set(VOICE_LINES[name].sequence)
        end
    end
    for name, setting in pairs(SETTINGS) do
        settings[name] = tools.read(handles[name], setting.min, setting.max)
    end
    advance(dt) -- before a new sequence, which starts now
    read_sequence()

    if tools.is_on(manual) then return end
    local scale = power and settings.BRIGHTNESS or 0
    local all = power and tools.is_on(light_test)
    for i = 1, CELLS do
        local c, s = all and 1 or center[i], all and 1 or side[i]
        tools.set(arguments.VOICE.CENTER[i], math.min(1, scale * c ^ settings.GAMMA))
        tools.set(arguments.VOICE.SIDE[i], math.min(1, scale * s ^ settings.GAMMA))
    end
end
