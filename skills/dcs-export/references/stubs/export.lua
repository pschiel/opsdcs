---@meta
---@diagnostic disable: missing-fields
------------------------------------------------------------------------------
--- Environment: export
--- Used by: `Export.lua` scripts and `net.dostring_in("export", ...)`
---
--- Globals/modules: package, require, io, lfs, os, math, table, string
------------------------------------------------------------------------------

---@type table
package = {}

---@param module string
function require(module) end

---@type lfs
lfs = {}

---@type iolib
io = {}

---@type oslib
os = {}

------------------------------------------------------------------------------
--- Export globals
------------------------------------------------------------------------------

---@class ExportFMData
---@field pitch number
---@field roll number
---@field yaw number
---@field G_factor vec3
---@field acceleration vec3
---@field angular_acceleration vec3
---@field angular_speed vec3
---@field speed vec3
---@field master boolean True when this player controls the flight model in multiplayer multicrew.

---@class ExportVersionInfo
---@field ProductName string
---@field FileVersion number[]
---@field ProductVersion number[]

---vec3 and Position3: see ../dcs-sse/references/stubs/sse.lua.

---@class ExportWsType
---@field level1 number
---@field level2 number
---@field level3 number
---@field level4 number

---@class ExportObjectFlags
---@field RadarActive boolean
---@field Human boolean
---@field Jamming boolean
---@field IRJamming boolean
---@field Born boolean
---@field AI_ON boolean
---@field Invisible boolean
---@field Static boolean

---@class ExportObject
---@field Name string
---@field Type ExportWsType
---@field Country number
---@field Coalition string
---@field CoalitionID number
---@field LatLongAlt {Lat:number, Long:number, Alt:number}
---@field Heading number
---@field Pitch number
---@field Bank number
---@field Position vec3
---@field PositionAsMatrix Position3|nil broken from LoGetObjectById: the z component of each vector and of p is a copy of y; build the axes from Heading, Pitch, Bank and Position instead
---@field UnitName string|nil mission unit name; the player's unit reports its callsign instead (e.g. "New callsign")
---@field GroupName string|nil
---@field Flags ExportObjectFlags

---@class ExportEngineInfo
---@field RPM number[]
---@field Temperature number[]
---@field HydraulicPressure number[]
---@field FuelConsumption number[]
---@field EngineStart number[]|nil
---@field fuel_internal number
---@field fuel_external number

---@class ExportMechanism
---@field status number
---@field value number

---@class ExportMechGear
---@field status number
---@field value number gear extension 0..1
---@field nose {rod: number} rod = current draw arg 1
---@field main {left: {rod: number}, right: {rod: number}} rods = current draw args 6 (left) and 4 (right); an FM contact whose arg_amortizer is another argument leaves its rod unchanged

---@class ExportMechInfo
---@field gear ExportMechGear
---@field flaps ExportMechanism|nil
---@field speedbrakes ExportMechanism|nil
---@field refuelingboom ExportMechanism|nil
---@field airintake ExportMechanism|nil
---@field noseflap ExportMechanism|nil
---@field parachute ExportMechanism|nil
---@field wheelbrakes ExportMechanism|nil
---@field hook ExportMechanism|nil
---@field wing ExportMechanism|nil
---@field canopy ExportMechanism|nil
---@field controlsurfaces table|nil

---@class ExportPayloadStation
---@field container boolean
---@field weapon ExportWsType
---@field count number
---@field CLSID string|nil
---@field adapter ExportWsType|nil
---@field wstype ExportWsType|nil

---@class ExportPayload
---@field CurrentStation number
---@field Stations ExportPayloadStation[]
---@field Cannon {shells:number}

---@class ExportRouteWaypoint
---@field this_point_num number
---@field world_point vec3
---@field speed_req number
---@field estimated_time number
---@field next_point_num number
---@field point_action string

---@class ExportRoute
---@field goto_point ExportRouteWaypoint
---@field route ExportRouteWaypoint[]

---@class ExportTarget
---@field ID number
---@field type ExportWsType
---@field country number
---@field position Position3
---@field velocity vec3
---@field distance number
---@field convergence_velocity number
---@field mach number
---@field flags number

