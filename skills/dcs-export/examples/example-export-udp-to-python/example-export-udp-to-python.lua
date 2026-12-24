-- Export state: send F-16C cockpit arguments, two cockpit parameters and IAS/Mach/AGL as one text
-- line over UDP to python-udp-listener.py (127.0.0.1:5055) every 0.05 s of model time.
-- Chains LuaExportStart, LuaExportStop and LuaExportActivityNextEvent; when an earlier
-- LuaExportActivityNextEvent returns a later time, this tool follows that schedule instead of its own.
--
-- Usage (in Saved Games/DCS/Scripts/Export.lua):
-- dofile(lfs.writedir() .. "Scripts/Export/example-export-udp-to-python/example-export-udp-to-python.lua")
-- or: dofile("<path>/example-export-udp-to-python.lua")

local ExampleUdpExport = {
    host = "127.0.0.1",
    port = 5055,
    interval = 0.05, -- 20 times per second
    ---@type SocketUdp?
    udp = nil,
    argIds = {
        JFS = 447,
        ENG_FEED = 556,
        ENG_CONT = 449,
        MPO = 425,
        DBU = 566,
        BRK_CHAN = 356,
        SPDBK = 363,
        ELEV = 736,
        AIL = 737,
        RUD = 903,
        L_BRK = 781,
        R_BRK = 782,
    },
    paramNames = {
        "BASE_SENSOR_LEFT_ENGINE_RPM",
        "BASE_SENSOR_LEFT_ENGINE_FAN_RPM",
    },
}

-- LuaSocket
package.path = package.path .. ";.\\LuaSocket\\?.lua;"
package.cpath = package.cpath .. ";.\\LuaSocket\\?.dll;"
local socket = require("socket")

function ExampleUdpExport:readLoData()
    return {
        IAS = LoGetIndicatedAirSpeed(),
        MACH = LoGetMachNumber(),
        AGL = LoGetAltitudeAboveGroundLevel(),
    }
end

local function num(v)
    if type(v) == "number" then
        return string.format("%.4f", v)
    end
    return ""
end

function ExampleUdpExport:buildPacket(t)
    local args = self:readArgs()
    local params = self:readParams()
    local lo = self:readLoData()

    local fields = {
        "T=" .. num(t),
        "JFS=" .. num(args.JFS),
        "RPM=" .. num(params.BASE_SENSOR_LEFT_ENGINE_RPM),
        "FAN=" .. num(params.BASE_SENSOR_LEFT_ENGINE_FAN_RPM),
        "FED=" .. num(args.ENG_FEED),
        "CNT=" .. num(args.ENG_CONT),
        "SPB=" .. num(args.SPDBK),
        "MPO=" .. num(args.MPO),
        "DBU=" .. num(args.DBU),
        "BCH=" .. num(args.BRK_CHAN),
        "ELV=" .. num(args.ELEV),
        "AIL=" .. num(args.AIL),
        "RUD=" .. num(args.RUD),
        "LBR=" .. num(args.L_BRK),
        "RBR=" .. num(args.R_BRK),
        "IAS=" .. num(lo.IAS),
        "MACH=" .. num(lo.MACH),
        "AGL=" .. num(lo.AGL),
    }

    return "TELEM:" .. table.concat(fields, ",") .. "\n"
end

local function parseCockpitParams(text)
    local out = {}
    for line in text:gmatch("[^\n]+") do
        local key, value = line:match("^(.*):([^:]*)$")
        if key and value then
            value = value:match("^%s*(.-)%s*$")
            local asNumber = tonumber(value)
            if asNumber ~= nil then
                out[key] = asNumber
            else
                out[key] = value:match('^"(.*)"$') or value
            end
        end
    end

    return out
end

function ExampleUdpExport:start()
    local udp = socket.udp()
    udp:settimeout(0)
    udp:setpeername(self.host, self.port)
    self.udp = udp
end

function ExampleUdpExport:stop()
    if self.udp then
        self.udp:close()
        self.udp = nil
    end
end

function ExampleUdpExport:readArgs()
    local values = {}
    local mainPanel = GetDevice(0)
    if not mainPanel then return values end -- no MainPanel: Su-25T, F-15C, Su-33
    for name, id in pairs(self.argIds) do
        values[name] = mainPanel:get_argument_value(id)
    end
    return values
end

function ExampleUdpExport:readParams()
    local raw = list_cockpit_params()
    local allParams = parseCockpitParams(raw)
    local selected = {}

    for _, name in ipairs(self.paramNames) do
        selected[name] = allParams[name]
    end

    return selected
end

function ExampleUdpExport:tick(t)
    if not self.udp then
        return
    end

    local packet = self:buildPacket(t)
    self.udp:send(packet)
end

local OldLuaExportStart = LuaExportStart
function LuaExportStart()
    if OldLuaExportStart then
        OldLuaExportStart()
    end
    ExampleUdpExport:start()
end

local OldLuaExportStop = LuaExportStop
function LuaExportStop()
    if OldLuaExportStop then
        OldLuaExportStop()
    end
    ExampleUdpExport:stop()
end

local OldLuaExportActivityNextEvent = LuaExportActivityNextEvent
function LuaExportActivityNextEvent(t)
    local tNext = t + ExampleUdpExport.interval

    if OldLuaExportActivityNextEvent then
        local oldNext = OldLuaExportActivityNextEvent(t)
        if type(oldNext) == "number" and oldNext > t then
            tNext = oldNext
        end
    end

    ExampleUdpExport:tick(t)
    return tNext
end
