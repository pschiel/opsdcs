-- Class: avSimpleWeaponSystem
-- Station select, release and jettison of the stock stores in debug-mod.lua; station and method contracts:
-- $OPSDCS_ROOT/skills/dcs-device/references/stubs/devices/avSimpleWeaponSystem.lua
-- Pylon CLSIDs: $OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua
log.info("[debug-mod] Systems/Weapons.lua")
local device = GetSelf() --[[@as avSimpleWeaponSystem]]
local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
dump("Weapons/_G", _G)
dump("Weapons/GetSelf", device, 3)
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
local cmd = device_commands.WEAPONS

-- The spring-loaded front-panel station switch stays owned by FRONT_PANEL (DEBUG_MOD_STATION_SELECT).
-- Its shared position is -1/0/+1; one nonzero edge steps the station once.
local selector = get_param_handle("DEBUG_MOD_STATION_SELECT")
local selected_param = get_param_handle("DEBUG_MOD_WEAPON_STATION")
local armed_param = get_param_handle("DEBUG_MOD_WEAPON_ARMED")
local ir_selected_param = get_param_handle("DEBUG_MOD_IR_SELECTED")
local ir_lock_param = get_param_handle("DEBUG_MOD_IR_LOCK")
local native_ir_lock = get_param_handle("WS_IR_MISSILE_LOCK")
local target_azimuth = get_param_handle("WS_IR_MISSILE_TARGET_AZIMUTH")
local target_elevation = get_param_handle("WS_IR_MISSILE_TARGET_ELEVATION")
local seeker_azimuth = get_param_handle("WS_IR_MISSILE_SEEKER_DESIRED_AZIMUTH")
local seeker_elevation = get_param_handle("WS_IR_MISSILE_SEEKER_DESIRED_ELEVATION")
local aim9m_clsid = "{6CEB49FC-DED8-4DED-B053-E1F033FF72D3}"
local r27t_clsid = "{88DAC840-9F75-4531-8689-B46E64E42E53}"
local ir_stores = {[aim9m_clsid] = true, [r27t_clsid] = true}
-- Radar state for the release log (Sensors/Radar.lua export_prefix).
local radar_mode = get_param_handle("DEBUG_MOD_RADAR_MODE")
local stt_range = get_param_handle("DEBUG_MOD_RADAR_STT_RANGE")
-- MFD page WEAPONS; store names for the pylon CLSIDs in debug-mod.lua.
local text = dofile(LockOn_Options.script_path .. "Common/text_lines.lua")
local page = text.page("DEBUG_MOD_WEAPONS")
local store_names = {
    ["{BCE4E030-38E9-423E-98ED-24BE3DA87C32}"] = "MK-82",
    ["{TER_9A_3*MK-82}"] = "TER 3X MK-82",
    ["{DB769D48-67D7-42ED-A2BE-108D566C8B1E}"] = "GBU-12",
    ["{GBU-38}"] = "GBU-38",
    ["{AGM_84D}"] = "AGM-84D",
    ["{A021F29D-18AB-4d3e-985C-FC9C60E35E9E}"] = "LAU-68 M151",
    ["{LAU-131 - 7 AGR-20A}"] = "LAU-131 APKWS",
    [aim9m_clsid] = "AIM-9M",
    ["{8D399DDA-FF81-4F14-904D-099B34FE7918}"] = "AIM-7M",
    ["{C8E06185-7CD6-4C90-959F-044679E90751}"] = "AIM-120B",
    ["{9B25D316-0434-4954-868F-D51DB1A38DF0}"] = "R-27R",
    [r27t_clsid] = "R-27T",
    ["{444BA8AE-82A7-4345-842E-76154EFCCA46}"] = "AGM-65D",
    ["{F16A4DE0-116C-4A71-97F0-2CF85B0313EF}"] = "AGM-65E",
    ["{AGM_45A}"] = "AGM-45A",
    ["{B06DD79A-F21E-4EB9-BD9D-AB3844618C9C}"] = "AGM-88C",
    ["{PTB-150GAL}"] = "TANK 150GAL",
}
local page_timer = 0
local selected_station = 1 -- zero-based; start at the left inner Mk-82
local station_count = 4
local last_selector = 0
local last_station_status
local last_ir_station
local last_ir_locked
local armed = false
local release_held = false

device:listen_command(cmd.MASTER_ARM_TOGGLE)
device:listen_command(cmd.RELEASE)
device:listen_command(cmd.JETTISON)
-- Master arm switch R_Switch_1 (-1 off / +1 on, clickable on devices.SYNC); the keyboard toggle moves it too.
local jettison_held = false
make_default_activity(0.02)

local function report_station()
    local station = device:get_station_info(selected_station)
    local clsid = station and station.CLSID or "<missing>"
    local count = station and station.count or 0
    local status = tostring(selected_station + 1) .. "/" .. tostring(clsid) .. "/" .. tostring(count)
    if status ~= last_station_status then
        log.info("[debug-mod:weapons] station/CLSID/count=" .. status)
        last_station_status = status
    end
    return station
end