---@class ExportTWSEmitter
---@field ID number
---@field Type ExportWsType
---@field Power number
---@field Azimuth number
---@field Priority number
---@field SignalType string

---@class ExportTWSInfo
---@field Mode number
---@field Emitters ExportTWSEmitter[]

---@class ExportWingmanInfo
---@field wingmen_id number
---@field wingmen_position Position3
---@field current_target number
---@field ordered_target number
---@field current_task string
---@field ordered_task string

------------------------------------------------------------------------------
--- Functions shared with GUI/hooks: globals here, `Export.*` there (`../dcs-hooks/references/stubs/gui.lua`).
--- Both environments return the same results.
------------------------------------------------------------------------------

---@class ExportApi
local ExportApi = {}

--- Gets clickable elements (Misc)
---@return table
function ExportApi.GetClickableElements() end

--- Gets avDevice (Misc)
---@param id number
---@return table
function ExportApi.GetDevice(id) end

--- Gets ccIndicator (Misc)
---@param id number
---@return table
function ExportApi.GetIndicator(id) end

--- Creates a camera request for `LoForceCamera`. Test-build camera API (install `Scripts/Export.lua`: SFL build), not enabled in the public release: returns nil.
---@return table|nil
function ExportApi.LoCreateCameraRequest() end

--- Creates a camera request for a named user bookmark. Test-build camera API (install `Scripts/Export.lua`: SFL build), not enabled in the public release: returns nil.
---@param name string
---@return table|nil
function ExportApi.LoCreateUserBookmarkRequest(name) end

--- Forces the local camera with a camera request. Test-build camera API (install `Scripts/Export.lua`: SFL build), not enabled in the public release.
---@param request table
function ExportApi.LoForceCamera(request) end

--- geo to ll (Always)
---@param longitude_degrees number
---@param latitude_degrees number
---@return vec3
function ExportApi.LoGeoCoordinatesToLoCoordinates(longitude_degrees, latitude_degrees) end

--- Gets ADI pitch, bank and yaw (Ownship)
---@return number
---@return number
---@return number
function ExportApi.LoGetADIPitchBankYaw() end

--- Gets acceleration in G units (Ownship).
---@return vec3
function ExportApi.LoGetAccelerationUnits() end

--- Gets a draw argument value of the own object (Ownship)
---@param arg number Draw argument number.
---@return number
function ExportApi.LoGetAircraftDrawArgumentValue(arg) end

--- Gets altitude (Always)
---@param x number
---@param z number
---@return number
function ExportApi.LoGetAltitude(x, z) end

--- Gets altitude above ground level (Ownship)
---@return number
function ExportApi.LoGetAltitudeAboveGroundLevel() end

--- Gets altitude above sea level (Ownship)
---@return number
function ExportApi.LoGetAltitudeAboveSeaLevel() end

--- Gets angle of attack (Ownship)
---@return number
function ExportApi.LoGetAngleOfAttack() end

--- Gets angle of side slip (Ownship)
---@return number
function ExportApi.LoGetAngleOfSideSlip() end

--- Get angular velocity (Ownship)
---@return vec3
function ExportApi.LoGetAngularVelocity() end

--- Gets basic atmosphere pressure (Ownship)
---@return number
function ExportApi.LoGetBasicAtmospherePressure() end

--- Gets camera position (Ownship)
---@return Position3
function ExportApi.LoGetCameraPosition() end

--- Gets control-panel HSI values (Ownship).
---@return {ADF_raw:number, RMI_raw:number, Heading_raw:number, HeadingPointer:number, Course:number, BearingPointer:number, CourseDeviation:number}|nil
function ExportApi.LoGetControlPanel_HSI() end

--- Gets engine information (Ownship).
---@return ExportEngineInfo|nil
function ExportApi.LoGetEngineInfo() end

--- Gets F-15 TWS contacts (Sensor)
function ExportApi.LoGetF15_TWS_Contacts() end

