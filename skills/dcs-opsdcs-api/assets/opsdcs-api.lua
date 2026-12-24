-- opsdcs-api: GUI hook serving a local HTTP/JSON API to run Lua in DCS environments and control DCS.
-- Install as Saved Games/DCS/Scripts/Hooks/opsdcs-api.lua or dofile it from a hook loader; restart DCS.
-- Listens on 127.0.0.1:31491 (set _G.OpsdcsApiPort before loading for another port).
-- Client: dcs_control.py (lua, mission, api); endpoints and env routing: dcs-opsdcs-api SKILL.md.

OpsdcsApi = {
    host = "127.0.0.1",
    port = rawget(_G, "OpsdcsApiPort") or 31491,
    logging = true,
}

-- log helper
function OpsdcsApi:log(message)
    if self.logging then log.info("[opsdcs-api] " .. message) end
end

-- starts server
function OpsdcsApi:startServer()
    local socket = require("socket")
    self:log("starting server")
    self.server = assert(socket.bind(self.host, self.port))
    self.server:settimeout(0)
    self.staticObjects = {}
    self.hasSimulationStarted = false
    self.hasSimulationPaused = true
    self.isMissionLoading = false
    -- Path passed to /mission/start; DCS.getMissionFilename() can report a temp copy instead.
    self.missionPath = nil
    self.missionStop = nil
    self.isReady = false
    self.pendingTimeSteps = 0
    self.pendingTimeCommand = nil
    self.nextTimeStepAt = 0
    self.missionServerDeltaTime = 0.01
    self.missionServerScheduleId = nil
end

-- stops server
function OpsdcsApi:stopServer()
    self:log("stopping server")
    if self.server then
        self.server:close()
        self.server = nil
    end
end

-- simulation start (main menu)
function OpsdcsApi:onSimulationStart()
    self:log("onSimulationStart")
    self.staticObjects = {}
    self.hasSimulationStarted = true
    if DCS == nil then
        timer.scheduleFunction(self.onSimulationFrame, self, timer.getTime() + self.missionServerDeltaTime)
    end
end

-- simulation stopped
function OpsdcsApi:onSimulationStop()
    self:log("onSimulationStop")
    self.hasSimulationStarted = false
    self.hasSimulationPaused = true
    self.pendingTimeSteps = 0
    self.pendingTimeCommand = nil
end

-- simulation paused
function OpsdcsApi:onSimulationPause()
    self:log("onSimulationPause")
    self.hasSimulationPaused = true
end

-- simulation resumed
function OpsdcsApi:onSimulationResume()
    self:log("onSimulationResume")
    self.hasSimulationPaused = false
end

-- runs every frame (starting in main menu)
function OpsdcsApi:onSimulationFrame()
    if self.server == nil then return end
    if not self.isReady then
        -- dcs_control.py start waits for this line; the API answers from this frame on.
        self.isReady = true
        self:log("ready")
    end
    if self.missionStop and DCS.getRealTime() >= self.missionStop.nextAt then
        local ok, err = pcall(self.stepMissionStop, self)
        if not ok then self:endMissionStop(tostring(err)) end
    end
    if self.pendingTimeSteps > 0 and DCS.getRealTime() >= self.nextTimeStepAt then
        Export.LoSetCommand(self.pendingTimeCommand)
        self.pendingTimeSteps = self.pendingTimeSteps - 1
        self.nextTimeStepAt = DCS.getRealTime() + 0.12
    end
    local client = self.server:accept()
    if client then
        client:settimeout(60)
        local request, err = client:receive("*l")
        if not err then
            local method, path, slug, queryString = request:match("^(%w+)%s(/[^/%?]+)/?([^%?]*)%??(.*)%sHTTP/%d%.%d$")
            local headers = self:getHeaders(client)
            local data = self:getBodyData(client, headers)
            if slug == "" then slug = nil end
            local query = {}
            queryString = queryString or ""
            for key, value in queryString:gmatch("([^&=?]+)=([^&=?]+)") do
                query[key] = value
            end
            if method == "OPTIONS" then
                client:send(self:responseOptions())
            else
                local okRoute, code, result = pcall(function()
                    local routeCode, routeResult = nil, nil
                    if self.isMissionLoading and not (method == "GET" and (path == "/health" or path == "/mission")) then
                        routeCode, routeResult = 503, "mission loading"
                    elseif method == "GET" and path == "/health" then
                        routeCode, routeResult = self:getHealth()
                    elseif method == "GET" and path == "/mission" then
                        routeCode, routeResult = self:getMission()
                    elseif method == "GET" and path == "/ui" and slug == "state" then
                        routeCode, routeResult = self:getUiState()
                    elseif method == "POST" and path == "/ui" and slug == "editor/exit" then
                        routeCode, routeResult = self:postEditorExit(data)
                    elseif method == "POST" and path == "/mission" and
                        (slug == "start" or slug == "stop" or slug == "restart" or slug == "pause" or slug == "unpause" or slug == "end") then
                        routeCode, routeResult = self:postMission({ action = slug, path = data and data.path })
                    elseif method == "POST" and path == "/view" and slug ~= nil then
                        routeCode, routeResult = self:postView({ name = slug, dismissBriefing = data and data.dismissBriefing })
                    elseif method == "POST" and path == "/time" and slug ~= nil then
                        routeCode, routeResult = self:postTime({ action = slug, steps = data and data.steps })
                    elseif method == "POST" and path == "/screenshot" then
                        routeCode, routeResult = self:postScreenshot(data)
                    elseif method == "GET" and path == "/current-mission" then
                        routeCode, routeResult = self:getCurrentMission()
                    elseif method == "POST" and path == "/lua" then
                        routeCode, routeResult = self:postLua(data)
                    elseif method == "GET" and path == "/static-objects" then
                        routeCode, routeResult = self:getStaticObjects(slug)
                    elseif method == "POST" and path == "/static-objects" then
                        routeCode, routeResult = self:postStaticObjects(data)
                    elseif method == "DELETE" and path == "/static-objects" then
                        routeCode, routeResult = self:deleteStaticObjects(slug, data)
                    elseif method == "GET" and path == "/camera-position" then
                        routeCode, routeResult = self:getCameraPosition()
                    elseif method == "POST" and path == "/camera-position" then
                        routeCode, routeResult = self:postSetCameraPosition(data)
                    elseif method == "GET" and path == "/export-world-objects" then
                        routeCode, routeResult = self:getExportWorldObjects()
                    elseif method == "GET" and path == "/export-self-data" then
                        routeCode, routeResult = self:getExportSelfData()
                    elseif method == "GET" and path == "/player-unit" then
                        routeCode, routeResult = self:getPlayerUnit()
                    elseif method == "GET" and path == "/db-countries" then
                        routeCode, routeResult = self:getDbCountries()
                    elseif method == "GET" and path == "/db-countries-by-name" then
                        routeCode, routeResult = self:getDbCountriesByName()
                    elseif method == "GET" and path == "/db-units" then
                        routeCode, routeResult = self:getDbUnits()
                    elseif method == "GET" and path == "/db-weapons" then
                        routeCode, routeResult = self:getDbWeapons()
                    elseif method == "GET" and path == "/db-callnames" then
                        routeCode, routeResult = self:getDbCallnames()
                    elseif method == "GET" and path == "/db-sensors" then
                        routeCode, routeResult = self:getDbSensors()
                    elseif method == "GET" and path == "/db-pods" then
                        routeCode, routeResult = self:getDbPods()
                    elseif method == "GET" and path == "/db-launcher" then
                        routeCode, routeResult = self:getDbLauncher()
                    elseif method == "GET" and path == "/db-bombs" then
                        routeCode, routeResult = self:getDbBombs()
                    elseif method == "GET" and path == "/db-guns" then
                        routeCode, routeResult = self:getDbGuns()
                    elseif method == "GET" and path == "/db-torpedoes" then
                        routeCode, routeResult = self:getDbTorpedoes()
                    elseif method == "GET" and path == "/db-rockets" then
                        routeCode, routeResult = self:getDbRockets()
                    elseif method == "GET" and path == "/db-pylons" then
                        routeCode, routeResult = self:getDbPylons()
                    elseif method == "GET" and path == "/db-plugins" then
                        routeCode, routeResult = self:getDbPlugins()
                    elseif method == "GET" and path == "/db-gtt" then
                        routeCode, routeResult = self:getDbGTt()
                    elseif method == "GET" and path == "/db-years" then
                        routeCode, routeResult = self:getDbYears()
                    elseif method == "GET" and path == "/db-years-launchers" then
                        routeCode, routeResult = self:getDbYearsLaunchers()
                    elseif method == "GET" and path == "/db-farp-objects" then
                        routeCode, routeResult = self:getDbFarpObjects()
                    elseif method == "GET" and path == "/db-objects" then
                        routeCode, routeResult = self:getDbObjects()
                    elseif method == "GET" and path == "/db-theatres" then
                        routeCode, routeResult = self:getDbTheatres()
                    elseif method == "GET" and path == "/db-terrains" then
                        routeCode, routeResult = self:getDbTerrains()
                    elseif method == "GET" and path == "/db-warheads" then
                        routeCode, routeResult = self:getDbWarheads()
                    elseif method == "GET" and path == "/db-fuzes" then
                        routeCode, routeResult = self:getDbFuzes()
                    elseif method == "GET" and path == "/coords" then
                        routeCode, routeResult = self:getCoords(query)
                    end
                    return routeCode, routeResult
                end)
                if not okRoute then
                    self:log("request handling failed: " .. tostring(code))
                    client:send(self:response500(code))
                elseif code == 200 then
                    client:send(self:response200(result))
                elseif code == 2002 then
                    client:send(self:responseContent(result, "application/json"))
                elseif code == 400 then
                    client:send(self:response400(result))
                elseif code == 409 then
                    client:send(self:response409(result))
                elseif code == 503 then
                    client:send(self:response503(result))
                elseif code == 500 then
                    client:send(self:response500(result))
                else
                    client:send(self:response404())
                end
            end
        end
        client:close()
    end
    if DCS == nil then
        timer.scheduleFunction(self.onSimulationFrame, self, timer.getTime() + self.missionServerDeltaTime)
    end
