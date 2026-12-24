-- Class: avSimpleRadar
-- debug-mod.lua declares Sensors.RADAR.
-- The electrical script publishes DC Bus 1 voltage for the RWR and radar.
power_bus_handle = "DEBUG_MOD_POWER_BUS"

-- Keep native radar outputs distinct from other aircraft/cockpit parameters.
export_prefix = "DEBUG_MOD_"

-- Native field spelling is perfomance. A 3 degree beam without scan_speed, tracking_elevation or
-- stabilization detects only once, at mission start (flying-carpet radar.lua).
-- max_available_distance also sets how far targets are detected: 150 km finds fighters at about 50 km
-- head-on, 30 km crossing (60 km: 28 / 19 km); tail-on targets much closer, low altitude less.
local max_range = 150000 -- m
perfomance = {
    roll_compensation_limits = {math.rad(-180), math.rad(180)},
    pitch_compensation_limits = {math.rad(-45), math.rad(45)},
    tracking_azimuth = {math.rad(-30), math.rad(30)},
    tracking_elevation = {math.rad(-30), math.rad(30)},
    scan_volume_azimuth = math.rad(60),
    scan_volume_elevation = math.rad(30),
    scan_beam = math.rad(4),
    scan_speed = math.rad(180),
    max_available_distance = max_range,
    dead_zone = 300,
    ground_clutter = {
        sea = {0, 0, 0},
        land = {0, 0, 0},
        artificial = {0, 0, 0},
        max_distance = max_range,
        rays_density = 0.01,
    },
}

-- Lock controls are stock input actions that the native class handles (Input/DebugMod):
-- iCommandPlane_LockOn_start/_finish (509/510) lock the return under the cursor,
-- iCommandPlaneRadarLeft/Right/Up/Down (88-91) and ...Stop (235) move the cursor.
-- RADAR.CURSOR_NEXT moves the cursor onto a target by writing the cursor parameters; locking stays
-- with the native class. The script also limits the cursor, shows the state and logs mode changes.
dofile(LockOn_Options.script_path .. "command_defs.lua")
local dev = GetSelf() --[[@as avSimpleRadar]]
local bus = get_param_handle(power_bus_handle)
local radar_mode = get_param_handle(export_prefix .. "RADAR_MODE")
local tdc_range = get_param_handle(export_prefix .. "RADAR_TDC_RANGE")
local tdc_azimuth = get_param_handle(export_prefix .. "RADAR_TDC_AZIMUTH")
local stt_range = get_param_handle(export_prefix .. "RADAR_STT_RANGE")
local stt_azimuth = get_param_handle(export_prefix .. "RADAR_STT_AZIMUTH")
local stt_elevation = get_param_handle(export_prefix .. "RADAR_STT_ELEVATION")
local scan_azimuth = get_param_handle(export_prefix .. "SCAN_ZONE_ORIGIN_AZIMUTH")
local scan_elevation = get_param_handle(export_prefix .. "SCAN_ZONE_ORIGIN_ELEVATION")
local scan_width = get_param_handle(export_prefix .. "SCAN_ZONE_VOLUME_AZIMUTH")
local scan_knob = get_param_handle("DEBUG_MOD_MIRROR_YAW")
-- Front panel right column: range (display range of the air radar pages, EFM/src/cockpit/air_radar_pages.cpp),
-- azimuth scan width and antenna elevation.
local ranges = {15, 30, 60, 120} -- km
local widths = {60, 30, 10} -- deg, full width (+-30 / +-15 / +-5)
local elevation_step, elevation_limit = 2, 20 -- deg
local range_index, width_index, elevation = 3, 1, 0 -- 60 km
local range_param = get_param_handle("DEBUG_MOD_AIR_RADAR_RANGE")
local contact_count = 128 -- two targets in the beam (stub: RADAR_CONTACT slots)
local displayed_returns = 5
local text = dofile(LockOn_Options.script_path .. "Common/text_lines.lua")
local page = text.page("DEBUG_MOD_RADAR") -- MFD page RADAR
local contacts = {}
for i = 1, contact_count do
    local prefix = export_prefix .. string.format("RADAR_CONTACT_%02d_", i)
    contacts[i] = {
        range = get_param_handle(prefix .. "RANGE"),
        azimuth = get_param_handle(prefix .. "AZIMUTH"),
        elevation = get_param_handle(prefix .. "ELEVATION"),
        time = get_param_handle(prefix .. "TIME"),
        friendly = get_param_handle(prefix .. "FRIENDLY"),
        rcs = get_param_handle(prefix .. "RCS"),
        nctr = get_param_handle(prefix .. "NCTR"),
        vx = get_param_handle(prefix .. "VX"),
        vy = get_param_handle(prefix .. "VY"),
        vz = get_param_handle(prefix .. "VZ"),
        rnd = get_param_handle(prefix .. "RND"),
        noise = get_param_handle(prefix .. "NOISE"),
        rcs_coeff = get_param_handle(prefix .. "RCS_COEFF"),
    }
