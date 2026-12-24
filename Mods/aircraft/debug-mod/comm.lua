local parameters = {
    fighter = true, -- Enable wingman "Go Pincher" commands in LockOnAirplane.lua.
    radar = false, -- No radar On/Off submenu.
    ECM = false, -- No jammer On/Off submenu.
    refueling = true, -- Enable wingman "Fly to Tanker" command.
}

-- The stock aircraft menu builds ATC, Tanker, AWACS and Ground Crew.
-- loadfileIn runs the stock menu in this radio-dialog environment; verifyChunk
-- checks the loaded chunk before executing it with the menu options above.
utils.verifyChunk(utils.loadfileIn("Scripts/UI/RadioCommandDialogPanel/Config/LockOnAirplane.lua", getfenv()))(parameters)

-- Optional stock JTAC submenu (F4):
-- utils.verifyChunk(utils.loadfileIn("Scripts/UI/RadioCommandDialogPanel/Config/Common/JTAC.lua", getfenv()))(4)

-- Extend the stock Ground Crew menu with a Wheel chocks submenu.
local menus = data.menus
menus["Wheel chocks"] = {
    name = _("Wheel chocks"),
    items = {
        [1] = { name = _("Place_"), command = sendMessage.new(Message.wMsgLeaderGroundToggleWheelChocks, true) },
        [2] = { name = _("Remove_"), command = sendMessage.new(Message.wMsgLeaderGroundToggleWheelChocks, false) },
    },
}
if menus["Ground Crew"] and menus["Ground Crew"].items then
    menus["Ground Crew"].items[#menus["Ground Crew"].items + 1] = {
        name = _("Wheel chocks"), submenu = menus["Wheel chocks"],
    }
end

-- Simple custom root command (F9); use data.base for mission-style APIs.
local function build_hello_command(self, menu)
    menu.items[9] = {
        name = "Hello",
        command = { perform = function() data.base.trigger.action.outText("Hello", 5) end },
    }
end
table.insert(data.rootItem.builders, build_hello_command)

-- Optional dynamic root submenu (F10): read the player unit when the menu is built.
-- local function build_player_menu(self, menu)
--     local unit = data.pUnit
--     if not unit or not unit:isExist() then return end
--     local name, coalition = unit:getName(), unit:getCoalition()
--     menu.items[10] = {
--         name = "Coalition " .. tostring(coalition),
--         submenu = {
--             name = "Hello " .. name,
--             items = {{
--                 name = "Hello " .. name,
--                 command = { perform = function()
--                     data.base.trigger.action.outText("Hello " .. name, 5)
--                 end },
--             }},
--         },
--     }
-- end
-- table.insert(data.rootItem.builders, build_player_menu)

-- The dialog populates data when it builds the root menu. Dump each surface once
-- per script load to keep subsequent radio-menu openings from flooding the log.
local dumped_comm_data = false
local function dump_comm_data()
    if dumped_comm_data then
        return
    end
    dumped_comm_data = true

    local base = data.base
    local function dump_fields(prefix, value)
        print("[debug-mod][" .. prefix .. "] BEGIN")
        print("[debug-mod][" .. prefix .. "] root = <" .. base.type(value) .. ">")
        if base.type(value) == "table" then
            for key, item in base.pairs(value) do
                local kind = base.type(item)
                local rendered = "<" .. kind .. ">"
                if kind == "string" or kind == "number" or kind == "boolean" or kind == "nil" then
                    rendered = base.tostring(item)
                end
                print("[debug-mod][" .. prefix .. "] root." .. base.tostring(key) .. " = " .. rendered)
            end
        end
        print("[debug-mod][" .. prefix .. "] END")
    end

    dump_fields("comm/data", data)
    dump_fields("comm/data.base", data and data.base)
    print("[debug-mod][comm/probe] data.base.net=" .. base.type(base.net)
        .. " data.intercomId=" .. base.tostring(data.intercomId))
end

-- Radio-dialog scripts do not have LockOn_Options.script_path; load the same
-- installed device and command IDs from the active Saved Games mod path instead.
-- Each file sets one global table; it is read from an own environment.
local cockpit_scripts = data.base.lfs.writedir() .. "Mods/aircraft/debug-mod/Cockpit/Scripts/"
local function load_defs(file)
    local env = {}
    local chunk = data.base.assert(data.base.loadfile(cockpit_scripts .. file))
    data.base.setfenv(chunk, env)
    chunk()
    return env