--- Gets flight-model data (Ownship)
---@return ExportFMData|nil
function ExportApi.LoGetFMData() end

--- Gets glide deviation (Ownship)
---@return number
function ExportApi.LoGetGlideDeviation() end

--- Gets height above the surface including objects, in meters (Ownship)
---@return number
function ExportApi.LoGetHeightWithObjects() end

--- Heli FM data (Ownship)
---@return table
function ExportApi.LoGetHelicopterFMData() end

--- Returns true when the own object is in the air (Ownship)
---@return boolean
function ExportApi.LoGetInAir() end

--- Gets indicated air speed (Ownship)
---@return number
function ExportApi.LoGetIndicatedAirSpeed() end

--- Gets the local player as `{ host_id, name }`. Test-build camera API (install `Scripts/Export.lua`: SFL build), not enabled in the public release: returns nil.
---@return table|nil
function ExportApi.LoGetLocalPlayer() end

--- Gets locked target information (Sensor).
---@return ExportTarget[]
function ExportApi.LoGetLockedTargetInformation() end

--- Gets master caution panel states (Ownship).
---@return table<string, boolean>|nil
function ExportApi.LoGetMCPState() end

--- Gets Mach number (Ownship)
---@return number
function ExportApi.LoGetMachNumber() end

--- Gets magnetic yaw (Ownship)
---@return number
function ExportApi.LoGetMagneticYaw() end

--- Gets aircraft mechanization state (Ownship).
---@return ExportMechInfo|nil
function ExportApi.LoGetMechInfo() end

--- Returns mission start time (Always)
---@return number
function ExportApi.LoGetMissionStartTime() end

--- Returns current model time (Always)
---@return number
function ExportApi.LoGetModelTime() end

--- Returns the current model-time acceleration factor.
---@return number
function ExportApi.LoGetModelTimeAcceleration() end

--- Weapon Control System (Always)
---@param level1 number
---@param level2 number
---@param level3 number
---@param level4 number
---@return string
function ExportApi.LoGetNameByType(level1, level2, level3, level4) end

--- Gets aircraft navigation and automatic-control state (Ownship).
---@return {SystemMode:string[], Requirements:table, ACS:table}|nil
function ExportApi.LoGetNavigationInfo() end

--- Returns true when a multiplayer session is running.
---@return boolean
function ExportApi.LoGetNetIsRunning() end

--- Gets an exported object by world ID (Object).
---@param id number
---@return ExportObject|nil
function ExportApi.LoGetObjectById(id) end

--- Returns weapon stations and cannon state (Ownship).
---@return ExportPayload|nil
function ExportApi.LoGetPayloadInfo() end

--- Gets pilot name (Always)
---@return string
function ExportApi.LoGetPilotName() end

--- Gets player plane ID (Ownship)
---@return number
function ExportApi.LoGetPlayerPlaneId() end

--- Returns the active multicrew seat number, starting at zero (Ownship).
--- Requires ownship export permission.
---@return number
function ExportApi.LoGetPlayerSeat() end

--- Gets all players as `{ { host_id, name }, ... }`. Test-build camera API (install `Scripts/Export.lua`: SFL build), not enabled in the public release: returns nil.
---@return table[]|nil
function ExportApi.LoGetPlayers() end

--- Gets the ID of the player-controlled unit (air or ground)
---@return number
function ExportApi.LoGetPlayerUnitId() end

--- Gets the radar-altimeter reading (Ownship)
---@return number
function ExportApi.LoGetRadarAltimeter() end

--- Gets beacon lock states (Ownship).
---@return {airfield_near:boolean, airfield_far:boolean, course_deviation_beacon_lock:boolean, glideslope_deviation_beacon_lock:boolean}|nil
function ExportApi.LoGetRadioBeaconsStatus() end

--- Gets the active route (Ownship).
---@return ExportRoute|nil
function ExportApi.LoGetRoute() end

--- Gets the ownship object regardless of object-export restrictions.
---@return ExportObject|nil
function ExportApi.LoGetSelfData() end

function ExportApi.LoGetShakeAmplitude() end