function post_initialize()
    selected_param:set(selected_station + 1)
    armed_param:set(0)
    local sync_device = GetDevice(devices.SYNC)
    if sync_device then sync_device:performClickableAction(cmd.MASTER_ARM_SWITCH, -1, true) end
    ir_selected_param:set(0)
    ir_lock_param:set(0)
    -- Boresight the simple native IR seeker; no radar/EFM target handoff.
    seeker_azimuth:set(0)
    seeker_elevation:set(0)
    device:select_station(selected_station)
    report_station()
end

function update()
    local position = selector:get()
    local direction = position > 0.5 and 1 or (position < -0.5 and -1 or 0)
    if direction ~= 0 and direction ~= last_selector then
        selected_station = (selected_station + direction + station_count) % station_count
        selected_param:set(selected_station + 1)
        device:select_station(selected_station)
        report_station()
        print_message_to_user("[weapons] Station " .. tostring(selected_station + 1))
    end
    last_selector = direction
    local station = report_station() -- Log only loadout/rearm/shot count changes.
    local ir_selected = station and ir_stores[station.CLSID] and station.count and station.count > 0
    local lock = tonumber(native_ir_lock:get()) or 0
    local locked = lock > 0.5
    ir_selected_param:set(ir_selected and 1 or 0)
    ir_lock_param:set(ir_selected and locked and 1 or 0)
    if ir_selected then
        -- A newly selected station is a baseline, not an acquisition event.
        if last_ir_station == selected_station and last_ir_locked ~= nil and locked ~= last_ir_locked then
            log.info(string.format(
                "[debug-mod:weapons] IR %s time=%.2fs station=%d raw_lock=%.2f target_az=%.2fdeg target_el=%.2fdeg",
                locked and "acquired" or "lost", get_model_time(), selected_station + 1, lock,
                math.deg(tonumber(target_azimuth:get()) or 0),
                math.deg(tonumber(target_elevation:get()) or 0)))
        end
        last_ir_station = selected_station
        last_ir_locked = locked
    else
        last_ir_station = nil
        last_ir_locked = nil
    end

    -- MFD page every 0.2 s (update runs at 0.02 s). ">" marks the selected station.
    page_timer = page_timer + 1
    if page_timer < 10 then return end
    page_timer = 0
    local lines = {
        text.row("MASTER ARM", text.on_off(armed)),
        text.row("STATION", string.format("%d / %d", selected_station + 1, station_count)),
        text.row("IR SEEKER", ir_selected and (locked and "LOCK" or "SEEK") or "--"),
        " ",
        string.format("%-4s %-14s %s", "STA", "STORE", "QTY"),
    }
    for i = 0, station_count - 1 do
        local info = device:get_station_info(i)
        local clsid = info and info.CLSID
        local count = info and info.count or 0
        local name = (clsid and clsid ~= "") and (store_names[clsid] or clsid:sub(1, 14)) or "--"
        lines[#lines + 1] = string.format("%-4s %-14s %d",
            (i == selected_station and ">" or " ") .. (i + 1), name, count)
    end
    page.set(lines)
end

function SetCommand(command, value)
    if (command == cmd.MASTER_ARM_TOGGLE and value > 0.5)
        or (command == cmd.MASTER_ARM_SWITCH and math.abs(value) > 0.5) then
        local was_armed = armed
        if command == cmd.MASTER_ARM_SWITCH then
            armed = value > 0
        else
            armed = not armed
            -- Keyboard toggle: move the synced switch through its clickable. This also sends its
            -- command, which the sync device runs on every seat with the state already set here.
            local sync_device = GetDevice(devices.SYNC)
            if sync_device then sync_device:performClickableAction(cmd.MASTER_ARM_SWITCH, armed and 1 or -1, true) end
        end
        if armed == was_armed then return end
        armed_param:set(armed and 1 or 0)
        log.info("[debug-mod:weapons] master arm=" .. tostring(armed))
        print_message_to_user("[weapons] Master arm " .. (armed and "ON" or "OFF"))
    elseif command == cmd.JETTISON then
        -- Emergency jettison of every station with stores, once per press; master arm not required.
        local pressed = value > 0.5
        if pressed and not jettison_held then
            for station = 0, station_count - 1 do
                local info = device:get_station_info(station)
                if info and info.count and info.count > 0 then
                    device:emergency_jettison(station)
                    log.info("[debug-mod:weapons] jettison station=" .. tostring(station + 1)
                        .. " CLSID=" .. tostring(info.CLSID))
                end
            end
            print_message_to_user("[weapons] Emergency jettison")
        end
        jettison_held = pressed
    elseif command == cmd.RELEASE then
        local pressed = value > 0.5
        if pressed and not release_held then
            local station = report_station()
            if armed and station and station.count and station.count > 0 then
                -- One store per press; IR acquisition comes from avSimpleWeaponSystem.
                device:launch_station(selected_station)
                log.info("[debug-mod:weapons] released station=" .. tostring(selected_station + 1)
                    .. " CLSID=" .. tostring(station.CLSID)
                    .. string.format(" time=%.2f radar_mode=%s stt_range=%s ir_lock=%s", get_model_time(),
                        tostring(radar_mode:get()), tostring(stt_range:get()), tostring(native_ir_lock:get())))
            else
                log.info("[debug-mod:weapons] release blocked: armed=" .. tostring(armed)
                    .. " station=" .. tostring(selected_station + 1)
                    .. " count=" .. tostring(station and station.count))
            end
        end
        release_held = pressed
    end
end

need_to_be_closed = false
