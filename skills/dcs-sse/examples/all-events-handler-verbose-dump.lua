-- Verbose world-event logger for discovering DCS event payload shapes.
-- Run in mission scripting/SSE while testing different actions (shoot, hit, die,
-- mark changes, player enter/leave, etc.), then inspect Saved Games/DCS/Logs/dcs.log.

eventDumpHandler = eventDumpHandler or {
    eventNamesById = nil,
}

local function safeCall(obj, methodName)
    if obj and obj[methodName] then
        local ok, result = pcall(function() return obj[methodName](obj) end)
        if ok then return result end
        return "<error: " .. tostring(result) .. ">"
    end
    return nil
end

local function vecToString(v)
    if type(v) ~= "table" then return tostring(v) end
    local parts = {}
    if v.x ~= nil then parts[#parts + 1] = "x=" .. tostring(v.x) end
    if v.y ~= nil then parts[#parts + 1] = "y=" .. tostring(v.y) end
    if v.z ~= nil then parts[#parts + 1] = "z=" .. tostring(v.z) end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function describeObject(label, obj)
    if not obj then return label .. "=nil" end
    local parts = { label .. "=" .. tostring(obj) }
    parts[#parts + 1] = "name=" .. tostring(safeCall(obj, "getName"))
    parts[#parts + 1] = "type=" .. tostring(safeCall(obj, "getTypeName"))
    parts[#parts + 1] = "category=" .. tostring(safeCall(obj, "getCategory"))
    parts[#parts + 1] = "coalition=" .. tostring(safeCall(obj, "getCoalition"))
    parts[#parts + 1] = "country=" .. tostring(safeCall(obj, "getCountry"))
    parts[#parts + 1] = "exists=" .. tostring(safeCall(obj, "isExist"))

    local group = safeCall(obj, "getGroup")
    if group then
        parts[#parts + 1] = "group=" .. tostring(safeCall(group, "getName"))
        parts[#parts + 1] = "groupId=" .. tostring(safeCall(group, "getID"))
    end

    local point = safeCall(obj, "getPoint")
    if point then parts[#parts + 1] = "point=" .. vecToString(point) end

    return table.concat(parts, ", ")
end

function eventDumpHandler:onEvent(event)
    if not event then
        env.info("[event-dump] event=nil")
        return
    end

    -- Build the reverse event-name lookup once, on the first observed event.
    if self.eventNamesById == nil then
        self.eventNamesById = {}
        for key, value in pairs(world.event) do
            self.eventNamesById[value] = key
        end
    end

    local eventName = self.eventNamesById[event.id] or tostring(event.id)
    local lines = {
        "[event-dump] " .. tostring(eventName),
        "  id=" .. tostring(event.id),
        "  time=" .. tostring(event.time),
    }

    -- Emit common scalar fields first, then append unrecognized payload fields with their Lua types.
    local scalarKeys = {
        "idx", "text", "comment", "coalition", "groupID", "unitName",
        "player_name", "weapon_name", "subPlace", "score", "side",
    }
    for _, key in ipairs(scalarKeys) do
        if event[key] ~= nil then
            lines[#lines + 1] = "  " .. key .. "=" .. tostring(event[key])
        end
    end

    if event.pos ~= nil then lines[#lines + 1] = "  pos=" .. vecToString(event.pos) end
    if event.place ~= nil then lines[#lines + 1] = "  " .. describeObject("place", event.place) end
    if event.initiator ~= nil then lines[#lines + 1] = "  " .. describeObject("initiator", event.initiator) end
    if event.target ~= nil then lines[#lines + 1] = "  " .. describeObject("target", event.target) end
    if event.weapon ~= nil then lines[#lines + 1] = "  " .. describeObject("weapon", event.weapon) end

    for key, value in pairs(event) do
        if key ~= "id" and key ~= "time" and key ~= "pos" and key ~= "place"
            and key ~= "initiator" and key ~= "target" and key ~= "weapon" then
            local known = false
            for _, scalarKey in ipairs(scalarKeys) do
                if key == scalarKey then known = true; break end
            end
            if not known then
                lines[#lines + 1] = "  " .. tostring(key) .. "=" .. tostring(value) .. " (" .. type(value) .. ")"
            end
        end
    end

    env.info(table.concat(lines, "\n"))
end

world.addEventHandler(eventDumpHandler)