end
local mode_names = {"OFF", "SCAN", "ACQUISITION", "TRACKING", "BIT"}

-- Power the radar, stabilize and center its forward scan. The bus can still cut power.
function post_initialize()
    for _, name in ipairs({"RADAR_PITCH_BANK_STABILIZATION", "RADAR_PITCH_STABILIZATION", "RADAR_BANK_STABILIZATION"}) do
        get_param_handle(export_prefix .. name):set(1)
    end
    scan_azimuth:set(0)
    dev:set_power(true)
end

local function clamp(handle, low, high)
    local value = handle:get()
    if value < low then handle:set(low) elseif value > high then handle:set(high) end
end

-- Targets from the returns of the last 3 s, nearest first. Returns of the same type within 1.5 km
-- and 2 deg count as one target (its newest return).
local function same_target(a, range, azimuth)
    return math.abs(a.range - range) < 1500 and math.abs(a.azimuth - azimuth) < math.rad(2)
end

local function find_targets()
    local returns, targets = {}, {}
    for _, contact in ipairs(contacts) do
        local range, time = contact.range:get(), contact.time:get()
        if range > 0 and time >= 0 and time < 3 then
            returns[#returns + 1] = {range = range, time = time, azimuth = contact.azimuth:get(), nctr = contact.nctr:get()}
        end
    end
    table.sort(returns, function(a, b) return a.time < b.time end)
    for _, r in ipairs(returns) do
        local known = false
        for _, target in ipairs(targets) do
            known = known or (target.nctr == r.nctr and same_target(target, r.range, r.azimuth))
        end
        if not known then targets[#targets + 1] = r end
    end
    table.sort(targets, function(a, b) return a.range < b.range end)
    return targets
end

-- Range, scan width and antenna elevation from the front panel; the native class reads the scan zone parameters,
-- update() writes them.
local function set_controls(command, value)
    local cmd = device_commands.RADAR
    if command == cmd.RANGE and value ~= 0 then
        range_index = math.max(1, math.min(#ranges, range_index + (value > 0 and 1 or -1)))
    elseif command == cmd.AZIMUTH_WIDTH and value > 0.5 then
        width_index = width_index % #widths + 1
    elseif command == cmd.ELEVATION_UP and value > 0.5 then
        elevation = math.min(elevation_limit, elevation + elevation_step)
    elseif command == cmd.ELEVATION_DOWN and value > 0.5 then
        elevation = math.max(-elevation_limit, elevation - elevation_step)
    else
        return false
    end
    log.info(string.format("[debug-mod:radar] range %d km, width %d deg, elevation %+d deg",
        ranges[range_index], widths[width_index], elevation))
    return true
end

-- Cursor onto the target after the one under the cursor, otherwise onto the nearest.
function SetCommand(command, value)
    if set_controls(command, value) then return end
    if command ~= device_commands.RADAR.CURSOR_NEXT or value < 0.5 then return end
    local targets = find_targets()
    if #targets == 0 then
        print_message_to_user("[radar] No target")
        return
    end
    local index = 1
    for i, target in ipairs(targets) do
        if same_target(target, tdc_range:get(), tdc_azimuth:get()) then index = i % #targets + 1 end
    end
    local target = targets[index]
    tdc_range:set(target.range)
    tdc_azimuth:set(target.azimuth)
    print_message_to_user(string.format("[radar] Cursor on target %d/%d: %s %.1f km %.0f deg", index, #targets,
        tostring(target.nctr), target.range / 1000, math.deg(target.azimuth)))
end

-- Front-panel rotary 2 steers the scan center through +/-30 degrees. Logs changes of power and
-- radar mode, and the cursor and tracked target at each mode change.
make_default_activity(0.2)
local last_status
function update()
    scan_azimuth:set(math.rad(30) * scan_knob:get())
    scan_elevation:set(math.rad(elevation))
    scan_width:set(math.rad(widths[width_index]))
    range_param:set(ranges[range_index])
    clamp(tdc_range, 0, max_range)
    clamp(tdc_azimuth, math.rad(-30), math.rad(30))
    local status = tostring(dev:get_power()) .. "/" .. tostring(radar_mode:get())
    if status ~= last_status then
        log.info(string.format(
            "[debug-mod:radar] power/mode=%s bus=%.1f tdc=%.0fm/%.1fdeg stt=%.0fm/%.1fdeg/%.1fdeg",
            status, bus:get(), tdc_range:get(), math.deg(tdc_azimuth:get()),
            stt_range:get(), math.deg(stt_azimuth:get()), math.deg(stt_elevation:get())))
        last_status = status
    end
    local mode = radar_mode:get()
    local valid = {}
    for i = 1, contact_count do
        local contact = contacts[i]
        local range = contact.range:get()
        local time = contact.time:get()
        if range > 0 and time >= 0 then
            valid[#valid + 1] = {slot = i, contact = contact, range = range, time = time}
        end
    end
    -- Newest returns first; each slot is a raw return, not necessarily a distinct target.
    table.sort(valid, function(a, b) return a.time < b.time end)
    local row = "%-3s %-6s %5s %4s %3s %s" -- slot, NCTR type, range km, az/el deg, friendly
    local lines = {
        text.row("MODE", string.format("%s (%d)", mode_names[mode + 1] or "UNKNOWN", mode)),
        text.row("POWER", string.format("%s  %.1f V", text.on_off(dev:get_power()), bus:get())),
        text.row("SCAN", string.format("AZ %+.0f EL %+.0f W%.0f %dKM", math.deg(scan_azimuth:get()),
            math.deg(scan_elevation:get()), math.deg(scan_width:get()), ranges[range_index])),
        text.row("CURSOR", string.format("%.1f km %.0f deg", tdc_range:get() / 1000, math.deg(tdc_azimuth:get()))),
        text.row("TRACK", mode == 3 and string.format("%.1f km %.0f/%.0f", stt_range:get() / 1000,
            math.deg(stt_azimuth:get()), math.deg(stt_elevation:get())) or "--"),
        text.row("RETURNS", string.format("%d / %d", #valid, contact_count)),
        string.format(row, "NR", "TYPE", "KM", "AZ", "EL", "F"),
    }
    for i = 1, math.min(displayed_returns, #valid) do
        local entry = valid[i]
        local contact = entry.contact
        lines[#lines + 1] = string.format(row, string.format("%03d", entry.slot),
            tostring(contact.nctr:get()):sub(1, 6), string.format("%.1f", entry.range / 1000),
            string.format("%.0f", math.deg(contact.azimuth:get())),
            string.format("%.0f", math.deg(contact.elevation:get())),
            contact.friendly:get() > 0.5 and "Y" or "-")
    end
    page.set(lines)
end

need_to_be_closed = false
