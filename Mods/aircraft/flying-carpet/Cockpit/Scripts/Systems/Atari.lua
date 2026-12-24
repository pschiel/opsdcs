-- Class: avLuaDevice
-- Atari 800 XL: keyboard, 40 x 24 screen editor and a tiny BASIC prompt.
-- Clicked keys (device_commands.ATARI.KEYS) and input bindings arrive as commands. The screen is
-- published as ATARI_LINE_1..24 for the TV page, with the cursor drawn into its row.
-- Cassette programs (AVIONICS.BAS, NAV.BAS, RADAR.BAS, RWR.BAS, LINK16.BAS) load with LOAD"C:<file>",
-- RUN"C:<file>", CLOAD"C:<file>" or a bare alias (AV*, NAV*, RAD*, RWR*, LINK*, L*; bare CLOAD is
-- AVIONICS.BAS); typed loads play the cassette sound, then clear the screen. Console keys clear
-- the screen and run one at once with the key click: OPTION AVIONICS, SELECT NAV, START RWR,
-- HELP RADAR. RESET reboots.
local device = GetSelf()
local main_panel = GetDevice(0)
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local cmd = device_commands.ATARI

local COLS, ROWS = 40, 24
local LEFT_MARGIN = 1
local UPDATE_STEP = 0.05
local LOAD_TIME = 1.0                             -- cassette sound plus a short pause

-- Unshifted and shifted characters per key; letters are handled separately.
local CHARS = {
    ["1"] = { "1", "!" }, ["2"] = { "2", '"' }, ["3"] = { "3", "#" }, ["4"] = { "4", "$" },
    ["5"] = { "5", "%" }, ["6"] = { "6", "&" }, ["7"] = { "7", "'" }, ["8"] = { "8", "@" },
    ["9"] = { "9", "(" }, ["0"] = { "0", ")" },
    LESS = { "<" }, GREATER = { ">" },
    MINUS = { "-", "_" }, EQUALS = { "=", "|" },
    SEMICOLON = { ";", ":" }, PLUS = { "+", "\\" }, ASTERISK = { "*", "^" },
    COMMA = { ",", "[" }, PERIOD = { ".", "]" }, SLASH = { "/", "?" },
    SPACE = { " ", " " },
}
local CURSOR_MOVES = { MINUS = { 0, -1 }, EQUALS = { 0, 1 }, PLUS = { -1, 0 }, ASTERISK = { 1, 0 } }

-- Key name by command.
local KEY_NAMES = {}
for name, command in pairs(cmd.KEYS) do KEY_NAMES[command] = name end
-- Modifier and console keys without the key click.
local SILENT_KEYS = {
    SHIFT_L = true, SHIFT_R = true, CONTROL = true,
    HELP = true, START = true, SELECT = true, OPTION = true, RESET = true,
}

local BLANK = string.rep(" ", COLS)
local CURSOR = string.char(127) -- solid block in atari_font.dds
local line_params = {}
local rows, published = {}, {}
local col, row = LEFT_MARGIN, 0
local lowercase = false
local shift_held, sticky_shift, sticky_control = false, false, false
local key_down = {}
local state = "ready" -- ready | loading | running
local timer, refresh_timer = 0, 0
---@type AtariProgram?
local loaded_program
---@type AtariProgram?
local found_program
local program_row = 0
local sound_host, key_sound, load_sound

-- Screen buffer --------------------------------------------------------------

-- One byte per cell. Screen text uses only codes below 0x80: DCS decodes higher bytes
-- as UTF-8 and loses multi-byte characters on long rows.
local function set_char(c, r, ch)
    local line = rows[r]
    rows[r] = line:sub(1, c) .. ch .. line:sub(c + 2)
end

local function scroll()
    for r = 0, ROWS - 2 do rows[r] = rows[r + 1] end
    rows[ROWS - 1] = BLANK
end

local function new_line()
    col = LEFT_MARGIN
    row = row + 1
    if row >= ROWS then
        scroll()
        row = ROWS - 1
    end
end

local function put_char(ch)
    set_char(col, row, ch)
    col = col + 1
    if col >= COLS then new_line() end
end

local function print_line(text)
    for i = 1, #text do put_char(text:sub(i, i)) end
    new_line()
end

local function clear_screen()
    for r = 0, ROWS - 1 do rows[r] = BLANK end
    col, row = LEFT_MARGIN, 0
end

local function boot()
    clear_screen()
    state = "ready"
    row = 1
    print_line("READY")
end

-- The cursor is drawn as the font's solid block glyph in place of its cell.
local function publish()
    for r = 0, ROWS - 1 do
        local line = rows[r]
        if r == row and state == "ready" then
            line = line:sub(1, col) .. CURSOR .. line:sub(col + 2)
        end
        if published[r] ~= line then
            published[r] = line
            line_params[r + 1]:set(line)
        end
    end
end

-- Programs -------------------------------------------------------------------------
-- Cassette programs, drawn below the line that loaded them and refreshed while
-- running. Each draw(r) writes rows r .. r + rows - 1 of the screen buffer.