end
local devices = load_defs("devices.lua").devices
local device_commands = load_defs("command_defs.lua").device_commands
-- Probe the radio-script -> cockpit-device bridge whenever the root menu is built.
local coalition_device_id = devices.LUA_DUMP
local coalition_command = device_commands.LUA_DUMP.COALITION
local mission_world_probed = false
local function probe_mission_world()
    local base = data.base
    local function run()
        print("[debug-mod][comm/world] mode multiplayer=" .. base.tostring(base.DCS.isMultiplayer())
            .. " server=" .. base.tostring(base.DCS.isServer()))
        print("[debug-mod][comm/world] env.mission=" .. base.type(base.env and base.env.mission)
            .. " env.warehouses=" .. base.type(base.env and base.env.warehouses)
            .. " DCS.getCurrentMission=" .. base.type(base.DCS.getCurrentMission()))
        local mission = base.env and base.env.mission
        print("[debug-mod][comm/world] mission theatre=" .. base.tostring(mission and mission.theatre)
            .. " sortie=" .. base.tostring(mission and mission.sortie)
            .. " coalition=" .. base.type(mission and mission.coalition)
            .. " triggers=" .. base.type(mission and mission.triggers))
        print("[debug-mod][comm/world] SSE-style APIs coalition.getGroups="
            .. base.type(base.coalition and base.coalition.getGroups)
            .. " missionCommands.addCommand=" .. base.type(base.missionCommands and base.missionCommands.addCommand)
            .. " trigger.action=" .. base.type(base.trigger and base.trigger.action)
            .. " timer.scheduleFunction=" .. base.type(base.timer and base.timer.scheduleFunction))
        print("[debug-mod][comm/world] world.searchObjects=" .. base.type(base.world and base.world.searchObjects)
            .. " world.VolumeType.SPHERE=" .. base.tostring(base.world and base.world.VolumeType and base.world.VolumeType.SPHERE)
            .. " Object.Category.UNIT=" .. base.tostring(base.Object and base.Object.Category and base.Object.Category.UNIT))

        local player = data.pUnit
        if not player or not player:isExist() then
            print("[debug-mod][comm/world] SKIP player unavailable")
            return
        end
        local point = player:getPoint()
        local count = 0
        local sample = {}
        local radius = 5000
        base.world.searchObjects(base.Object.Category.UNIT, {
            id = base.world.VolumeType.SPHERE,
            params = { point = point, radius = radius },
        }, function(object)
            count = count + 1
            if #sample < 5 then
                sample[#sample + 1] = object:getName()
            end
            return count < 20
        end)
        print("[debug-mod][comm/world] OK search radius=" .. radius
            .. " count=" .. count .. " sample=" .. base.table.concat(sample, ", "))
    end
    local ok, err = base.pcall(run)
    if not ok then
        print("[debug-mod][comm/world] FAIL " .. base.tostring(err))
    end
end
-- Root-menu builders run on every menu rebuild; send the coalition once per script load.
local coalition_sent = false
local function send_coalition_to_device(self, menu)
    dump_comm_data()
    if not mission_world_probed then
        mission_world_probed = true
        probe_mission_world()
    end
    if coalition_sent then
        return
    end
    local unit = data.pUnit
    if not unit or not unit:isExist() then
        print("[debug-mod:comm] no player unit when building radio menu")
        return
    end

    local coalition_id = unit:getCoalition()
    local country_id = unit:getCountry()
    local device = data.base.GetDevice(coalition_device_id)
    print("[debug-mod:comm] unit=" .. tostring(unit:getName())
        .. " coalition=" .. tostring(coalition_id)
        .. " country=" .. tostring(country_id)
        .. " device=" .. tostring(device))
    if device then
        device:SetCommand(coalition_command, coalition_id)
        coalition_sent = true
        print("[debug-mod:comm] sent command=" .. coalition_command
            .. " value=" .. tostring(coalition_id))
    end
end
table.insert(data.rootItem.builders, send_coalition_to_device)
