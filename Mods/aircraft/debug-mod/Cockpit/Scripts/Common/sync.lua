-- Multicrew sync library for a DebugMod::avSyncDevice script (EFM/src/cockpit/sync_device.cpp).
-- The device script only declares what to share, then calls sync.start():
--   local sync = dofile(LockOn_Options.script_path .. "Common/sync.lua")
--
--   sync.commands(target_device, cmd1, cmd2, ...)
--       Point the clickables at the sync device (device = devices.SYNC). A click on any
--       seat runs the command on the target device on every crew client, and the switch
--       moves on every client.
--   sync.param(name, min, max, resolution [, owner, source])
--       Numeric cockpit parameter any client can write; the other clients get the value.
--       resolution = number of values across [min, max]: 201 over -1..1 gives steps of
--       0.01. Only changes of at least one step are sent; pick the coarsest step that is
--       not visible. With owner and source(), the owner writes source() into the parameter
--       every update. owner = zero-based seat, or "control" for the client that has
--       aircraft control.
--   sync.input(command, name, min, max, resolution)
--       Input command value (e.g. a throttle axis) of the client that has aircraft control,
--       shared as a parameter on every seat.
--   sync.start()
--
-- The native device reads the declarations from parameter SYNC_CONFIG
-- ("c:<cmd>,...|p:<name>,<min>,<max>,<resolution>|...") in post_initialize.
local sync = {}

local targets = {}  -- command -> target device id
local last = {}     -- command -> SYNC_CMD_<command> handle: last value, part of the join snapshot
local owned = {}    -- { name, handle, owner, source }
local inputs = {}   -- input command -> last value on this client
local config = {}

function sync.commands(target, ...)
    for _, command in ipairs({ ... }) do
        targets[command] = target
        local name = "SYNC_CMD_" .. command
        config[#config + 1] = string.format("p:%s,-1,1,2001", name)
        last[command] = get_param_handle(name)
    end
end

function sync.param(name, min, max, resolution, owner, source)
    config[#config + 1] = string.format("p:%s,%g,%g,%d", name, min, max, resolution)
    if source then owned[#owned + 1] = { name = name, handle = get_param_handle(name), owner = owner, source = source } end
end

function sync.input(command, name, min, max, resolution)
    inputs[command] = 0
    sync.param(name, min, max, resolution, "control", function() return inputs[command] end)
end

function sync.start()
    local commands = {}
    for command in pairs(targets) do commands[#commands + 1] = command end
    table.insert(config, 1, "c:" .. table.concat(commands, ","))
    get_param_handle("SYNC_CONFIG"):set(table.concat(config, "|"))

    local device = GetSelf()
    local suppress = get_param_handle("SYNC_SUPPRESS")    -- 1 = native device does not send this command
    local fm_master = get_param_handle("SYNC_FM_MASTER")  -- 1 = this client has aircraft control
    local own_seat
    local moving = false
    local applied = {} -- command -> value last run on this seat
    local pending = {} -- command -> { value, time }: switch moved here, its command arrives once more
    local missing = {} -- target device ids already reported missing
    local replay_at

    local function run(command, value)
        local target = GetDevice(targets[command])
        if target then
            target:SetCommand(command, value)
        elseif not missing[targets[command]] then
            missing[targets[command]] = true
            log.error(string.format("[sync] command %d: target device %s not found", command, tostring(targets[command])))
        end
        applied[command] = value
    end

    -- Moves the clickable without running it; DCS still delivers the command once more.
    local function move(command, value)
        pending[command] = { value = value, time = get_model_time() }
        moving = true
        device:performClickableAction(command, value, true)
        moving = false
    end

    -- Runs on every crew client. Inside a received command get_player_crew_index()
    -- is the sending seat; elsewhere it is the own seat.
    function SetCommand(command, value)
        if inputs[command] then inputs[command] = value return end
        if not targets[command] then return end
        if moving then suppress:set(1) return end -- immediate callback from move()
        local sender = get_player_crew_index()
        local p = pending[command]
        -- The delayed echo of move() comes from this seat; a received command never does.
        if p and sender == own_seat and p.value == value and get_model_time() - p.time < 1 then
            pending[command] = nil
            suppress:set(1)
            return
        end
        run(command, value)
        last[command]:set(value)
        if own_seat and sender ~= own_seat then move(command, value) end
    end

    -- Late join: the snapshot holds the last value of every command; run the ones this seat missed.
    local function replay()
        for command, h in pairs(last) do
            local value = h:get()
            if math.abs(value - (applied[command] or 0)) > 0.001 then
                log.info(string.format("[sync] seat %d late join: command %d value %.3f", own_seat, command, value))
                run(command, value)
                move(command, value)
            end
        end
    end

    for command in pairs(inputs) do device:listen_command(command) end
    local function is_owner(owner)
        if owner == "control" then return fm_master:get() == 1 end
        return owner == own_seat
    end

    make_default_activity(0.05) -- also schedules the native parameter mirroring
    function update()
        -- A crew client creates its cockpit on join: replay 1 s after its first update.
        if own_seat == nil and get_player_crew_index() ~= 0 then replay_at = get_model_time() + 1 end
        own_seat = get_player_crew_index()
        if replay_at and get_model_time() >= replay_at then
            replay_at = nil
            replay()
        end
        -- Write only changes: the native device writes every param once per update.
        for _, p in ipairs(owned) do
            if is_owner(p.owner) then
                local value = p.source()
                if value ~= p.handle:get() then p.handle:set(value) end
            end
        end
    end
end

return sync