local function write_row(r, text)
    rows[r] = (" " .. text .. BLANK):sub(1, COLS)
end

-- ATASCII box-drawing codes (atari_font.dds, build_atari_font.py LINE_GLYPHS).
local BOX_TL, BOX_TR, BOX_BL, BOX_BR = string.char(0x11), string.char(0x05), string.char(0x1A), string.char(0x03)
local BOX_H, BOX_V = string.char(0x12), "|"

-- Top, middle and bottom rows of a box around text padded to width.
local function box(text, width)
    return BOX_TL .. string.rep(BOX_H, width) .. BOX_TR,
        BOX_V .. (text .. string.rep(" ", width)):sub(1, width) .. BOX_V,
        BOX_BL .. string.rep(BOX_H, width) .. BOX_BR
end

-- RWR.BAS: live contact table of the avSimpleRWR device.
local RWR_CONTACTS = 8
local rwr = {}
for i = 1, RWR_CONTACTS do
    local prefix = string.format("RWR_CONTACT_%02d_", i)
    rwr[i] = {
        unit = get_param_handle(prefix .. "UNIT_TYPE"),
        signal = get_param_handle(prefix .. "SIGNAL"),
        power = get_param_handle(prefix .. "POWER"),
        azimuth = get_param_handle(prefix .. "AZIMUTH"),
    }
end
local SIGNALS = { [1] = "SRCH", [2] = "LOCK", [3] = "LNCH" }

local function draw_rwr(r)
    write_row(r, "")
    write_row(r + 1, "RWR CONTACTS")
    write_row(r + 2, "")
    write_row(r + 3, string.format("# %-14s %4s %4s %s", "TYPE", "AZ", "PWR", "SIG"))
    for i = 1, RWR_CONTACTS do
        local contact = rwr[i]
        local name = contact.unit:get()
        local text = string.format("%d --", i)
        if type(name) == "string" and name ~= "" then
            local azimuth = math.deg(contact.azimuth:get()) % 360
            local signal = contact.signal:get()
            text = string.format("%d %-14s %4.0f %4.2f %s", i, name:upper():sub(1, 14), azimuth,
                contact.power:get(), SIGNALS[signal] or tostring(signal))
        end
        write_row(r + 3 + i, text)
    end
end

-- Own-aircraft data from the cockpit base data (avLuaDevice environment).
local sensor = get_base_data()
local M_TO_FT, MPS_TO_KT, MPS_TO_FPM = 3.28084, 1.943844, 196.8504

local function sensor_value(method)
    local ok, value = pcall(function() return sensor[method](sensor) end)
    return ok and type(value) == "number" and value or 0
end

-- True heading in degrees clockwise from north; getHeading() runs counter-clockwise.
local function true_heading()
    return (360 - math.deg(sensor_value("getHeading"))) % 360
end

-- AVIONICS.BAS: altitude and airspeed boxed, other flight data below.
local function draw_avionics(r)
    local alt = sensor_value("getBarometricAltitude") * M_TO_FT
    local ias = sensor_value("getIndicatedAirSpeed") * MPS_TO_KT
    local alt_top, alt_mid, alt_bottom = box(string.format("ALT %7.0f FT", alt), 15)
    local ias_top, ias_mid, ias_bottom = box(string.format("IAS %7.0f KT", ias), 15)
    write_row(r, "")
    write_row(r + 1, "AVIONICS")
    write_row(r + 2, "")
    write_row(r + 3, alt_top .. "  " .. ias_top)
    write_row(r + 4, alt_mid .. "  " .. ias_mid)
    write_row(r + 5, alt_bottom .. "  " .. ias_bottom)
    write_row(r + 6, string.format(" TAS  %6.0f KT     MACH  %5.2f",
        sensor_value("getTrueAirSpeed") * MPS_TO_KT, sensor_value("getMachNumber")))
    write_row(r + 7, string.format(" RALT %6.0f FT     VS  %+6.0f FPM",
        sensor_value("getRadarAltitude") * M_TO_FT, sensor_value("getVerticalVelocity") * MPS_TO_FPM))
    write_row(r + 8, string.format(" HDG     %03.0f", true_heading()))
end

-- NAV.BAS: present position and a compass rose.
-- Degrees and decimal minutes with a hemisphere letter, such as N 42 15.123.
local function format_coordinate(value, positive, negative, degree_digits)
    local hemisphere = value < 0 and negative or positive
    value = math.abs(value)
    local degrees = math.floor(value)
    local minutes = (value - degrees) * 60
    return string.format("%s %0" .. degree_digits .. "d %06.3f", hemisphere, degrees, minutes)
end

-- Heading-up compass rose: one-cell dotted ring whose N/E/S/W turn with the heading,
-- center +, and a fixed needle pointing up with a * tip. Cells are square (8 x 8).
local COMPASS_RADIUS = 7
local COMPASS_SIZE = 2 * COMPASS_RADIUS + 1
local COMPASS_INDENT = string.rep(" ", math.floor((COLS - COMPASS_SIZE) / 2) - 1) -- write_row adds one column

