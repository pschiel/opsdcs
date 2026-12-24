-- Class: avLuaDevice
-- Publishes the MFD text pages of devices that do not write their own (pages and layout:
-- Displays/MFD/MFD_pages.lua, Displays/MFD/MFD_helpers.lua mfd.text_page): HOME, INTERCOM, ATTITUDE,
-- FRONT PANEL, SYNC and FLIGHT DATA. Reads shared parameters, device getters and cockpit or
-- exterior arguments only; it changes nothing.
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local text = dofile(LockOn_Options.script_path .. "Common/text_lines.lua")
local row, on_off = text.row, text.on_off
local main_panel = GetDevice(0)
local sensors = get_base_data()

local pages = {
    home = text.page("DEBUG_MOD_HOME"),
    intercom = text.page("DEBUG_MOD_INTERCOM"),
    attitude = text.page("DEBUG_MOD_ATTITUDE"),
    panel = text.page("DEBUG_MOD_PANEL"),
    sync = text.page("DEBUG_MOD_SYNC"),
    flight = text.page("DEBUG_MOD_FLIGHT"),
}

-- Numeric parameter; 0 while unset or while it holds text.
local params = {}
local function param(name)
    params[name] = params[name] or get_param_handle(name)
    return tonumber(params[name]:get()) or 0
end

-- Optional device getter: nil when the device or method is missing.
local function call(device_id, method)
    local dev = GetDevice(device_id)
    if not dev then return nil end
    local ok, value = pcall(function() return dev[method](dev) end)
    if ok then return value end -- keeps a false flag
end

local function number(value, format)
    return type(value) == "number" and string.format(format, value) or "--"
end

-- avBaseIKP warning flags are booleans (true = flag shown).
local function flag(value)
    if type(value) == "boolean" then return value and "SHOWN" or "HIDDEN" end
    return number(value, "%.2f")
end

local function down_up(down) return down and "DOWN" or "UP" end

-- Radio names by device ID (devices.lua); DEBUG_MOD_RADIO_SELECT holds the transmitting one.
-- Power parameters: DEBUG_MOD_<key>_POWER (Systems/Front_Panel.lua). Page RADIOS has the details.
local radios = {
    { devices.UHF1_RADIO, "UHF1", "U1" }, { devices.UHF2_RADIO, "UHF2", "U2" },
    { devices.UHF_GUARD_RADIO, "UHF_GUARD", "UG" },
    { devices.VHF_AM_RADIO, "VHF_AM", "VA" }, { devices.VHF_FM_RADIO, "VHF_FM", "VF" },
}
local radio_names = { [devices.UHF1_RADIO] = "UHF1", [devices.UHF2_RADIO] = "UHF2",
    [devices.UHF_GUARD_RADIO] = "UHF G", [devices.VHF_AM_RADIO] = "VHF AM", [devices.VHF_FM_RADIO] = "VHF FM" }
