------------------------------------------------------------------------------
--- EXPORT ENV
--- used by Export.lua scripts and net.dostring_in("export", ..)
---
--- Available:
--- - package, require, io, lfs, os, math, table, string
--- - `LuaExport*`, `Lo*`, `Get*`
--- - net: available
------------------------------------------------------------------------------

--- @type table
package = {}

--- @param module string
function require(module) end

--- @type lfs
lfs = {}

--- @type io
io = {}

--- @type os
os = {}

------------------------------------------------------------------------------
--- Export globals
------------------------------------------------------------------------------

--- Gets clickable elements (Misc)
--- @return table
function GetClickableElements() end

--- Gets avDevice (Misc)
--- @param id number
--- @return table
function GetDevice(id) end

--- Gets ccIndicator (Misc)
--- @param id number
--- @return table
function GetIndicator(id) end

--- geo to ll (Always)
--- @param longitude_degrees number
--- @param latitude_degrees number
--- @return vec3
function LoGeoCoordinatesToLoCoordinates(longitude_degrees, latitude_degrees) end

--- Gets ADI pitch, bank and yaw (Ownship)
--- @return number
--- @return number
--- @return number
function LoGetADIPitchBankYaw() end

--- Gets acceleration units (Ownship)
--- @return table
function LoGetAccelerationUnits() end

function LoGetAircraftDrawArgumentValue() end

--- Gets altitude (Always)
--- @param x number
--- @param z number
--- @return number
function LoGetAltitude(x, z) end

--- Gets altitude above ground level (Ownship)
--- @return number
function LoGetAltitudeAboveGroundLevel() end

--- Gets altitude above sea level (Ownship)
--- @return number
function LoGetAltitudeAboveSeaLevel() end

--- Gets angle of attack (Ownship)
--- @return number
function LoGetAngleOfAttack() end

function LoGetAngleOfSideSlip() end

--- Get angular velocity (Ownship)
--- @return vec3
function LoGetAngularVelocity() end

--- Gets basic atmosphere pressure (Ownship)
--- @return number
function LoGetBasicAtmospherePressure() end

--- Gets camera position (Ownship)
--- @return Position3
function LoGetCameraPosition() end

--- Gets control panel HSI (Ownship)
--- @return table
function LoGetControlPanel_HSI() end

--- Gets engine info (Ownship)
--- @return table
function LoGetEngineInfo() end

function LoGetF15_TWS_Contacts() end
function LoGetFMData() end

--- Gets glide deviation (Ownship)
--- @return number
function LoGetGlideDeviation() end

function LoGetHeightWithObjects() end

--- Heli FM data (Ownship)
--- @return table
function LoGetHelicopterFMData() end

function LoGetInAir() end

--- Gets indicated air speed (Ownship)
--- @return number
function LoGetIndicatedAirSpeed() end

--- Gets locked target information (Sensor)
--- @return table
function LoGetLockedTargetInformation() end

--- Gets MCP state (Ownship)
--- @return table
function LoGetMCPState() end

--- Gets Mach number (Ownship)
--- @return number
function LoGetMachNumber() end

--- Gets magnetic yaw (Ownship)
--- @return number
function LoGetMagneticYaw() end

--- Mechanization info (Ownship)
--- @return table
function LoGetMechInfo() end

--- Returns mission start time (Always)
--- @return number
function LoGetMissionStartTime() end

--- Returns current model time (Always)
--- @return number
function LoGetModelTime() end

--- Weapon Control System (Always)
--- @param level1 number
--- @param level2 number
--- @param level3 number
--- @param level4 number
--- @return string
function LoGetNameByType(level1, level2, level3, level4) end

--- Gets navigation info (Ownship)
--- @return table
function LoGetNavigationInfo() end

--- Gets object by id (Object)
--- @param id number
--- @return table
function LoGetObjectById(id) end

--- Return weapon stations (Ownship)
--- @return table
function LoGetPayloadInfo() end

--- Gets pilot name (Always)
--- @return string
function LoGetPilotName() end

--- Gets player plane ID (Ownship)
--- @return number
function LoGetPlayerPlaneId() end

