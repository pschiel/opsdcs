-- Class: avLuaDevice
-- Smoke light: lights unused host lamps (host_defs.lua) while the smoke generator is on. Source: the native module
-- (bin/l39_smoke_light.dll), or the fire-press fallback.
local dev = GetSelf()
dofile(LockOn_Options.script_path .. "host_defs.lua")
local host = hosts[get_aircraft_type()]

local CMD_FIRE = 84 -- iCommandPlaneFire
local TAG = "[l39-smoke-light] "
local POLL = 0.1

local native = nil
local smoke_on = nil

local function arg(n)
    return get_cockpit_draw_argument_value(n) or 0
end

local function show(on)
    if smoke_on == on then return end
    smoke_on = on
    local panel = GetDevice(0)
    for _, a in ipairs(host.lamps) do
        panel:set_argument_value(a, on and 1 or 0)
    end
    log.info(TAG .. (on and "ON" or "OFF"))
end

local function load_native()
    local root = LockOn_Options.script_path:gsub("[/\\]Cockpit[/\\]Scripts[/\\]?$", "")
    local open, err = package.loadlib(root .. "/bin/l39_smoke_light.dll", "luaopen_l39_smoke_light")
    if not open then
        log.info(TAG .. "native module not loaded: " .. tostring(err))
        return nil
    end
    local ok, mod = pcall(open)
    if not ok then
        log.info(TAG .. "native module init failed: " .. tostring(mod))
        return nil
    end
    return mod
end

make_default_activity(POLL)

function update()
    if not native then return end
    local on, err = native.is_on()
    if on == nil then
        log.info(TAG .. "native query failed, using fallback: " .. tostring(err))
        native = nil
        return
    end
    show(on)
end

function post_initialize()
    native = load_native()
    if native then
        local on, err = native.is_on()
        if on == nil then
            log.info(TAG .. "native query unavailable: " .. tostring(err))
            native = nil
        end
    end
    if host.fallback then dev:listen_command(CMD_FIRE) end
    show(false)
    log.info(TAG .. "loaded on " .. tostring(get_aircraft_type()) .. ", source: "
        .. (native and "native" or (host.fallback and "fire-press fallback" or "none")))
end

-- Fallback: each fire press toggles smoke while the armament is powered and the
-- trigger safety is open. Cockpit args freeze outside the cockpit view.
function SetCommand(cmd, value)
    if cmd ~= CMD_FIRE or native or not host.fallback then return end
    if arg(host.fallback.stand_alert) > 0.5 and arg(host.fallback.safety) > -0.5 then
        show(not smoke_on)
    end
end

need_to_be_closed = false
