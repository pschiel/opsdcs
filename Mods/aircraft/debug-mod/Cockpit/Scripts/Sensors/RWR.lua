-- Class: avSimpleRWR
-- debug-mod.lua declares Sensors.RWR.
-- Systems/Electrics.lua writes DC bus voltage to the shared power bus.
-- For this RWR, zero disables power; positive values enable it when set_power(true).
-- Only avSimpleRWR and avSimpleRadar read power_bus_handle.
power_bus_handle = "DEBUG_MOD_POWER_BUS"
MaxThreats = 8
EmitterLiveTime = 7.0
RWR_detection_coeff = 0.85

-- Four broad sectors around the aircraft origin; refine the geometry for a
-- real exterior model. Coordinates use the aircraft x-forward/z-right frame.
eyes = {}
for i, azimuth in ipairs({45, -45, 135, -135}) do
    eyes[i] = {
        position = {x = 0, y = 0, z = 0},
        orientation = {azimuth = math.rad(azimuth), elevation = 0},
        field_of_view = math.rad(120),
    }
end

local dev = GetSelf() --[[@as avSimpleRWR]]
local bus = get_param_handle(power_bus_handle)
-- Read the built-in RWR's named contact outputs without replacing them.
local contacts = {}
for i = 1, MaxThreats do
    local prefix = string.format("RWR_CONTACT_%02d_", i)
    contacts[i] = {
        unit = get_param_handle(prefix .. "UNIT_TYPE"),
        signal = get_param_handle(prefix .. "SIGNAL"),
        power = get_param_handle(prefix .. "POWER"),
        azimuth = get_param_handle(prefix .. "AZIMUTH"),
        elevation = get_param_handle(prefix .. "ELEVATION"),
        time = get_param_handle(prefix .. "TIME"),
        priority = get_param_handle(prefix .. "PRIORITY"),
        source = get_param_handle(prefix .. "SOURCE"),
        general_type = get_param_handle(prefix .. "GENERAL_TYPE"),
    }
end
local text = dofile(LockOn_Options.script_path .. "Common/text_lines.lua")
local page = text.page("DEBUG_MOD_RWR") -- MFD page RWR

make_default_activity(0.2)
local last_power, last_bus, last_contact

-- Enable the receiver; the named bus still controls its effective power.
function post_initialize()
    dev:set_power(true)
    log.info("[debug-mod:rwr] initialized; bus=" .. tostring(bus:get())
        .. " power=" .. tostring(dev:get_power()))
end

-- Log changes in bus/power and the first contact without logging every tick.
function update()
    local voltage = bus:get()
    local powered = dev:get_power()
    if voltage ~= last_bus or powered ~= last_power then
        log.info("[debug-mod:rwr] bus=" .. tostring(voltage)
            .. " power=" .. tostring(powered))
        last_bus, last_power = voltage, powered
    end

    local first = contacts[1]
    local unit = first.unit:get()
    local signal = first.signal:get()
    local contact = tostring(unit) .. "/" .. tostring(signal)
    if contact ~= last_contact then
        log.info("[debug-mod:rwr] contact_01=" .. contact)
        last_contact = contact
    end

    -- One line per contact: slot, unit type, azimuth/elevation (deg), signal, priority.
    local row = "%-2s %-10s %4s %3s %3s %4s"
    local rows = {}
    for i = 1, MaxThreats do
        local emitter = contacts[i]
        local name = emitter.unit:get()
        if type(name) == "string" and name ~= "" then
            rows[#rows + 1] = string.format(row, string.format("%02d", i), name:sub(1, 10),
                string.format("%.0f", math.deg(emitter.azimuth:get())),
                string.format("%.0f", math.deg(emitter.elevation:get())),
                string.format("%d", emitter.signal:get()), string.format("%.1f", emitter.priority:get()))
        end
    end
    local lines = {
        text.row("POWER", string.format("%s  %.1f V", text.on_off(powered), voltage)),
        text.row("CONTACTS", string.format("%d / %d", #rows, MaxThreats)),
        string.format(row, "NR", "TYPE", "AZ", "EL", "SIG", "PRIO"),
    }
    for _, row in ipairs(rows) do lines[#lines + 1] = row end
    page.set(lines)
end

need_to_be_closed = false