end

-- mission load begin/end
function OpsdcsApi:onMissionLoadBegin()
    self:log("onMissionLoadBegin")
    self.isMissionLoading = true
end
function OpsdcsApi:onMissionLoadEnd()
    self:log("onMissionLoadEnd")
    self.isMissionLoading = false
end
function OpsdcsApi:onMissionLoadFail(mission, reason)
    self:log("onMissionLoadFail: " .. tostring(mission) .. ": " .. tostring(reason))
    self.isMissionLoading = false
end

------------------------------------------------------------------------------
-- helper functions
------------------------------------------------------------------------------

-- url decode
function OpsdcsApi:urlDecode(str)
    str = string.gsub(str, "%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end)
    return str
end

-- yet another serialize helper
function OpsdcsApi:serializeTable(t)
    if type(t) ~= "table" then
        return tostring(t)
    end
    local str = "{"
    for k, v in pairs(t) do
        local key = type(k) == "string" and string.format("%q", k) or tostring(k)
        local value
        if type(v) == "table" then
            value = self:serializeTable(v)
        elseif type(v) == "string" then
            value = string.format("%q", v)
        else
            value = tostring(v)
        end
        str = str .. "[" .. key .. "]=" .. value .. ","
    end
    return str .. "}"
end

-- saves file content; returns the io.open error message on failure
---@param path string
---@param content string
---@return string? err
function OpsdcsApi:saveFileContent(path, content)
    local file, err = io.open(path, "w+")
    if not file then return err end
    file:write(content)
    file:close()
    return
end

-- reads http headers
function OpsdcsApi:getHeaders(client)
    local headers = {}
    while true do
        local line, err = client:receive()
        if err or line == "" then break end
        local key, value = line:match("^(.-):%s*(.*)$")
        if key and value then
            headers[key:lower()] = value
        end
    end
    return headers
end

-- reads http body, returns json
function OpsdcsApi:getBodyData(client, headers)
    local body = nil
    if headers["content-length"] then
        local contentLength = tonumber(headers["content-length"])
        if contentLength > 0 then
            local json, err = client:receive(contentLength)
            if not err then
                local success, data = pcall(net.json2lua, json)
                if success then
                    body = data
                end
            end
        end
    end
    return body
end

-- default http headers
function OpsdcsApi:defaultHeaders()
    return "Access-Control-Allow-Origin: *\r\n"
        .. "Access-Control-Allow-Methods: GET, POST, DELETE, OPTIONS\r\n"
        .. "Access-Control-Allow-Headers: Content-Type\r\n"
end

-- options response
function OpsdcsApi:responseOptions()
    return "HTTP/1.1 204 No Content\r\n"
        .. "Access-Control-Max-Age: 86400\r\n"
        .. self:defaultHeaders() .. "\r\n"
end

-- 200 response
function OpsdcsApi:response200(data)
    local body = ""
    if data ~= nil then
        local ok, json = pcall(net.lua2json, data)
        if ok then
            body = json
        else
            self:log("json encode failed: " .. tostring(json))
            local okFallback, fallbackJson = pcall(net.lua2json, { error = tostring(json) })
            body = okFallback and fallbackJson or "{\"error\":\"json encode failed\"}"
        end
    end
    return "HTTP/1.1 200 OK\r\n"
        .. "Content-Type: application/json\r\n"
        .. self:defaultHeaders() .. "\r\n"
        .. body
end

-- generic content response
function OpsdcsApi:responseContent(body, contentType)
    return "HTTP/1.1 200 OK\r\n"
        .. "Content-Type: " .. contentType .. "\r\n"
        .. self:defaultHeaders() .. "\r\n"
        .. (body or "")
end

-- 400 response
function OpsdcsApi:response400(message)
    local ok, body = pcall(net.lua2json, { error = tostring(message) })
    if not ok then
        body = "{\"error\":\"invalid request\"}"
    end
    return "HTTP/1.1 400 Bad Request\r\n"
        .. "Content-Type: application/json\r\n"
        .. self:defaultHeaders() .. "\r\n"
        .. body
end

function OpsdcsApi:response409(message)
    return "HTTP/1.1 409 Conflict\r\n"
        .. "Content-Type: application/json\r\n"
        .. self:defaultHeaders() .. "\r\n"
        .. net.lua2json({ error = tostring(message) })
end

-- 500 response
function OpsdcsApi:response500(message)
    local ok, body = pcall(net.lua2json, { error = tostring(message) })
    if not ok then
        body = "{\"error\":\"internal server error\"}"
    end
    return "HTTP/1.1 500 Internal Server Error\r\n"
        .. "Content-Type: application/json\r\n"
        .. self:defaultHeaders() .. "\r\n"
        .. body
end

function OpsdcsApi:response503(message)
    local body = net.lua2json({ error = tostring(message) })
    return "HTTP/1.1 503 Service Unavailable\r\n"
        .. "Content-Type: application/json\r\n"
        .. self:defaultHeaders() .. "\r\n"
        .. body
end

-- 404 response
function OpsdcsApi:response404()
    return "HTTP/1.1 404 Not Found\r\n"
        .. "Content-Type: text/plain\r\n"
        .. self:defaultHeaders() .. "\r\n"
        .. "404 Not Found"
end

-- rotates two vectors around their axes by the given angle
function OpsdcsApi:applyRotation(a, b, angle)
    local cos_angle, sin_angle = math.cos(angle), math.sin(angle)
    local ax, ay, az, bx, by, bz = a.x, a.y, a.z, b.x, b.y, b.z
    a.x, a.y, a.z = cos_angle * ax + sin_angle * bx, cos_angle * ay + sin_angle * by, cos_angle * az + sin_angle * bz
    b.x, b.y, b.z = cos_angle * bx - sin_angle * ax, cos_angle * by - sin_angle * ay, cos_angle * bz - sin_angle * az
end

-- returns orientation matrix from roll, pitch and heading
function OpsdcsApi:getOrientation(roll, pitch, heading)
    local h, p, r = math.rad(heading), math.rad(pitch), math.rad(roll)
    local o = { x = { x = 1, y = 0, z = 0 }, y = { x = 0, y = 1, z = 0 }, z = { x = 0, y = 0, z = 1 } }
    self:applyRotation(o.x, o.z, h)
    self:applyRotation(o.x, o.y, p)
    self:applyRotation(o.z, o.y, r)
    return o
end

-- degrees to radians
function OpsdcsApi:deg2rad(degrees)
    if degrees < 0 then
        degrees = degrees + 360
    end
    return degrees * (math.pi / 180)
end

-- coord to degrees, minutes, seconds
function OpsdcsApi:toDMS(coord)
    local deg = math.floor(coord)
    local min = math.floor((coord - deg) * 60)
    local sec = ((coord - deg) * 60 - min) * 60
    return deg, min, sec
end

-- coord to degrees, decimal minutes
function OpsdcsApi:toDM(coord)
    local deg = math.floor(coord)
    local min = ((coord - deg) * 60)
    return deg, min
end

-- coord format LL: N 41°36'00"
function OpsdcsApi:formatLL(coord, isLat)
    local direction = (coord >= 0) and (isLat and "N" or "E") or (isLat and "S" or "W")
    coord = math.abs(coord)
    local degrees, minutes, seconds = self:toDMS(coord)
    return string.format("%s %02d°%02d'%02d\"", direction, degrees, minutes, math.floor(seconds))
end

-- coord format PLL: N 41°36'00.67"
function OpsdcsApi:formatPLL(coord, isLat)
    local direction = (coord >= 0) and (isLat and "N" or "E") or (isLat and "S" or "W")
    coord = math.abs(coord)
    local degrees, minutes, seconds = self:toDMS(coord)
    return string.format("%s %02d°%02d'%05.2f\"", direction, degrees, minutes, seconds)
end

-- coord format LLDM: N 41°36.008'
function OpsdcsApi:formatLLDM(coord, isLat)
    local direction = (coord >= 0) and (isLat and "N" or "E") or (isLat and "S" or "W")
    coord = math.abs(coord)
    local degrees, minutesFloat = self:toDM(coord)
    return string.format("%s %02d°%06.3f'", direction, degrees, minutesFloat)
end

-- parse LL format, return degrees
function OpsdcsApi:parseLL(input)
    local direction, degrees, minutes, seconds = input:match("([NSWE])%s*(%d+)°%s*(%d+)'%s*(%d+%.?%d*)\"?")
    if not direction then
        return tonumber(input)
    end
    local coord = tonumber(degrees) + tonumber(minutes) / 60 + tonumber(seconds) / 3600
    if direction == "S" or direction == "W" then
        coord = -coord
    end
    return coord
end

-- parse LLDM format, return degrees
function OpsdcsApi:parseLLDM(input)
    local direction, degrees, minutes = input:match("([NSWE])%s*(%d+)°%s*(%d+%.?%d*)'")
    if not direction then
        return tonumber(input)
    end
    local coord = tonumber(degrees) + tonumber(minutes) / 60
    if direction == "S" or direction == "W" then
        coord = -coord
    end
    return coord
end

-- parse any LL coordinate format, return degrees
function OpsdcsApi:parseCoordinate(input)
    input = self:urlDecode(input)
    input = input:gsub("%s+", "")
    if input:match("°.*'") then
        if input:match("%d+%.?%d*\"?") then
            return self:parseLL(input)
        elseif input:match("%d+%.?%d*'") then
            return self:parseLLDM(input)
        end
    else
        return tonumber(input)
    end
end

------------------------------------------------------------------------------
-- endpoints
------------------------------------------------------------------------------

-- health check
function OpsdcsApi:getHealth()
    local result = {
        hasSimulationStarted = self.hasSimulationStarted,
        hasSimulationPaused = self.hasSimulationPaused,
        isMissionLoading = self.isMissionLoading,
        isServer = DCS.isServer(),
        isMultiplayer = DCS.isMultiplayer(),
        isTrackPlaying = DCS.isTrackPlaying()
    }
    return 200, result
end

function OpsdcsApi:getMission()
    if self.isMissionLoading then return 503, "mission loading" end
    if not self.hasSimulationStarted then return 404, "no running mission" end
    return 200, { path = self.missionPath or DCS.getMissionFilename(), paused = DCS.getPause() }
end

---UI state of GET /ui/state; `screen` is derived from the visibility flags.
---@class OpsdcsUiState
---@field screen string message, loading, multiplayer-coalition, multiplayer-role, multiplayer-server-list, briefing, preflight-briefing, debriefing, pause-menu, editor, main-menu, mission or unknown
---@field mainMenuOpen boolean
---@field editorVisible boolean
---@field editorModified boolean
---@field editorPath? string mission path of the open editor mission; nil for an unsaved mission
---@field waitVisible boolean
---@field preflightBriefingVisible boolean
---@field briefingVisible boolean
---@field pauseMenuVisible boolean
---@field messageVisible boolean
---@field debriefingVisible boolean
---@field mpCoalitionSelectVisible boolean
---@field mpRoleVisible boolean
---@field mpServerListVisible boolean
---@field debriefingReturnScreen? string panel_debriefing.returnScreen, e.g. "openmission"
---@field hasSimulationStarted boolean
---@field isMissionLoading boolean

---@return integer code 200 on success
---@return OpsdcsUiState|string state UI state, or an error message when code ~= 200
function OpsdcsApi:getUiState()
    -- Reuse /lua's existing bridge and serialization rather than maintaining a second one.
    -- Check child widgets with parent-aware visibility for the preflight and debriefing windows.
    local uiStateCode = [[
        local function visible(module)
            return type(module) == "table" and type(module.getVisible) == "function" and module.getVisible() == true
        end
        local lastMessage = require("MsgWindow").handlerLastMsg
        local message = type(lastMessage) == "table" and lastMessage or nil
        local editor = visible(me_map_window)
        local mission = type(me_mission) == "table" and type(me_mission.mission) == "table" and me_mission.mission or nil
        local loaded = type(package) == "table" and package.loaded or {}
        local mpCoalition = loaded["MultiplayerSelectCoalitionDialog"]
        local mpRole = loaded["MultiplayerSelectRole"]
        return {
            mainMenuOpen = openMainMenu == true,
            editorVisible = editor,
            editorModified = editor and mission and me_mission.isMissionModified() or false,
            editorPath = editor and mission and mission.path or nil,
            waitVisible = require("me_wait_screen").getVisible() == true,
            preflightBriefingVisible = type(panel_autobriefing) == "table"
                and type(panel_autobriefing.flyBtn) == "table"
                and panel_autobriefing.flyBtn:getVisible(true) == true,
            briefingVisible = visible(BriefingDialog),
            pauseMenuVisible = visible(GameMenu),
            messageVisible = message ~= nil and message.window:getVisible() == true,
            debriefingVisible = type(panel_debriefing) == "table"
                and type(panel_debriefing.b_refly) == "table"
                and panel_debriefing.b_refly:getVisible(true) == true,
            mpCoalitionSelectVisible = type(mpCoalition) == "table" and type(mpCoalition.window) == "table"
                and mpCoalition.window:getVisible(true) == true,
            mpRoleVisible = type(mpRole) == "table" and type(mpRole.isVisible) == "function"
                and mpRole.isVisible() == true,
            mpServerListVisible = type(panel_server_list) == "table" and type(panel_server_list.window) == "table"
                and panel_server_list.window:getVisible(true) == true,
            debriefingReturnScreen = type(panel_debriefing) == "table" and panel_debriefing.returnScreen or nil,
        }
    ]]
    local code, json = self:postLua({ env = "gui", code = uiStateCode })
    if code ~= 2002 then return code, json end
    local ok, state = pcall(net.json2lua, json)
    if not ok or type(state) ~= "table" then return 500, "UI state decode failed" end
    ---@cast state OpsdcsUiState
    state.hasSimulationStarted = self.hasSimulationStarted
    state.isMissionLoading = self.isMissionLoading
    if state.messageVisible then
        state.screen = "message"
    elseif state.waitVisible or self.isMissionLoading then
        state.screen = "loading"
    elseif state.mpCoalitionSelectVisible then
        state.screen = "multiplayer-coalition"
    elseif state.mpRoleVisible then
        state.screen = "multiplayer-role"
    elseif state.mpServerListVisible then
        state.screen = "multiplayer-server-list"
    elseif state.briefingVisible then
        state.screen = "briefing"
    elseif state.preflightBriefingVisible then
        state.screen = "preflight-briefing"
    elseif state.debriefingVisible then
        state.screen = "debriefing"
    elseif state.pauseMenuVisible then
        state.screen = "pause-menu"
    elseif state.editorVisible then
        state.screen = "editor"
    elseif state.mainMenuOpen then
        state.screen = "main-menu"
    elseif self.hasSimulationStarted then
        state.screen = "mission"
    else
        state.screen = "unknown"
    end
    return 200, state
end

function OpsdcsApi:postEditorExit(data)
    local choice = type(data) == "table" and data.choice or nil
    if choice ~= nil and choice ~= "save" and choice ~= "discard" and choice ~= "cancel" then
        return 400, "choice must be save, discard, or cancel"
    end
    local code, ui = self:getUiState()
    if code ~= 200 then return code, ui end
    if ui.screen ~= "editor" then return 409, "Mission Editor is not visible (screen: " .. ui.screen .. ")" end
    if ui.editorModified and choice == nil then
        return 409, "unsaved editor changes: choose save, discard, or cancel"
    end
    if choice == "cancel" then return 200, { choice = choice, queued = false } end
    if ui.editorModified and choice == "save" and not ui.editorPath then
        return 409, "save requires a mission path; save the new mission in the editor first"
    end

    local exitCode = [[
        if me_mission.isMissionModified() then
            if CHOICE == "save" then
                me_map_window.updateMissionMapCenter()
                assert(me_mission.save_mission_safe(me_mission.mission.path, true), "Mission Editor save failed")
            else
                assert(CHOICE == "discard", "unsaved changes require a save or discard choice")
            end
            me_menubar.Exit()
        else
            me_menubar.onExit()
        end
        return { choice = CHOICE, queued = true }
    ]]
    return self:postLua({ env = "gui", code = "local CHOICE = " .. (choice and string.format("%q", choice) or "nil") .. "\n" .. exitCode })
end

-- Mission control. Each action queues one DCS action and returns; dcs_control.py then waits for
-- its log line: start and restart end at "onSimulationStart", stop at "mission stopped".
function OpsdcsApi:postMission(data)
    local action = type(data) == "table" and data.action or nil
    if action == "start" then
        if type(data.path) ~= "string" or data.path == "" then return 400, "path is required" end
        -- DCS.startMission() during a running mission does nothing.
        if self.hasSimulationStarted or self.missionStop then
            return 409, "a mission is running; POST /mission/stop first"
        end
        -- A return screen left by an earlier Mission Editor start would apply to this mission.
        local code, result = self:postLua({ env = "gui", code = 'START_PARAMS.returnScreen = ""\nreturn true' })
        if code ~= 2002 then return code, result end
        self.missionPath = data.path
        self:log("mission start: " .. data.path)
        DCS.startMission(data.path)
    elseif action == "restart" then
        if not self.hasSimulationStarted then return 409, "no running mission; POST /mission/start" end
        -- DCS.restartMission() also restarts a paused mission; Export.LoSetCommand(iCommandMissionRestart)
        -- stays queued while paused and fires later, after a resume.
        self:log("mission restart")
        DCS.restartMission()
    elseif action == "stop" then
        if not self.hasSimulationStarted and not self.missionStop then
            local code, ui = self:getUiState()
            if code == 200 and ui.screen == "main-menu" then return 200, { action = action, stopped = true } end
        end
        self.missionStop = self.missionStop or { nextAt = 0, at = 0, deadline = DCS.getRealTime() + 60 }
    elseif action == "end" then
        -- SP End Mission button; leads to Debriefing.
        local code, result = self:postLua({ env = "gui", code = "GameMenu.Quit_onChange()\nreturn true" })
        if code ~= 2002 then return code, result end
    elseif action == "pause" or action == "unpause" then
        DCS.setPause(action == "pause")
    else
        return 400, "unsupported mission action"
    end
    return 200, { action = action, queued = true }
end

-- /mission/stop takes one player-facing exit per step until the main menu. The return path depends
-- on how the mission was started: main menu (Debriefing), Mission Editor (Debriefing, editor),
-- Mission selection, hosted multiplayer (server list).
local MISSION_STOP_STEPS = {
    ["mission"] = "GameMenu.Quit_onChange()",
    ["briefing"] = "GameMenu.Quit_onChange()",
    ["pause-menu"] = "GameMenu.Quit_onChange()",
    ["preflight-briefing"] = "panel_autobriefing.cancelBtnOnChange()",
    ["debriefing"] = "panel_debriefing.onExit()",
    ["editor"] = "me_menubar.onExit()",
    ["multiplayer-server-list"] = "panel_server_list.btnExit:onChange()",
}

function OpsdcsApi:stepMissionStop()
    local stop = self.missionStop
    local now = DCS.getRealTime()
    stop.nextAt = now + 0.5
    if now > stop.deadline then
        return self:endMissionStop("main menu not reached within 60 s (screen: " .. tostring(stop.screen) .. ")")
    end
    local code, ui = self:getUiState()
    if code ~= 200 then return self:endMissionStop(tostring(ui)) end
    local screen = ui.screen
    -- Give the previous exit 5 s to change the screen before repeating it.
    if screen == "loading" or (screen == stop.screen and now < stop.at + 5) then return end

    local step
    if self.hasSimulationStarted and DCS.isMultiplayer() then
        if not DCS.isServer() then
            return self:endMissionStop("connected to a multiplayer server; disconnect first")
        end
        step = "hosted"
    elseif screen == "main-menu" and stop.selection then
        -- Debriefing returned to Mission selection.
        stop.selection = false
        step = "panel_openfile.onButtonCancel()"
    elseif screen == "main-menu" and not self.hasSimulationStarted then
        return self:endMissionStop()
    elseif screen == "editor" and ui.editorModified then
        return self:endMissionStop("unsaved Mission Editor changes; "
            .. "POST /ui/editor/exit {\"choice\":\"save\"} or {\"choice\":\"discard\"}, then stop again")
    else
        step = MISSION_STOP_STEPS[screen]
        if not step then return self:endMissionStop("cannot leave screen " .. tostring(screen)) end
    end
    if screen == "debriefing" then stop.selection = ui.debriefingReturnScreen == "openmission" end

    self:log("mission stop: leaving " .. screen)
    if step == "hosted" then
        DCS.stopMission()
    else
        local stepCode, stepResult = self:postLua({ env = "gui", code = step .. "\nreturn true" })
        if stepCode ~= 2002 then return self:endMissionStop(tostring(stepResult)) end
    end
    stop.screen, stop.at = screen, now
end

function OpsdcsApi:endMissionStop(failure)
    self.missionStop = nil
    -- The time keeps repeated lines distinct: dcs.log drops a message identical to the previous one.
    if failure then
        self:log(string.format("mission stop failed at %.1f: %s", DCS.getRealTime(), failure))
    else
        self.missionPath = nil
        self:log(string.format("mission stopped at %.1f", DCS.getRealTime()))
    end
end

function OpsdcsApi:postView(data)
    local actionNames = {
        cockpit = "iCommandViewCockpit",
        ["hud-only"] = "iCommandViewHUDOnlyOnOff",
        aircraft = "iCommandViewAir",
        ground = "iCommandViewGround",
        weapon = "iCommandViewWeapons",
        navy = "iCommandViewNavy",
        static = "iCommandViewStatic",
        map = "iCommandViewAWACS",
        free = "iCommandViewFree",
    }
    local actionName = type(data) == "table" and actionNames[data.name]
    if actionName == nil then
        return 400, "name must be cockpit, hud-only, aircraft, ground, weapon, navy, static, map, or free"
    end
    local stateCode, ui = self:getUiState()
    if stateCode ~= 200 then return stateCode, ui end
    if not self.hasSimulationStarted or ui.screen ~= "mission" and ui.screen ~= "briefing" and ui.screen ~= "pause-menu" then
        return 409, "cannot select a view from " .. ui.screen
    end
    if data.dismissBriefing ~= false then
        local code, result = self:postLua({ env = "gui", code = [[
            if BriefingDialog and BriefingDialog.getVisible() then BriefingDialog.Fly_onChange() end
            return true
        ]] })
        if code ~= 2002 then return code, result end
    end
    local command = require("Input").getEnvTable().Actions[actionName]
    if type(command) ~= "number" then
        return 500, "view command unavailable"
    end
    Export.LoSetCommand(command)
    return 200, { view = data.name, command = command, toggle = data.name == "hud-only" }
end

function OpsdcsApi:postTime(data)
    local actionNames = {
        faster = "iCommandAccelerate",
        slower = "iCommandDecelerate",
        normal = "iCommandNoAcceleration",
    }
    local actionName = type(data) == "table" and actionNames[data.action]
    if actionName == nil then
        return 400, "action must be faster, slower, or normal"
    end
    local command = require("Input").getEnvTable().Actions[actionName]
    if type(command) ~= "number" then
        return 500, "time command unavailable"
    end
    local steps = type(data) == "table" and data.steps or nil
    if steps ~= nil and (data.action ~= "faster" or type(steps) ~= "number"
        or steps ~= math.floor(steps) or steps < 1 or steps > 19) then
        return 400, "steps must be an integer from 1 to 19 for faster"
    end
    self.pendingTimeSteps = 0
    self.pendingTimeCommand = nil
    if steps and steps > 1 then
        self.pendingTimeSteps = steps
        self.pendingTimeCommand = command
        self.nextTimeStepAt = DCS.getRealTime()
    else
        Export.LoSetCommand(command)
    end
    return 200, { action = data.action, command = command, steps = steps or 1, queued = self.pendingTimeSteps > 0 }
end

function OpsdcsApi:postScreenshot(data)
    local name = type(data) == "table" and (data.name or data.basename)
    if type(name) ~= "string" or name == "" or name:find("[^%w_.-]") then
        return 400, "name or basename must be a basename"
    end
    DCS.makeScreenShot(name)
    return 200, {
        name = name,
        path = lfs.writedir():gsub("\\", "/") .. "ScreenShots/" .. name .. ".jpg",
        queued = true,
    }
end

-- returns current mission data
function OpsdcsApi:getCurrentMission()
    local result = DCS.getCurrentMission() or {}
    return 200, result
end

-- runs lua code
function OpsdcsApi:postLua(data)
    local function jsonResult(value)
        local function validate(current, seen)
            local currentType = type(current)
            if currentType == "nil" or currentType == "string" or currentType == "boolean" then return end
            if currentType == "number" then
                if current ~= current or current == math.huge or current == -math.huge then
                    error("cannot encode non-finite number")
                end
                return
            end
            if currentType ~= "table" then error("cannot encode " .. currentType) end
            if seen[current] then error("cannot encode cyclic table") end
            seen[current] = true
            for key, item in pairs(current) do
                local keyType = type(key)
                if keyType ~= "string" and keyType ~= "number" then
                    error("cannot encode table key of type " .. keyType)
                end
                validate(item, seen)
            end
            seen[current] = nil
        end

        local valid, validationError = pcall(validate, value, {})
        if not valid then
            return 500, "result JSON encoding failed: " .. tostring(validationError)
        end
        local ok, json = pcall(net.lua2json, value)
        if not ok then
            return 500, "result JSON encoding failed: " .. tostring(json)
        end
        return 2002, json
    end

    if type(data) ~= "table" or type(data.code) ~= "string" then
        return 400, "invalid payload: expected { code: string, env?: string }"
    end

    -- Compile-check in GUI first so syntax errors never reach a DCS state that
    -- could display a blocking script-error dialog.
    local chunk, compileError = loadstring(data.code)
    if not chunk then
        return 400, tostring(compileError)
    end

    -- "opsdcs" (or no env) executes in this user hook and sees its globals. The named
    -- "gui" target below has separate globals despite exposing the same GUI APIs.
    if not data.env or data.env == "opsdcs" then
        local ok, value = pcall(chunk)
        if not ok then
            return 500, tostring(value)
        end
        return jsonResult(value)
    end

    if data.env ~= "sse"
        and data.env ~= "mission"
        and data.env ~= "gui"
        and data.env ~= "export"
        and data.env ~= "server"
        and data.env ~= "config"
        and data.env ~= "scripting"
    then
        return 400, "unsupported env: " .. tostring(data.env)
    end

    if data.env == "sse" and not self.hasSimulationStarted then
        return 409, "sse environment needs a running mission"
    end

    -- net.dostring_in only carries scalar values reliably. Serialize the first
    -- return as Lua source in the target, then reconstruct it in the hook state
    -- before the normal HTTP lua2json encoding.
    local successMarker = "__OPSDCS_LUA_SUCCESS__:"
    local errorMarker = "__OPSDCS_LUA_ERROR__:"
    local wrappedCode = [[
        local function serialize(value, seen)
            local valueType = type(value)
            if valueType == "nil" then return "nil" end
            if valueType == "boolean" or valueType == "number" then return tostring(value) end
            if valueType == "string" then return string.format("%q", value) end
            if valueType ~= "table" then error("cannot serialize " .. valueType) end
            if seen[value] then error("cannot serialize cyclic table") end
            seen[value] = true
            local parts = { "{" }
            for key, item in pairs(value) do
                local keyType = type(key)
                if keyType ~= "string" and keyType ~= "number" then
                    error("cannot serialize table key of type " .. keyType)
                end
                parts[#parts + 1] = "[" .. serialize(key, seen) .. "]=" .. serialize(item, seen) .. ","
            end
            seen[value] = nil
            parts[#parts + 1] = "}"
            return table.concat(parts)
        end
    ]]
        .. "local fn, compileError = loadstring(" .. string.format("%q", data.code) .. "); "
        .. "if not fn then return " .. string.format("%q", errorMarker) .. " .. tostring(compileError), nil end; "
        .. "local ok, value = pcall(fn); "
        .. "if not ok then return " .. string.format("%q", errorMarker) .. " .. tostring(value), nil end; "
        .. "local serializedOk, serialized = pcall(serialize, value, {}); "
        .. "if not serializedOk then return " .. string.format("%q", errorMarker) .. " .. tostring(serialized), nil end; "
        .. "return " .. string.format("%q", successMarker) .. " .. serialized, nil"

    local bridgeResult, bridgeOk
    if data.env == "sse" then
        local missionChunk = "local _, result = a_do_script(" .. string.format("%q", wrappedCode) .. "); return result"
        bridgeResult, bridgeOk = net.dostring_in("mission", missionChunk)
    else
        bridgeResult, bridgeOk = net.dostring_in(data.env, wrappedCode)
    end

    if not bridgeOk then
        -- A connected multiplayer client refuses net.dostring_in for every target.
        if bridgeResult == nil and DCS.isMultiplayer() and not DCS.isServer() then
            return 409, "net.dostring_in is unavailable on a multiplayer client; use env opsdcs"
        end
        return 500, tostring(bridgeResult)
    end
    if type(bridgeResult) ~= "string" then
        return 500, "environment unavailable or returned an invalid bridge response"
    end
    if bridgeResult:sub(1, #errorMarker) == errorMarker then
        return 500, bridgeResult:sub(#errorMarker + 1)
    end
    if bridgeResult:sub(1, #successMarker) ~= successMarker then
        return 500, "unexpected environment bridge response: " .. tostring(bridgeResult)
    end

    local serialized = bridgeResult:sub(#successMarker + 1)
    local decode, decodeError = loadstring("return " .. serialized)
    if not decode then
        return 500, "result decode failed: " .. tostring(decodeError)
    end
    local decodedOk, result = pcall(decode)
    if not decodedOk then
        return 500, "result decode failed: " .. tostring(result)
    end
    return jsonResult(result)
end

-- get camera position
function OpsdcsApi:getCameraPosition()
    local camera = Export.LoGetCameraPosition()
    return 200, { x = camera.x, y = camera.y, z = camera.z, p = camera.p, fov = DCS.getCurrentFOV() }
end

-- sets camera position
function OpsdcsApi:postSetCameraPosition(data)
    if data.position then
        local x, z = terrain.convertLatLonToMeters(data.position[2], data.position[1])
        local y = data.position[3]
        if data.agl then
            y = y + terrain.GetHeight(x, z)
        end
        local orientation = self:getOrientation(data.roll or 0, data.pitch or 0, data.heading or 0)
        local camera = {
            x = orientation.x,
            y = orientation.y,
            z = orientation.z,
            p = { x = x, y = y, z = z }
        }
        Export.LoSetCameraPosition(camera)
    end
    if data.commands then
        for _, command in ipairs(data.commands) do
            Export.LoSetCommand(command)
        end
    end
    if data.fov then
        local fov = tonumber(data.fov)
        if not fov then return 400, "fov must be a number" end
        DCS.setCurrentFOV(fov)
    end
    return 200
end

-- returns dynamically created static objects
function OpsdcsApi:getStaticObjects(id)
    local result = {}
    if id == nil then
        result = self.staticObjects
    else
        for _, static in pairs(self.staticObjects) do
            if static.unitId == id then
                result = static
                break
            end
        end
    end
    return 200, result
end

-- creates static objects
function OpsdcsApi:postStaticObjects(data)
    local result = {}
    local luaCode = ""
    for _, static in ipairs(data or {}) do
        local pos = Export.LoGeoCoordinatesToLoCoordinates(static.position[1], static.position[2])
        local staticObject = {
            name = static.name,
            type = static.type,
            x = pos.x,
            y = pos.z,
            shape_name = static.shapeName,
            category = static.category,
            dead = static.dead or nil,
            rate = static.rate or nil,
            groupId = static.groupId or nil,
            unitId = static.unitId or nil,
            heading = static.heading and self:deg2rad(static.heading) or 0,
            linkOffset = static.linkOffset or nil,
            linkUnit = static.linkUnit or nil,
            offsets = static.offsets or nil,
            mass = static.mass or nil,
            canCargo = static.canCargo or nil,
            livery_id = static.livery_id or nil,
        }
        luaCode = luaCode .. "coalition.addStaticObject(" .. static.country .. "," .. self:serializeTable(staticObject) .. ");"
        self.staticObjects[staticObject.name] = staticObject
        table.insert(result, staticObject)
    end
    if luaCode ~= "" then
        luaCode = "a_do_script([[" .. luaCode .. "]])"
        net.dostring_in("mission", luaCode)
    end
    return 200, result
end

-- deletes static objects
function OpsdcsApi:deleteStaticObjects(slug, data)
    local result = {}
    local luaCode = ""
    if slug == "all" then
        for name, _ in pairs(self.staticObjects) do
            luaCode = luaCode .. "local s=StaticObject.getByName('" .. name .. "');if s then s:destroy() end;"
            self.staticObjects[name] = nil
        end
    else
        for _, name in ipairs(data or {}) do
            if self.staticObjects[name] then
                luaCode = luaCode .. "local s=StaticObject.getByName('" .. name .. "');if s then s:destroy() end;"
                self.staticObjects[name] = nil
            else
                table.insert(result, "static object not found: " .. name)
            end
        end
    end
    if luaCode ~= "" then
        luaCode = "a_do_script([[" .. luaCode .. "]])"
        net.dostring_in("mission", luaCode)
    end
    return 200, result
end

-- returns Export world objects
function OpsdcsApi:getExportWorldObjects()
    local result = Export.LoGetWorldObjects()
    return 200, result
end

-- returns player data
function OpsdcsApi:getExportSelfData()
    local result = Export.LoGetSelfData()
    return 200, result
end

-- returns player unit
function OpsdcsApi:getPlayerUnit()
    local result = DCS.getPlayerUnit()
    return 200, result
end

-- Returns numeric country descriptors from db.Countries.
function OpsdcsApi:getDbCountries()
    local result = db.Countries
    return 200, result
end

-- Returns country descriptors indexed by name from db.CountriesByName.
function OpsdcsApi:getDbCountriesByName()
    local result = db.CountriesByName
    return 200, result
end

-- Returns unit collections grouped by category from db.Units.
function OpsdcsApi:getDbUnits()
    local result = db.Units
    return 200, result
end

-- Returns weapon categories and the CLSID loadout index from db.Weapons.
function OpsdcsApi:getDbWeapons()
    local result = db.Weapons
    return 200, result
end

-- Returns callsign tables grouped by category from db.Callnames.
function OpsdcsApi:getDbCallnames()
    local result = db.Callnames
    return 200, result
end

-- Returns registered sensor descriptors from db.Sensors.Sensor.
function OpsdcsApi:getDbSensors()
    local result = db.Sensors.Sensor
    return 200, result
end

-- Returns registered pod descriptors from db.Pods.Pod.
function OpsdcsApi:getDbPods()
    local result = db.Pods.Pod
    return 200, result
end

-- Returns the global CLSID payload/loadout catalog named `launcher`.
-- This is not the GT.WS[*].LN surface-unit launcher hierarchy.
function OpsdcsApi:getDbLauncher()
    local result = launcher
    return 200, result
end

-- Returns bomb-family weapon records from the global `bombs` table.
function OpsdcsApi:getDbBombs()
    local result = bombs
    return 200, result
end

-- Returns gun records grouped by wsType from `guns_by_wstype`.
function OpsdcsApi:getDbGuns()
    local result = guns_by_wstype
    return 200, result
end

-- Returns torpedo weapon records from the global `torpedoes` table.
function OpsdcsApi:getDbTorpedoes()
    local result = torpedoes
    return 200, result
end

-- Returns rocket weapon records from the global `rockets` table.
function OpsdcsApi:getDbRockets()
    local result = rockets
    return 200, result
end

-- Returns named aircraft pylon/adapter templates from global `Pylons`.
function OpsdcsApi:getDbPylons()
    local result = Pylons
    return 200, result
end

-- Returns shared surface-unit templates from global `GT_t`.
function OpsdcsApi:getDbGTt()
    local result = GT_t
    return 200, result
end

-- Returns loaded plugin descriptors from global `plugins`.
function OpsdcsApi:getDbPlugins()
    local result = plugins
    return 200, result
end

-- Returns unit country/service-life data indexed by type name.
function OpsdcsApi:getDbYears()
    local result = dbYears
    return 200, result
end

-- Returns loadout service years indexed by CLSID.
function OpsdcsApi:getDbYearsLaunchers()
    local result = dbYearsLaunchers
    return 200, result
end

-- Returns FARP support-object mappings.
function OpsdcsApi:getDbFarpObjects()
    local result = FARP_data.FARP_objects
    return 200, result
end

-- Returns registered object descriptors indexed by type name.
function OpsdcsApi:getDbObjects()
    local result = Objects
    return 200, result
end

-- Returns installed theatre descriptors indexed by theatre name.
function OpsdcsApi:getDbTheatres()
    local result = theatresByName
    return 200, result
end

-- Returns terrain map/detailed bounds and available beacon/radio/town Lua data.
function OpsdcsApi:getDbTerrains()
    -- key = theatre name; boxes are lat/lon {south, west, north, east}.
    -- me = Mission Editor SW_bound/NE_bound {x, z} in km (local coordinates);
    -- bounds = lat/lon envelope of that rectangle;
    -- detailed = bbox of placed scenery (buildings/props) inside it.
    -- summerTimeDelta = Terrain.GetTerrainConfig('SummerTimeDelta'): hours the map's local (mission) time is
    -- ahead of UTC (UTC = mission time - summerTimeDelta * 3600).
    -- SouthAtlantic: approximate ME box.
    local terrains = {
        ["Afghanistan"] = { folder = "Afghanistan", summerTimeDelta = 5, me = { sw = { -1180, -534 }, ne = { 532, 757 } },
            bounds = { 22.9895, 60.3093, 38.7736, 75.0446 }, detailed = { 29.3905, 60.7243, 36.2981, 71.7481 } },
        ["Caucasus"] = { folder = "Caucasus", summerTimeDelta = 4, me = { sw = { -600, -560 }, ne = { 380, 1130 } },
            bounds = { 38.8651, 26.7787, 48.556, 49.3098 }, detailed = { 41.3569, 36.6858, 45.4194, 45.3897 } },
        ["GermanyCW"] = { folder = "GermanyColdWar", summerTimeDelta = 2, me = { sw = { -600, -1100 }, ne = { 200, -300 } },
            bounds = { 48.2762, 3.0686, 56.38, 16.3934 }, detailed = { 48.6524, 6.3362, 55.9574, 15.1718 } },
        ["Iraq"] = { folder = "Iraq", summerTimeDelta = 3, me = { sw = { -950, -500 }, ne = { 440, 850 } },
            bounds = { 24.4895, 38.5674, 37.227, 53.7204 }, detailed = { 29.201, 38.9118, 37.223, 50.3454 } },
        ["Kola"] = { folder = "Kola", summerTimeDelta = 3, me = { sw = { -315, -900 }, ne = { 900, 856 } },
            bounds = { 63.9401, -7.6159, 76.0752, 51.9202 }, detailed = { 64.9033, 13.1788, 70.733, 39.5608 } },
        ["MarianaIslands"] = { folder = "MarianaIslands", summerTimeDelta = 10, me = { sw = { -300, -800 }, ne = { 1000, 800 } },
            bounds = { 10.6377, 136.9613, 22.5331, 152.4517 }, detailed = { 13.2307, 144.6132, 20.5597, 146.0708 } },
        ["MarianaIslandsWWII"] = { folder = "MarianasWWII", summerTimeDelta = 10, me = { sw = { -300, -500 }, ne = { 1000, 500 } },
            bounds = { 10.7085, 139.8406, 22.5331, 149.5429 }, detailed = { 13.2401, 144.6132, 20.5597, 146.0708 } },
        ["Nevada"] = { folder = "Nevada", summerTimeDelta = -8, me = { sw = { -600, -450 }, ne = { 0, 225 } },
            bounds = { 34.3469, -119.9902, 39.8402, -112.1112 }, detailed = { 34.7573, -118.6408, 38.7949, -113.3957 } },
        ["Normandy"] = { folder = "Normandy", summerTimeDelta = 0, me = { sw = { -130, -230 }, ne = { 260, 260 } },
            bounds = { 48.1828, -3.5005, 51.8541, 3.5903 }, detailed = { 48.2301, -2.7377, 51.7628, 3.2706 } },
        ["PersianGulf"] = { folder = "PersianGulf", summerTimeDelta = 4, me = { sw = { -460, -900 }, ne = { 800, 800 } },
            bounds = { 21.7492, 46.5834, 33.3937, 64.7566 }, detailed = { 22.766, 50.8468, 30.8351, 59.3536 } },
        ["SinaiMap"] = { folder = "Sinai", summerTimeDelta = 2, me = { sw = { -500, -280 }, ne = { 500, 560 } },
            bounds = { 25.477, 28.1105, 34.5696, 37.255 }, detailed = { 26.004, 29.1719, 34.5331, 37.2423 } },
        ["SouthAtlantic"] = { folder = "SouthAtlantic",
            bounds = { -56.3646796, -77.4595916, -47.6054687, -52.4547088 } },
        ["Syria"] = { folder = "Syria", summerTimeDelta = 3, me = { sw = { -460, -400 }, ne = { 380, 500 } },
            bounds = { 30.7159, 31.2045, 38.4871, 41.4893 }, detailed = { 30.9243, 32.1694, 38.2059, 40.6617 } },
        ["TheChannel"] = { folder = "TheChannel", summerTimeDelta = 2, me = { sw = { -130, -115 }, ne = { 75, 130 } },
            bounds = { 49.6764, -0.0899, 51.5581, 3.4417 }, detailed = { 49.6805, -0.0899, 51.5273, 3.4385 } },
    }
    -- Runs a terrain data file in its own table so its globals do not overwrite the GUI _G;
    -- reads (_, dofile, require) fall through to _G.
    local function loadTerrainGlobal(path, name)
        local ok, value = pcall(function()
            local chunk = assert(loadfile(path))
            local env = setmetatable({}, { __index = _G })
            setfenv(chunk, env)
            chunk()
            return env[name]
        end)
        if ok then return value end
    end
    for theatre, terraindata in pairs(terrains) do
        local dir = "./Mods/terrains/" .. terraindata.folder
        terrains[theatre].beacons = loadTerrainGlobal(dir .. "/beacons.lua", "beacons")
        terrains[theatre].radio = loadTerrainGlobal(dir .. "/radio.lua", "radio")
        terrains[theatre].towns = loadTerrainGlobal(dir .. "/map/towns.lua", "towns")
    end
    return 200, terrains
end

function OpsdcsApi:getDbWarheads()
    local result = warheads
    return 200, result
end

function OpsdcsApi:getDbFuzes()
    local predefined = {}
    local names = {}

    if type(SchemeFuzeParameters) == "table" then
        for name, _ in pairs(SchemeFuzeParameters) do
            table.insert(names, name)
        end
        table.sort(names)
    end

    if type(predefined_fuze) == "function" then
        for _, name in ipairs(names) do
            local ok, fuze = pcall(predefined_fuze, name)
            if ok then
                predefined[name] = fuze
            else
                predefined[name] = { error = tostring(fuze) }
            end
        end
    end

    local result = {
        names = names,
        predefined = predefined,
        descriptions = FuzeDescriptions,
        scheme_parameters = SchemeFuzeParameters,
        individual_gui_settings = IndividualFuzeGUISettings,
    }

    return 200, result
end

-- converts any coordinate format
function OpsdcsApi:getCoords(query)
    ---@type Terrain
    local Terrain = require("terrain")
    local x, z, result = nil, nil, {}
    if query.x and query.z then
        x, z = tonumber(query.x), tonumber(query.z)
    elseif query.lat and query.lon then
        local lat, lon = self:parseCoordinate(query.lat), self:parseCoordinate(query.lon)
        x, z = Terrain.convertLatLonToMeters(lat, lon)
    elseif query.mgrs then
        x, z = Terrain.convertMGRStoMeters(self:urlDecode(query.mgrs))
    end
    if x and z then
        result.CCS = { x = x, z = z }
        local lat, lon = Terrain.convertMetersToLatLon(x, z)
        result.LL = { lat = self:formatLL(lat, true), lon = self:formatLL(lon, false) }
        result.PLL = { lat = self:formatPLL(lat, true), lon = self:formatPLL(lon, false) }
        result.LLDM = { lat = self:formatLLDM(lat, true), lon = self:formatLLDM(lon, false) }
        result.MGRS = Terrain.GetMGRScoordinates(x, z)
        local alt, seabed = Terrain.GetSurfaceHeightWithSeabed(x, z)
        result.height = { alt = alt, seabed = seabed }
    end
    return 200, result
end

------------------------------------------------------------------------------

if DCS ~= nil then
    DCS.setUserCallbacks({
        onSimulationStart = function() OpsdcsApi:onSimulationStart() end,
        onSimulationStop = function() OpsdcsApi:onSimulationStop() end,
        onSimulationFrame = function() OpsdcsApi:onSimulationFrame() end,
        onSimulationPause = function() OpsdcsApi:onSimulationPause() end,
        onSimulationResume = function() OpsdcsApi:onSimulationResume() end,
        onMissionLoadBegin = function() OpsdcsApi:onMissionLoadBegin() end,
        onMissionLoadEnd = function() OpsdcsApi:onMissionLoadEnd() end,
        onMissionLoadFail = function(mission, reason) OpsdcsApi:onMissionLoadFail(mission, reason) end,
        onPlayerConnect = function(id, name)
            OpsdcsApi:log("onPlayerConnect: id=" .. tostring(id) .. " name=" .. tostring(name))
        end,
        onPlayerDisconnect = function(id, errCode)
            OpsdcsApi:log("onPlayerDisconnect: id=" .. tostring(id) .. " errCode=" .. tostring(errCode))
        end,
        onPlayerStart = function(id)
            OpsdcsApi:log("onPlayerStart: "..id)
        end,
        onPlayerStop = function(id)
            OpsdcsApi:log("onPlayerStop: " .. tostring(id))
        end,
        onPlayerChangeSlot = function(id)
            OpsdcsApi:log("onPlayerChangeSlot: "..id)
        end,
        onPlayerTryConnect = function(addr, name, ucid, id)
            OpsdcsApi:log("onPlayerTryConnect: id=" .. tostring(id) .. " name=" .. tostring(name))
        end,
        onPlayerTrySendChat = function(id, message, all)
            OpsdcsApi:log("onPlayerTrySendChat: id=" .. tostring(id) .. " all=" .. tostring(all))
        end,
        onPlayerTryChangeSlot = function(id, side, slot)
            OpsdcsApi:log("onPlayerTryChangeSlot: "..id)
        end,
        onGameEvent = function(eventName, ...)
            OpsdcsApi:log("onGameEvent: "..eventName)
        end,
        onShowBriefing = function() OpsdcsApi:log("onShowBriefing") end,
        onShowGameMenu = function() OpsdcsApi:log("onShowGameMenu") end,
        onTriggerMessage = function(message, duration, clearView)
            OpsdcsApi:log("onTriggerMessage: duration=" .. tostring(duration) .. " clearView=" .. tostring(clearView))
        end,
        onRadioMessage = function(message, duration, subtitles, subtitlesDuration)
            OpsdcsApi:log("onRadioMessage: duration=" .. tostring(duration))
        end,
        onChatMessage = function(message, from, to)
            OpsdcsApi:log("onChatMessage: "..message)
        end,
        onShowRadioMenu = function(id)
            OpsdcsApi:log("onShowRadioMenu: " .. tostring(id))
        end,
        onNetConnect = function(id)
            OpsdcsApi:log("onNetConnect: " .. tostring(id))
        end,
        onNetDisconnect = function(reason, errCode)
            OpsdcsApi:log("onNetDisconnect: reason=" .. tostring(reason) .. " errCode=" .. tostring(errCode))
        end,
        onNetMissionChanged = function(missionName, fullPath)
            OpsdcsApi:log("onNetMissionChanged: name=" .. tostring(missionName) .. " path=" .. tostring(fullPath))
        end,

        onActivatePlane = function(unitType)
            OpsdcsApi:log("onActivatePlane: "..unitType)
        end,
        onATCClientStatusUpdated = function() OpsdcsApi:log("onATCClientStatusUpdated") end,
    })
end

if DCS ~= nil then
    OpsdcsApi:startServer()
end
