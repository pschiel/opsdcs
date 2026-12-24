-- Goldeneye - Reconnaissance script

if Goldeneye then return end -- do not load twice; call Goldeneye:stop() and set Goldeneye = nil to reload

-- Folder with the aircraft, sensor and data files, set before loading (goldeneye-hook.lua or a DO SCRIPT:
-- GoldeneyeBasedir = lfs.writedir() .. "Scripts/goldeneye/"); nil when the files are inside the .miz.
local hookBasedir = rawget(_G, "GoldeneyeBasedir")
if hookBasedir then hookBasedir = hookBasedir:gsub("\\", "/") end -- lfs.writedir() uses backslashes

Goldeneye = {
    --- defaults; per mission, zone properties of the settings zone "Goldeneye" override them (README: Options)
    options = {
        -- realism, debug
        realism = "arcade",        -- preset applied at start (see realismPresets): "arcade", "intermediate",
                                   -- "simulation" or "debug"; zone properties override it
        debug = false,             -- log messages on screen and the F10 debug menu
        debugSmoke = false,        -- smoke on detected objects (red: units, orange: statics), once per 5 min each

        -- who may do recon
        reconGroupName = "Recon",  -- only groups whose name contains this may do recon, case-insensitive ("" = all)
        reconTask = false,         -- only groups with the Mission Editor task "Reconnaissance" may do recon
        checkAmmo = true,          -- players may only carry the aircraft's allowedAmmoTypes
        aircraftList = "",         -- comma-separated aircraft types to load instead of aircraftTypes; sensors
                                   -- are loaded as the payloads need them (mission-only installs: fewer files)

        -- payload
        payloadSelectOnGround = true, -- players select payloads only stopped near a friendly base
        payloadSelectTime = 5,     -- seconds from the payload request to mounted cameras (ground crew)
        copyDelay = 2,             -- seconds from the payload request or F10 "Return film" to the crew's "copy"

        -- film
        filmCounterInterval = 30,  -- seconds between frames-left messages while recording (0 = off)
        filmLowFraction = 0.1,     -- "film low" message when this fraction of a film is left
        recordAnywhere = false,    -- testing: REC entries also on the ground (normally only in the air)

        -- return, development
        reveal = "rtb",            -- "instant": markers while recording; "rtb": markers after "Return film"
        autoReturnFilm = false,    -- return the film automatically after landing or engine shutdown (when the
                                   -- conditions are met)
        returnDistance = 5000,     -- meters to a friendly airbase/FARP/ship for "Return film" and payload changes
        returnMaxSpeed = 2,        -- m/s; "Return film" and payload changes only when (nearly) stopped on the ground
        returnRequiresEngineOff = false, -- "Return film" only after S_EVENT_ENGINE_SHUTDOWN (realism stage)
        returnAnywhere = false,    -- testing: "Return film" without conditions (in the air, anywhere)
        developmentTime = 0,       -- seconds from film handover to markers (realism stage)
        filmLab = "",              -- name prefix of units/statics that develop the film ("" = not used)
        filmLabDistance = 2000,    -- meters from the aircraft at "Return film" within which a film lab counts
        slowDevelopmentFactor = 2, -- development time factor when filmLab is set and no film lab is nearby
        filmTransport = "Willys_MB", -- vehicle type that brings the film from the aircraft to the film lab; development
                                   -- starts at the lab ("" = none; only with a film lab nearby and a developmentTime)
        filmTransportWait = 60,    -- seconds the film transport waits at the aircraft
        filmTransportTimeout = 120, -- seconds beyond the expected trip (out and back at 30 km/h plus the wait) after
                                   -- which development starts anyway (transport stuck or lost); it is removed

        -- detection
        includeStatics = true,     -- detect static objects besides units
        includeAirborne = false,   -- detect units that are in the air
        lineOfSight = true,        -- terrain masking between sensor and object (land.isVisible)
        minSunElevation = 0,       -- degrees; sensors with night = false record only while the sun is at least this high
        degradeFraction = 0.6,     -- beyond this fraction of a sensor's max range: one information category lower
        positionErrorFactor = 0.02, -- position error per meter of range beyond degradeFraction

        -- markers
        groupDistance = 200,       -- meters: statics this close together share one marker; units of one DCS group
                                   -- farther apart than this get separate markers
        markerCircles = false,     -- draw a circle around each marker group
        markerMoveDistance = 50,   -- meters an object must move before its marker is replaced
        markerRefreshTime = 300,   -- seconds after which a marker is replaced anyway (updates its time)
        markerUnitLines = 4,       -- unit lines under the position line (the F10 box shows 5 lines)

        -- persistence
        intelFiles = "",           -- comma-separated intel JSON files loaded at start (relative to Saved Games/DCS/)
        saveIntel = false,         -- save intel every saveInterval seconds and at mission end (needs io/lfs)
        saveInterval = 300,

        -- tuning (rarely changed)
        broadPhaseMarginDeg = 10,  -- frame cameras: PYRAMID pre-search widened by this (its vertical edge is up to
                                   -- ~6 deg too strict), exact field-of-view test afterwards; panoramic: SPHERE
        minFrameInterval = 0.25,   -- seconds; lower sensor frame intervals are clamped to this
        markerIdBase = 47450000,   -- first F10 marker id; keeps clear of ids from other scripts
        markerOpsPerTick = 10,     -- marker updates per scheduler tick; the rest wait in the marker queue
        tickInterval = 0.05,       -- scheduler period in seconds: due frames and queued markers are handled per tick
        frameBudgetMs = 5,         -- CPU time per tick for frames; due frames beyond it wait (needs os.clock)
        slowScanMs = 20,           -- debug warning for a single scan slower than this
        warnInterval = 10,         -- seconds between performance warnings
    },

    ---@type string[] available aircraft types. definitions in aircraft/*.lua
    aircraftTypes = {
        "AJS37",
        "F-100D",
        "F-104G",
        "F-14B",            -- also F-14A-135-GR
        "F-16C_50",
        "F-4E-45MC",
        "F-5E-3",
        "L-39ZA",           -- also L-39C
        "M-2000C",
        "MB-339A",          -- also MB-339APAN
        "MiG-21Bis",
        "Mirage-F1CE",      -- also Mirage-F1EE
        "UH-1H",
    },

    --- option values per realism stage, applied over the defaults (zone properties override them)
    realismPresets = {
        arcade = {
            autoReturnFilm          = true,
            returnRequiresEngineOff = false,
            developmentTime         = 0,
            payloadSelectTime       = 5,
        },
        intermediate = {
            autoReturnFilm          = false,
            returnRequiresEngineOff = true,
            developmentTime         = 60,
            payloadSelectTime       = 60,
        },
        simulation = {
            autoReturnFilm          = false,
            returnRequiresEngineOff = true,
            developmentTime         = 1200,
            payloadSelectTime       = 300,
        },
        debug = {
            autoReturnFilm          = true,
            returnRequiresEngineOff = false,
            developmentTime         = 1,
            payloadSelectTime       = 2,
            -- debug only: every helper on, short times
            returnAnywhere          = true,
            recordAnywhere          = true,
            payloadSelectOnGround   = false,
            copyDelay               = 1,
            debug                   = true,
        },
    },
    --- what each sensor type does, per frame: world search -> view check -> range, enemy, on the ground,
    --- line of sight (ELINT: radar on instead of the view check) -> what the marker shows
    ---   search "pyramid": the sensor's picture (widened); "sphere": everything within maxDistance
    ---   view "picture": horizFOV wide, vertFOV high; "sweep": horizFOV across the track, vertFOV along it;
    ---   "none": no view check
    ---   info "high": exact type and damage; "low": class only (tank, truck); "group": count only;
    ---   "elint": only units with an active radar
    sensorTypes = {
        Frame     = { search = "pyramid", view = "picture", info = "high" },
        LOROP     = { search = "pyramid", view = "picture", info = "high" },
        Panoramic = { search = "sphere",  view = "sweep",   info = "high" },
        IR        = { search = "sphere",  view = "sweep",   info = "low" },
        SLAR      = { search = "pyramid", view = "picture", info = "group" },
        ELINT     = { search = "sphere",  view = "none",    info = "elint" },
    },
    --- hours each map's mission time is ahead of UTC (DCS terrain config SummerTimeDelta), by env.mission.theatre;
    --- South Atlantic unverified (real Falklands/Argentina time)
    utcOffsets = {
        Afghanistan = 5, Caucasus = 4, GermanyCW = 2, Iraq = 3, Kola = 3, MarianaIslands = 10, MarianaIslandsWWII = 10,
        Nevada = -8, Normandy = 0, PersianGulf = 4, SinaiMap = 2, Syria = 3, TheChannel = 2,
        Falklands = -3, SouthAtlantic = -3,
    },
    presetPayloads = {},         -- (table<string,string>) payload name by unit name, from "payload-<unit name>" zone properties

    aircraft = {},               -- (table<string,Aircraft>) supported aircraft by type
    sensors = {},                -- (table<string,Sensor>) all sensors by type
    platforms = {},              -- (table<number,Platform>) recon platforms by group id
    intel = {},                  -- (table<number,table<string,Detection>>) revealed detections by coalition and key
    groups = {},                 -- (table<number,table<string,IntelGroup>>) marker groups by coalition and group key
    developments = {},           -- (Development[]) films on their way to markers (film lab, timer)
    filmTransportCount = 0,      -- film transports spawned (unique group names)
    missionTasks = nil,          -- (table<string,string>) Mission Editor task by group name, read at start
    sceneryTargets = {},         -- (table[]) scenery objects marked in the ME (zones with OBJECT ID), see readSceneryTargets
    sceneryLabels = {},          -- (table<string,string>) marker label by scenery object id
    ignoredStatics = {},         -- (table<string,boolean>) static types the cameras ignore (data/ignored-statics.lua)
    nextMarkId = 0,              -- next F10 marker id offset
    markerNumbers = {},          -- (table<number,number>) last marker number per coalition (#N in the marker, exports)
    stats = {                    -- counters for tests and tuning; see Goldeneye:getStats()
        frames = 0,              -- frames taken (all platforms and mounts)
        scans = 0,               -- frames that ran a search (daylight or night-capable sensor)
        candidates = 0,          -- objects returned by the sphere broad phase
        detections = 0,          -- objects that passed range, field of view and line of sight
        scanSeconds = 0,         -- CPU time in scan() (os.clock; 0 when os is sanitized)
        scanSecondsMax = 0,
        markersCreated = 0,
        markersRemoved = 0,
        framesSkipped = 0,       -- frames whose scan was dropped because the mount fell behind (film still used)
        framesLate = 0,          -- frames handled after their due time (budget or tick granularity)
        lateSecondsMax = 0,      -- largest delay of a frame
        slowScans = 0,           -- scans slower than options.slowScanMs
        ticksOverBudget = 0,     -- ticks that left due frames for the next tick
        tickSecondsMax = 0,      -- largest frame CPU time in one tick
        markerQueueMax = 0,      -- largest marker queue length
    },
    metaCache = {},              -- (table<number,table>) static object data by internal object id; see objectMeta()
    markerQueue = {},            -- ({ side, key }[]) marker groups waiting for an update, oldest first; see processMarkers()
    markerQueued = {},           -- (table<string,boolean>) "side:groupKey" already in markerQueue (queued once)
    schedulerId = nil,           -- timer id of the scheduler tick
    lastWarning = -math.huge,    -- model time of the last performance warning
    hookSeconds = 0,             -- CPU time spent in the onFrame test hook (excluded from the frame budget)
    onFrame = nil,               -- test hook function(platform, index, frame, pose, detections)
    activeCamViewMount = 0,      -- mount index while camera view active
    mainmenu = "Goldeneye",      -- F10 root menu name
    settingsZone = "Goldeneye",  -- trigger zone whose properties override options (name case-insensitive)
    isRunning = false,           -- true while running
}

------------------------------------------------------------------------------

---@class Sensor
---@field type "Frame"|"LOROP"|"Panoramic"|"IR"|"SLAR"|"ELINT" what it does: see Goldeneye.sensorTypes
---@field horizFOV number degrees, picture width (panoramic, IR: sweep across the track)
---@field vertFOV number degrees, picture height (panoramic, IR: thickness along the track)
---@field minDistance number meters, minimum slant range
---@field maxDistance number meters, maximum slant range
---@field frameCount number frames per film
---@field frameInterval number seconds between frames
---@field night boolean|"flash" records at night: true, or "flash" (with flash cartridges); false: only while the sun is at least minSunElevation high
---@field description string|nil one-line summary (info only, like the fields below)
---@field details string|nil what it physically is: size, film, lenses, altitude band
---@field carriers string[]|nil real aircraft and where it was mounted
---@field operation string|nil how the crew operated it (controls, sighting, automation)
---@field output string|nil what it produced and how that was exploited
---@field notes string|nil differences between our values and the sources, suggested values
---@field sources string[]|nil source URLs

---@class MountData installed camera in an aircraft file (Aircraft.mounts, by name)
---@field sensor string sensor type name
---@field position vec3 aircraft-local offset (x forward, y up, z right)
---@field yaw number degrees, right positive
---@field pitch number degrees, up positive (vertical: -90)
---@field roll number|nil degrees, default 0

---@class SensorMount mount of a loaded payload (resolvePayloads)
---@field name string mount name
---@field sensor string sensor type name
---@field station number index into the payload's stationNames
---@field position vec3 aircraft-local offset (x forward, y up, z right)
---@field orientation table { yaw = right positive, pitch = up positive, roll } in degrees

---@class Payload in the file: name, notes and one list of mount names per used station (e.g. Forward = { ... })
---@field name string
---@field mounts SensorMount[] after loading: all mounts of the used stations
---@field stationNames string[] after loading: names of the used stations, in station order
---@field notes string|nil info only: where the arrangement comes from, deviations

---@class Aircraft
---@field stations string[] up to 4 station names, in panel/menu order
---@field mounts table<string, MountData> installed cameras by name
---@field payloads Payload[]
---@field allowedAmmoTypes table<string,boolean>|nil
---@field description string|nil one-line summary (info only, like the fields below)
---@field reconVariant string|nil real recon variants or pod fits of this type
---@field historical "dedicated"|"plausible"|"made-up"|nil dedicated: this type had a real recon fit; plausible: a close sibling did
---@field details string|nil sensors and installation of the real variant
---@field operation string|nil how the crew operated the sensors (cockpit controls, sighting, automation)
---@field notes string|nil where payloads come from, deviations from the sources
---@field sources string[]|nil source URLs or documents

---@class MountState
---@field recording boolean
---@field framesLeft number
---@field frame number frames taken
---@field nextTime number model time the next frame is due

---@class Platform
---@field unit Unit
---@field unitName string
---@field groupId number
---@field unitType string
---@field coalition number
---@field isPlayer boolean
---@field payload Payload|nil
---@field mounts MountState[]
---@field pending table<string,Detection> detections on the film, developed by "Return film"
---@field engineOff boolean last engine event was a shutdown
---@field menu table|nil F10 root path and child paths
---@field nextCounterTime number|nil model time of the next frames-left message
---@field mounting table|nil running payload request (ground crew); replaced by a newer request
---@field flightAnnounced boolean|nil "Recon flight started" sent since the last landing

---@class Detection
---@field key string
---@field name string
---@field typeName string
---@field displayName string
---@field className string type class for low information (tank, truck, SAM launcher, ...)
---@field category number Object.Category
---@field coalition number
---@field groupName string|nil
---@field groupKey string|nil marker group (set on reveal)
---@field point vec3 reported position (with position error)
---@field error number position error radius in meters
---@field info "high"|"low"|"group"|"elint" information category of this observation
---@field status string|nil "No damage", "Slightly damaged", "Damaged", "Major damage", "Destroyed"; nil: undefined
---@field object Object|nil the detected object (not saved)
---@field time number mission time of the frame
---@field sensor string
---@field platform string recording unit name
---@field platformType string recording aircraft type
---@field pilot string|nil player name
---@field stamp number recording time, seconds since 1970-01-01 in mission local time (saved; time is derived from it on load)
---@field markerNumber number|nil marker number from an intel file (only read when its marker is created)
---@field range number|nil slant range, only until qualify()

---@class IntelGroup
---@field key string
---@field members table<string,boolean> detection keys
---@field markId number|nil
---@field shapeId number|nil circle id
---@field markPoint vec3|nil
---@field markTime number|nil mission time of the newest observation when the marker was placed
---@field signature string|nil marker content without time, to skip unchanged updates

---@class Development
---@field coalition number
---@field film table<string,Detection>
---@field count number
---@field platform string unit name
---@field groupId number
---@field pilot string|nil
---@field state string "transport" (film transport on its way to the lab) or "developing"
---@field point vec3 aircraft position at handover
---@field doneTime number|nil model time the markers appear

------------------------------------------------------------------------------

-- Messages: every message goes to dcs.log as well, except the frames-left counter (filmCounter).
--   log:     debug message, on screen for everyone only with options.debug
--   error:   error, on screen for everyone always (the same text at most every 10 s)
--   message: regular message to the platform's group; pass to = "coalition" to send it to the whole coalition

--- debug message
---@param msg string message
---@param duration? number duration
function Goldeneye:log(msg, duration)
    env.info("[Goldeneye] " .. msg)
    if self.options.debug then
        trigger.action.outText("[Goldeneye] " .. msg, duration or 10)
    end
end

--- error message, always on screen
---@param msg string message
function Goldeneye:error(msg)
    env.error("[Goldeneye] " .. msg)
    self.errorTimes = self.errorTimes or {}
    local now = timer.getTime()
    if (self.errorTimes[msg] or -math.huge) + 10 > now then return end
    self.errorTimes[msg] = now
    trigger.action.outText("[Goldeneye] ERROR: " .. msg, 20)
end

--- regular message to the crew of a platform, or to its coalition
---@param platform Platform
---@param msg string message
---@param duration? number seconds on screen
---@param to? "group"|"coalition" recipients, default "group"
function Goldeneye:message(platform, msg, duration, to)
    self:sendMessage(platform.unitName, platform.groupId, platform.coalition, msg, duration, to)
end

--- shared by message and developmentMessage (developments outlive their platform)
function Goldeneye:sendMessage(source, groupId, side, msg, duration, to)
    env.info("[Goldeneye] " .. source .. ": " .. msg)
    if to == "coalition" then
        trigger.action.outTextForCoalition(side, "[Goldeneye] " .. msg, duration or 10)
    else
        trigger.action.outTextForGroup(groupId, "[Goldeneye] " .. msg, duration or 10)
    end
end

--- loads a script (from inside mission or from file system)
---@param filename string filename relative to basedir
function Goldeneye:loadScript(filename)
    if hookBasedir then
        dofile(hookBasedir .. filename)
    else
        net.dostring_in("mission", "a_do_script_file('" .. filename .. "')")
    end
end

--- splits a comma-separated option into trimmed, non-empty entries
local function splitList(text)
    local list = {}
    for entry in string.gmatch(text or "", "[^,;]+") do
        entry = entry:match("^%s*(.-)%s*$")
        if entry ~= "" then list[#list + 1] = entry end
    end
    return list
end

--- turns an aircraft file's payloads into mount tables (each payload gets its own copies):
--- aircraft.stations lists up to 4 station names; a payload lists mount names per station name
--- (payload.Forward = { "mount", ... }). Result: payload.mounts = SensorMount[] with station index,
--- payload.stationNames = the names of the stations this payload uses, in station order.
--- Sibling types sharing a table are resolved once.
---@param aircraftType string
---@param aircraft table
function Goldeneye:resolvePayloads(aircraftType, aircraft)
    if aircraft.resolved then return end
    aircraft.resolved = true
    local stations = aircraft.stations or {}
    if #stations == 0 or #stations > 4 then
        self:error(string.format("%s: %d stations, 1 to 4 needed", aircraftType, #stations))
    end
    local isStation = {}
    for _, name in ipairs(stations) do isStation[name] = true end
    local defined = aircraft.mounts or {}
    for _, payload in ipairs(aircraft.payloads or {}) do
        for key in pairs(payload) do
            if key ~= "name" and key ~= "notes" and not isStation[key] then
                self:error(string.format("%s payload %s: unknown station %s", aircraftType, tostring(payload.name), tostring(key)))
            end
        end
        local mounts, stationNames = {}, {}
        for _, stationName in ipairs(stations) do
            local list = payload[stationName]
            if list then
                stationNames[#stationNames + 1] = stationName
                for _, mountName in ipairs(list) do
                    local m = defined[mountName]
                    if m then
                        mounts[#mounts + 1] = {
                            name = mountName, sensor = m.sensor, station = #stationNames,
                            position = { x = m.position.x, y = m.position.y, z = m.position.z },
                            orientation = { yaw = m.yaw or 0, pitch = m.pitch or 0, roll = m.roll or 0 },
                        }
                    else
                        self:error(string.format("%s payload %s: unknown mount %s", aircraftType, tostring(payload.name), tostring(mountName)))
                    end
                end
            end
        end
        if #mounts == 0 then
            self:error(string.format("%s payload %s: no cameras", aircraftType, tostring(payload.name)))
        end
        payload.mounts, payload.stationNames = mounts, stationNames
    end
end

--- loads aircraft data (aircraftList or aircraftTypes), then the sensors their payloads use
function Goldeneye:loadPluginData()
    local aircraftTypes = splitList(self.options.aircraftList)
    if #aircraftTypes == 0 then aircraftTypes = self.aircraftTypes end
    for _, aircraftType in ipairs(aircraftTypes) do
        self:loadScript("aircraft/" .. aircraftType .. ".lua")
        if not self.aircraft[aircraftType] then self:error("Aircraft file not loaded: " .. aircraftType) end
    end
    for aircraftType, aircraft in pairs(self.aircraft) do
        self:resolvePayloads(aircraftType, aircraft)
    end
    local needed, order = {}, {}
    for _, aircraft in pairs(self.aircraft) do
        for _, payload in ipairs(aircraft.payloads or {}) do
            for _, mount in ipairs(payload.mounts) do
                if not needed[mount.sensor] then
                    needed[mount.sensor] = true
                    order[#order + 1] = mount.sensor
                end
            end
        end
    end
    table.sort(order)
    for _, sensorType in ipairs(order) do
        self:loadScript("sensors/" .. sensorType .. ".lua")
        local sensor = self.sensors[sensorType]
        if not sensor then
            self:error("Sensor file not loaded: " .. sensorType)
        elseif not self.sensorTypes[sensor.type] then
            self:error(string.format("Sensor %s: unknown type '%s' (Frame, LOROP, Panoramic, IR, SLAR, ELINT)",
                sensorType, tostring(sensor.type)))
        end
    end
    self:loadScript("data/ignored-statics.lua")
end

------------------------------------------------------------------------------

--- converts a zone property value to the type of an option's default
---@return any|nil value, string|nil error
local function convertOption(default, text)
    local kind = type(default)
    if kind == "number" then
        local value = tonumber(text)
        if value == nil then return nil, "not a number" end
        return value
    elseif kind == "boolean" then
        local value = ({ ["true"] = true, yes = true, on = true, ["1"] = true,
            ["false"] = false, no = false, off = false, ["0"] = false })[string.lower(text)]
        if value == nil then return nil, "not a boolean (true/false, yes/no, on/off, 1/0)" end
        return value
    elseif kind == "string" then
        return text
    end
    return nil, "option of type " .. kind .. " cannot be set from a zone"
end

--- applies the realism preset, then the properties of the settings trigger zone (Mission Editor: zone
--- properties); zone properties override single preset values
---@return number count of applied zone options
function Goldeneye:applyZoneOptions()
    local wanted = string.lower(self.settingsZone)
    local zone
    for _, candidate in pairs(env.mission.triggers and env.mission.triggers.zones or {}) do
        if type(candidate.name) == "string" and string.lower(candidate.name) == wanted then zone = candidate end
    end

    local keys = {}
    for key in pairs(self.options) do keys[string.lower(key)] = key end
    local values = {}
    for _, property in pairs(zone and zone.properties or {}) do
        local key = keys[string.lower(tostring(property.key or ""))]
        local text = tostring(property.value or ""):match("^%s*(.-)%s*$")
        local unitName = tostring(property.key or ""):match("^[Pp][Aa][Yy][Ll][Oo][Aa][Dd]%-(.+)$")
        if unitName then
            -- "payload-<unit name>" = payload name: mounted at once when that unit's player is added
            self.presetPayloads[unitName] = text
            env.info(string.format("[Goldeneye] settings zone: payload for %s = %s", unitName, text))
        elseif not key then
            self:error("Settings zone: unknown option '" .. tostring(property.key) .. "'")
        else
            local value, err = convertOption(self.options[key], text)
            if err then
                self:error(string.format("Settings zone: %s = '%s': %s", key, text, err))
            else
                values[key] = value
            end
        end
    end

    local realism = string.lower(values.realism or self.options.realism)
    local preset = self.realismPresets[realism]
    if preset then
        for key, value in pairs(preset) do self.options[key] = value end
    else
        self:error("Unknown realism '" .. realism .. "' (arcade, intermediate, simulation, debug)")
    end
    local count = 0
    for key, value in pairs(values) do
        self.options[key] = value
        count = count + 1
        env.info(string.format("[Goldeneye] settings zone: %s = %s", key, tostring(value)))
    end
    return count
end

--- start Goldeneye (event handler, players already seated)
function Goldeneye:start()
    local applied = self:applyZoneOptions()
    -- after a reload (stop, Goldeneye = nil, dofile): DCS ignores a mark id that was already used in this
    -- mission, even when that mark was removed, so the ids continue where the earlier instance stopped
    self.nextMarkId = math.max(self.nextMarkId, rawget(_G, "GoldeneyeLastMarkId") or 0)
    self:log(string.format("Start: realism %s%s", self.options.realism,
        applied > 0 and string.format(", %d options from zone '%s'", applied, self.settingsZone) or ""))
    self:loadPluginData()
    self.missionTasks = self:readMissionTasks()
    self.sceneryTargets = self:readSceneryTargets()
    for _, file in ipairs(splitList(self.options.intelFiles)) do
        -- a broken file must not stop the start
        local ok, err = pcall(self.loadIntel, self, file, { merge = true })
        if not ok then self:error("Intel file " .. file .. ": " .. tostring(err)) end
    end
    if self.options.saveIntel then
        timer.scheduleFunction(function(_, time)
            if not self.isRunning then return nil end
            self:saveIntel()
            return time + self.options.saveInterval
        end, nil, timer.getTime() + self.options.saveInterval)
    end
    world.addEventHandler(self)
    for _, side in ipairs({ coalition.side.RED, coalition.side.BLUE }) do
        for _, unit in ipairs(coalition.getPlayers(side) or {}) do
            self:addPlayer(unit)
        end
    end
    -- SP: coalition.getPlayers usually lists the player already
    local player = world.getPlayer()
    if player and not self:platformByUnit(player) then self:addPlayer(player) end
    self.schedulerId = timer.scheduleFunction(self.tick, self, timer.getTime() + self.options.tickInterval)
    self.menuCheckId = timer.scheduleFunction(function(_, time)
        local ok, err = pcall(self.checkMenus, self)
        if not ok then self:error("Menu check: " .. tostring(err)) end
        return time + 2
    end, nil, timer.getTime() + 2)
    self.isRunning = true
end

--- stop Goldeneye (event handler, scheduler, recordings, menus); markers stay, queued markers are dropped
function Goldeneye:stop()
    self:log("Stop")
    world.removeEventHandler(self)
    for _, key in ipairs({ "schedulerId", "menuCheckId" }) do
        if self[key] then
            pcall(timer.removeFunction, self[key])
            self[key] = nil
        end
    end
    for groupId in pairs(self.platforms) do
        self:removePlatform(groupId)
    end
    self.markerQueue, self.markerQueued = {}, {}
    rawset(_G, "GoldeneyeLastMarkId", self.nextMarkId) -- read by the next start (reload)
    self.isRunning = false
end

--- event handler
---@param event Event event
function Goldeneye:onEvent(event)
    local ok, err = pcall(self.handleEvent, self, event)
    if not ok then self:error("Event " .. tostring(event.id) .. ": " .. tostring(err)) end
end

function Goldeneye:handleEvent(event)
    local unit = event.initiator
    if event.id == world.event.S_EVENT_BIRTH then
        if unit and unit.getPlayerName and unit:getPlayerName() then
            self:addPlayer(unit --[[@as Unit]])
        end
    elseif event.id == world.event.S_EVENT_LAND then
        local platform = self:platformByUnit(unit)
        if platform then
            platform.flightAnnounced = false
            self:onLanded(platform)
        end
    elseif event.id == world.event.S_EVENT_RUNWAY_TAKEOFF or event.id == world.event.S_EVENT_TAKEOFF then
        local platform = self:platformByUnit(unit)
        if platform then self:onTakeoff(platform) end
    elseif event.id == world.event.S_EVENT_WEAPON_REARM then
        -- SP only; the last store can show up in getAmmo() shortly after the event
        local platform = self:platformByUnit(unit)
        if platform then
            timer.scheduleFunction(function()
                if self.platforms[platform.groupId] == platform then self:checkLoadout(platform) end
            end, nil, timer.getTime() + 2)
        end
    elseif event.id == world.event.S_EVENT_ENGINE_SHUTDOWN or event.id == world.event.S_EVENT_ENGINE_STARTUP then
        local platform = self:platformByUnit(unit)
        if platform then
            platform.engineOff = event.id == world.event.S_EVENT_ENGINE_SHUTDOWN
            if platform.engineOff and self.options.autoReturnFilm and self:hasFilmToReturn(platform) then
                self:returnFilm(platform, { silent = true })
            end
        end
    elseif event.id == world.event.S_EVENT_MISSION_END then
        if self.options.saveIntel then self:saveIntel() end
    elseif event.id == world.event.S_EVENT_PLAYER_LEAVE_UNIT then
        -- multicrew: another crew member leaving fires this too; the platform ends only when nobody is left
        local platform = self:platformByUnit(unit)
        if platform then
            timer.scheduleFunction(function()
                if self.platforms[platform.groupId] ~= platform then return nil end
                local okName, playerName = pcall(platform.unit.getPlayerName, platform.unit)
                local still = self:platformPresent(platform) and okName and playerName
                if not still then self:removePlatform(platform.groupId) end
            end, nil, timer.getTime() + 1)
        end
    elseif event.id == world.event.S_EVENT_DEAD
        or event.id == world.event.S_EVENT_CRASH
        or event.id == world.event.S_EVENT_EJECTION
        or event.id == world.event.S_EVENT_UNIT_LOST then
        local platform = self:platformByUnit(unit)
        if platform then self:removePlatform(platform.groupId) end
    end
end

------------------------------------------------------------------------------
-- platforms

--- platform of a unit, by unit name
---@return Platform|nil
function Goldeneye:platformByUnit(unit)
    if not unit or not unit.getName then return nil end
    local ok, name = pcall(unit.getName, unit)
    if not ok then return nil end
    for _, platform in pairs(self.platforms) do
        if platform.unitName == name then return platform end
    end
    return nil
end

--- add a player unit as recon platform if its aircraft and loadout allow it
---@param unit Unit
function Goldeneye:addPlayer(unit)
    if not self:isReconAllowed(unit) then return end
    local platform = self:addPlatform(unit, { isPlayer = true })
    local preset = platform and self.presetPayloads[platform.unitName]
    if platform and preset then self:selectPayload(platform, preset, { immediate = true }) end
end

--- add any aircraft unit as recon platform (players: addPlayer; AI and tests: directly)
---@param unit Unit
---@param opts? { isPlayer: boolean, menu: boolean }
---@return Platform|nil
function Goldeneye:addPlatform(unit, opts)
    opts = opts or {}
    local group = unit:getGroup()
    local groupId = group:getID()
    if self.platforms[groupId] then
        self:log("Recon not available for " .. unit:getName() .. ": group " .. group:getName() .. " already has a recon aircraft")
        return nil
    end
    ---@type Platform
    local platform = {
        unit = unit,
        unitName = unit:getName(),
        groupId = groupId,
        unitType = unit:getTypeName(),
        coalition = unit:getCoalition(),
        isPlayer = opts.isPlayer or false,
        engineOff = false,
        payload = nil,
        mounts = {},
        pending = {},
    }
    self.platforms[groupId] = platform
    self:log(string.format("Recon available: %s (%s), group %d", platform.unitName, platform.unitType, groupId))
    if opts.menu ~= false then self:refreshMenu(platform) end
    return platform
end

--- remove a platform: stops recording, removes menu, drops undeveloped film
function Goldeneye:removePlatform(groupId)
    local platform = self.platforms[groupId]
    if not platform then return end
    for index in ipairs(platform.mounts) do
        self:setRecording(platform, index, false, true)
    end
    if platform.menu then
        missionCommands.removeItemForGroup(groupId, platform.menu.root)
    end
    self.platforms[groupId] = nil
    self:log("Recon ended: " .. platform.unitName)
end

--- Mission Editor task by group name (aircraft groups of all coalitions)
---@return table<string,string>
function Goldeneye:readMissionTasks()
    local tasks = {}
    for _, side in pairs(env.mission.coalition or {}) do
        for _, country in ipairs(side.country or {}) do
            for _, category in ipairs({ "plane", "helicopter" }) do
                for _, group in ipairs(country[category] and country[category].group or {}) do
                    if group.name then tasks[group.name] = group.task end
                end
            end
        end
    end
    return tasks
end

--- scenery objects the mission maker marked as targets: trigger zones with an OBJECT ID property, as the
--- Mission Editor creates them with "assign as" on a map object; NAME (optional) is the marker label, and
--- zones with the same NAME share one marker. Each object is looked up once here; frames only check this
--- list (searching scenery per frame costs up to 100 ms over a city). Recorded by every coalition.
---@return table[] targets { object }; the labels go to self.sceneryLabels (object id -> label)
function Goldeneye:readSceneryTargets()
    local targets = {}
    for _, zone in ipairs(env.mission.triggers and env.mission.triggers.zones or {}) do
        local id, label
        for _, property in pairs(zone.properties or {}) do
            local key = string.upper(tostring(property.key or ""))
            if key == "OBJECT ID" then id = tostring(property.value) end
            if key == "NAME" and property.value ~= "" then label = tostring(property.value) end
        end
        if id then
            local point = { x = zone.x, y = land.getHeight({ x = zone.x, y = zone.y }), z = zone.y }
            local object
            world.searchObjects(Object.Category.SCENERY, { id = world.VolumeType.SPHERE,
                params = { point = point, radius = math.max(zone.radius or 0, 100) } }, function(candidate)
                    if tostring(candidate:getName()) == id then object = candidate end
                    return object == nil
                end)
            if object then
                targets[#targets + 1] = { object = object }
                self.sceneryLabels[id] = label or zone.name
            else
                self:error(string.format("Scenery zone %s: object %s not found", tostring(zone.name), id))
            end
        end
    end
    if #targets > 0 then self:log(string.format("Scenery targets: %d", #targets)) end
    return targets
end

--- checks if a player unit is allowed to do recon (coalition, aircraft type, group name, task, ammo);
--- the crew is told only about forbidden weapons, the other reasons go to the log
---@param unit Unit player unit
---@return boolean
function Goldeneye:isReconAllowed(unit)
    -- recon is for red and blue only (intel, markers and exports exist per side)
    local side = unit:getCoalition()
    if side ~= coalition.side.RED and side ~= coalition.side.BLUE then return false end
    local unitType = unit:getTypeName()
    local aircraft = self.aircraft[unitType]
    if not aircraft then
        self:log("Recon not available: unsupported aircraft " .. unitType)
        return false
    end
    local group = unit:getGroup()
    local groupName = group and group:getName() or ""
    local function refuse(reason)
        self:log("Recon not available for " .. unit:getName() .. ": " .. reason)
        if group then trigger.action.outTextForGroup(group:getID(), "[Goldeneye] Recon not available: " .. reason, 15) end
        return false
    end
    local wanted = self.options.reconGroupName
    if wanted ~= "" and not string.find(string.lower(groupName), string.lower(wanted), 1, true) then
        self:log("Recon not available for " .. unit:getName() .. ": group name without '" .. wanted .. "'")
        return false
    end
    if self.options.reconTask then
        local task = self.missionTasks and self.missionTasks[groupName]
        if task ~= "Reconnaissance" then
            self:log("Recon not available for " .. unit:getName() .. ": task " .. tostring(task))
            return false
        end
    end
    local forbidden = self:forbiddenAmmo(unit)
    if forbidden then
        return refuse("weapons not allowed (allowedAmmoTypes): " .. forbidden)
    end
    return true
end

--- ammo types on board that allowedAmmoTypes does not allow, comma separated; nil when none or checkAmmo is off
---@param unit Unit
---@return string|nil
function Goldeneye:forbiddenAmmo(unit)
    if not self.options.checkAmmo then return nil end
    local aircraft = self.aircraft[unit:getTypeName()]
    local allowed = aircraft and aircraft.allowedAmmoTypes or {}
    local refused = {}
    local ok, ammoList = pcall(unit.getAmmo, unit)
    for _, ammo in ipairs(ok and ammoList or {}) do
        if not allowed[ammo.desc.typeName] then refused[#refused + 1] = ammo.desc.typeName end
    end
    return #refused > 0 and table.concat(refused, ", ") or nil
end

--- removes the payload when weapons were loaded after it was selected (rearm in SP, takeoff in MP:
--- the server gets no rearm event for client aircraft)
---@param platform Platform
function Goldeneye:checkLoadout(platform)
    if not platform.payload and not platform.mounting then return end
    local forbidden = self:forbiddenAmmo(platform.unit)
    if not forbidden then return end
    self:removePayload(platform, "Payload removed, weapons not allowed: " .. forbidden)
end

--- reason why the payload cannot be changed now, nil when it can
---@param platform Platform
---@return string|nil
function Goldeneye:selectPayloadBlocker(platform)
    if not self.options.payloadSelectOnGround or not platform.isPlayer then return nil end
    return self:groundBlocker(platform, "change the payload")
end

--- select a payload by table or by name, or false for no payload ("Remove payload"): ground crew request,
--- confirmation and mounting time (options.payloadSelectTime), then the new cameras with fresh film
---@param platform Platform
---@param payload Payload|string|false
---@param opts? { immediate: boolean } immediate: no crew sounds or mounting time (preset payloads, tests)
function Goldeneye:selectPayload(platform, payload, opts)
    opts = opts or {}
    local remove = payload == false
    local blocker = not opts.immediate and self:selectPayloadBlocker(platform)
    if blocker then
        self:message(platform, (remove and "Remove payload: " or "Select payload: ") .. blocker)
        return
    end
    local aircraft = self.aircraft[platform.unitType]
    if type(payload) == "string" then
        for _, candidate in ipairs(aircraft and aircraft.payloads or {}) do
            if candidate.name == payload then payload = candidate end
        end
    end
    if not remove and type(payload) ~= "table" then
        self:error("Unknown payload " .. tostring(payload))
        return
    end
    -- removing is allowed with weapons on board
    local forbidden = not remove and self:forbiddenAmmo(platform.unit)
    if forbidden then
        self:message(platform, "Select payload: weapons not allowed: " .. forbidden)
        return
    end
    local function apply()
        if remove then self:removePayload(platform) else self:applyPayload(platform, payload --[[@as Payload]]) end
    end
    local mountTime = self.options.payloadSelectTime
    if opts.immediate or mountTime <= 0 then
        return apply()
    end
    -- ground crew: request now, confirmation after copyDelay, mounted after payloadSelectTime
    local label = remove and "Payload removal" or ("Payload " .. (payload --[[@as Payload]]).name)
    local job = {}
    platform.mounting = job
    self:playSound(platform, "sounds/request-rearming.ogg")
    self:message(platform, string.format("%s requested, ready in %d:%02d", label,
        math.floor(mountTime / 60), math.floor(mountTime % 60)))
    local copyDelay = math.min(self.options.copyDelay, mountTime)
    timer.scheduleFunction(function()
        if platform.mounting == job and self.platforms[platform.groupId] == platform then
            self:playSound(platform, "sounds/copy.ogg")
        end
    end, nil, timer.getTime() + copyDelay)
    timer.scheduleFunction(function()
        if platform.mounting ~= job or self.platforms[platform.groupId] ~= platform then return end
        platform.mounting = nil
        local late = self:selectPayloadBlocker(platform)
        if late then
            self:message(platform, (remove and "Payload not removed: " or "Payload not mounted: ") .. late)
            return
        end
        apply()
        self:playSound(platform, "sounds/rearming-complete.ogg")
    end, nil, timer.getTime() + math.max(mountTime, copyDelay + 1))
    self:progressMessages(label, timer.getTime() + mountTime,
        function(text) self:message(platform, text) end,
        function() return platform.mounting == job and self.platforms[platform.groupId] == platform end)
end

--- puts a payload on the platform: stops recording, new mounts with full film (objects on film stay)
function Goldeneye:applyPayload(platform, payload)
    for index in ipairs(platform.mounts) do
        self:setRecording(platform, index, false, true)
    end
    platform.payload = payload
    platform.mounts = {}
    for index, mount in ipairs(payload.mounts) do
        local sensor = self.sensors[mount.sensor]
        if not sensor then
            self:error("Payload " .. payload.name .. ": unknown sensor " .. mount.sensor)
        end
        platform.mounts[index] = { recording = false, framesLeft = sensor and sensor.frameCount or 0, frame = 0, nextTime = 0 }
    end
    self:message(platform, "Payload: " .. payload.name)
    self:refreshMenu(platform)
end

--- plays a sound for the crew of a platform: with GoldeneyeBasedir through the GUI state (absolute path,
--- local machine: SP and the host), else from inside the .miz to the group (MP)
---@param filename string relative to the Goldeneye folder / the .miz, e.g. "sounds/copy.ogg"
function Goldeneye:playSound(platform, filename)
    if hookBasedir then
        net.dostring_in("gui", string.format("require('sound').playSound(%q)", hookBasedir .. filename))
    else
        trigger.action.outSoundForGroup(platform.groupId, filename)
    end
end
------------------------------------------------------------------------------
-- recording

local function dot(a, b)
    return a.x * b.x + a.y * b.y + a.z * b.z
end

--- frame interval of a sensor in seconds
function Goldeneye:frameInterval(sensor)
    local interval = sensor.frameInterval or 1
    if interval <= 0 then interval = 1 end
    return math.max(interval, self.options.minFrameInterval)
end

--- start or stop recording on one mount
---@param platform Platform
---@param index number mount index
---@param on boolean
---@param silent? boolean no message and menu refresh
function Goldeneye:setRecording(platform, index, on, silent)
    local state = platform.mounts[index]
    if not state or state.recording == on then return end
    local mount = platform.payload.mounts[index]
    local sensor = self.sensors[mount.sensor]
    if on then
        if not sensor then return end
        if state.framesLeft <= 0 then
            self:message(platform, mount.sensor .. ": no film left")
            return
        end
        state.recording = true
        state.nextTime = timer.getTime()
    else
        state.recording = false
    end
    if not silent then
        self:message(platform, string.format("%s: recording %s (%d frames left)",
            mount.sensor, on and "started" or "stopped", state.framesLeft))
        self:refreshMenu(platform)
    end
end

function Goldeneye:toggleRecording(platform, index)
    local state = platform.mounts[index]
    if state then self:setRecording(platform, index, not state.recording) end
end

--- scheduler tick: due frames of all recording mounts, oldest first, within the frame budget; then queued markers
function Goldeneye.tick(self, time)
    local ok, err = pcall(self.runFrames, self, time)
    if not ok then self:error("Frames: " .. tostring(err)) end
    ok, err = pcall(self.processMarkers, self)
    if not ok then self:error("Markers: " .. tostring(err)) end
    ok, err = pcall(self.filmCounter, self, time)
    if not ok then self:error("Film counter: " .. tostring(err)) end
    return time + self.options.tickInterval
end

--- frames-left message to recording player crews every options.filmCounterInterval seconds
function Goldeneye:filmCounter(time)
    local interval = self.options.filmCounterInterval
    if interval <= 0 then return end
    for _, platform in pairs(self.platforms) do
        local parts = {}
        for index, state in ipairs(platform.mounts) do
            if state.recording then
                parts[#parts + 1] = string.format("%s %d", platform.payload.mounts[index].sensor, state.framesLeft)
            end
        end
        if #parts == 0 then
            platform.nextCounterTime = nil
        elseif platform.isPlayer then
            if not platform.nextCounterTime then
                platform.nextCounterTime = time + interval
            elseif time >= platform.nextCounterTime then
                platform.nextCounterTime = time + interval
                trigger.action.outTextForGroup(platform.groupId, "[Goldeneye] REC " .. table.concat(parts, ", "), 5)
            end
        end
    end
end

--- debug warning, at most once per options.warnInterval
function Goldeneye:warn(msg)
    local now = timer.getTime()
    if now - self.lastWarning < self.options.warnInterval then return end
    self.lastWarning = now
    self:log("PERF " .. msg, 10)
end

--- due frames of all mounts; skips frames of mounts that fell behind more than one interval
function Goldeneye:runFrames(time)
    local due = {}
    for _, platform in pairs(self.platforms) do
        for index, state in ipairs(platform.mounts) do
            if state.recording and state.nextTime <= time then
                due[#due + 1] = { platform = platform, index = index, state = state }
            end
        end
    end
    if #due == 0 then return end
    table.sort(due, function(a, b) return a.state.nextTime < b.state.nextTime end)

    local stats = self.stats
    local clock = os and os.clock
    local started = clock and clock()
    local budget = self.options.frameBudgetMs / 1000
    local hookAtStart = self.hookSeconds or 0
    local function spentSeconds()
        return started and (clock() - started - ((self.hookSeconds or 0) - hookAtStart)) or 0
    end
    for n, item in ipairs(due) do
        local spent = spentSeconds()
        if n > 1 and started and spent > budget then
            stats.ticksOverBudget = stats.ticksOverBudget + 1
            self:warn(string.format("frame budget %.1f ms used up after %d of %d due frames (%.1f ms)",
                self.options.frameBudgetMs, n - 1, #due, spent * 1000))
            break
        end
        local platform, index, state = item.platform, item.index, item.state
        local sensor = self.sensors[platform.payload.mounts[index].sensor]
        local interval = self:frameInterval(sensor)
        local late = time - state.nextTime
        local framesBefore = state.framesLeft -- before skipped frames, for the "film low" message
        if late > 0.001 then
            stats.framesLate = stats.framesLate + 1
            stats.lateSecondsMax = math.max(stats.lateSecondsMax, late)
        end
        -- behind by more than one interval: the camera kept running, those frames are not scanned
        local skipped = math.floor(late / interval)
        if skipped > 0 then
            skipped = math.min(skipped, state.framesLeft - 1)
            state.framesLeft = state.framesLeft - skipped
            state.frame = state.frame + skipped
            stats.framesSkipped = stats.framesSkipped + skipped
        end
        state.nextTime = state.nextTime + (skipped + 1) * interval
        local ok, err = pcall(self.takeFrame, self, platform, index)
        if not ok then self:error("Frame: " .. tostring(err)) end
        local low = math.floor((sensor.frameCount or 0) * self.options.filmLowFraction)
        if state.framesLeft > 0 and framesBefore > low and state.framesLeft <= low then
            self:message(platform, string.format("%s: film low, %d frames left", platform.payload.mounts[index].sensor, state.framesLeft))
        end
        if state.framesLeft <= 0 then
            state.recording = false
            self:message(platform, platform.payload.mounts[index].sensor .. ": film used up")
            self:refreshMenu(platform)
        end
    end
    if started then stats.tickSecondsMax = math.max(stats.tickSecondsMax, spentSeconds()) end
end

--- true while the sensor can record: night capable, or the sun at the point is at least minSunElevation high
---@param point vec3
function Goldeneye:canRecord(sensor, point)
    if sensor.night then return true end
    return self:sunElevation(point) >= self.options.minSunElevation
end

--- sun elevation in degrees (negative: below the horizon) at a point for the current mission time
--- (NOAA approximation, within 0.1 deg of DCS.getSunAzimuthElevation); the map's UTC offset from utcOffsets
---@param point vec3
---@return number degrees
function Goldeneye:sunElevation(point)
    local lat, lon = coord.LOtoLL(point)
    local offset = self.utcOffsets[env.mission.theatre] or math.floor(lon / 15 + 0.5)
    local utc = timer.getAbsTime() - offset * 3600
    local date = env.mission.date or { Day = 1, Month = 1, Year = 2000 }
    local daysBefore = { 0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334 }
    local startDay = (daysBefore[date.Month or 1] or 0) + (date.Day or 1)
    local dayOfYear = startDay + math.floor(utc / 86400)
    local hours = (utc % 86400) / 3600
    local g = 2 * math.pi / 365 * (dayOfYear - 1 + (hours - 12) / 24)
    local decl = 0.006918 - 0.399912 * math.cos(g) + 0.070257 * math.sin(g)
        - 0.006758 * math.cos(2 * g) + 0.000907 * math.sin(2 * g)
        - 0.002697 * math.cos(3 * g) + 0.00148 * math.sin(3 * g)
    local eqTime = 229.18 * (0.000075 + 0.001868 * math.cos(g) - 0.032077 * math.sin(g)
        - 0.014615 * math.cos(2 * g) - 0.040849 * math.sin(2 * g))
    local hourAngle = math.rad((hours * 60 + eqTime + 4 * lon) / 4 - 180)
    local latR = math.rad(lat)
    local cosZenith = math.sin(latR) * math.sin(decl) + math.cos(latR) * math.cos(decl) * math.cos(hourAngle)
    return 90 - math.deg(math.acos(math.max(-1, math.min(1, cosZenith))))
end

--- world pose of a mount
function Goldeneye:sensorPose(platform, mount)
    return self:transformPosition(platform.unit:getPosition(), mount.position, mount.orientation)
end

--- takes one frame: consumes film, scans the sensor volume, records detections
---@return Detection[] detections of this frame
function Goldeneye:takeFrame(platform, index)
    local state = platform.mounts[index]
    local mount = platform.payload.mounts[index]
    local sensor = self.sensors[mount.sensor]
    if not self:platformPresent(platform) then return {} end
    state.framesLeft = state.framesLeft - 1
    state.frame = state.frame + 1
    local stats = self.stats
    stats.frames = stats.frames + 1
    if not self:canRecord(sensor, platform.unit:getPoint()) then return {} end

    local pose = self:sensorPose(platform, mount)
    local clock = os and os.clock
    local started = clock and clock()
    local candidatesBefore = stats.candidates
    local detections = self:scan(platform, sensor, pose)
    if started then
        local seconds = clock() - started
        stats.scanSeconds = stats.scanSeconds + seconds
        stats.scanSecondsMax = math.max(stats.scanSecondsMax, seconds)
        if seconds * 1000 > self.options.slowScanMs then
            stats.slowScans = stats.slowScans + 1
            self:warn(string.format("slow scan %.1f ms: %s %s, %d candidates, %d detections", seconds * 1000,
                platform.unitName, mount.sensor, stats.candidates - candidatesBefore, #detections))
        end
    end
    stats.scans = stats.scans + 1
    stats.detections = stats.detections + #detections
    local time = timer.getTime()
    local info = self:sensorInfo(sensor)
    local pilot = platform.isPlayer and platform.unit:getPlayerName() or nil
    local observed = {}
    for _, detection in ipairs(detections) do
        self:qualify(detection, sensor, info)
        observed[#observed + 1] = detection
    end
    if self.options.debugSmoke then self:smokeDetections(detections, time) end
    for _, detection in ipairs(observed) do
        detection.time = time
        detection.stamp = self:timestamp(time)
        detection.sensor = mount.sensor
        detection.platform = platform.unitName
        detection.platformType = platform.unitType
        detection.pilot = pilot
        local onFilm = platform.pending[detection.key]
        if onFilm then self:mergeObservation(onFilm, detection) end -- the film keeps the better observation
        platform.pending[detection.key] = detection
        if self.options.reveal == "instant" then
            self:reveal(platform.coalition, detection)
        end
    end
    if self.onFrame then
        -- test hook; its CPU time is kept out of the frame budget
        local hookStarted = clock and clock()
        self.onFrame(platform, index, state.frame, pose, detections)
        if hookStarted then self.hookSeconds = (self.hookSeconds or 0) + clock() - hookStarted end
    end
    return detections
end

--- scans a sensor volume; returns detections of enemy ground units and statics
---@param platform Platform
---@param sensor Sensor
---@param pose table sensor world pose { p, x, y, z }
---@return Detection[]
function Goldeneye:scan(platform, sensor, pose)
    local found = {}
    local margin = self.options.broadPhaseMarginDeg
    local halfH, halfV = sensor.horizFOV / 2 + margin, sensor.vertFOV / 2 + margin
    local volume
    -- a pyramid cannot open 170 deg or more; such pictures fall back to the sphere
    if self:sensorType(sensor).search == "pyramid" and halfH < 85 and halfV < 85 then
        -- length runs along the forward axis; the slant range limit is never longer
        volume = {
            id = world.VolumeType.PYRAMID,
            params = { pos = pose, length = sensor.maxDistance, halfAngleHor = math.rad(halfH), halfAngleVer = math.rad(halfV) },
        }
    else
        volume = { id = world.VolumeType.SPHERE, params = { point = pose.p, radius = sensor.maxDistance } }
    end
    local function collect(object)
        found[#found + 1] = object
        return true
    end
    local elint = self:sensorInfo(sensor) == "elint"
    world.searchObjects(Object.Category.UNIT, volume, collect)
    if self.options.includeStatics and not elint then
        world.searchObjects(Object.Category.STATIC, volume, collect)
    end
    if not elint then
        -- marked scenery: no DCS search, the exact checks in checkObject decide
        for _, target in ipairs(self.sceneryTargets) do found[#found + 1] = target.object end
    end
    self.stats.candidates = self.stats.candidates + #found

    local detections = {}
    for _, object in ipairs(found) do
        local detection = self:checkObject(platform, sensor, pose, object, elint)
        if detection then detections[#detections + 1] = detection end
    end
    return detections
end

--- debug: smoke on detected objects, at most once per 300 s per object (DCS smoke lasts about 5 min)
function Goldeneye:smokeDetections(detections, time)
    self.smoked = self.smoked or {}
    for _, detection in ipairs(detections) do
        local last = self.smoked[detection.key]
        if not last or time - last >= 300 then
            self.smoked[detection.key] = time
            local p = detection.object and detection.object:getPoint() or detection.point
            local color = detection.category == Object.Category.STATIC and trigger.smokeColor.Orange or trigger.smokeColor.Red
            trigger.action.smoke(p, color)
        end
    end
end

--- debug menu: toggles smoke on detected objects
function Goldeneye:toggleSmoke(platform)
    self.options.debugSmoke = not self.options.debugSmoke
    self:log("Smoke on detections " .. (self.options.debugSmoke and "on" or "off"))
end

--- the rules of a sensor's type (sensorTypes); unknown types were reported at load and count as Frame
---@return table rule { search, view, info }
function Goldeneye:sensorType(sensor)
    return self.sensorTypes[sensor.type] or self.sensorTypes.Frame
end

--- information category of a sensor (from its type)
---@return "high"|"low"|"group"|"elint"
function Goldeneye:sensorInfo(sensor)
    return self:sensorType(sensor).info
end

local lowerInfo = { high = "low", low = "group", group = "group", elint = "elint" }

--- deterministic angle per object, so repeated observations keep the direction of their position error
local function hashAngle(text)
    local h = 0
    for i = 1, #text do h = (h * 31 + string.byte(text, i)) % 1000003 end
    return h / 1000003 * 2 * math.pi
end

--- information category, position error and status of one observation; beyond degradeFraction of the
--- sensor's max range the category drops one step and the position gets an error
---@param detection Detection with range
---@param sensor Sensor
---@param info string sensor information category
function Goldeneye:qualify(detection, sensor, info)
    local start = sensor.maxDistance * self.options.degradeFraction
    local range = detection.range or 0
    detection.info = info
    detection.error = 0
    if range > start then
        detection.info = lowerInfo[info]
        detection.error = math.floor((range - start) * self.options.positionErrorFactor)
        if detection.error > 0 then
            local angle = hashAngle(detection.key)
            local p = detection.point
            detection.point = { x = p.x + math.cos(angle) * detection.error * 0.7, y = p.y, z = p.z + math.sin(angle) * detection.error * 0.7 }
        end
    end
    detection.status = detection.info == "high" and detection.object and self:objectStatus(detection.object) or nil
    detection.range = nil
end

--- damage adjective from the object's life
---@return string
function Goldeneye:objectStatus(object)
    local okLife, life = pcall(object.getLife, object)
    if not okLife or not life or life <= 0 then return "Destroyed" end
    local meta = self:objectMeta(object)
    local full = meta.life0
    if not full or full <= 0 then return "No damage" end
    local ratio = life / full
    if ratio >= 0.99 then return "No damage" end
    if ratio >= 0.75 then return "Slightly damaged" end
    if ratio >= 0.4 then return "Damaged" end
    return "Major damage"
end


--- view check in sensor coordinates (x forward, y up, z right), by the sensor type's view
---@return boolean inside
function Goldeneye:inFieldOfView(sensor, lx, ly, lz)
    local view = self:sensorType(sensor).view
    if view == "none" then return true end
    local halfH = math.rad(sensor.horizFOV / 2)
    local halfV = math.rad(sensor.vertFOV / 2)
    if view == "sweep" then
        -- sweep: up to horizFOV across z (180 = horizon to horizon), only vertFOV thick across y
        local scan = math.atan2(lz, lx)
        local slit = math.atan2(ly, math.sqrt(lx * lx + lz * lz))
        return math.abs(scan) <= halfH and math.abs(slit) <= halfV
    end
    -- picture: horizFOV wide, vertFOV high
    if lx <= 0 then return false end
    return math.abs(lz) <= lx * math.tan(halfH) and math.abs(ly) <= lx * math.tan(halfV)
end

--- checks one object against coalition, range, field of view and line of sight
---@return Detection|nil
---@param elint? boolean only units with an active radar
function Goldeneye:checkObject(platform, sensor, pose, object, elint)
    -- geometry first: one API call, rejects most broad-phase candidates
    local point = object:getPoint()
    local d = { x = point.x - pose.p.x, y = point.y - pose.p.y, z = point.z - pose.p.z }
    local range = math.sqrt(dot(d, d))
    if range < (sensor.minDistance or 0) or range > sensor.maxDistance then return nil end
    if not self:inFieldOfView(sensor, dot(d, pose.x), dot(d, pose.y), dot(d, pose.z)) then return nil end

    local meta = self:objectMeta(object)
    -- enemies only; marked scenery (no coalition) is recorded by every coalition
    if meta.category ~= Object.Category.SCENERY
        and (meta.coalition == platform.coalition or meta.coalition == coalition.side.NEUTRAL) then return nil end
    if meta.category == Object.Category.STATIC and self.ignoredStatics[meta.typeName] then return nil end
    if meta.canFly and not self.options.includeAirborne and object:inAir() then return nil end
    if elint then
        if meta.category ~= Object.Category.UNIT then return nil end
        local ok, active = pcall(object.getRadar, object)
        if not (ok and active) then return nil end
    end
    if self.options.lineOfSight then
        if not land.isVisible(pose.p, { x = point.x, y = point.y + 2, z = point.z }) then return nil end
    end
    return {
        key = meta.key,
        name = meta.name,
        typeName = meta.typeName,
        displayName = meta.displayName,
        className = meta.className,
        category = meta.category,
        coalition = meta.coalition,
        groupName = meta.groupName,
        point = point,
        range = range,
        object = object,
    }
end

--- attributes to type classes for low information, first match wins
local classAttributes = {
    { "SAM SR", "SAM radar" }, { "SAM TR", "SAM radar" }, { "SAM LL", "SAM launcher" }, { "SAM", "SAM" },
    { "AAA", "AAA" }, { "Tanks", "tank" }, { "IFV", "IFV" }, { "APC", "APC" }, { "MLRS", "rocket artillery" },
    { "Artillery", "artillery" }, { "Infantry", "infantry" }, { "Ships", "ship" }, { "Helicopters", "helicopter" },
    { "Planes", "aircraft" }, { "Trucks", "truck" }, { "Cars", "car" }, { "Unarmed vehicles", "vehicle" },
}

--- type class of an object from its attributes
local function objectClass(desc, category)
    local attributes = desc.attributes or {}
    for _, entry in ipairs(classAttributes) do
        if attributes[entry[1]] then return entry[2] end
    end
    return (category == Object.Category.STATIC or category == Object.Category.SCENERY) and "structure" or "vehicle"
end

--- static data of an object, read once per object (internal id) and cached
---@return table meta { key, name, typeName, displayName, category, coalition, groupName, canFly }
function Goldeneye:objectMeta(object)
    local id = object.id_
    local meta = id and self.metaCache[id]
    if meta then return meta end
    local category = object:getCategory()
    local desc = object:getDesc() or {}
    local name = object:getName()
    local groupName
    if category == Object.Category.UNIT then
        local group = object:getGroup()
        groupName = group and group:getName()
    end
    local life0 = desc.life
    if category == Object.Category.UNIT then
        local ok, value = pcall(object.getLife0, object)
        if ok and value then life0 = value end
    end
    local scenery = category == Object.Category.SCENERY
    local label = scenery and self.sceneryLabels[tostring(name)] or nil
    if label then groupName = label end -- marked scenery: one marker per NAME of its zones
    meta = {
        key = category .. ":" .. name,
        name = name,
        typeName = object:getTypeName(),
        displayName = label or desc.displayName or object:getTypeName(),
        className = objectClass(desc, category),
        life0 = life0,
        category = category,
        -- units keep their coalition; captured statics are not handled; scenery belongs to nobody
        coalition = not scenery and object:getCoalition() or nil,
        groupName = groupName,
        canFly = category == Object.Category.UNIT
            and (desc.category == Unit.Category.AIRPLANE or desc.category == Unit.Category.HELICOPTER),
    }
    if id then self.metaCache[id] = meta end
    return meta
end

------------------------------------------------------------------------------
-- intel and markers

local monthNames = { "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC" }

--- days since 1970-01-01 for a date (Gregorian calendar)
local function daysFromDate(year, month, day)
    if month <= 2 then year = year - 1 end
    local era = math.floor(year / 400)
    local yoe = year - era * 400
    local doy = math.floor((153 * (month > 2 and month - 3 or month + 9) + 2) / 5) + day - 1
    return era * 146097 + yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy - 719468
end

--- date for days since 1970-01-01 (inverse of daysFromDate)
local function dateFromDays(days)
    days = days + 719468
    local era = math.floor(days / 146097)
    local doe = days - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local day = doy - math.floor((153 * mp + 2) / 5) + 1
    local month = mp < 10 and mp + 3 or mp - 9
    return yoe + era * 400 + (month <= 2 and 1 or 0), month, day
end

--- timestamp of a mission time: seconds since 1970-01-01 in mission local time (from the mission date);
--- comparable across missions
---@param time number mission time
function Goldeneye:timestamp(time)
    local date = env.mission.date
    return daysFromDate(date.Year, date.Month, date.Day) * 86400 + timer.getAbsTime() - timer.getTime() + time
end

--- date-time group of a timestamp, e.g. "141130L DEC 26"
---@param stamp number seconds since 1970-01-01, mission local time
function Goldeneye:dtg(stamp)
    local year, month, day = dateFromDays(math.floor(stamp / 86400))
    local seconds = math.floor(stamp) % 86400
    return string.format("%02d%02d%02dL %s %02d", day, math.floor(seconds / 3600), math.floor(seconds % 3600 / 60),
        monthNames[month], year % 100)
end

--- position line of a marker: lat, lon in decimal degrees, QNH in hPa and inHg at the point
--- e.g. "37.0511, 37.5889 | 1015 | 29.97"
local function positionLine(point)
    local parts = {}
    local okLL, lat, lon = pcall(coord.LOtoLL, point)
    if okLL and lat then parts[#parts + 1] = string.format("%.4f, %.4f", lat, lon) end
    local okP, _, pressure = pcall(atmosphere.getTemperatureAndPressure, { x = point.x, y = 0, z = point.z })
    if okP and pressure then
        parts[#parts + 1] = string.format("%d | %.2f", math.floor(pressure / 100 + 0.5), pressure / 3386.39)
    end
    return table.concat(parts, " | ")
end

-- ELINT (radar type) ranks above low (class only): a later IR pass keeps a radar type known from ELINT
local infoRank = { group = 1, low = 2, elint = 3, high = 4 }

--- a newer observation of an object keeps the better parts of the older one: the higher information level
--- (type and status) and, within markerRefreshTime, the more accurate position
---@param old Detection older observation (intel, or the same film)
---@param detection Detection newer observation, changed in place
function Goldeneye:mergeObservation(old, detection)
    if (infoRank[old.info] or 0) > (infoRank[detection.info] or 0) then
        detection.info, detection.displayName, detection.typeName = old.info, old.displayName, old.typeName
        if detection.status == nil then detection.status = old.status end
    end
    if (detection.error or 0) > (old.error or 0) and detection.time - old.time < self.options.markerRefreshTime then
        detection.point, detection.error = old.point, old.error
    end
    if not detection.object then detection.object = old.object end
end

--- reveals one detection to a coalition: merges it into the intel (better identification and more
--- accurate positions are kept) and queues its marker group for an update
---@param side number coalition
---@param detection Detection
function Goldeneye:reveal(side, detection)
    self.intel[side] = self.intel[side] or {}
    self.groups[side] = self.groups[side] or {}
    local known = self.intel[side]
    local old = known[detection.key]
    if old then
        if (detection.time or 0) < (old.time or 0) then
            -- an older film developed later: the newer observation stays (status, DTG) and only takes over a
            -- better identification and, within markerRefreshTime, a more accurate position
            self:mergeObservation(detection, old)
            detection = old
        else
            self:mergeObservation(old, detection)
            detection.groupKey = old.groupKey
        end
    end
    detection.groupKey = detection.groupKey or self:groupKeyFor(side, detection)
    known[detection.key] = detection
    local group = self.groups[side][detection.groupKey]
    if not group then
        -- loaded intel keeps its marker number unless another marker of this coalition has it already
        local number = detection.markerNumber
        if number then
            for _, other in pairs(self.groups[side]) do
                if other.number == number then number = nil break end
            end
        end
        number = number or (self.markerNumbers[side] or 0) + 1
        self.markerNumbers[side] = math.max(self.markerNumbers[side] or 0, number)
        group = { key = detection.groupKey, members = {}, number = number }
        self.groups[side][detection.groupKey] = group
    end
    group.members[detection.key] = true
    self:queueMarker(side, detection.groupKey)
end

--- marker group of a detection, joined when a member is within options.groupDistance:
--- units: their DCS group ("G:name"), split into "G:name#2", "G:name#3", ... where its units are farther apart;
--- marked scenery: the name of its zones; statics: other statics nearby ("S:" + first static name)
---@return string
function Goldeneye:groupKeyFor(side, detection)
    local limit = self.options.groupDistance
    local known = self.intel[side] or {}
    local groups = self.groups[side] or {}
    local function near(group)
        for member in pairs(group.members) do
            local other = known[member]
            if other then
                local dx, dz = other.point.x - detection.point.x, other.point.z - detection.point.z
                if dx * dx + dz * dz <= limit * limit then return true end
            end
        end
        return false
    end
    if detection.groupName then
        local base = "G:" .. detection.groupName
        if detection.category == Object.Category.SCENERY then return base end
        local index = 1
        local key = base
        while groups[key] do
            if near(groups[key]) then return key end
            index = index + 1
            key = base .. "#" .. index
        end
        return key
    end
    for key, group in pairs(groups) do
        if string.sub(key, 1, 2) == "S:" and near(group) then return key end
    end
    return "S:" .. detection.name
end

--- queues a marker group update once (several detections of a frame update it together)
function Goldeneye:queueMarker(side, groupKey)
    local queueKey = side .. ":" .. groupKey
    if self.markerQueued[queueKey] then return end
    self.markerQueued[queueKey] = true
    self.markerQueue[#self.markerQueue + 1] = { side = side, key = groupKey }
    self.stats.markerQueueMax = math.max(self.stats.markerQueueMax, #self.markerQueue)
end

--- scheduler: updates up to options.markerOpsPerTick queued marker groups
function Goldeneye:processMarkers()
    local queue = self.markerQueue
    if #queue == 0 then return end
    local count = math.min(#queue, self.options.markerOpsPerTick)
    -- take the entries off the queue first, so an error in one marker cannot block the queue
    local rest = {}
    for i = count + 1, #queue do rest[#rest + 1] = queue[i] end
    self.markerQueue = rest
    for i = 1, count do
        local entry = queue[i]
        self.markerQueued[entry.side .. ":" .. entry.key] = nil
        local group = self.groups[entry.side] and self.groups[entry.side][entry.key]
        if group then
            local ok, err = pcall(self.updateMarker, self, entry.side, group)
            if not ok then self:error("Marker " .. entry.key .. ": " .. tostring(err)) end
        end
    end
end

--- type of a member: the DCS type name (e.g. "M-60"); marked scenery: the name of its zones
local function typeLabel(detection)
    local name = detection.category == Object.Category.SCENERY and detection.displayName or detection.typeName
    return (string.match(name or "unknown", "^%s*(.-)%s*$")) -- some DCS names carry trailing spaces
end

--- label of a group member by its information category
local function memberLabel(detection)
    if detection.info == "high" then return typeLabel(detection) end
    if detection.info == "low" then return detection.className or "vehicle" end
    if detection.info == "elint" then return typeLabel(detection) .. " radar" end
    local structure = detection.category == Object.Category.STATIC or detection.category == Object.Category.SCENERY
    return structure and "object" or "vehicle"
end

--- damage words in marker lines, most severe first; no damage and undefined are not shown
local damageWords = {
    { status = "Destroyed", word = "destroyed" },
    { status = "Major damage", word = "heavy" },
    { status = "Damaged", word = "damaged" },
    { status = "Slightly damaged", word = "light" },
}

--- damage of some units as text, e.g. "1 heavy, 2 destroyed"; with single = true without counts ("destroyed")
---@param damage table<string,number> count per status
---@return string|nil nil without damage
local function damageText(damage, single)
    local parts = {}
    for _, entry in ipairs(damageWords) do
        local count = damage[entry.status]
        if count and count > 0 then parts[#parts + 1] = single and entry.word or (count .. " " .. entry.word) end
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

--- one marker line: label with the damage in brackets
local function damageLine(label, damage, single)
    local text = damageText(damage, single)
    return text and (label .. " (" .. text .. ")") or label
end

--- unit lines of a marker, at most maxLines:
--- up to maxLines units: one line per unit ("snr s-125 tr (damaged)");
--- else up to maxLines types: one line per type ("4x 5p73 s-125 ln (1 destroyed)");
--- else maxLines - 1 type lines and "+N more (1 destroyed)" for the rest
---@param types table[] { label, count, damage } most units first, unidentified last
local function unitLines(types, total, maxLines)
    local lines = {}
    if total <= maxLines then
        for _, entry in ipairs(types) do
            -- one line per unit: spread the damage of the type over its units, most severe first
            local left = {}
            for status, count in pairs(entry.damage) do left[status] = count end
            for _ = 1, entry.count do
                local damage = {}
                for _, word in ipairs(damageWords) do
                    if (left[word.status] or 0) > 0 then
                        left[word.status] = left[word.status] - 1
                        damage[word.status] = 1
                        break
                    end
                end
                lines[#lines + 1] = damageLine(entry.label, damage, true)
            end
        end
        return lines
    end
    local shown = #types <= maxLines and #types or maxLines - 1
    for index = 1, shown do
        local entry = types[index]
        lines[#lines + 1] = damageLine(entry.count .. "x " .. entry.label, entry.damage)
    end
    if shown < #types then
        local rest, damage = 0, {}
        for index = shown + 1, #types do
            rest = rest + types[index].count
            for status, count in pairs(types[index].damage) do damage[status] = (damage[status] or 0) + count end
        end
        lines[#lines + 1] = damageLine("+" .. rest .. " more", damage)
    end
    return lines
end

--- marker text of a group; also returns the content signature (without time and position), center,
--- radius, the newest member and the details for the exports { dtg, error, sensor, pilot, aircraft }
function Goldeneye:markerContent(members)
    local byLabel, types = {}, {}
    local center = { x = 0, y = 0, z = 0 }
    local newest, maxError = members[1], 0
    for _, detection in ipairs(members) do
        local label = memberLabel(detection)
        local identified = detection.info == "high" or detection.info == "elint"
        if not identified then label = label .. " (unidentified)" end
        local entry = byLabel[label]
        if not entry then
            entry = { label = label, count = 0, damage = {}, identified = identified }
            byLabel[label] = entry
            types[#types + 1] = entry
        end
        entry.count = entry.count + 1
        if detection.status then entry.damage[detection.status] = (entry.damage[detection.status] or 0) + 1 end
        center.x, center.y, center.z = center.x + detection.point.x, center.y + detection.point.y, center.z + detection.point.z
        if (detection.time or 0) > (newest.time or 0) then newest = detection end
        maxError = math.max(maxError, detection.error or 0)
    end
    center.x, center.y, center.z = center.x / #members, center.y / #members, center.z / #members
    local radius = 0
    for _, detection in ipairs(members) do
        local dx, dz = detection.point.x - center.x, detection.point.z - center.z
        radius = math.max(radius, math.sqrt(dx * dx + dz * dz))
    end
    local errorRadius = math.floor(maxError / 10 + 0.5) * 10
    -- exact types first, then objects known only by class; within each most units first
    table.sort(types, function(a, b)
        if a.identified ~= b.identified then return a.identified end
        if a.count ~= b.count then return a.count > b.count end
        return a.label < b.label
    end)
    local units = unitLines(types, #members, self.options.markerUnitLines)
    -- the F10 box shows 5 lines: position and QNH (updateMarker puts the number in front), then the units
    local lines = { positionLine(center) }
    for _, line in ipairs(units) do lines[#lines + 1] = line end
    local signature = table.concat(units, "|") .. "|" .. errorRadius
    -- details only for the exports (CSV, KML)
    local details = {
        dtg = self:dtg(newest.stamp),
        error = errorRadius,
        sensor = newest.sensor or "",
        pilot = newest.pilot or newest.platform or "",
        aircraft = newest.platformType or "",
    }
    return table.concat(lines, "\n"), signature, center, radius + maxError, newest, details
end

--- removes the F10 marker and circle of a group
function Goldeneye:removeMarker(group)
    if group.markId then
        trigger.action.removeMark(group.markId)
        self.stats.markersRemoved = self.stats.markersRemoved + 1
        group.markId = nil
    end
    if group.shapeId then
        trigger.action.removeMark(group.shapeId)
        group.shapeId = nil
    end
end

--- places or replaces the F10 marker of a group when its content changed, it moved more than
--- options.markerMoveDistance, or the marker is older than options.markerRefreshTime
function Goldeneye:updateMarker(side, group)
    local known = self.intel[side] or {}
    local members = {}
    for key in pairs(group.members) do
        if known[key] then members[#members + 1] = known[key] else group.members[key] = nil end
    end
    if #members == 0 then
        self:removeMarker(group)
        self.groups[side][group.key] = nil
        return
    end
    local text, signature, center, radius, newest = self:markerContent(members)
    text = string.format("#%d  %s", group.number or 0, text)
    if group.markId and group.markPoint then
        local dx, dz = center.x - group.markPoint.x, center.z - group.markPoint.z
        local moved = dx * dx + dz * dz > self.options.markerMoveDistance ^ 2
        local age = (newest.time or 0) - (group.markTime or 0)
        if not moved and signature == group.signature and age < self.options.markerRefreshTime then return end
    end
    self:removeMarker(group)
    self.stats.markersCreated = self.stats.markersCreated + 1
    self.nextMarkId = self.nextMarkId + 1
    group.markId = self.options.markerIdBase + self.nextMarkId
    group.markPoint, group.markTime, group.signature = center, newest.time or 0, signature
    trigger.action.markToCoalition(group.markId, text, center, side, true)
    if self.options.markerCircles then
        self.nextMarkId = self.nextMarkId + 1
        group.shapeId = self.options.markerIdBase + self.nextMarkId
        local color = side == coalition.side.BLUE and { 1, 0, 0, 0.8 } or { 0, 0, 1, 0.8 }
        local fill = side == coalition.side.BLUE and { 1, 0, 0, 0.15 } or { 0, 0, 1, 0.15 }
        trigger.action.circleToAll(side, group.shapeId, center, math.max(radius + 50, 100), color, fill, 1, true)
    end
end

--- nearest friendly airbase, FARP or ship and its 2D distance; uses the current coalition of each base
--- (coalition.getAirbases does not follow captures or Airbase:setCoalition)
---@return Airbase|nil base, number distance
function Goldeneye:nearestFriendlyBase(platform)
    local point = platform.unit:getPoint()
    local nearest, nearestDistance = nil, math.huge
    for _, base in ipairs(world.getAirbases() or {}) do
        local ok, side = pcall(base.getCoalition, base)
        if ok and side == platform.coalition then
            local p = base:getPoint()
            local dx, dz = p.x - point.x, p.z - point.z
            local distance = math.sqrt(dx * dx + dz * dz)
            if distance < nearestDistance then nearest, nearestDistance = base, distance end
        end
    end
    return nearest, nearestDistance
end

--- true while the platform's aircraft can still be read; isExist() is not used: on a dedicated server it
--- returned false for a landed (hard landing, life 1 of 20) dynamic-slot client aircraft that was still
--- crewed and readable. Crash, death, ejection and leaving the slot remove platforms through their events.
function Goldeneye:platformPresent(platform)
    local ok, point = pcall(platform.unit.getPoint, platform.unit)
    return ok and point ~= nil
end

--- reason why the aircraft is not stopped near a friendly base, nil when it is
---@param action string for the message, e.g. "return the film"
---@return string|nil
function Goldeneye:groundBlocker(platform, action)
    local unit = platform.unit
    if not self:platformPresent(platform) then return "aircraft lost" end
    if unit:inAir() then return "land at a friendly base to " .. action end
    -- on a moving carrier the aircraft moves with the ship: hasCarrier() is true only while on a carrier deck
    local okCarrier, onCarrier = pcall(unit.hasCarrier, unit)
    local v = unit:getVelocity()
    if not (okCarrier and onCarrier) and math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) > self.options.returnMaxSpeed then
        return "come to a stop to " .. action
    end
    local base, distance = self:nearestFriendlyBase(platform)
    if not base or distance > self.options.returnDistance then
        return string.format("no friendly base within %.1f km", self.options.returnDistance / 1000)
    end
    return nil
end

--- reason why the film cannot be returned now, nil when it can
---@return string|nil
function Goldeneye:returnFilmBlocker(platform)
    if self.options.returnAnywhere then return nil end
    local blocker = self:groundBlocker(platform, "return the film")
    if blocker then return blocker end
    if self.options.returnRequiresEngineOff and not platform.engineOff then
        return "shut down the engine to return the film"
    end
    return nil
end

--- true when the platform used film or has detections on board
function Goldeneye:hasFilmToReturn(platform)
    if next(platform.pending) then return true end
    for _, state in ipairs(platform.mounts) do
        if state.frame > 0 then return true end
    end
    return false
end

--- "Return film": checks the conditions, stops recording, hands the film over for development and restocks it
---@param platform Platform
---@param opts? { force: boolean, silent: boolean, sound: boolean } force: skip the conditions and develop at
--- once (tests); silent: no message when blocked; sound: crew radio "ready to download", "copy" after copyDelay (F10)
---@return number|nil count of objects on the film, nil when blocked
function Goldeneye:returnFilm(platform, opts)
    opts = opts or {}
    local blocker = not opts.force and self:returnFilmBlocker(platform)
    if blocker then
        if not opts.silent then self:message(platform, "Return film: " .. blocker) end
        return nil
    end
    if not opts.force and not self:hasFilmToReturn(platform) then
        if not opts.silent then self:message(platform, "Return film: no film used") end
        return 0
    end
    if opts.sound then
        self:playSound(platform, "sounds/ready-to-download.ogg")
        timer.scheduleFunction(function()
            if self.platforms[platform.groupId] == platform then self:playSound(platform, "sounds/copy.ogg") end
        end, nil, timer.getTime() + self.options.copyDelay)
    end
    for index in ipairs(platform.mounts) do
        self:setRecording(platform, index, false, true)
    end
    local film, count = platform.pending, 0
    for _ in pairs(film) do count = count + 1 end
    platform.pending = {}
    for index, mount in ipairs(platform.payload and platform.payload.mounts or {}) do
        local sensor = self.sensors[mount.sensor]
        platform.mounts[index].framesLeft = sensor and sensor.frameCount or 0
        platform.mounts[index].frame = 0
    end
    self:refreshMenu(platform)
    self:message(platform, "Film returned, film restocked")
    if self.options.reveal == "instant" then return count end
    self:developFilm(platform, film, count, opts.force)
    return count
end

--- takeoff (RUNWAY_TAKEOFF and TAKEOFF): loadout check, then announces the recon flight to the coalition once
--- per flight
---@param platform Platform
function Goldeneye:onTakeoff(platform)
    self:checkLoadout(platform)
    if not platform.payload or platform.flightAnnounced then return end
    platform.flightAnnounced = true
    local ok, pilot = pcall(platform.unit.getPlayerName, platform.unit)
    self:message(platform, string.format("Recon flight started: %s (%s), %s", ok and pilot or platform.unitName,
        platform.unitType, platform.payload.name), 10, "coalition")
end

--- landing: returns the film automatically with options.autoReturnFilm; otherwise the film stays on board
---@param platform Platform
function Goldeneye:onLanded(platform)
    if not self.options.autoReturnFilm or not self:hasFilmToReturn(platform) then return end
    -- the aircraft is still rolling at touchdown: retry while it is on the ground with film on board
    -- (taxiing to the parking spot can take minutes)
    local function attempt(_, time)
        if not self.isRunning or self.platforms[platform.groupId] ~= platform or not self:platformPresent(platform) or platform.unit:inAir() then return nil end
        if not self:hasFilmToReturn(platform) then return nil end
        if self:returnFilm(platform, { silent = true }) then return nil end
        return time + 5
    end
    timer.scheduleFunction(attempt, nil, timer.getTime() + 5)
end

------------------------------------------------------------------------------
-- film development: optional film lab, then options.developmentTime

local function distance2D(a, b)
    local dx, dz = a.x - b.x, a.z - b.z
    return math.sqrt(dx * dx + dz * dz)
end

local function startsWith(text, prefix)
    return string.sub(string.lower(text), 1, #prefix) == string.lower(prefix)
end

--- message to the crew that returned a film (while its group exists) and to the log
function Goldeneye:developmentMessage(job, text, to)
    self:sendMessage(job.platform, job.groupId, job.coalition, text, 15, to)
end

--- hands a returned film over: development is slower when the mission set up film labs (options.filmLab)
--- and none is alive within options.filmLabDistance of the aircraft
---@param immediate? boolean markers at once (tests)
function Goldeneye:developFilm(platform, film, count, immediate)
    ---@type Development
    local job = {
        coalition = platform.coalition, film = film, count = count, platform = platform.unitName,
        groupId = platform.groupId, pilot = platform.isPlayer and platform.unit:getPlayerName() or nil,
        point = platform.unit:getPoint(), state = "developing",
    }
    if immediate then return self:finishDevelopment(job) end
    self.developments[#self.developments + 1] = job
    local lab = self.options.filmLab ~= "" and self:findFilmLab(job) or nil
    local slow = self.options.filmLab ~= "" and not lab
    if slow and self.options.developmentTime > 0 then
        self:developmentMessage(job, string.format("No film lab within %.1f km, development delayed",
            self.options.filmLabDistance / 1000))
    end
    -- with a development time, a film transport brings the film to the lab first; development starts there
    if lab and self.options.filmTransport ~= "" and self.options.developmentTime > 0 then
        job.state = "transport"
        local ok, sent = pcall(self.sendFilmTransport, self, lab, job)
        if ok and sent then return end
        if not ok then self:error("Film transport: " .. tostring(sent)) end
    end
    self:startDevelopment(job, slow)
end

--- spawns a vehicle (options.filmTransport) at the film lab that drives to the aircraft, waits
--- options.filmTransportWait seconds and drives back; at the lab it is removed and development starts.
--- When it is stuck or lost, development starts anyway once the expected trip plus options.filmTransportTimeout
--- is over.
---@param lab CoalitionObject film lab (unit or static)
---@param job Development the returned film (aircraft position, crew for the messages)
---@return boolean sent false when the vehicle could not be spawned
function Goldeneye:sendFilmTransport(lab, job)
    local target = job.point
    local labPoint = lab:getPoint()
    local dx, dz = target.x - labPoint.x, target.z - labPoint.z
    local length = math.max(math.sqrt(dx * dx + dz * dz), 1)
    local ux, uz = dx / length, dz / length
    -- start 15 m from the lab towards the aircraft, stop 20 m before the aircraft
    local start = { x = labPoint.x + ux * 15, y = labPoint.z + uz * 15 }
    local stop = { x = target.x - ux * 20, y = target.z - uz * 20 }
    -- unique name: after a reload the count starts again while earlier transports may still drive
    local name
    repeat
        self.filmTransportCount = self.filmTransportCount + 1
        name = "Goldeneye Film Transport " .. self.filmTransportCount
    until not Group.getByName(name)
    local group = coalition.addGroup(lab:getCountry(), Group.Category.GROUND, {
        name = name, task = "Ground Nothing",
        units = { { name = name, type = self.options.filmTransport, x = start.x, y = start.y,
            heading = math.atan2(uz, ux), skill = "Average" } },
        route = { points = {} },
    })
    if not group then
        self:error("Film transport: cannot spawn " .. self.options.filmTransport)
        return false
    end
    self:developmentMessage(job, "Film transport on the way")
    local speed = 30 / 3.6
    -- stuck or lost: development starts after the expected drive out and back plus the wait, plus a margin
    local timeout = 2 * length / speed + self.options.filmTransportWait + self.options.filmTransportTimeout
    local function drive(to)
        local unit = group:isExist() and group:getUnit(1)
        if not unit then return end
        local p = unit:getPoint()
        group:getController():setTask({ id = "Mission", params = { route = { points = {
            { x = p.x, y = p.z, speed = speed, action = "Off Road", type = "Turning Point" },
            { x = to.x, y = to.y, speed = speed, action = "Off Road", type = "Turning Point" },
        } } } })
    end
    local spawned = timer.getTime()
    local state = { leg = "out", moved = false, still = 0, waitUntil = nil }
    local function remove()
        if group:isExist() then group:destroy() end
    end
    -- the film reaches the lab once: on arrival, or when the transport is stuck or lost
    local delivered = false
    ---@param late? boolean timeout: no "Film at the lab"
    local function deliver(late)
        if delivered then return end
        delivered = true
        if not late then self:developmentMessage(job, "Film at the lab") end
        self:startDevelopment(job, false)
    end
    -- arrived: standing still for 4 s after having moved (DCS stops a few meters off the point)
    local function arrived(unit)
        local v = unit:getVelocity()
        local moving = math.sqrt(v.x * v.x + v.z * v.z) > 1
        if moving then state.moved, state.still = true, 0 elseif state.moved then state.still = state.still + 2 end
        return state.moved and state.still >= 4
    end
    timer.scheduleFunction(function(_, time)
        if not self.isRunning then
            remove()
            return nil
        end
        local unit = group:isExist() and group:getUnit(1)
        if time - spawned > timeout then
            -- stuck or lost: development starts anyway, without "Film at the lab"
            remove()
            deliver(true)
            return nil
        end
        if not unit then return time + 2 end -- destroyed: the film waits for the timeout
        if state.leg == "out" then
            if arrived(unit) then state.leg, state.waitUntil = "wait", time + self.options.filmTransportWait end
        elseif state.leg == "wait" then
            if time >= state.waitUntil then
                state.leg, state.moved, state.still = "back", false, 0
                self:developmentMessage(job, "Film picked up")
                drive(start)
            end
        elseif arrived(unit) then
            remove()
            deliver()
            return nil
        end
        return time + 2
    end, nil, spawned + 2)
    -- tasks on a fresh group need a moment (dcs-sse: wait 1 s after addGroup)
    timer.scheduleFunction(function() drive(stop) end, nil, spawned + 1)
    return true
end

--- nearest living film lab (unit or static of the job's coalition whose name starts with options.filmLab)
--- within options.filmLabDistance of the aircraft (several per map are fine)
---@return Object|nil
function Goldeneye:findFilmLab(job)
    local prefix = self.options.filmLab
    local best, bestDistance = nil, self.options.filmLabDistance
    local function consider(object)
        if object and object:isExist() and startsWith(object:getName(), prefix) then
            local ok, life = pcall(object.getLife, object)
            if ok and life and life > 0 then
                local d = distance2D(object:getPoint(), job.point)
                if d <= bestDistance then best, bestDistance = object, d end
            end
        end
    end
    for _, group in ipairs(coalition.getGroups(job.coalition, Group.Category.GROUND) or {}) do
        for _, unit in ipairs(group:getUnits() or {}) do consider(unit) end
    end
    for _, static in ipairs(coalition.getStaticObjects(job.coalition) or {}) do consider(static) end
    return best
end

--- starts the development timer (options.developmentTime, times slowDevelopmentFactor when slow)
function Goldeneye:startDevelopment(job, slow)
    local seconds = self.options.developmentTime * (slow and self.options.slowDevelopmentFactor or 1)
    if seconds <= 0 then return self:finishDevelopment(job) end
    job.state = "developing"
    job.doneTime = timer.getTime() + seconds
    self:developmentMessage(job, string.format("Film in development, intel in %d:%02d",
        math.floor(seconds / 60), math.floor(seconds % 60)))
    timer.scheduleFunction(function()
        if self.isRunning then self:finishDevelopment(job) end
    end, nil, job.doneTime)
    self:progressMessages("Film development", job.doneTime, function(text) self:developmentMessage(job, text) end,
        function()
            for _, candidate in ipairs(self.developments) do
                if candidate == job then return true end
            end
            return false
        end)
end

--- "<label>: N min left" every minute until doneTime, for waits longer than a minute
---@param label string
---@param doneTime number model time when the wait ends
---@param send fun(text: string)
---@param active fun(): boolean false stops the messages (cancelled)
function Goldeneye:progressMessages(label, doneTime, send, active)
    local function tick()
        local left = doneTime - timer.getTime()
        if left < 30 or not self.isRunning or not active() then return nil end
        send(string.format("%s: %d min left", label, math.ceil(left / 60 - 0.01)))
        return timer.getTime() + 60
    end
    if doneTime - timer.getTime() > 60 then timer.scheduleFunction(tick, nil, timer.getTime() + 60) end
end

--- develops a film: its detections become intel of the coalition
function Goldeneye:finishDevelopment(job)
    for index, candidate in ipairs(self.developments) do
        if candidate == job then table.remove(self.developments, index) break end
    end
    for _, detection in pairs(job.film) do
        self:reveal(job.coalition, detection)
    end
    if job.count > 0 then
        self:developmentMessage(job, string.format("Recon %s: film developed, intel on %d objects",
            job.pilot or job.platform, job.count), "coalition")
    else
        self:developmentMessage(job, "Film developed, no intel")
    end
end

--- removes all markers of a coalition (nil: all)
function Goldeneye:clearIntel(side)
    for groupSide, groups in pairs(self.groups) do
        if side == nil or side == groupSide then
            for _, group in pairs(groups) do self:removeMarker(group) end
            self.groups[groupSide] = {}
        end
    end
    for intelSide in pairs(self.intel) do
        if side == nil or side == intelSide then self.intel[intelSide] = {} end
    end
end

--- for other scripts: removes the marker and the intel of a DCS group, or of the static marker that
--- contains the static with this name (e.g. after a campaign script moved or respawned the group)
---@param name string DCS group name, or static object name
---@return boolean removed
function Goldeneye:removeMarkers(name)
    local removed = false
    for side, groups in pairs(self.groups) do
        -- a DCS group can have several markers ("G:name", "G:name#2", ...)
        local matches = {}
        local staticKey = Object.Category.STATIC .. ":" .. name
        for key, candidate in pairs(groups) do
            if key == "G:" .. name or string.sub(key, 1, #name + 3) == "G:" .. name .. "#"
                or candidate.members[staticKey] then
                matches[#matches + 1] = candidate
            end
        end
        for _, group in ipairs(matches) do
            self:removeMarker(group)
            for member in pairs(group.members) do
                if self.intel[side] then self.intel[side][member] = nil end
            end
            groups[group.key] = nil
            removed = true
        end
    end
    return removed
end

--- counters with derived values (active markers, average and maximum scan time in ms)
function Goldeneye:getStats()
    local s = self.stats
    local intel = 0
    for _, entries in pairs(self.intel) do
        for _ in pairs(entries) do intel = intel + 1 end
    end
    return {
        frames = s.frames,
        scans = s.scans,
        candidates = s.candidates,
        detections = s.detections,
        intel = intel,
        markersCreated = s.markersCreated,
        markersRemoved = s.markersRemoved,
        markersActive = s.markersCreated - s.markersRemoved,
        markerQueue = #self.markerQueue,
        markerQueueMax = s.markerQueueMax,
        scanMsAvg = s.scans > 0 and s.scanSeconds * 1000 / s.scans or 0,
        scanMsMax = s.scanSecondsMax * 1000,
        candidatesPerScan = s.scans > 0 and s.candidates / s.scans or 0,
        slowScans = s.slowScans,
        tickMsMax = s.tickSecondsMax * 1000,
        ticksOverBudget = s.ticksOverBudget,
        framesLate = s.framesLate,
        lateMsMax = s.lateSecondsMax * 1000,
        framesSkipped = s.framesSkipped,
    }
end

--- debug status of the scheduler and markers, as a message
function Goldeneye:showPerformance(platform)
    local s = self:getStats()
    local text = string.format(
        "scans %d, %.0f candidates/scan, scan avg %.2f ms max %.1f ms, slow %d\n" ..
        "tick max %.1f ms, over budget %d, late frames %d (max %.0f ms), skipped %d\n" ..
        "intel %d, markers %d active, queue %d (max %d)",
        s.scans, s.candidatesPerScan, s.scanMsAvg, s.scanMsMax, s.slowScans,
        s.tickMsMax, s.ticksOverBudget, s.framesLate, s.lateMsMax, s.framesSkipped,
        s.intel, s.markersActive, s.markerQueue, s.markerQueueMax)
    self:log("Performance\n" .. text, 20)
end

------------------------------------------------------------------------------
-- F10 menu: one root per group, created once so its position stays stable; children are rebuilt

--- adds entries to a submenu, at most 9 per page; further entries go to a "More" submenu on F10
--- (DCS uses F11 for the previous menu and F12 for exit)
---@param entries table[] { text, fn, ... arguments }
local function addPaged(groupId, parent, entries)
    local page, count = parent, 0
    for _, entry in ipairs(entries) do
        if count == 9 then
            page = missionCommands.addSubMenuForGroup(groupId, "More", page)
            count = 0
        end
        missionCommands.addCommandForGroup(groupId, entry[1], page, entry[2], entry[3], entry[4], entry[5])
        count = count + 1
    end
end

--- removes the payload and cancels a running payload request (recording stops; objects already on film stay on board)
---@param platform Platform
---@param text? string message to the crew
function Goldeneye:removePayload(platform, text)
    for index in ipairs(platform.mounts) do
        self:setRecording(platform, index, false, true)
    end
    platform.mounting = nil
    platform.payload = nil
    platform.mounts = {}
    self:message(platform, text or "Payload removed")
    self:refreshMenu(platform)
end

--- true while any mount of the platform (or of one station) records
---@param platform Platform
---@param station? number station index; nil: all mounts
function Goldeneye:isRecording(platform, station)
    for index, state in ipairs(platform.mounts) do
        if state.recording and (station == nil or platform.payload.mounts[index].station == station) then return true end
    end
    return false
end

--- REC switch for all mounts or one station: starts the mounts that have film, or stops them when any records
---@param platform Platform
---@param on? boolean nil: toggle
---@param station? number station index; nil: all mounts
function Goldeneye:setAllRecording(platform, on, station)
    if not platform.payload then
        self:message(platform, "Select a payload first")
        return
    end
    if on == nil then on = not self:isRecording(platform, station) end
    local parts = {}
    for index, mount in ipairs(platform.payload.mounts) do
        local state = platform.mounts[index]
        if station == nil or mount.station == station then
            if on and state.framesLeft <= 0 then
                parts[#parts + 1] = mount.sensor .. " no film"
            elseif on or state.recording then
                -- REC OFF lists only the cameras that were recording
                self:setRecording(platform, index, on, true)
                parts[#parts + 1] = string.format("%s %d", mount.sensor, state.framesLeft)
            end
        end
    end
    local label = station and (" " .. platform.payload.stationNames[station]) or ""
    self:message(platform, string.format("REC %s%s: %s", on and "ON" or "OFF", label, table.concat(parts, ", ")))
    self:refreshMenu(platform)
end

--- REC switch of one station (menu entry "REC ON/OFF <station>")
function Goldeneye:toggleStation(platform, station)
    self:setAllRecording(platform, nil, station)
end

--- what the menu shows; the menu is rebuilt when this changes (menu check every 2 s, and after actions)
---@param platform Platform
---@return table state { inAir, select, ret, key } key: text of all of them plus payload and recording flags
function Goldeneye:menuConditions(platform)
    local present = self:platformPresent(platform)
    local state = {
        inAir = present and platform.unit:inAir() or false,
        select = present and self:selectPayloadBlocker(platform) == nil,
        ret = present and self:hasFilmToReturn(platform) and self:returnFilmBlocker(platform) == nil,
    }
    local parts = { tostring(state.inAir), tostring(state.select), tostring(state.ret),
        platform.payload and platform.payload.name or "-" }
    for _, mountState in ipairs(platform.mounts) do parts[#parts + 1] = mountState.recording and "1" or "0" end
    state.key = table.concat(parts, "|")
    return state
end

--- menu check: rebuilds a player's menu when what it shows changed (landed, stopped near a base, film used, ...)
function Goldeneye:checkMenus()
    for _, platform in pairs(self.platforms) do
        if platform.isPlayer and platform.menu and self:menuConditions(platform).key ~= platform.menu.key then
            self:refreshMenu(platform)
        end
    end
end

--- rebuild the F10 menu of a platform; shows only what works now, the REC entries first so their F-keys stay fixed:
--- in the air (or with recordAnywhere) with a payload: REC ON/OFF (all), Cameras..., REC ON/OFF <station> (2-4 stations);
--- then Select payload... (when allowed), Return film (film on board and allowed), Debug... (option debug)
---@param platform Platform
function Goldeneye:refreshMenu(platform)
    if not platform.isPlayer and not self.options.debug then return end
    local groupId = platform.groupId
    if not platform.menu then
        platform.menu = { root = missionCommands.addSubMenuForGroup(groupId, self.mainmenu, nil), items = {} }
    end
    for _, item in ipairs(platform.menu.items) do
        missionCommands.removeItemForGroup(groupId, item)
    end
    local items, root = {}, platform.menu.root
    platform.menu.items = items
    local conditions = self:menuConditions(platform)
    platform.menu.key = conditions.key
    local payload = platform.payload

    -- on the ground only while something records (REC OFF after landing), or with recordAnywhere
    if payload and (conditions.inAir or self.options.recordAnywhere or self:isRecording(platform)) then
        items[#items + 1] = missionCommands.addCommandForGroup(groupId,
            self:isRecording(platform) and "REC OFF" or "REC ON", root, self.setAllRecording, self, platform)
        local cameraMenu = missionCommands.addSubMenuForGroup(groupId, "Cameras", root)
        items[#items + 1] = cameraMenu
        local cameras = {}
        for index, mount in ipairs(payload.mounts) do
            local state = platform.mounts[index]
            -- no frame count here: the menu is not rebuilt per frame (the film counter messages show it)
            cameras[#cameras + 1] = { string.format("%s %s", state.recording and "REC OFF" or "REC ON",
                mount.name or mount.sensor), self.toggleRecording, self, platform, index }
        end
        addPaged(groupId, cameraMenu, cameras)
        if #payload.stationNames > 1 then
            for station, stationName in ipairs(payload.stationNames) do
                items[#items + 1] = missionCommands.addCommandForGroup(groupId, string.format("%s %s",
                    self:isRecording(platform, station) and "REC OFF" or "REC ON", stationName), root,
                    self.toggleStation, self, platform, station)
            end
        end
    end

    if conditions.select then
        local aircraft = self.aircraft[platform.unitType]
        local payloadMenu = missionCommands.addSubMenuForGroup(groupId, "Select payload", root)
        items[#items + 1] = payloadMenu
        local payloads = {}
        for _, candidate in ipairs(aircraft and aircraft.payloads or {}) do
            payloads[#payloads + 1] = { candidate.name, self.selectPayload, self, platform, candidate }
        end
        if payload then payloads[#payloads + 1] = { "Remove payload", self.selectPayload, self, platform, false } end
        addPaged(groupId, payloadMenu, payloads)
    end

    if conditions.ret then
        items[#items + 1] = missionCommands.addCommandForGroup(groupId, "Return film", root,
            function() self:returnFilm(platform, { sound = true }) end)
    end

    if self.options.debug then
        local debugMenu = missionCommands.addSubMenuForGroup(groupId, "Debug", root)
        items[#items + 1] = debugMenu
        missionCommands.addCommandForGroup(groupId, "Status", debugMenu, self.showStatus, self, platform)
        missionCommands.addCommandForGroup(groupId, "Toggle smoke on detections", debugMenu, self.toggleSmoke, self, platform)
        missionCommands.addCommandForGroup(groupId, "Performance", debugMenu, self.showPerformance, self, platform)
        missionCommands.addCommandForGroup(groupId, "Clear markers", debugMenu, self.clearIntel, self, platform.coalition)
        missionCommands.addCommandForGroup(groupId, "Save intel", debugMenu, function() self:saveIntel() end)
        missionCommands.addCommandForGroup(groupId, "Load intel", debugMenu, function() self:loadIntel() end)
        if payload then
            local camView = missionCommands.addSubMenuForGroup(groupId, "Camera view (SP)", debugMenu)
            local views = {}
            for index, mount in ipairs(payload.mounts) do
                views[#views + 1] = { "View " .. (mount.name or mount.sensor), self.camViewToggle, self, platform, index }
            end
            addPaged(groupId, camView, views)
            local capture = missionCommands.addSubMenuForGroup(groupId, "Capture pose (SP)", debugMenu)
            local poses = {}
            for index, mount in ipairs(payload.mounts) do
                poses[#poses + 1] = { "Capture " .. (mount.name or mount.sensor), self.camCapturePosition, self, platform, index }
            end
            addPaged(groupId, capture, poses)
        end
    end
end

--- status message for the crew
function Goldeneye:showStatus(platform)
    local lines = { "Status " .. platform.unitName, "Payload: " .. (platform.payload and platform.payload.name or "none") }
    for index, state in ipairs(platform.mounts) do
        lines[#lines + 1] = string.format("%s: %s, %d frames taken, %d left", platform.payload.mounts[index].sensor,
            state.recording and "REC" or "off", state.frame, state.framesLeft)
    end
    local pending = 0
    for _ in pairs(platform.pending) do pending = pending + 1 end
    lines[#lines + 1] = string.format("Objects on film: %d (realism %s, reveal %s)", pending, self.options.realism, self.options.reveal)
    for _, job in ipairs(self.developments) do
        if job.platform == platform.unitName then
            local left = job.doneTime and math.max(0, job.doneTime - timer.getTime())
            lines[#lines + 1] = string.format("Film with %d objects: %s%s", job.count, job.state,
                left and string.format(", %d:%02d left", math.floor(left / 60), math.floor(left % 60)) or "")
        end
    end
    self:log(table.concat(lines, "\n"), 15)
end

------------------------------------------------------------------------------
-- camera view debug (SP only: drives the local camera through the GUI state)

function Goldeneye:camViewToggle(platform, mountIndex)
    if self.activeCamViewMount == mountIndex then
        self:camReset()
        return
    end
    self.activeCamViewMount = mountIndex
    net.dostring_in("gui", "Export.LoSetCommand(1708)")
    -- the free camera accepts a position only from the next frame on
    timer.scheduleFunction(function() self:camViewLoop(platform) end, nil, timer.getTime() + 0.05)
end

function Goldeneye:camReset()
    net.dostring_in("gui", "Export.LoSetCommand(7);Export.LoSetCommand(36)")
    self.activeCamViewMount = 0
end

function Goldeneye:camViewLoop(platform)
    -- debug, SP: stops when Goldeneye stopped, the platform is gone, or the mount was removed
    local mount = platform.payload and platform.payload.mounts[self.activeCamViewMount]
    if self.activeCamViewMount == 0 or not mount or not self.isRunning
        or self.platforms[platform.groupId] ~= platform or not self:platformPresent(platform) then
        self.activeCamViewMount = 0
        return
    end
    local sensor = self.sensors[mount.sensor]
    local B = self:sensorPose(platform, mount)
    local code = string.format("Export.LoSetCameraPosition({p={x=%f,y=%f,z=%f},x={x=%f,y=%f,z=%f},y={x=%f,y=%f,z=%f},z={x=%f,y=%f,z=%f}});DCS.setCurrentFOV(%f)",
        B.p.x, B.p.y, B.p.z, B.x.x, B.x.y, B.x.z, B.y.x, B.y.y, B.y.z, B.z.x, B.z.y, B.z.z, math.min(sensor.horizFOV, 120))
    net.dostring_in("gui", code)
    timer.scheduleFunction(function() self:camViewLoop(platform) end, nil, timer.getTime() + 0.02)
end

--- captures the current camera as an aircraft-local sensor mount pose
function Goldeneye:camCapturePosition(platform, mountIndex)
    local cameraJson = net.dostring_in("gui", "return net.lua2json(Export.LoGetCameraPosition())")
    if not cameraJson then
        self:error("Could not read camera position")
        return
    end
    local camera = net.json2lua(cameraJson)
    local aircraft = platform.unit:getPosition()
    local position, orientation = self:relativePosition(aircraft, camera)
    local reconstructed = self:transformPosition(aircraft, position, orientation)
    local positionError, orientationError = self:positionErrors(camera, reconstructed)
    local mount = platform.payload.mounts[mountIndex]
    mount.position = position
    mount.orientation = orientation
    self:log(string.format(
        "Captured %s\nposition = { x = %.6f, y = %.6f, z = %.6f }, yaw = %.6f, pitch = %.6f, roll = %.6f\nRound-trip error: %.9f m, %.9f deg",
        mount.name or mount.sensor, position.x, position.y, position.z,
        orientation.yaw, orientation.pitch, orientation.roll,
        positionError, orientationError), 30)
end

------------------------------------------------------------------------------
-- math

--- converts a rotation matrix to yaw, pitch, roll in degrees
function Goldeneye:rotationMatrixToEuler(p)
    local pitch = math.atan2(p.x.y, math.sqrt(p.x.z * p.x.z + p.x.x * p.x.x))
    local yaw = math.atan2(p.x.z, p.x.x)
    local roll = math.atan2(p.z.y, p.y.y)
    return math.deg(yaw), math.deg(pitch), math.deg(roll)
end

--- rotates two vectors a and b around their shared perpendicular axis by the specified angle
--- yaw:   applyRotation(x, z, angle) - rotates around y axis
--- pitch: applyRotation(x, y, angle) - rotates around z axis
--- roll:  applyRotation(z, y, angle) - rotates around x axis
function Goldeneye:applyRotation(a, b, angle)
    local cos_angle, sin_angle = math.cos(angle), math.sin(angle)
    local ax, ay, az, bx, by, bz = a.x, a.y, a.z, b.x, b.y, b.z
    a.x, a.y, a.z = cos_angle * ax + sin_angle * bx, cos_angle * ay + sin_angle * by, cos_angle * az + sin_angle * bz
    b.x, b.y, b.z = cos_angle * bx - sin_angle * ax, cos_angle * by - sin_angle * ay, cos_angle * bz - sin_angle * az
end

local function localVector(reference, vector)
    return { x = dot(reference.x, vector), y = dot(reference.y, vector), z = dot(reference.z, vector) }
end

--- transforms an aircraft-local mount pose into world coordinates
function Goldeneye:transformPosition(reference, position, orientation)
    local result = {
        p = {
            x = reference.p.x + position.x * reference.x.x + position.y * reference.y.x + position.z * reference.z.x,
            y = reference.p.y + position.x * reference.x.y + position.y * reference.y.y + position.z * reference.z.y,
            z = reference.p.z + position.x * reference.x.z + position.y * reference.y.z + position.z * reference.z.z,
        },
        x = { x = reference.x.x, y = reference.x.y, z = reference.x.z },
        y = { x = reference.y.x, y = reference.y.y, z = reference.y.z },
        z = { x = reference.z.x, y = reference.z.y, z = reference.z.z },
    }
    self:applyRotation(result.x, result.z, math.rad(orientation.yaw or 0))
    self:applyRotation(result.x, result.y, math.rad(orientation.pitch or 0))
    self:applyRotation(result.z, result.y, math.rad(orientation.roll or 0))
    return result
end

--- transforms a world pose into aircraft-local position and yaw/pitch/roll
function Goldeneye:relativePosition(reference, target)
    local offset = { x = target.p.x - reference.p.x, y = target.p.y - reference.p.y, z = target.p.z - reference.p.z }
    local relative = {
        p = localVector(reference, offset),
        x = localVector(reference, target.x),
        y = localVector(reference, target.y),
        z = localVector(reference, target.z),
    }
    local yaw, pitch, roll = self:rotationMatrixToEuler(relative)
    return relative.p, { yaw = yaw, pitch = pitch, roll = roll }
end

--- returns position error in meters and maximum axis error in degrees
function Goldeneye:positionErrors(expected, actual)
    local dx, dy, dz = expected.p.x - actual.p.x, expected.p.y - actual.p.y, expected.p.z - actual.p.z
    local orientationError = 0
    for _, axis in ipairs({ "x", "y", "z" }) do
        local cosine = dot(expected[axis], actual[axis])
            / (math.sqrt(dot(expected[axis], expected[axis])) * math.sqrt(dot(actual[axis], actual[axis])))
        orientationError = math.max(orientationError, math.deg(math.acos(math.max(-1, math.min(1, cosine)))))
    end
    return math.sqrt(dx * dx + dy * dy + dz * dz), orientationError
end

------------------------------------------------------------------------------
-- persistence (needs io and lfs: desanitized MissionScripting.lua)

function Goldeneye:intelPath()
    local missionName = net.dostring_in("server", "return DCS.getMissionName()") or "mission"
    return lfs.writedir() .. "goldeneye-intel-" .. missionName .. ".json"
end

--- absolute path of an intel file; relative names are relative to Saved Games/DCS/
local function resolvePath(name)
    if string.match(name, "^%a:[/\\]") or string.match(name, "^[/\\]") then return name end
    return lfs.writedir() .. name
end

--- saves the intel of all coalitions as JSON
---@param path? string default: intelPath()
function Goldeneye:saveIntel(path)
    if not io or not lfs then
        self:error("Save needs io and lfs (desanitized mission scripting)")
        return
    end
    path = path and resolvePath(path) or self:intelPath()
    local file = io.open(path, "w+")
    if not file then
        self:error("Cannot write " .. path)
        return
    end
    local intel = {}
    for side, entries in pairs(self.intel) do
        intel[side] = {}
        for key, detection in pairs(entries) do
            local copy = {}
            for field, value in pairs(detection) do
                if field ~= "object" then copy[field] = value end
            end
            -- the marker number, so a follow-up mission keeps #N (exports refer to it)
            local group = detection.groupKey and self.groups[side] and self.groups[side][detection.groupKey]
            copy.markerNumber = group and group.number or nil
            intel[side][key] = copy
        end
    end
    file:write(net.lua2json({ theatre = env.mission.theatre, intel = intel }))
    file:close()
    self:log("Intel saved: " .. path)
    self:exportMarkers((string.gsub(path, "%.json$", "")))
end

--- the markers of a coalition for the exports, by marker number: number, name, marker text, lat/lon, details,
--- the member detections
---@param side number coalition
---@return table[] markers { number, name, text, lat, lon, details, members }
function Goldeneye:markerList(side)
    local known = self.intel[side] or {}
    local list = {}
    for key, group in pairs(self.groups[side] or {}) do
        local members = {}
        for member in pairs(group.members) do
            if known[member] then members[#members + 1] = known[member] end
        end
        if #members > 0 then
            local text, _, center, _, _, details = self:markerContent(members)
            local lat, lon = coord.LOtoLL(center)
            list[#list + 1] = { number = group.number or 0, name = (string.gsub(key, "^%a:", "")), text = text,
                lat = lat, lon = lon, details = details, members = members }
        end
    end
    table.sort(list, function(a, b) return a.number < b.number end)
    return list
end

--- writes the markers of each coalition as KML (e.g. for CombatFlite) and CSV (spreadsheets):
--- <base>-blue.kml/.csv and <base>-red.kml/.csv; the number is the #N of the F10 marker
---@param base string path without extension
function Goldeneye:exportMarkers(base)
    local function write(path, text)
        local file = io.open(path, "w+")
        if not file then return self:error("Cannot write " .. path) end
        file:write(text)
        file:close()
    end
    local function xml(text)
        return (string.gsub(text, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
    end
    local function csv(text)
        return '"' .. string.gsub(string.gsub(text, '"', '""'), "\n", " | ") .. '"'
    end
    for side in pairs(self.groups) do
        local base_ = string.format("%s-%s", base, side == coalition.side.BLUE and "blue" or "red")
        local kml, rows = {}, { "number,marker,type,status,latitude,longitude,error_m,dtg,sensor,pilot,aircraft" }
        for _, m in ipairs(self:markerList(side)) do
            local d = m.details
            -- KML description: marker text, then the details
            local description = string.format("%s\nDTG %s\nPosition error %d m\n%s, %s (%s)",
                m.text, d.dtg, d.error, d.sensor, d.pilot, d.aircraft)
            kml[#kml + 1] = string.format(
                "<Placemark><name>#%d %s</name><description>%s</description><Point><coordinates>%.6f,%.6f,0</coordinates></Point></Placemark>",
                m.number, xml(m.name), xml(description), m.lon, m.lat)
            -- CSV: one row per object, with its own position and observation
            for _, member in ipairs(m.members) do
                local lat, lon = coord.LOtoLL(member.point)
                rows[#rows + 1] = string.format("%d,%s,%s,%s,%.6f,%.6f,%d,%s,%s,%s,%s", m.number, csv(m.name),
                    csv(memberLabel(member) .. ((member.info == "high" or member.info == "elint") and "" or " (unidentified)")),
                    csv(member.status or ""), lat, lon, math.floor((member.error or 0) + 0.5),
                    csv(self:dtg(member.stamp)), csv(member.sensor or ""), csv(member.pilot or member.platform or ""),
                    csv(member.platformType or ""))
            end
        end
        write(base_ .. ".kml", '<?xml version="1.0" encoding="UTF-8"?>\n<kml xmlns="http://www.opengis.net/kml/2.2"><Document>\n'
            .. table.concat(kml, "\n") .. "\n</Document></kml>\n")
        write(base_ .. ".csv", table.concat(rows, "\n") .. "\n")
    end
end

--- loads intel from JSON; the mission time of each observation is derived from its saved stamp
---@param path? string default: intelPath()
---@param opts? { merge: boolean } merge: keep the current intel
function Goldeneye:loadIntel(path, opts)
    if not io or not lfs then
        self:error("Load needs io and lfs (desanitized mission scripting)")
        return
    end
    path = path and resolvePath(path) or self:intelPath()
    local file = io.open(path, "r")
    if not file then
        self:error("Intel file not found: " .. path)
        return
    end
    local data = net.json2lua(file:read("*a"))
    file:close()
    if data.theatre and data.theatre ~= env.mission.theatre then
        self:error("Intel file is for " .. tostring(data.theatre) .. ", not loaded: " .. path)
        return
    end
    if not (opts and opts.merge) then self:clearIntel() end
    local count = 0
    for side, entries in pairs(data.intel or {}) do
        local sideNumber = tonumber(side)
        for _, detection in pairs(sideNumber and entries or {}) do
            detection.time = detection.stamp - self:timestamp(0) -- negative: before this mission
            self:reveal(sideNumber --[[@as number]], detection)
            count = count + 1
        end
    end
    self:log(string.format("Intel loaded: %d objects from %s", count, path))
end

------------------------------------------------------------------------------

Goldeneye:start()