--- Gets side deviation (Ownship)
---@return number
function ExportApi.LoGetSideDeviation() end

--- Sight system info (Sensor)
---@return table
function ExportApi.LoGetSightingSystemInfo() end

--- Gets slip ball position (Ownship)
---@return number
function ExportApi.LoGetSlipBallPosition() end

--- Gets remaining countermeasures (Ownship).
---@return {chaff:number, flare:number}|nil
function ExportApi.LoGetSnares() end

--- Gets threat-warning-system state (Sensor).
---@return ExportTWSInfo|nil
function ExportApi.LoGetTWSInfo() end

--- Gets current target information (Sensor).
---@return ExportTarget[]
function ExportApi.LoGetTargetInformation() end

--- Returns true during track replay.
---@return boolean
function ExportApi.LoGetTrackIsReading() end

--- Gets true air speed (Ownship)
---@return number
function ExportApi.LoGetTrueAirSpeed() end

--- Gets the user bookmarks of the current camera and unit type. Test-build camera API (install `Scripts/Export.lua`: SFL build), not enabled in the public release: returns nil.
---@return table|nil
function ExportApi.LoGetUserBookmarks() end

--- Get vector velocity (Ownship)
---@return vec3
function ExportApi.LoGetVectorVelocity() end

--- Get wind velocity (Ownship)
---@return vec3
function ExportApi.LoGetVectorWindVelocity() end

--- Gets executable product and version information (Always)
---@return ExportVersionInfo
function ExportApi.LoGetVersionInfo() end

--- Gets vertical velocity (Ownship)
---@return number
function ExportApi.LoGetVerticalVelocity() end

--- Gets wind at a world point, including wake turbulence. A table argument returns all zeros. Wind below 0.5 m/s returns exactly 0.
---@param x number
---@param y number
---@param z number
---@param is_radio_alt? boolean true: `y` is radar altitude and is converted to absolute altitude.
---@return number windX
---@return number windY
---@return number windZ
---@return number yUsed Absolute altitude used for `y`.
function ExportApi.LoGetWindAtPoint(x, y, z, is_radio_alt) end

--- Gets wingman states (Ownship).
---@return ExportWingmanInfo[]
function ExportApi.LoGetWingInfo() end

--- Gets wingman target positions (Sensor).
---@return vec3[]
function ExportApi.LoGetWingTargets() end

--- Gets world objects (Object)
---@param type? string Object category: `"units"` (default), `"ballistic"`, or `"airdromes"`.
---@return table<number, ExportObject>
function ExportApi.LoGetWorldObjects(type) end

--- Returns whether world-object export is allowed by current server settings.
---@return boolean
function ExportApi.LoIsObjectExportAllowed() end

--- Returns whether ownship export is allowed by current server settings.
---@return boolean
function ExportApi.LoIsOwnshipExportAllowed() end

--- Returns whether sensor export is allowed by current server settings.
---@return boolean
function ExportApi.LoIsSensorExportAllowed() end

--- ll to geo (Always)
---@param x number
---@param z number
---@return number
---@return number
function ExportApi.LoLoCoordinatesToGeoCoordinates(x, z) end

--- Sends a camera request to `hostId` (0: all other hosts). Test-build camera API (install `Scripts/Export.lua`: SFL build), not enabled in the public release.
---@param hostId number
---@param request table
function ExportApi.LoSendForceCamera(hostId, request) end

--- Allows camera requests from other hosts to move the local camera (default false). Test-build camera API (install `Scripts/Export.lua`: SFL build), not enabled in the public release.
---@param allowed boolean
function ExportApi.LoSetAllowRemoteForceCameraRequests(allowed) end

--- Set camera position (Ownship): world pose, applied in the next frame (LoGetCameraPosition reports it from then on)
---@param pos Position3|table
function ExportApi.LoSetCameraPosition(pos) end

--- Set command (Ownship)
---@param command number
---@param value? number Analog value, -1.0 to 1.0; omitted for discrete commands.
function ExportApi.LoSetCommand(command, value) end

--- Returns true while the simulation is in active pause (Always)
---@return boolean
function ExportApi.LoSimulationOnActivePause() end

