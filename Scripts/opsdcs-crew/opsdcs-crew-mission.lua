--- OpsdcsCrew - Virtual Crew (mission script)
-- SSE. Loaded by opsdcs-crew-hook.lua, by a mission DO SCRIPT, or embedded with DO SCRIPT FILE (README.md).
-- OpsdcsCrewBasedir set before loading (hook, DO SCRIPT): aircraft files and sounds come from that folder.
-- Not set (DO SCRIPT FILE): aircraft files and sounds come from the .miz.
-- Aircraft: only aircraft/<type>.lua of the player's type loads; its table OpsdcsCrew["<type>"] makes the type
-- supported. A variant file loads its base file (aircraft/SA342M.lua). Argument tables: tools/cockpit_args.py.

-- if OpsdcsCrew then return end -- do not load twice (mission+hook)

-- Set by opsdcs-crew-hook.lua or the mission DO SCRIPT; nil when the script runs from the .miz.
local hookBasedir = rawget(_G, "OpsdcsCrewBasedir")
if hookBasedir then hookBasedir = hookBasedir:gsub("\\", "/") end -- lfs.writedir() has backslashes

OpsdcsCrew = {
    ---@type table default options
    options = {
        debug = true,               -- debug mode, set true for ingame debug messages
        timeDelta = 0.1,            -- seconds between updates
        showChecklist = true,       -- show interactive checklist when true
        output = "text",            -- checklist output: "text" (messages), "kneeboard" (kneeboard page kneeboard/1.lua), "both"
        showHighlights = true,      -- shows highlights for next check
        playSounds = true,          -- play sounds
        chatterDelay = 0,           -- play random chatter sound after X sec when waiting (only if playSounds=true), 0 = disable
        chatterSeat = "cp",         -- seat for chatter sounds
        autoAdvance = 2,            -- auto advance to next state if all checked within this time (0 to disable)
        showMenu = true,            -- F10 menu "Crew"; false when the mission starts procedures with OpsdcsCrew:startProcedure
        airbaseRadius = 3000,       -- metres from an airbase, helipad or ship for procedures that require "nearAirbase"
    },

    typeName = nil,                -- (string?) player unit type
    groupId = nil,                 -- (number?) player group id
    menu = {},                     -- stores f10 menu items
    params = {},                   -- current params
    args = {},                     -- current args
    indications = {},              -- current indications
    state = nil,                   -- (string?) current state
    firstUnchecked = nil,          -- (number?) first unchecked item
    numHighlights = 0,             -- current number of highlights
    zones = {},                    -- opsdcs-crew zones
    isRunning = false,             -- true when procedure is running
    argsDebugMaxId = 5000,         -- maximum argument id for debug
    sndPlayUntil = nil,            -- (number?) sound play until time
    mainmenu = "Crew",             -- main menu name
    eventHandlerId = "OpsdcsCrew", -- event handler id
    lastRearmEvent = 0,            -- last rearm event time
    kneeboardLines = 30,           -- checklist lines on the kneeboard page (MAX_LINES in kneeboard/1.lua)
    cockpitParamCache = {},        -- last values written by setCockpitParams
}

------------------------------------------------------------------------------

--- get option: global OpsdcsCrewOptions (set by the mission, read live) wins over the aircraft file, then the defaults
---   OpsdcsCrewOptions = { playSounds = false }   -- before or after loading the script
---@param name string option name
---@return any # option value
function OpsdcsCrew:getOption(name)
    local overrides = rawget(_G, "OpsdcsCrewOptions")
    if type(overrides) == "table" and overrides[name] ~= nil then
        return overrides[name]
    end
    local aircraft = self.typeName and self[self.typeName]
    if aircraft and aircraft.options and aircraft.options[name] ~= nil then
        return aircraft.options[name]
    end
    return self.options[name]
end

--- debug log helper
---@param msg string message
---@param duration number? duration
function OpsdcsCrew:log(msg, duration)
    if self:getOption("debug") then
        log.info("[opsdcs-crew] " .. msg)
        trigger.action.outText("[opsdcs-crew] " .. msg, duration or 3)
    end
end

--- load script (from inside mission or from file system); a missing file loads nothing
---@param filename string filename relative to basedir
function OpsdcsCrew:loadScript(filename)
    if hookBasedir then
        local ok, err = pcall(dofile, hookBasedir .. filename)
        if not ok and not tostring(err):find("no file", 1, true) and not tostring(err):find("cannot open", 1, true) then
            self:log("error loading " .. filename .. ": " .. tostring(err), 10)
        end
    else
        -- a missing .miz file is silent: no error, no dialog
        net.dostring_in("mission", "a_do_script_file('" .. filename .. "')")
    end
end