local function compass_rows(heading)
    local c = COMPASS_RADIUS
    local grid = {}
    for y = 0, COMPASS_SIZE - 1 do
        grid[y] = {}
        for x = 0, COMPASS_SIZE - 1 do grid[y][x] = " " end
    end
    local function plot(x, y, ch)
        x, y = math.floor(x + 0.5), math.floor(y + 0.5)
        if grid[y] and grid[y][x] then grid[y][x] = ch end
    end
    -- x right, y down; bearings clockwise from north (up).
    local function polar(bearing, distance, ch)
        local angle = math.rad(bearing)
        plot(c + distance * math.sin(angle), c - distance * math.cos(angle), ch)
    end
    for y = 0, COMPASS_SIZE - 1 do
        for x = 0, COMPASS_SIZE - 1 do
            if math.abs(math.sqrt((x - c) ^ 2 + (y - c) ^ 2) - c) < 0.5 then grid[y][x] = "." end
        end
    end
    -- Cardinal points relative to the nose (screen up).
    polar(0 - heading, c, "N") polar(90 - heading, c, "E")
    polar(180 - heading, c, "S") polar(270 - heading, c, "W")
    for y = 1, c - 2 do grid[y][c] = "|" end
    grid[0][c] = grid[0][c] == "." and "*" or grid[0][c] -- tip on the ring unless a letter is there
    grid[1][c] = "*"
    grid[c][c] = "+"
    local lines = {}
    for y = 0, COMPASS_SIZE - 1 do lines[y + 1] = COMPASS_INDENT .. table.concat(grid[y], "", 0, COMPASS_SIZE - 1) end
    return lines
end

local function draw_nav(r)
    local lat, lon
    local ok = pcall(function()
        local x, _, z = sensor:getSelfCoordinates()
        local geo = lo_to_geo_coords(x, z) -- table { lat, lon } in degrees
        lat, lon = geo.lat, geo.lon
    end)
    write_row(r, "")
    write_row(r + 1, "NAVIGATION")
    write_row(r + 2, "")
    if ok and type(lat) == "number" and type(lon) == "number" then
        write_row(r + 3, "LAT  " .. format_coordinate(lat, "N", "S", 2))
        write_row(r + 4, "LON  " .. format_coordinate(lon, "E", "W", 3))
    else
        write_row(r + 3, "LAT  ----")
        write_row(r + 4, "LON  ----")
    end
    local heading = true_heading()
    write_row(r + 5, "")
    write_row(r + 6, string.format("HDG  %03.0f", heading))
    for i, line in ipairs(compass_rows(heading)) do write_row(r + 6 + i, line) end
end

-- RADAR.BAS: heading-up PPI scope in quarter-block pixels, 2 x 2 per cell. Mask bit 0
-- top-left, 1 top-right, 2 bottom-left, 3 bottom-right; QUARTER_CODES[mask] is the
-- font code (build_atari_font.py QUARTER_CODES), mask 0 a space.
-- Outer range ring, dotted half-range ring, own aircraft in the centre and a
-- clockwise sweep with a dotted trail. Returns of the avSimpleRadar device
-- (Sensors/Radar.lua) appear when the sweep passes their bearing and stay for one
-- revolution, as inverse F (friendly IFF reply) or H in their cell. < and > step
-- the range scale while the program runs; SPACE switches the radar off (OFF, no sweep)
-- and on.
local QUARTER_CODES = { 0x02, 0x06, 0x07, 0x0E, 0x0F, 0x10, 0x14, 0x15,
    0x16, 0x19, 0x1B, 0x1C, 0x1D, 0x1E, 0x1F }
local QUARTER = { [0] = " " }
for mask, code in ipairs(QUARTER_CODES) do QUARTER[mask] = string.char(code) end
local RADAR_ROWS = ROWS - 3                         -- below the title lines
local RADAR_CELLS = COLS - 1                        -- write_row adds one column
local RADAR_W, RADAR_H = 2 * RADAR_CELLS, 2 * RADAR_ROWS
local RADAR_CX, RADAR_CY = (RADAR_W - 1) / 2, (RADAR_H - 1) / 2
local RADAR_RADIUS = RADAR_ROWS - 1                 -- pixels
local RADAR_RANGES = { 2, 5, 10, 20, 40 }           -- NM at the outer ring
local radar_range_index = 2
local METERS_PER_NM = 1852
local RADAR_SLOTS = 30                              -- RADAR_CONTACT_01..30
-- Detection is intermittent (gaps of several seconds per target), so the scope uses
-- every valid return (about 10 s) and keeps only the newest of each group closer
-- than these limits, which stands for one target (see radar_targets).
local SAME_TARGET_AZIMUTH = math.rad(6)             -- true bearing, between returns of the same age
local SAME_TARGET_TURN = math.rad(3)                -- bearing change allowed per second of age gap
local SAME_TARGET_RANGE = 500                       -- m between returns of the same age
local SAME_TARGET_SPEED = 400                       -- m/s range change allowed per second of age gap
local CONTACT_FRIENDLY, CONTACT_OTHER = string.char(0x01), string.char(0x04) -- inverse F, H (build_atari_font.py)
local SWEEP_PERIOD = 4.0                            -- seconds per revolution
local SWEEP_TRAIL = { 8, 16 }                       -- degrees behind the sweep, dotted
local RADAR_REFRESH = 0.1
local sweep_angle = 0
local radar_clock = 0
local painted = {} -- cell index -> { col, row, symbol, expires }