local function transmitter() return radio_names[param("DEBUG_MOD_RADIO_SELECT")] or "--" end
-- Short names of the radios whose power switch is on.
local function radios_on()
    local on = {}
    for _, radio in ipairs(radios) do
        if param("DEBUG_MOD_" .. radio[2] .. "_POWER") > 0.5 then on[#on + 1] = radio[3] end
    end
    return #on > 0 and table.concat(on, " ") or "OFF"
end
local exterior = get_aircraft_draw_argument_value
local exterior_args = arguments.EXTERIOR
local panel_args = arguments.FRONT_PANEL

local function home()
    pages.home.set({
        row("POWER", string.format("BATT %s  GEN %s", on_off(param("DEBUG_MOD_BATTERY") > 0.5),
            on_off(param("DEBUG_MOD_GENERATOR") > 0.5))),
        row("DC BUS", string.format("%.1f V", param("DEBUG_MOD_POWER_BUS"))),
        row("RADIOS ON", radios_on()),
        row("TRANSMIT", transmitter()),
        row("GND ICS", on_off(param("DEBUG_MOD_GROUND_INTERCOM") > 0.5)),
        " ",
        row("GEAR", down_up(exterior(exterior_args.GEAR.NOSE.EXTENSION) > 0.5)),
        row("HOOK", down_up(exterior(exterior_args.HOOK) > 0.5)),
        row("LAUNCH BAR", down_up(exterior(exterior_args.LAUNCH_BAR) > 0.5)),
        row("CANOPY", string.format("%.2f", exterior(exterior_args.CANOPY))),
        row("MASTER ARM", on_off(param("DEBUG_MOD_WEAPON_ARMED") > 0.5)),
        row("STATION", string.format("%d", param("DEBUG_MOD_WEAPON_STATION"))),
    })
end

local function intercom()
    local ground = param("DEBUG_MOD_GROUND_INTERCOM") > 0.5
    pages.intercom.set({
        row("GND ICS", on_off(ground)),
        row("WIRE", (ground and param("DEBUG_MOD_POWER_BUS") > 0) and "LIVE" or "DEAD"),
        row("SIGNAL", number(call(devices.INTERCOM, "get_signal_level"), "%.2f")),
        row("NOISE", number(call(devices.INTERCOM, "get_noise_level"), "%.2f")),
        row("TRANSMIT", transmitter()),
    })
end

-- avBaseIKP getters in radians; compass pointers arguments.STANDBY_COMPASS
-- (Systems/Standby_Compass.lua: one turn = arg 1).
local function attitude()
    local deg = function(value) return value and math.deg(value) end
    pages.attitude.set({
        "ADI",
        row("PITCH", number(deg(call(devices.ADI, "get_pitch")), "%.1f deg")),
        row("BANK", number(deg(call(devices.ADI, "get_bank")), "%.1f deg")),
        row("SLIP", number(call(devices.ADI, "get_sideslip"), "%.2f")),
        row("ATT FLAG", flag(call(devices.ADI, "get_attitude_warn_flag_val"))),
        row("STEER FLAG", flag(call(devices.ADI, "get_steering_warn_flag_val"))),
        " ",
        "COMPASS",
        row("HEADING", string.format("%.0f deg", main_panel:get_argument_value(arguments.STANDBY_COMPASS.HEADING) * 360)),
        row("PITCH", string.format("%.1f deg", main_panel:get_argument_value(arguments.STANDBY_COMPASS.PITCH) * 360)),
        row("BANK", string.format("%.1f deg", main_panel:get_argument_value(arguments.STANDBY_COMPASS.BANK) * 360)),
    })
end

-- Switch position (cockpit arg, -1 = left/down) next to the EFM state (exterior arg).
local function panel()
    local function switch(arg, exterior_arg)
        return string.format("SW %-4s EFM %s", main_panel:get_argument_value(arg) < 0 and "DN" or "UP",
            exterior(exterior_arg) > 0.5 and "DN" or "UP")
    end
    pages.panel.set({
        row("GEAR", switch(panel_args.L_SWITCH_1, exterior_args.GEAR.NOSE.EXTENSION)),
        row("LAUNCH BAR", switch(panel_args.L_SWITCH_2, exterior_args.LAUNCH_BAR)),
        row("HOOK", switch(panel_args.L_SWITCH_3, exterior_args.HOOK)),
        row("MASTER ARM", main_panel:get_argument_value(panel_args.R_SWITCH_1) > 0 and "ON" or "OFF"),
        row("WPN SEL", string.format("%.0f", param("DEBUG_MOD_STATION_SELECT"))),
        row("UHF1 PRESET", string.format("%d", math.floor((main_panel:get_argument_value(panel_args.L_ROTARY_1) + 1) / 0.5 + 0.5) + 1)),
        row("CANOPY", string.format("%.2f", (main_panel:get_argument_value(panel_args.R_ROTARY_3) + 1) / 2)),
        row("MIRROR TILT", string.format("%.2f", param("DEBUG_MOD_MIRROR_TILT"))),
        row("MIRROR YAW", string.format("%.2f", param("DEBUG_MOD_MIRROR_YAW"))),
        row("MFD PAGES", string.format("L%d C%d R%d", param("DEBUG_MOD_MFD_L_PAGE"),
            param("DEBUG_MOD_MFD_C_PAGE"), param("DEBUG_MOD_MFD_R_PAGE"))),
    })
end

-- Systems/Sync.lua, EFM/src/cockpit/sync_device.cpp.
local function sync()
    pages.sync.set({
        row("SEAT", string.format("%d", get_player_crew_index())),
        row("CONTROL", param("SYNC_FM_MASTER") > 0.5 and "YES" or "NO"),
        row("THROTTLE", string.format("%.2f", param("DEBUG_MOD_THROTTLE_AXIS"))),
    })
end

local function flight()
    local vx, vy, vz = sensors.getSelfVelocity()
    local kmh = function(mps) return string.format("%.0f km/h", mps * 3.6) end
    pages.flight.set({
        row("ALT", string.format("%.0f m", sensors.getBarometricAltitude())),
        row("TAS", kmh(sensors.getTrueAirSpeed())),
        row("GS", kmh(math.sqrt(vx * vx + vy * vy + vz * vz))),
        row("IAS", kmh(sensors.getIndicatedAirSpeed())),
        row("MACH", string.format("%.2f", sensors.getMachNumber())),
        row("G", string.format("%.1f", sensors.getVerticalAcceleration())),
    })
end

-- Each page in its own pcall: an error on one page must not stop the others.
local builders = { home = home, intercom = intercom, attitude = attitude, panel = panel, sync = sync, flight = flight }
local reported = {}
make_default_activity(0.2)
function update()
    for name, build in pairs(builders) do
        local ok, err = pcall(build)
        if not ok and not reported[name] then
            reported[name] = true
            log.error("[debug-mod:status-pages] " .. name .. ": " .. tostring(err))
        end
    end
end

need_to_be_closed = false