--- Returns true while the simulation is paused (Always)
---@return boolean
function ExportApi.LoSimulationOnPause() end

GetClickableElements = ExportApi.GetClickableElements
GetDevice = ExportApi.GetDevice
GetIndicator = ExportApi.GetIndicator
LoCreateCameraRequest = ExportApi.LoCreateCameraRequest
LoCreateUserBookmarkRequest = ExportApi.LoCreateUserBookmarkRequest
LoForceCamera = ExportApi.LoForceCamera
LoGeoCoordinatesToLoCoordinates = ExportApi.LoGeoCoordinatesToLoCoordinates
LoGetADIPitchBankYaw = ExportApi.LoGetADIPitchBankYaw
LoGetAccelerationUnits = ExportApi.LoGetAccelerationUnits
LoGetAircraftDrawArgumentValue = ExportApi.LoGetAircraftDrawArgumentValue
LoGetAltitude = ExportApi.LoGetAltitude
LoGetAltitudeAboveGroundLevel = ExportApi.LoGetAltitudeAboveGroundLevel
LoGetAltitudeAboveSeaLevel = ExportApi.LoGetAltitudeAboveSeaLevel
LoGetAngleOfAttack = ExportApi.LoGetAngleOfAttack
LoGetAngleOfSideSlip = ExportApi.LoGetAngleOfSideSlip
LoGetAngularVelocity = ExportApi.LoGetAngularVelocity
LoGetBasicAtmospherePressure = ExportApi.LoGetBasicAtmospherePressure
LoGetCameraPosition = ExportApi.LoGetCameraPosition
LoGetControlPanel_HSI = ExportApi.LoGetControlPanel_HSI
LoGetEngineInfo = ExportApi.LoGetEngineInfo
LoGetF15_TWS_Contacts = ExportApi.LoGetF15_TWS_Contacts
LoGetFMData = ExportApi.LoGetFMData
LoGetGlideDeviation = ExportApi.LoGetGlideDeviation
LoGetHeightWithObjects = ExportApi.LoGetHeightWithObjects
LoGetHelicopterFMData = ExportApi.LoGetHelicopterFMData
LoGetInAir = ExportApi.LoGetInAir
LoGetIndicatedAirSpeed = ExportApi.LoGetIndicatedAirSpeed
LoGetLocalPlayer = ExportApi.LoGetLocalPlayer
LoGetLockedTargetInformation = ExportApi.LoGetLockedTargetInformation
LoGetMCPState = ExportApi.LoGetMCPState
LoGetMachNumber = ExportApi.LoGetMachNumber
LoGetMagneticYaw = ExportApi.LoGetMagneticYaw
LoGetMechInfo = ExportApi.LoGetMechInfo
LoGetMissionStartTime = ExportApi.LoGetMissionStartTime
LoGetModelTime = ExportApi.LoGetModelTime
LoGetModelTimeAcceleration = ExportApi.LoGetModelTimeAcceleration
LoGetNameByType = ExportApi.LoGetNameByType
LoGetNavigationInfo = ExportApi.LoGetNavigationInfo
LoGetNetIsRunning = ExportApi.LoGetNetIsRunning
LoGetObjectById = ExportApi.LoGetObjectById
LoGetPayloadInfo = ExportApi.LoGetPayloadInfo
LoGetPilotName = ExportApi.LoGetPilotName
LoGetPlayerPlaneId = ExportApi.LoGetPlayerPlaneId
LoGetPlayerSeat = ExportApi.LoGetPlayerSeat
LoGetPlayers = ExportApi.LoGetPlayers
LoGetPlayerUnitId = ExportApi.LoGetPlayerUnitId
LoGetRadarAltimeter = ExportApi.LoGetRadarAltimeter
LoGetRadioBeaconsStatus = ExportApi.LoGetRadioBeaconsStatus
LoGetRoute = ExportApi.LoGetRoute
LoGetSelfData = ExportApi.LoGetSelfData
LoGetShakeAmplitude = ExportApi.LoGetShakeAmplitude
LoGetSideDeviation = ExportApi.LoGetSideDeviation
LoGetSightingSystemInfo = ExportApi.LoGetSightingSystemInfo
LoGetSlipBallPosition = ExportApi.LoGetSlipBallPosition
LoGetSnares = ExportApi.LoGetSnares
LoGetTWSInfo = ExportApi.LoGetTWSInfo
LoGetTargetInformation = ExportApi.LoGetTargetInformation
LoGetTrackIsReading = ExportApi.LoGetTrackIsReading
LoGetTrueAirSpeed = ExportApi.LoGetTrueAirSpeed
LoGetUserBookmarks = ExportApi.LoGetUserBookmarks
LoGetVectorVelocity = ExportApi.LoGetVectorVelocity
LoGetVectorWindVelocity = ExportApi.LoGetVectorWindVelocity
LoGetVersionInfo = ExportApi.LoGetVersionInfo
LoGetVerticalVelocity = ExportApi.LoGetVerticalVelocity
LoGetWindAtPoint = ExportApi.LoGetWindAtPoint
LoGetWingInfo = ExportApi.LoGetWingInfo
LoGetWingTargets = ExportApi.LoGetWingTargets
LoGetWorldObjects = ExportApi.LoGetWorldObjects
LoIsObjectExportAllowed = ExportApi.LoIsObjectExportAllowed
LoIsOwnshipExportAllowed = ExportApi.LoIsOwnshipExportAllowed
LoIsSensorExportAllowed = ExportApi.LoIsSensorExportAllowed
LoLoCoordinatesToGeoCoordinates = ExportApi.LoLoCoordinatesToGeoCoordinates
LoSendForceCamera = ExportApi.LoSendForceCamera
LoSetAllowRemoteForceCameraRequests = ExportApi.LoSetAllowRemoteForceCameraRequests
LoSetCameraPosition = ExportApi.LoSetCameraPosition
LoSetCommand = ExportApi.LoSetCommand
LoSimulationOnActivePause = ExportApi.LoSimulationOnActivePause
LoSimulationOnPause = ExportApi.LoSimulationOnPause