--- loads/resets the aircraft data of a type from aircraft/<type>.lua; variant files load their base file
---@param typeName string
---@return boolean # true when the type is supported
function OpsdcsCrew:loadAircraft(typeName)
    self[typeName] = nil
    self:loadScript("aircraft/" .. typeName .. ".lua")
    local aircraft = self[typeName]
    if type(aircraft) ~= "table" or aircraft.procedures == nil then return false end
    aircraft.indicationIds = self:collectIndicationIds(aircraft)
    return true
end

------------------------------------------------------------------------------

--- start script
function OpsdcsCrew:start()
    self:log("start")
    world.addEventHandler(self)
    missionCommands.addSubMenu(self.mainmenu, nil)
    local player = world.getPlayer()
    if player then
        self:initPlayer(player)
    end
end

--- init player
function OpsdcsCrew:initPlayer(unit)
    self.groupId = unit:getGroup():getID()
    self.typeName = unit:getTypeName()
    self:log("group id: " .. self.groupId .. " type: " .. self.typeName)
    if not self:loadAircraft(self.typeName) then return end
    self:log("start: " .. self.typeName .. " (" .. (hookBasedir and "hook" or "mission") .. ")")
    self:setupWaitForUserFlags()
    self:refreshMenu()
end

--- stop script
function OpsdcsCrew:stop()
    self:log("stop")
    self.isRunning = false
    self:clearHighlights()
    self:clearKneeboard()
    missionCommands.removeItem(self.mainmenu)
    world.removeEventHandler(self)
end

--- event handler
---@param event Event event
function OpsdcsCrew:onEvent(event)
    if event.id == world.event.S_EVENT_PLAYER_ENTER_UNIT then
        self:initPlayer(event.initiator)
    elseif event.id == world.event.S_EVENT_PLAYER_LEAVE_UNIT then
        self.isRunning = false
        self:clearMenu()
        self:clearKneeboard()
        trigger.action.outText("", 0, true)
    elseif event.id == world.event.S_EVENT_WEAPON_REARM then
        local group = event.initiator and event.initiator:getGroup()
        if group and group:getID() == self.groupId then
            self.lastRearmEvent = timer.getTime()
        end
    else
        --self:genericOnEvent(event)
    end
end

--- generic debug event handler
---@param event Event event
function OpsdcsCrew:genericOnEvent(event)
    if self.eventNamesById == nil then
        self.eventNamesById = {}
        for key, value in pairs(world.event) do
            self.eventNamesById[value] = key
        end
    end
    if event.initiator == nil then return end
    local eventName = self.eventNamesById[event.id] or event.id
    local unitName = event.initiator:getName() or "n/a"
    local group = event.initiator.getGroup and event.initiator:getGroup()
    local groupId = group and group:getID() or nil
    local groupName = group and group:getName() or "n/a"
    trigger.action.outText(string.format(
        "Event: %s, initiator: %s, group: %s (ID: %s)",
        eventName,
        unitName,
        groupName,
        tostring(groupId)
    ), 10)
end

------------------------------------------------------------------------------

--- plays sound (from inside miz, or absolute path when using basedir)
---@param filename string
---@param duration? number
function OpsdcsCrew:playSound(filename, duration)
    self:log("playing sound: " .. filename)
    if hookBasedir then
        local code = string.format("require('sound').playSound(%q)", hookBasedir .. filename)
        net.dostring_in("gui", code)
    else
        trigger.action.outSound(filename)
    end
    self.sndPlayUntil = timer.getTime() + (duration or 1)
    self.sndLastPlayed = timer.getTime()
end

-- plays sound from text/seat/soundpack (sounds/typename/seat/soundpack/state/text.ogg)
function OpsdcsCrew:playSoundFromText(text, duration, seat)
    self:log("playing sound from text: " .. text)
    seat = seat or "cp"
    local filename = "sounds/" .. self.typeName .. "/" .. seat .. "/" .. self[self.typeName].soundpack[seat] .. "/" .. self.state .. "/"
    filename = filename .. text:gsub("[/>:]", "-") .. ".ogg"
    self:playSound(filename, duration)
end

------------------------------------------------------------------------------

--- sets up user input (space and backspace)
function OpsdcsCrew:setupWaitForUserFlags()
    local code = "a_clear_flag('pressedSpace');a_clear_flag('pressedBS');c_start_wait_for_user('pressedSpace','pressedBS')"
    net.dostring_in("mission", code)
end

--- returns all cockpit params
function OpsdcsCrew:getCockpitParams()
    local list = net.dostring_in("export", "return list_cockpit_params()") or ""
    local params = {}
    for line in list:gmatch("[^\n]+") do
        local key, value = line:match("^(.*):([^:]*)$")
        if key and value then
            value = value:match("^%s*(.-)%s*$")
            if tonumber(value) then
                params[key] = tonumber(value)
            else
                params[key] = value:match('^"(.*)"$') or value
            end
        end
    end
    return params