function LoGetPlayerUnitId() end
function LoGetRadarAltimeter() end

--- Beacons lock (Ownship)
--- @return table
function LoGetRadioBeaconsStatus() end

--- Gets route info (Ownship)
--- @return table
function LoGetRoute() end

--- Gets self data (Ownship)
--- @return table
function LoGetSelfData() end

function LoGetShakeAmplitude() end

--- Gets side deviation (Ownship)
--- @return number
function LoGetSideDeviation() end

--- Sight system info (Sensor)
--- @return table
function LoGetSightingSystemInfo() end

--- Gets slip ball position (Ownship)
--- @return number
function LoGetSlipBallPosition() end

--- Get chaff/flare info (Ownship)
--- @return table
function LoGetSnares() end

--- Get TWS info (Sensor)
--- @return table
function LoGetTWSInfo() end

--- Gets target information (Sensor)
--- @return table
function LoGetTargetInformation() end

--- Gets true air speed (Ownship)
--- @return number
function LoGetTrueAirSpeed() end

--- Get vector velocity (Ownship)
--- @return vec3
function LoGetVectorVelocity() end

--- Get wind velocity (Ownship)
--- @return vec3
function LoGetVectorWindVelocity() end

--- Gets version info (Always)
--- @return string
function LoGetVersionInfo() end

--- Gets vertical velocity (Ownship)
--- @return number
function LoGetVerticalVelocity() end

function LoGetWindAtPoint() end

--- Get wingmen info (Ownship)
--- @return table
function LoGetWingInfo() end

--- Get wing targets (Sensor)
--- @return table
function LoGetWingTargets() end

--- Gets world objects (Object)
--- @param type string
--- @return table
function LoGetWorldObjects(type) end

function LoIsObjectExportAllowed() end
function LoIsOwnshipExportAllowed() end
function LoIsSensorExportAllowed() end

--- ll to geo (Always)
--- @param x number
--- @param z number
--- @return number
--- @return number
function LoLoCoordinatesToGeoCoordinates(x, z) end

--- Set camera position (Ownship)
--- @param pos Position3|table
function LoSetCameraPosition(pos) end

--- Set command (Ownship)
--- @param command number
--- @param value number
function LoSetCommand(command, value) end

function LoSimulationOnActivePause() end
function LoSimulationOnPause() end

--- Put your event code here and increase return value for the next event. if return value == t then the activity will be terminated
--- @param t any
--- @return any
function LuaExportActivityNextEvent(t) end

--- Works just after every simulation frame.
function LuaExportAfterNextFrame() end

--- Works just before every simulation frame.
function LuaExportBeforeNextFrame() end

--- Works once just before mission start.
function LuaExportStart() end

--- Works once just after mission stop.
function LuaExportStop() end

function a_cockpit_highlight(id, name, size, plugin) end
function a_cockpit_highlight_indication(id, indicator, name, size, plugin) end
function a_cockpit_highlight_position(id, x, y, z, dimX, dimY, dimZ) end
function a_cockpit_lock_player_seat(number) end
function a_cockpit_param_save_as(source, destination) end
function a_cockpit_perform_clickable_action(device, command, value, plugin) end
function a_cockpit_pop_actor() end
function a_cockpit_push_actor(number) end
function a_cockpit_remove_highlight(id) end
function a_cockpit_unlock_player_seat() end
function a_start_listen_command(command, flag, count, min, max, device) end
function a_start_listen_event(event, flag) end
function c_argument_in_range(argument, min, max, plugin) end
function c_cockpit_highlight_visible(id) end
function c_cockpit_param_equal_to(param, value) end
function c_cockpit_param_in_range(param, min, max) end
function c_cockpit_param_is_equal_to_another(param1, param2) end
function c_indication_txt_equal_to(id, name, value) end
function c_start_wait_for_user(flagCont, flagBack) end
function c_stop_wait_for_user() end
function copy_to_mission_and_dofile() end
function copy_to_mission_and_get_buffer() end
function dbg_print() end

function get_param_handle(param) end
function list_cockpit_params() end
function list_indication(indicator_id) end
function show_param_handles_list(enable) end