------------------------------------------------------------------------------
--- Export-state globals not in GUI `Export` (the a_*/c_* trigger helpers also exist in cockpit states), and callbacks
------------------------------------------------------------------------------

--- Creates a coroutine activity with the specified index, start time, and period.
---@param index number
---@param tStart number
---@param tPeriod number
function LoCreateCoroutineActivity(index, tStart, tPeriod) end

--- Removes the shared texture identified by name.
---@param name string
function LoRemoveSharedTexture(name) end

--- Sets the shared texture identified by name.
---@param name string
function LoSetSharedTexture(name) end

--- Updates the shared texture identified by name.
---@param name string
function LoUpdateSharedTexture(name) end

--- Put your event code here and increase return value for the next event. if return value == t then the activity will be terminated
---@param t any
---@return any
function LuaExportActivityNextEvent(t) end

--- Works just after every simulation frame.
function LuaExportAfterNextFrame() end

--- Works just before every simulation frame.
function LuaExportBeforeNextFrame() end

--- Marks birth of the player's unit.
function LuaExportOnHumanStart() end

--- Marks death of the player's unit.
function LuaExportOnHumanStop() end

--- Works once just before mission start.
function LuaExportStart() end

--- Works once just after mission stop.
function LuaExportStop() end

--- Highlights a named cockpit element.
---@param id number Highlight ID.
---@param element string Cockpit element name.
---@param size number Highlight box size.
---@param plugin string Overlay name (add_plugin_systems); "" = host cockpit.
function a_cockpit_highlight(id, element, size, plugin) end

--- Highlights a named element on a cockpit indicator.
---@param id number Highlight ID.
---@param indicator number Indicator ID.
---@param element string Indicator element name.
---@param size number Highlight box size.
---@param plugin string Overlay name (add_plugin_systems); "" = host cockpit.
function a_cockpit_highlight_indication(id, indicator, element, size, plugin) end