end

--- returns cockpit args
---@param maxId? number maximum argument id (if nil, get named arguments from aircraft definition)
---@param idList? number[] list of argument ids to get
function OpsdcsCrew:getCockpitArgs(maxId, idList)
    if self[self.typeName].argsById == nil then
        self[self.typeName].argsById = {}
        self[self.typeName].argsByIdAll = {}
        for k, v in pairs(self[self.typeName].args) do
            if self[self.typeName].argsById[v] == nil then
                self[self.typeName].argsById[v] = k
            end
            self[self.typeName].argsByIdAll[v] = self[self.typeName].argsByIdAll[v] or {}
            table.insert(self[self.typeName].argsByIdAll[v], k)
        end
        for _, names in pairs(self[self.typeName].argsByIdAll) do
            table.sort(names)
        end
    end
    local code
    local keys = {}
    if maxId == nil and idList == nil then
        idList = {}
        for _, v in pairs(self[self.typeName].args) do
            table.insert(idList, v)
        end
    end
    if maxId then
        code = "local d,r=GetDevice(0),'';for i=1," .. maxId .. " do r=r..d:get_argument_value(i)..';' end;return r"
    elseif idList then
        code = "local d,r=GetDevice(0),'';for _,i in ipairs({" .. table.concat(idList, ",") .. "}) do r=r..d:get_argument_value(i)..';' end;return r"
    end
    local csv = net.dostring_in("export", code) or ""
    local args = {}
    local i = 1
    for value in csv:gmatch("([^;]+)") do
        if maxId then
            args[i] = tonumber(value)
        elseif idList then
            local key = self[self.typeName].argsById[idList[i]] or idList[i]
            args[key] = tonumber(value)
        end
        i = i + 1
    end
    return args
end

--- indicator ids used by the ind_* conditions of an aircraft
---@param aircraft table aircraft data (OpsdcsCrew["<type>"])
---@return number[]
function OpsdcsCrew:collectIndicationIds(aircraft)
    local ops = { ind_eq = true, ind_neq = true, ind_match = true, ind_gt = true, ind_lt = true, ind_between = true,
        any_ind_eq = true, no_ind_eq = true }
    local seen, ids = {}, {}
    for _, state in pairs(aircraft.states or {}) do
        for _, condition in ipairs(state.conditions or {}) do
            local cond = condition.cond or {}
            for i, value in ipairs(cond) do
                local id = ops[value] and cond[i + 1]
                if type(id) == "number" and not seen[id] then
                    seen[id] = true
                    table.insert(ids, id)
                end
            end
        end
    end
    table.sort(ids)
    return ids
end