local radar_returns = {}
for i = 1, RADAR_SLOTS do
    local prefix = string.format("RADAR_CONTACT_%02d_", i)
    radar_returns[i] = {
        range = get_param_handle(prefix .. "RANGE"),
        azimuth = get_param_handle(prefix .. "AZIMUTH"),
        time = get_param_handle(prefix .. "TIME"),
        friendly = get_param_handle(prefix .. "FRIENDLY"),
    }
end

-- AZIMUTH is relative to the nose at detection, so a return's true bearing is fixed
-- when RADAR.BAS first sees it (true heading + azimuth). Keyed by the return's
-- unchanging range and azimuth values; returns already present when the program
-- starts get the current heading.
local return_bearings = {}

-- Newest valid return per target, with its true bearing. Returns are taken newest
-- first; each joins the closest target whose oldest return so far (its tail) lies
-- within the limits, so a target's returns chain about one second apart. Both
-- limits grow with the age gap as the target moves.
local function radar_targets()
    local heading = math.rad(true_heading())
    local valid, bearings = {}, {}
    for _, slot in ipairs(radar_returns) do
        local range, age = slot.range:get(), slot.time:get()
        if range > 0 and age >= 0 then
            local azimuth = slot.azimuth:get()
            local key = string.format("%.3f/%.6f", range, azimuth)
            bearings[key] = return_bearings[key] or (heading + azimuth) % (2 * math.pi)
            valid[#valid + 1] = { range = range, age = age, bearing = bearings[key], friendly = slot.friendly:get() }
        end
    end
    return_bearings = bearings -- drops expired returns
    table.sort(valid, function(a, b) return a.age < b.age end)
    local targets = {}
    for _, candidate in ipairs(valid) do
        local match, best = nil, 2 -- closest target within both limits (score < 2)
        for _, target in ipairs(targets) do
            local tail = target.tail
            local gap = candidate.age - tail.age
            local azimuth_gap = math.abs((candidate.bearing - tail.bearing + math.pi) % (2 * math.pi) - math.pi)
            local azimuth_share = azimuth_gap / (SAME_TARGET_AZIMUTH + SAME_TARGET_TURN * gap)
            local range_share = math.abs(candidate.range - tail.range) / (SAME_TARGET_RANGE + SAME_TARGET_SPEED * gap)
            if azimuth_share < 1 and range_share < 1 and azimuth_share + range_share < best then
                match, best = target, azimuth_share + range_share
            end
        end
        if match then
            match.tail = candidate
        else
            candidate.tail = candidate
            targets[#targets + 1] = candidate
        end
    end
    return targets
end

-- Paints targets whose bearing the sweep crossed since the last draw, relative to
-- the current heading (heading-up scope).
local function paint_returns(previous, swept)
    local scale = RADAR_RADIUS / (RADAR_RANGES[radar_range_index] * METERS_PER_NM)
    local heading = math.rad(true_heading())
    for _, target in ipairs(radar_targets()) do
        local azimuth, distance = target.bearing - heading, target.range * scale
        if (math.deg(azimuth) - previous) % 360 <= swept and distance <= RADAR_RADIUS - 1 then
            local col = math.floor((RADAR_CX + distance * math.sin(azimuth) + 0.5) / 2)
            local row = math.floor((RADAR_CY - distance * math.cos(azimuth) + 0.5) / 2)
            painted[row * RADAR_CELLS + col] = {
                col = col, row = row,
                symbol = target.friendly == 1 and CONTACT_FRIENDLY or CONTACT_OTHER,
                expires = radar_clock + SWEEP_PERIOD + RADAR_REFRESH,
            }
        end
    end
    for key, blip in pairs(painted) do
        if blip.expires <= radar_clock then painted[key] = nil end
    end
end

-- avSimpleRadar device id (device_init.lua).

local function radar_powered()
    local radar = GetDevice(devices.RADAR)
    return radar ~= nil and radar:get_power()
end

-- < and > step the range while RADAR.BAS runs; SPACE switches the radar on and off.
local function radar_key(name)
    if name == "SPACE" then
        local radar = GetDevice(devices.RADAR)
        if radar then radar:set_power(not radar:get_power()) end
        painted = {}
        return
    end
    local step = name == "LESS" and -1 or (name == "GREATER" and 1 or 0)
    local index = math.max(1, math.min(#RADAR_RANGES, radar_range_index + step))
    if index ~= radar_range_index then
        radar_range_index = index
        painted = {}
    end
end

-- Static scope pixels, indexed y * RADAR_W + x: solid outer ring, own aircraft,
-- and the half-range ring dotted. Dots are spread evenly along the top-right quarter,
-- one at each end, and mirrored into the other quarters (the centre lies between
-- pixels), which doubles the dots at top, bottom, left and right.
local radar_base = {}
local quarter = {}
for y = 0, RADAR_H - 1 do
    for x = 0, RADAR_W - 1 do
        local dx, dy = x - RADAR_CX, y - RADAR_CY
        local distance = math.sqrt(dx * dx + dy * dy)
        radar_base[y * RADAR_W + x] = math.abs(distance - RADAR_RADIUS) < 0.5 or distance < 1
        if dx > 0 and dy < 0 and math.abs(distance - RADAR_RADIUS / 2) < 0.5 then
            quarter[#quarter + 1] = { x = x, y = y, bearing = math.atan2(dx, -dy) }
        end
    end
end
table.sort(quarter, function(a, b) return a.bearing < b.bearing end)
local quarter_dots = math.floor(#quarter / 2) + 1
for dot = 0, quarter_dots - 1 do
    local i = 1 + math.floor(dot * (#quarter - 1) / (quarter_dots - 1) + 0.5)
    local x, y = quarter[i].x, quarter[i].y
    local mx, my = RADAR_W - 1 - x, RADAR_H - 1 - y
    for _, p in ipairs({ { x, y }, { mx, y }, { x, my }, { mx, my } }) do
        radar_base[p[2] * RADAR_W + p[1]] = true
    end
end

-- Lights pixels along a ray from the centre; every step-th pixel for dotted rays.
local function radar_ray(pixels, bearing, step)
    local angle = math.rad(bearing)
    local i = 0
    for distance = 1, RADAR_RADIUS - 1, 0.5 do
        i = i + 1
        if i % step == 0 then
            local x = math.floor(RADAR_CX + distance * math.sin(angle) + 0.5)
            local y = math.floor(RADAR_CY - distance * math.cos(angle) + 0.5)
            pixels[y * RADAR_W + x] = true
        end
    end
end

-- Overwrites cells with ASCII text from a 0-based column.
local function overlay(cells, col, text)
    for i = 1, #text do cells[col + i] = text:sub(i, i) end
end

local function draw_radar(r)
    local powered = radar_powered()
    local pixels = {}
    for i, lit in pairs(radar_base) do pixels[i] = lit end
    if powered then
        local previous, swept = sweep_angle, 360 * RADAR_REFRESH / SWEEP_PERIOD
        sweep_angle = (sweep_angle + swept) % 360
        radar_clock = radar_clock + RADAR_REFRESH
        paint_returns(previous, swept)
        radar_ray(pixels, sweep_angle, 1)
        for _, behind in ipairs(SWEEP_TRAIL) do radar_ray(pixels, sweep_angle - behind, 3) end
    else
        painted = {}
    end

    write_row(r, "")
    write_row(r + 1, "RADAR")
    write_row(r + 2, "")
    for row = 0, RADAR_ROWS - 1 do
        local cells = {}
        for col = 0, RADAR_CELLS - 1 do
            local top, x = 2 * row * RADAR_W, 2 * col
            local mask = (pixels[top + x] and 1 or 0) + (pixels[top + x + 1] and 2 or 0)
                + (pixels[top + RADAR_W + x] and 4 or 0) + (pixels[top + RADAR_W + x + 1] and 8 or 0)
            cells[col + 1] = QUARTER[mask]
        end
        for _, blip in pairs(painted) do
            if blip.row == row then cells[blip.col + 1] = blip.symbol end
        end
        if row == 0 then
            overlay(cells, 0, "RNG " .. RADAR_RANGES[radar_range_index])
            overlay(cells, RADAR_CELLS - 8, string.format("HDG %03.0f", true_heading()))
        elseif row == RADAR_ROWS - 1 and not powered then
            overlay(cells, 0, "OFF")
        end
        write_row(r + 3 + row, table.concat(cells))
    end
end

-- LINK16.BAS: one table of all datalink tracks, nearest first, from the datalink computer
-- (Radio/Link16.lua). Senders transmit only with EPLRS on; the AWACS reports tracks only
-- with its AWACS task. ID: object id / 256 in hex (DCS ids end in 00). SRC: P own position
-- on 422.75 MHz (J2.2), T own position on 1092.5 MHz (TADIL J,16), S AWACS track (TADIL
-- J,23), "-" not heard. TN track number, I identity (F friend, H hostile), TY type.
-- BRG/NM from own position, AN altitude / 1000 ft, KT, CRS.
local LINK16_TRACKS = 17 -- rows; Radio/Link16.lua publishes up to 20
local LINK16_ROWS = 7 + LINK16_TRACKS -- title block, two frequency lines, header, tracks: 24
local link16_status = get_param_handle("LINK16_STATUS")
local link16_received = {}
for _, source in ipairs({ "P", "T", "S" }) do link16_received[source] = get_param_handle("LINK16_RX_" .. source) end
local link16_tracks = {}
for i = 1, LINK16_TRACKS do
    local base = string.format("LINK16_TRACK_%02d_", i)
    link16_tracks[i] = {}
    for _, field in ipairs({ "ID", "SRC", "TN", "IDENT", "TYPE", "LAT", "LON", "ALT", "SPD", "CRS" }) do
        link16_tracks[i][field] = get_param_handle(base .. field)
    end
end

-- Type codes as in the F-16C Radio/MIDS.lua (AirSpecificTypes).
local TYPE_NAMES = {
    [1] = "F4", [2] = "F5", [4] = "F14", [5] = "F15", [6] = "F16", [11] = "F111", [12] = "FA18",
    [16] = "J11A", [37] = "MF1", [41] = "M2K", [54] = "SU17", [58] = "SU24", [59] = "SU25",
    [62] = "MG21", [63] = "MG23", [64] = "MG25", [65] = "MG27", [71] = "MG19", [72] = "SU27",
    [73] = "MG29", [74] = "MG31", [88] = "SU30", [89] = "SU33", [90] = "SU34", [93] = "SU39",
    [257] = "A6", [259] = "A10", [261] = "B1", [262] = "B52", [281] = "AJ37", [288] = "GR1",
    [291] = "TU16", [293] = "TU22", [294] = "TU95", [295] = "T142", [298] = "T160", [303] = "F117",
    [322] = "GR4", [323] = "AV8B", [512] = "E2", [513] = "E3", [516] = "EA6", [525] = "KC10",
    [526] = "C130", [527] = "K135", [544] = "S3", [566] = "KJ2K", [601] = "IL76", [789] = "L39",
    [1031] = "C130", [1091] = "AN26", [1093] = "AN30", [1100] = "IL76", [1106] = "YK40",
    [1125] = "C17", [1137] = "IL78", [1280] = "AH1", [1298] = "SH3", [1299] = "SH60",
    [1304] = "UH60", [1335] = "MI8", [1345] = "KA27", [1348] = "MI28", [1399] = "LYNX",
    [2200] = "JF17", [4093] = "UKN",
}
local IDENTITY = { [3] = "F", [6] = "H" }
local EARTH_RADIUS_NM = 3440.065

-- Own latitude and longitude in degrees, or nil.
local function own_position()
    local lat, lon
    pcall(function()
        local x, _, z = sensor:getSelfCoordinates()
        local geo = lo_to_geo_coords(x, z)
        lat, lon = geo.lat, geo.lon
    end)
    if type(lat) == "number" and type(lon) == "number" then return lat, lon end
end

-- Great-circle range (NM) and initial true bearing (deg) from point 1 to point 2.
local function range_bearing(lat1, lon1, lat2, lon2)
    local p1, p2 = math.rad(lat1), math.rad(lat2)
    local dl = math.rad(lon2 - lon1)
    local a = math.sin((p2 - p1) / 2) ^ 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ^ 2
    local range = 2 * EARTH_RADIUS_NM * math.asin(math.min(1, math.sqrt(a)))
    local bearing = math.deg(math.atan2(math.sin(dl) * math.cos(p2),
        math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl))) % 360
    return range, bearing
end

local LINK16_HEADER = string.format("%-3s %-3s %-4s %1s %-4s %3s %3s %2s %3s %3s",
    "ID", "SRC", "TN", "I", "TY", "BRG", "NM", "AN", "KT", "CRS")

local function draw_link16(r)
    write_row(r, "")
    write_row(r + 1, "LINK 16")
    write_row(r + 2, "")
    if link16_status:get() < 0.5 then
        write_row(r + 3, "NO TERMINAL")
        for row = r + 4, r + LINK16_ROWS - 1 do write_row(row, "") end
        return
    end
    write_row(r + 3, string.format("422.75 MHZ   RX P %d", link16_received.P:get()))
    write_row(r + 4, string.format("1092.50 MHZ  RX T %d  S %d", link16_received.T:get(), link16_received.S:get()))
    write_row(r + 5, "")
    write_row(r + 6, LINK16_HEADER)
    local first_row = r + 7
    local own_lat, own_lon = own_position()
    local rows = {}
    for i = 1, LINK16_TRACKS do
        local track = link16_tracks[i]
        local id = track.ID:get()
        if id > 0 then
            local range, bearing
            if own_lat then range, bearing = range_bearing(own_lat, own_lon, track.LAT:get(), track.LON:get()) end
            local tn, ident, type_code = track.TN:get(), track.IDENT:get(), track.TYPE:get()
            local sources = track.SRC:get()
            rows[#rows + 1] = {
                range = range or math.huge,
                text = string.format("%03X %-3s %-4s %1s %-4s %3s %3s %2.0f %3.0f %03.0f",
                    math.floor(id / 256) % 0x1000,
                    type(sources) == "string" and sources or "---",
                    tn > 0 and string.format("%d", tn):sub(1, 4) or "",
                    IDENTITY[ident] or (ident >= 0 and string.format("%d", ident) or "-"),
                    type_code > 0 and (TYPE_NAMES[type_code] or string.format("%d", type_code)):sub(1, 4) or "",
                    bearing and string.format("%03.0f", bearing) or "---",
                    range and string.format("%3.0f", math.min(999, range)) or "---",
                    math.min(99, track.ALT:get() / 1000), math.min(999, track.SPD:get()), track.CRS:get()),
            }
        end
    end
    table.sort(rows, function(a, b) return a.range < b.range end)
    for i = 1, LINK16_TRACKS do write_row(first_row + i - 1, rows[i] and rows[i].text or "") end
end

-- prefix: typed alias (AV, AVIONICS, LOAD"C:AV...) that loads the program; aliases add
-- further prefixes.
---@class AtariProgram
---@field file string cassette file name
---@field prefix string typed alias that loads the program
---@field aliases? string[] further prefixes
---@field rows integer screen rows the program draws
---@field refresh number redraw interval in seconds
---@field draw fun(first_row: integer)
---@field key? fun(name: string) key handler while the program runs
---@type AtariProgram[]
local PROGRAMS = {
    { file = "AVIONICS.BAS", prefix = "AV", rows = 9, refresh = 0.1, draw = draw_avionics },
    { file = "NAV.BAS", prefix = "NAV", rows = 7 + COMPASS_SIZE, refresh = 0.2, draw = draw_nav },
    { file = "RADAR.BAS", prefix = "RAD", rows = 3 + RADAR_ROWS, refresh = RADAR_REFRESH, draw = draw_radar, key = radar_key },
    { file = "RWR.BAS", prefix = "RWR", rows = RWR_CONTACTS + 4, refresh = 0.25, draw = draw_rwr },
    { file = "LINK16.BAS", prefix = "LINK", aliases = { "L16", "L" }, rows = LINK16_ROWS, refresh = 0.5, draw = draw_link16 },
}
local PROGRAM = {}
for _, program in ipairs(PROGRAMS) do PROGRAM[program.prefix] = program end
-- Console keys: clear the screen and load their program.
local CONSOLE_PROGRAMS = { OPTION = PROGRAM.AV, SELECT = PROGRAM.NAV, START = PROGRAM.RWR, HELP = PROGRAM.RAD }

local function find_program(name)
    for _, program in ipairs(PROGRAMS) do
        if name:sub(1, #program.prefix) == program.prefix then return program end
        for _, alias in ipairs(program.aliases or {}) do
            if name:sub(1, #alias) == alias then return program end
        end
    end
end

local function run_program()
    local program = loaded_program
    if not program then return end
    -- Keep the output on screen below the current line.
    while row + program.rows > ROWS do
        scroll()
        row = row - 1
    end
    program_row = row
    state = "running"
    refresh_timer = 0
end

local function stop_program()
    state = "ready"
    col, row = LEFT_MARGIN, program_row + (loaded_program and loaded_program.rows or 1) - 1
    new_line()
    print_line("STOPPED AT LINE 40")
    print_line("READY")
end

-- BASIC prompt -------------------------------------------------------------------

-- Typed loads play the cassette sound. program is nil for a file that is not on
-- the cassette.
local function load_from_cassette(program)
    state = "loading"
    found_program = program
    timer = LOAD_TIME
    if load_sound then load_sound:play_once() end
end

-- Parses the entered line. LOAD"C:<file>", RUN"C:<file>" and CLOAD"C:<file>" load the
-- program whose prefix starts the file name; a bare alias such as AV, RAD or RWR does
-- the same, and a bare CLOAD loads AVIONICS.BAS.
local function execute(line)
    local command = line:upper()
    local file = command:match('^C?LOAD%s*"C:([^"]*)') or command:match('^RUN%s*"C:([^"]*)')
    if command == "CLOAD" then
        load_from_cassette(PROGRAM.AV)
    elseif file then
        load_from_cassette(find_program(file))
    elseif command == "RUN" then
        if loaded_program then run_program() else print_line("READY") end
    elseif command == "NEW" then
        loaded_program = nil
        print_line("READY")
    elseif find_program(command) then
        load_from_cassette(find_program(command))
    end
end

local function finish_loading()
    state = "ready"
    if found_program then
        -- The program replaces the screen, its title on the second line.
        clear_screen()
        loaded_program = found_program
        run_program()
    else
        print_line("ERROR-  170")
        print_line("READY")
    end
end

local function return_key()
    local line = rows[row]:sub(LEFT_MARGIN + 1):match("^%s*(.-)%s*$")
    new_line()
    if line ~= "" then execute(line) end
end

-- Key handling ---------------------------------------------------------------------

local function handle_key(name, shift)
    if name == "RESET" then boot() return end
    if state == "running" then
        if name == "BREAK" then
            stop_program()
        elseif loaded_program and loaded_program.key then
            loaded_program.key(name)
        end
        return
    end
    if state ~= "ready" then return end

    if name == "SHIFT_L" or name == "SHIFT_R" then sticky_shift = true return end
    if name == "CONTROL" then sticky_control = true return end
    shift = shift or sticky_shift
    local control = sticky_control or key_down.CONTROL
    sticky_shift, sticky_control = false, false

    if control and CURSOR_MOVES[name] then
        local move = CURSOR_MOVES[name]
        col = math.max(0, math.min(COLS - 1, col + move[1]))
        row = math.max(0, math.min(ROWS - 1, row + move[2]))
    elseif name == "RETURN" then
        return_key()
    elseif name == "BACKSPACE" then
        if shift then
            rows[row] = BLANK
            col = LEFT_MARGIN
        elseif col > LEFT_MARGIN then
            col = col - 1
            set_char(col, row, " ")
        end
    elseif name == "LESS" and (shift or control) then
        clear_screen()
    elseif name == "TAB" then
        col = math.min(COLS - 1, (math.floor(col / 8) + 1) * 8)
    elseif name == "CAPS" then
        lowercase = not lowercase
    elseif #name == 1 and name:match("%a") then
        put_char((lowercase and not shift) and name:lower() or name)
    elseif CHARS[name] then
        put_char(shift and CHARS[name][2] or CHARS[name][1])
    end
end

local function set_key_argument(name, value)
    main_panel:set_argument_value(arguments.ATARI.KEYS[name], value)
end

-- Console keys: stop whatever runs, clear the screen and
-- run the program at once, without the cassette load.
local function run_shortcut(program)
    clear_screen()
    loaded_program = program
    run_program()
end
-- TV touch -------------------------------------------------------------------------

-- Native indicator_touch.cpp publishes clicks on the screen; TOUCH_COUNT changes on each.
local touch_x = get_param_handle("TOUCH_X")
local touch_y = get_param_handle("TOUCH_Y")
local touch_button = get_param_handle("TOUCH_BUTTON")
local touch_count = get_param_handle("TOUCH_COUNT")
local touch_seen = 0

-- Playfield share of the page, as in Displays/Common/text_screen.lua.
local PLAYFIELD_X, PLAYFIELD_Y = 0.84, 0.82

local function check_touch()
    local count = touch_count:get()
    if count == touch_seen then return end
    touch_seen = count
    if state ~= "ready" then return end

    local x, y = touch_x:get(), touch_y:get()
    local cell_col = math.floor((x + PLAYFIELD_X) / (2 * PLAYFIELD_X) * COLS)
    local cell_row = math.floor((PLAYFIELD_Y - y) / (2 * PLAYFIELD_Y) * ROWS)
    if col > LEFT_MARGIN then new_line() end
    print_line(string.format("TOUCH C%d R%d X%+.3f Y%+.3f B%d", cell_col, cell_row, x, y, touch_button:get()))
end

-- Device callbacks -----------------------------------------------------------------

for _, command in pairs(cmd.KEYS) do device:listen_command(command) end
device:listen_command(cmd.SHIFT)

for r = 1, ROWS do line_params[r] = get_param_handle("ATARI_LINE_" .. r) end

make_default_activity(UPDATE_STEP)

function post_initialize()
    -- Positioned at the keyboard: cockpit coordinates relative to the cockpit EDM origin
    -- (Views.lua CockpitLocalPoint), x forward, y up, z right.
    sound_host = create_sound_host("ATARI_800XL", "3D", 0.334, -1.03, 1.026)
    key_sound = sound_host:create_sound("FlyingCarpet/AtariKey")
    load_sound = sound_host:create_sound("FlyingCarpet/AtariCassetteLoad")
    boot()
    touch_seen = touch_count:get()
    publish()
end

function SetCommand(command, value)
    local down = value > 0.5
    if command == cmd.SHIFT then
        shift_held = down
        set_key_argument("SHIFT_L", down and 1 or 0)
        return
    end
    local name = KEY_NAMES[command]
    if not name then return end
    -- Input bindings bypass the clickable, so move the key here as well.
    set_key_argument(name, down and 1 or 0)
    if down and not key_down[name] then
        local shift = shift_held or key_down.SHIFT_L or key_down.SHIFT_R
        key_down[name] = true
        -- Key click on press only; clickabledata.lua turns off the DCS standard click.
        if key_sound and not SILENT_KEYS[name] then key_sound:play_once() end
        if CONSOLE_PROGRAMS[name] then
            if key_sound then key_sound:play_once() end -- console keys are otherwise silent
            run_shortcut(CONSOLE_PROGRAMS[name])
        else
            handle_key(name, shift)
        end
    elseif not down then
        key_down[name] = nil
    end
end

function update()
    check_touch()
    if state == "loading" then
        timer = timer - UPDATE_STEP
        if timer <= 0 then finish_loading() end
    elseif state == "running" and loaded_program then
        refresh_timer = refresh_timer - UPDATE_STEP
        if refresh_timer <= 0 then
            loaded_program.draw(program_row)
            refresh_timer = loaded_program.refresh
        end
    end
    publish()
end

need_to_be_closed = false