--- Highlights a box at a cockpit-relative position.
---@param id number Highlight ID.
---@param x number Forward/aft position.
---@param y number Up/down position.
---@param z number Right/left position.
---@param sizeX number Box size on the X axis.
---@param sizeY number Box size on the Y axis.
---@param sizeZ number Box size on the Z axis.
function a_cockpit_highlight_position(id, x, y, z, sizeX, sizeY, sizeZ) end

--- Locks the player into a multicrew seat.
---@param number number Seat number.
function a_cockpit_lock_player_seat(number) end

--- Saves one cockpit parameter under another name.
---@param source string Source cockpit parameter name.
---@param destination string Destination parameter name.
function a_cockpit_param_save_as(source, destination) end

--- Performs a clickable cockpit action.
---@param device number Cockpit device ID.
---@param command number Clickable command ID.
---@param value number Command value.
---@param plugin string Overlay name (add_plugin_systems); "" = host cockpit.
function a_cockpit_perform_clickable_action(device, command, value, plugin) end

--- Stops playing the current cockpit actor.
function a_cockpit_pop_actor() end

--- Begins playing a cockpit actor.
---@param number number Actor number.
function a_cockpit_push_actor(number) end

--- Removes a cockpit highlight.
---@param id number Highlight ID.
function a_cockpit_remove_highlight(id) end

--- Unlocks the player's multicrew seat.
function a_cockpit_unlock_player_seat() end

--- Starts listening for a cockpit command and records matching input in a flag.
---@param command number Command ID.
---@param flag string Flag name or number represented as text.
---@param count number Required hit count.
---@param min number Minimum command value.
---@param max number Maximum command value.
---@param device number Cockpit device ID.
function a_start_listen_command(command, flag, count, min, max, device) end

--- Starts listening for a cockpit device event and sets a flag when it occurs.
---@param event string Device event name.
---@param flag string Flag name or number represented as text.
function a_start_listen_event(event, flag) end

--- Tests whether a player cockpit argument is within an inclusive range.
---@param argument number Cockpit argument number.
---@param min number Minimum argument value.
---@param max number Maximum argument value.
---@param plugin string Overlay name (add_plugin_systems); "" = host cockpit.
---@return boolean
function c_argument_in_range(argument, min, max, plugin) end

--- Tests whether a cockpit highlight is visible.
---@param id number Highlight ID.
---@return boolean
function c_cockpit_highlight_visible(id) end

--- Tests whether a cockpit parameter equals text.
---@param param string Cockpit parameter name.
---@param value string Expected text value.
---@return boolean
function c_cockpit_param_equal_to(param, value) end

--- Tests whether a cockpit parameter is within a numeric range.
---@param param string Cockpit parameter name.
---@param min number Minimum value.
---@param max number Maximum value.
---@return boolean
function c_cockpit_param_in_range(param, min, max) end

--- Tests whether two cockpit parameters are equal.
---@param param1 string First cockpit parameter name.
---@param param2 string Second cockpit parameter name.
---@return boolean
function c_cockpit_param_is_equal_to_another(param1, param2) end

--- Tests whether a cockpit indication element contains the expected text.
---@param id number Indicator ID.
---@param name string Indicator element name.
---@param value string Expected element text.
---@return boolean
function c_indication_txt_equal_to(id, name, value) end

--- Starts a user-response wait controlled by continue and back flags.
---@param flag string Continue flag name or number represented as text.
---@param flagBack string Back flag name or number represented as text.
function c_start_wait_for_user(flag, flagBack) end

--- Stops the current user-response wait.
function c_stop_wait_for_user() end

function dbg_print() end

--- Gets or creates a shared cockpit parameter handle.
---@param param string Parameter name.
---@return ParamHandle
function get_param_handle(param) end

--- Returns local cockpit parameters, including `BASE_SENSOR_*` base-sensor values, as newline-delimited `name:value` text.
---@return string
function list_cockpit_params() end

--- Returns the parsed text for a cockpit indicator, or an empty string when unavailable.
---@param indicator_id number Indicator ID.
---@return string
function list_indication(indicator_id) end

function show_param_handles_list(enable) end