--- returns indications from specified devices
---@param maxId? number maximum device id (if nil, only the indicators the aircraft's ind_* conditions use)
function OpsdcsCrew:getIndications(maxId)
    local code = "return ''"
    if maxId == nil then
        for _, device_id in ipairs(self[self.typeName].indicationIds or {}) do
            code = code .. "..'##" .. device_id .. "##\\n'..list_indication(" .. device_id .. ")"
        end
    else
        for device_id = maxId, maxId do
            code = code .. "..'##" .. device_id .. "##\\n'..list_indication(" .. device_id .. ")"
        end
    end
    local lfsv = net.dostring_in("export", code) or ""
    local indications = {}
    local device_id, key, content = nil, nil, ""
    for line in lfsv:gmatch("[^\n]+") do
        local id = line:match("^##(%d+)##$")
        if id then
            device_id = tonumber(id) --[[@as number]] -- digits only
            indications[device_id] = {}
        elseif line == "-----------------------------------------" then
            if key then
                indications[device_id][key] = content:sub(1, -2)
            end
            key, content = nil, ""
        elseif not key then
            key = line
        else
            if line ~= "}" then
                content = content .. line .. "\n"
            end
        end
    end
    if key then
        indications[device_id][key] = content:sub(1, -2)
    end
    return indications
end

------------------------------------------------------------------------------

--- converts ranges string to list
---@param str string ranges string (e.g. "1-3 5 7-12 18 33")
function OpsdcsCrew:rangesToList(str)
    local ids = {}
    for range in str:gmatch("%S+") do
        local from, to = range:match("(%d+)-(%d+)")
        if not (from and to) then
            table.insert(ids, tonumber(range))
        else
            for j = tonumber(from), tonumber(to) do
                table.insert(ids, j)
            end
        end
    end
    return ids
end

--- diy condition construct
---@param cond table
---@return boolean # condition true/false
---@return table # args for highlights
function OpsdcsCrew:evaluateCond(cond)
    local delta = 0.001
    local i, result, highlights = 1, true, {}
    local check = {
        skip = { 0, function() return true end },
        arg_eq = { 2, function(a, b) return math.abs(self.args[a] - b) < delta end },
        arg_neq = { 2, function(a, b) return math.abs(self.args[a] - b) >= delta end },
        arg_gt = { 2, function(a, b) return self.args[a] > b end },
        arg_lt = { 2, function(a, b) return self.args[a] < b end },
        arg_diff_lt = { 3, function(a, b, c) return math.abs(self.args[a] - self.args[b]) < c end },
        arg_between = { 3, function(a, b, c) return self.args[a] >= b and self.args[a] <= c end },
        param_eq = { 2, function(a, b) return self.params[a] == b end },
        param_neq = { 2, function(a, b) return self.params[a] ~= b end },
        param_gt = { 2, function(a, b) return self.params[a] > b end },
        param_lt = { 2, function(a, b) return self.params[a] < b end },
        param_between = { 3, function(a, b, c) return self.params[a] >= b and self.params[a] <= c end },
        ind_eq = { 3, function(a, b, c) return self.indications[a][b] == c end },
        ind_neq = { 3, function(a, b, c) return self.indications[a][b] ~= c end },
        ind_match = { 3, function(a, b, c) return self.indications[a][b] ~= nil and self.indications[a][b]:match(c) end },
        ind_gt = { 3, function(a, b, c)
            local x = tonumber(self.indications[a][b])
            if x == nil then return false end
            return x > c
        end },
        ind_lt = { 3, function(a, b, c)
            local x = tonumber(self.indications[a][b])
            if x == nil then return false end
            return x < c
        end },
        ind_between = { 4, function(a, b, c, d)
            local x = tonumber(self.indications[a][b])
            if x == nil then return false end
            return x >= c and x <= d
        end },
        any_ind_eq = { 2, function(a, b)
            for _, v in pairs(self.indications[a]) do
                if v == b then return true end
            end
            return false
        end },
        no_ind_eq = { 2, function(a, b)
            for _, v in pairs(self.indications[a]) do
                if v == b then return false end
            end
            return true
        end },
        arg_range_between = { 3, function(a, b, c)
            local ids = self:rangesToList(a)
            local args = self:getCockpitArgs(nil, ids)
            for _, v in pairs(args) do
                if v < b or v > c then return false end
            end
            return true
        end }
    }
    while i <= #cond do
        local op = cond[i]
        if op == "arg_eq" or op == "arg_neq" or op == "arg_gt" or op == "arg_lt" or op == "arg_between" then table.insert(highlights, cond[i + 1]) end
        if check[op] then
            if check[op][1] == 0 then
                result = result and check[op][2]()
            elseif check[op][1] == 1 then
                result = result and check[op][2](cond[i + 1])
            elseif check[op][1] == 2 then
                result = result and check[op][2](cond[i + 1], cond[i + 2])
            elseif check[op][1] == 3 then
                result = result and check[op][2](cond[i + 1], cond[i + 2], cond[i + 3])
            else
                result = result and check[op][2](cond[i + 1], cond[i + 2], cond[i + 3], cond[i + 4])
            end
            i = i + check[op][1] + 1
        else
            self:log("unknown condition: " .. op)
            i = i + 1
        end
    end
    return result, highlights
end

--- update loop
function OpsdcsCrew:update()
    if not self.isRunning then return end

    local timeDelta = self:getOption("timeDelta")
    if self.sndPlayUntil and timer.getTime() > self.sndPlayUntil then
        self.sndPlayUntil = nil
    end

    self.params = self:getCockpitParams()
    self.args = self:getCockpitArgs()
    self.indications = self:getIndications()
    local state = self[self.typeName].states[self.state]
    local lines = { state.text }
    local items = {} -- kneeboard: { text, state } per visible condition (state: 1 open, 2 done, 3 next)
    local footer = nil
    local allCondsAreTrue = true
    local previousWasTrue = true
    local foundUnchecked = nil

    -- play state sound (played only once when state is entered)
    if self:getOption("playSounds") and state.sndPlayed == nil and state.snd ~= nil then
        self:playSoundFromText(state.text, state.snd, state.seat)
        state.sndPlayed = true
    end

    -- check conditions
    for i, condition in ipairs(state.conditions or {}) do
        local condIsTrue, highlights = self:evaluateCond(condition.cond)

        -- needPrevious=true - previous check must be true first
        if condition.needPrevious then condIsTrue = condIsTrue and previousWasTrue end

        -- needAllPrevious=true - all previous checks must be true first (if set as state property, applies to all conditions)
        if state.needAllPrevious or condition.needAllPrevious then condIsTrue = condIsTrue and allCondsAreTrue end

        -- duration=SECONDS - check if condition was true for a certain time
        condition.trueSince = condIsTrue and (condition.trueSince or timer.getTime()) or nil
        if condition.duration then
            condIsTrue = condition.trueSince ~= nil and timer.getTime() - condition.trueSince >= condition.duration
        end

        -- onlyOnce=true - condition must be true only once (no uncheck once checked)
        if condition.onlyOnce then
            condition.wasTrueOnce = condition.wasTrueOnce or condIsTrue
            condIsTrue = condition.wasTrueOnce
        end

        -- sounds
        if self:getOption("playSounds") then

            -- check if condition sound finished playing
            if condition.sndPlayUntil and timer.getTime() > condition.sndPlayUntil then
                condition.sndPlayed = true
            end

            -- condition sound not played yet - mark false
            if condition.snd and condition.sndPlayed == nil then
                condIsTrue = false
                -- play when nothing else playing and all other checked so far
                if condition.sndPlayUntil == nil and self.sndPlayUntil == nil and allCondsAreTrue then
                    self:playSoundFromText(condition.text, condition.snd, condition.seat)
                    condition.sndPlayUntil = timer.getTime() + condition.snd
                end
            end

            -- play check if not played yet and everything checked until here
            if condIsTrue and condition.check and allCondsAreTrue and condition.checkPlayed == nil and self.sndPlayUntil == nil then
                local n = math.random(1, 8)
                self:playSound("sounds/" .. self.typeName .. "/plt/" .. self[self.typeName].soundpack.plt .. "/check" .. n .. ".ogg", 1)
                condition.checkPlayed = true
            end

            -- long pause, repeat
            local chatterDelay = self:getOption("chatterDelay")
            if not condIsTrue and condition.snd and self.sndLastPlayed and chatterDelay > 0 and timer.getTime() > chatterDelay + self.sndLastPlayed then
                condition.sndPlayed, condition.sndPlayUntil = nil, nil
                -- play random chatter sound before repeating
                local n = math.random(1, 5)
                local seat = self:getOption("chatterSeat")
                self:playSound("sounds/" .. self.typeName .. "/" .. seat .. "/" .. self[self.typeName].soundpack[seat] .. "/wait" .. n .. ".ogg", 2)
            end

        end

        -- action: run once when condition becomes true
        if condIsTrue and condition.action and not condition.actionDone then
            if condition.action == "placeWheelChocks" then
                self:setWheelChocks(true)
            elseif condition.action == "removeWheelChocks" then
                self:setWheelChocks(false)
            elseif condition.action == "connectGroundPower" then
                self:setGroundPower(true)
            elseif condition.action == "disconnectGroundPower" then
                self:setGroundPower(false)
            elseif condition.action == "rearmRefuel" then
                self:rearmRefuel()
            else
                self:log("unknown action: " .. condition.action)
            end
            condition.actionDone = true
        end

        -- condition true: create checked item, clear highlights
        if condIsTrue then
            if not condition.hide then
                table.insert(lines, "[X]  " .. condition.text)
            end
            if self.firstUnchecked == i then
                self.firstUnchecked = nil
                self:clearHighlights()
            end
        end

        -- condition false: create unchecked item, show highlights when first unchecked changed
        if not condIsTrue then
            if not condition.hide then
                table.insert(lines, "[  ]  " .. condition.text)
            end
            if not foundUnchecked then
                foundUnchecked = i
                if foundUnchecked ~= self.firstUnchecked then
                    self.firstUnchecked = foundUnchecked
                    if self:getOption("showHighlights") then
                        self:showHighlights(condition.highlights or highlights)
                    end
                end
            end
        end

        if not condition.hide then
            local itemState = condIsTrue and 2 or (foundUnchecked == i and 3 or 1)
            table.insert(items, { text = condition.text, state = itemState })
        end

        -- needed for needPrevious and needAllPrevious
        allCondsAreTrue = allCondsAreTrue and condIsTrue
        previousWasTrue = condIsTrue
    end

    -- check for user space/BS input, hacky AF but works
    local code = "return (c_flag_is_true('pressedSpace') and '1' or '0') .. (c_flag_is_true('pressedBS') and '1' or '0')"
    local keys = net.dostring_in("mission", code)
    if keys ~= "00" then self:setupWaitForUserFlags() end
    local pressedSpace, pressedBS = keys:sub(1, 1) == "1", keys:sub(2, 2) == "1"

    -- advance state when all conditions are true (auto or spacebar)
    state.allCondsAreTrueSince = allCondsAreTrue and (state.allCondsAreTrueSince or timer.getTime()) or nil
    if state.allCondsAreTrueSince and timer.getTime() - state.allCondsAreTrueSince >= self:getOption("autoAdvance") then
        if self:getOption("autoAdvance") > 0 then
            self:transition(state)
        else
            if pressedSpace or state.next_state == nil then
                self:transition(state)
            else
                table.insert(lines, "\n[Press SPACEBAR to continue]")
                footer = "Press SPACEBAR to continue"
                timeDelta = 0.5
            end
        end
    end

    -- show text/checklist
    if self:getOption("showChecklist") then
        local output = self:getOption("output")
        if output ~= "kneeboard" then
            local text = lines[1] .. (#lines > 1 and "\n\n" or "")
            text = text .. table.concat(lines, "\n", 2)
            trigger.action.outText(text, 3, true)
        end
        if output ~= "text" then
            self:showKneeboard(state.text, items, footer)
        end
    end

    timer.scheduleFunction(self.update, self, timer.getTime() + timeDelta)
end

--- transition to state
---@param state table current state definition; state.next_state names the next state (nil ends the procedure)
function OpsdcsCrew:transition(state)
    self.state = state.next_state
    self.firstUnchecked = nil
    if self.state == nil then
        self.isRunning = false
        self:refreshMenu()
    end
end

--- shows the checklist on the kneeboard page (kneeboard/1.lua)
--- with more items than lines, scrolls so that the first open item is near the top
---@param title string state text
---@param items table[] { text = string, state = number } (state: 1 open, 2 done, 3 next)
---@param footer string? footer text
function OpsdcsCrew:showKneeboard(title, items, footer)
    local maxLines = self.kneeboardLines
    local first = 1
    if #items > maxLines then
        local open = #items
        for i, item in ipairs(items) do
            if item.state ~= 2 then
                open = i
                break
            end
        end
        first = math.max(1, math.min(open - 3, #items - maxLines + 1))
    end
    ---@type table<string, string|number>
    local values = {
        OPSDCS_CREW_TITLE = title,
        OPSDCS_CREW_FOOTER = footer or "",
    }
    for n = 1, maxLines do
        local item = items[first + n - 1]
        values["OPSDCS_CREW_LINE_" .. n] = item and item.text or ""
        values["OPSDCS_CREW_LINE_" .. n .. "_STATE"] = item and item.state or 0
    end
    self:setCockpitParams(values)
end

--- clears the kneeboard page
function OpsdcsCrew:clearKneeboard()
    if self:getOption("output") == "text" then return end
    self:showKneeboard("", {}, nil)
end

--- sets cockpit parameters through the Export environment; writes only changed values
---@param values table<string, string|number>
function OpsdcsCrew:setCockpitParams(values)
    local code = {}
    for name, value in pairs(values) do
        -- DCS stores a numeric-looking text as a number, and the page's "%s" crashes on numbers
        if type(value) == "string" and (value == "" or tonumber(value)) then
            value = value == "" and " " or ("'" .. value .. "'")
        end
        if self.cockpitParamCache[name] ~= value then
            self.cockpitParamCache[name] = value
            local format = type(value) == "string" and "get_param_handle(%q):set(%q)" or "get_param_handle(%q):set(%.17g)"
            table.insert(code, string.format(format, name, value))
        end
    end
    if #code > 0 then
        net.dostring_in("export", table.concat(code, "\n"))
    end
end

--- shows highlights for next check
---@param highlights table
function OpsdcsCrew:showHighlights(highlights)
    local code, id = "", 1
    for _, arg in ipairs(highlights) do
        code = code .. "a_cockpit_highlight(" .. id .. ', "' .. arg .. '", 0, "");'
        id = id + 1
    end
    net.dostring_in("mission", code)
    self.numHighlights = id - 1
end

--- clears highlights
function OpsdcsCrew:clearHighlights()
    local code = ""
    for id = 1, self.numHighlights do
        code = code .. "a_cockpit_remove_highlight(" .. id .. ");"
    end
    net.dostring_in("mission", code)
end

------------------------------------------------------------------------------

--- toggles cockpit argument debug display
function OpsdcsCrew:onArgsDebug()
    if self.isRunningArgsDebug then
        self.isRunningArgsDebug = false
    else
        self.isRunningArgsDebug = true
        self.argsDebugLastArgs = self:getCockpitArgs(self.argsDebugMaxId)
        timer.scheduleFunction(self.argsDebugLoop, self, timer.getTime() + 0.5)
    end
end

--- cockpit argument debug display loop, excluding stuff in excludeDebugArgs
function OpsdcsCrew:argsDebugLoop()
    local maxDelta = 0.02
    if not self.isRunningArgsDebug then return end
    local currentArgs = self:getCockpitArgs(self.argsDebugMaxId)
    for i = 1, self.argsDebugMaxId do
        local last, current = self.argsDebugLastArgs[i], currentArgs[i]
        self.argsDebugLastArgs[i] = current
        if math.abs(tonumber(last) - tonumber(current)) > maxDelta and self[self.typeName].excludeDebugArgs[i] == nil then
            local argName = tostring(i)
            if self[self.typeName].argsByIdAll and self[self.typeName].argsByIdAll[i] then
                argName = table.concat(self[self.typeName].argsByIdAll[i], " | ")
            elseif self[self.typeName].argsById and self[self.typeName].argsById[i] then
                argName = self[self.typeName].argsById[i]
            end
            trigger.action.outText("arg " .. argName .. " changed: " .. last .. " -> " .. current, 10)
        end
    end
    timer.scheduleFunction(self.argsDebugLoop, self, timer.getTime() + 0.2)
end

--- toggles whats this
function OpsdcsCrew:onWhatsThis()
    if self.isRunningWhatsThis then
        self.isRunningWhatsThis = false
    else
        self.isRunningWhatsThis = true
        self.whatsThisLastArgs = self:getCockpitArgs()
        timer.scheduleFunction(self.whatsThisLoop, self, timer.getTime() + 0.5)
    end
end

--- plays sounds on cockpit argument changes
function OpsdcsCrew:whatsThisLoop()
    local maxDelta = 0.08
    if not self.isRunningWhatsThis then return end
    local currentArgs = self:getCockpitArgs()
    for i, _ in pairs(self[self.typeName].args) do
        local last, current = self.whatsThisLastArgs[i], currentArgs[i]
        self.whatsThisLastArgs[i] = current
        if math.abs(tonumber(last) - tonumber(current)) > maxDelta then
            local filename = "sounds/" .. self.typeName .. "/cockpit-tutor/" .. i .. ".ogg"
            trigger.action.outText("playing sound: " .. filename, 10)
            self:playSound(filename)
            -- delay
            timer.scheduleFunction(self.whatsThisLoop, self, timer.getTime() + 3)
            return
        end
    end
    timer.scheduleFunction(self.whatsThisLoop, self, timer.getTime() + 0.1)
end

--- refresh f10 menu (one item per procedure, debug, options)
function OpsdcsCrew:refreshMenu()
    self:clearMenu()
    if not self:getOption("showMenu") then return end
    for _, procedure in ipairs(self[self.typeName].procedures) do
        self.menu[procedure.name] = missionCommands.addCommandForGroup(self.groupId, procedure.name, { self.mainmenu }, OpsdcsCrew.onProcedure, self, procedure)
    end
    --self.menu["whats_this"] = missionCommands.addCommandForGroup(self.groupId, "Cockpit Tutor", { self.mainmenu }, OpsdcsCrew.onWhatsThis, self)
    self.menu["options"] = missionCommands.addSubMenuForGroup(self.groupId, "Options", { self.mainmenu })
    self.menu["args_debug"] = missionCommands.addCommandForGroup(self.groupId, "Toggle Arguments Debug", { self.mainmenu, "Options" }, OpsdcsCrew.onArgsDebug, self)
end

--- clears f10 menu for group
function OpsdcsCrew:clearMenu()
    for name, item in pairs(self.menu) do
        self.menu[name] = nil
        missionCommands.removeItemForGroup(self.groupId, item)
    end
end

------------------------------------------------------------------------------
-- Global API for mission scripts (DO SCRIPT), e.g.:
--   OpsdcsCrew:startProcedure("Cold Start")         -- false, reason when a requirement is not met
--   OpsdcsCrew:startProcedure("Cold Start", true)   -- start without checking the requirements
--   OpsdcsCrew:abortProcedure()
--   OpsdcsCrew:getStatus()                          -- true, current state name while a procedure runs
-- Set the option showMenu = false to start procedures only from the mission.

--- larger of both engine RPMs (0..1, BASE_SENSOR_*_ENGINE_RPM); above 0.05 counts as running
---@return number
function OpsdcsCrew:getEngineRpm()
    local params = self:getCockpitParams()
    return math.max(tonumber(params.BASE_SENSOR_LEFT_ENGINE_RPM) or 0, tonumber(params.BASE_SENSOR_RIGHT_ENGINE_RPM) or 0)
end

--- true when an airbase, helipad or ship is within the option airbaseRadius
---@param unit table player unit
---@return boolean
function OpsdcsCrew:isNearAirbase(unit)
    local p, radius = unit:getPoint(), self:getOption("airbaseRadius")
    for _, airbase in ipairs(world.getAirbases()) do
        local q = airbase:getPoint()
        if (p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 <= radius ^ 2 then return true end
    end
    return false
end

--- checks a procedure's requires list: "onGround", "inAir", "engineOff", "engineOn", "nearAirbase"
---@param procedure table
---@return string[] # reasons why the procedure cannot start; empty when it can
function OpsdcsCrew:checkRequirements(procedure)
    local unit = world.getPlayer()
    if not unit then return { "no player aircraft" } end
    local reasons = {}
    for _, requirement in ipairs(procedure.requires or {}) do
        if requirement == "onGround" and unit:inAir() then
            table.insert(reasons, "airborne")
        elseif requirement == "inAir" and not unit:inAir() then
            table.insert(reasons, "on the ground")
        elseif requirement == "engineOff" and self:getEngineRpm() > 0.05 then
            table.insert(reasons, "engines running")
        elseif requirement == "engineOn" and self:getEngineRpm() <= 0.05 then
            table.insert(reasons, "engines not running")
        elseif requirement == "nearAirbase" and not self:isNearAirbase(unit) then
            table.insert(reasons, "ground crew not available, not near an airbase")
        end
    end
    return reasons
end

--- starts a procedure of the player aircraft by name
---@param name string procedure name, as in the aircraft file and the F10 menu
---@param force boolean? true to skip the requirements
---@return boolean # true when started
---@return string? # reason when not started
function OpsdcsCrew:startProcedure(name, force)
    local aircraft = self.typeName and self[self.typeName]
    if not aircraft then return false, "no supported aircraft" end
    for _, procedure in ipairs(aircraft.procedures) do
        if procedure.name == name then
            if not force then
                local reasons = self:checkRequirements(procedure)
                if #reasons > 0 then return false, table.concat(reasons, ", ") end
            end
            self:runProcedure(procedure)
            return true
        end
    end
    return false, "unknown procedure: " .. tostring(name)
end

--- aborts the running procedure
function OpsdcsCrew:abortProcedure()
    self:onAbort()
end

--- true while a procedure runs, and the current state name
---@return boolean, string?
function OpsdcsCrew:getStatus()
    return self.isRunning, self.state
end

--- f10 menu procedure: starts it, or shows why it cannot start
---@param procedure table
function OpsdcsCrew:onProcedure(procedure)
    local started, reason = self:startProcedure(procedure.name)
    if not started then
        trigger.action.outText(procedure.name .. " not available: " .. reason, 10)
    end
end

--- runs a procedure (no checks)
---@param procedure table
function OpsdcsCrew:runProcedure(procedure)
    self:clearHighlights()
    self:clearMenu()
    self:loadAircraft(self.typeName)
    if self:getOption("showMenu") then
        self.menu["abort-" .. procedure.name] = missionCommands.addCommandForGroup(self.groupId, "Abort " .. procedure.name, { self.mainmenu }, OpsdcsCrew.onAbort, self)
    end
    self.state = procedure.start_state
    self.isRunning = true
    self.sndLastPlayed = nil
    self.cockpitParamCache = {} -- the kneeboard page may have been reloaded since the last write
    self:update()
end

--- f10 menu abort
function OpsdcsCrew:onAbort()
    self.isRunning = false
    self:clearHighlights()
    self:clearKneeboard()
    self:refreshMenu()
    trigger.action.outText("", 0, true)
end

--- set ALARM STATE for unit's group
---@param unitName string mission unit name (example: "Ground-2-1")
---@param state number|string 1/"green" or 2/"red" (0/"auto" also supported)
function OpsdcsCrew:setAlarmStateByUnitName(unitName, state)
    local value = state
    if type(state) == "string" then
        local s = state:lower()
        if s == "green" then value = 1
        elseif s == "red" then value = 2
        elseif s == "auto" then value = 0
        end
    end

    Unit.getByName(unitName):getGroup():getController():setTask({
        id = "WrappedAction",
        params = {
            action = {
                id = "Option",
                params = {
                    name = 9, -- ALARM_STATE
                    value = value,
                },
            },
        },
    })
end

--- Sends commands via mission a_set_command
--- Usable for e.g. radio menus (F1 = 966 .. F12 = 977)
function OpsdcsCrew:sendCommands(commands)
    local code = ""
    for _, cmd in ipairs(commands) do
        code = code .. "a_set_command(" .. cmd .. ");"
    end
    net.dostring_in("mission", code)
end

--- Sets or removes wheel chocks
--- F8 F4 F1/F2
---@param placed boolean true to place chocks, false to remove
function OpsdcsCrew:setWheelChocks(placed)
    local wheelChockMenu = self.typeName == "MiG-29 Fulcrum" and 970 or 969
    if placed then
        self:sendCommands({ 179, 976, 976, 976, 973, wheelChockMenu, 966 })
    else
        self:sendCommands({ 179, 976, 976, 976, 973, wheelChockMenu, 967 })
    end
end

--- Connect or disconnect ground power
--- F8 F2 F1/F2
---@param connected boolean true to connect power, false to disconnect
function OpsdcsCrew:setGroundPower(connected)
    if connected then
        self:sendCommands({ 179, 976, 976, 976, 973, 967, 966 })
    else
        self:sendCommands({ 179, 976, 976, 976, 973, 967, 967 })
    end
end

--- Opens Rearm & Refuel window
--- F8 F1
function OpsdcsCrew:rearmRefuel()
    self:sendCommands({ 179, 976, 976, 976, 973, 966 })
end

OpsdcsCrew:start()
