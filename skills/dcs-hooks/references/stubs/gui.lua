---@meta
---@diagnostic disable: missing-fields
------------------------------------------------------------------------------
--- Environment: GUI/hooks
--- Used by: `Scripts/Hooks/*.lua` and `net.dostring_in("gui", ...)`
---
--- Globals/modules: package, require, io, lfs, os, math, table, string, DCS, net, Export
--- Scripts/UserHooks.lua also creates Gui, GuiWin, OptionsData, RPC and me_db in hook states.
------------------------------------------------------------------------------

---@type table
package = {}

---@param module string
function require(module) end

---@class GuiPluginUnitSettings
---@field HumanCockpit? boolean

---@class GuiPluginInfo
---@field id string
---@field state string
---@field applied boolean
---@field various_unit_settings table<string, GuiPluginUnitSettings>

--- Loaded plugin descriptors indexed by an internal key.
---@type table<any, GuiPluginInfo>
plugins = {}

--- Installed module IDs mapped to whether each module is applied.
---@type table<string, boolean>
enableModules = {}

--- Flyable aircraft type names mapped to owning plugin IDs.
---@type table<string, string>
aircraftFlyableInPlugins = {}

--- Applied plugin IDs mapped to their flyable aircraft type names.
---@type table<string, string[]>
aircraftsFlyableByPluginId = {}

--- Applied plugin descriptors indexed by plugin ID.
---@type table<string, GuiPluginInfo>
pluginsById = {}

--- Recursive template inheritance helper.
--- `dst` falls back to `src` for missing fields.
--- Table children that exist in `src` at wrap time are recursively wrapped into distinct local `dst` tables.
--- In wrapped tables: reads fall through to the linked `src` table, writes stay local, and `nil` reveals the inherited value again.
--- If `src.child` is a table but `dst.child` is a non-table at wrap time, wrapping errors.
--- Links are fixed at wrap time; replacing `src.child` later does not relink an already wrapped `dst.child`.
--- Replacing `dst.child` with a new plain table removes fallback for that child until explicitly wrapped.
--- If a table child appears in `src` only later on an unwrapped path, `dst` reads that table through directly, so it is shared until explicitly wrapped.
---@param dst table
---@param src table
---@return table
function set_recursive_metatable(dst, src) end

---Export functions as `Export.*`; the export state has the same functions as globals.
---API and types: `ExportApi` in ../dcs-export/references/stubs/export.lua.
---@type ExportApi
Export = {}

---@class GuiLoadout
---@field CLSID string
---@field displayName? string
---@field category number
---@field Count number
---@field Weight number
---@field Weight_Empty? number empty tank/container mass in kg
---@field Capacity? number fuel tanks: fuel mass in kg; Weight = Weight_Empty + Capacity
---@field Elements table
---@field attribute table
---@field wsTypeOfWeapon table|string

---@class GuiDatabase
---@field Countries table<number, table> country descriptors indexed numerically
---@field CountriesByName table<string, table> same country descriptors indexed by name
---@field Units table<string, table> unit collections grouped by category
---@field Weapons {Categories:table, ByCLSID:table<string, GuiLoadout>}
---@field Callnames table callsign tables grouped by category
---@field Sensors {Sensor:table<number, table>}
---@field Pods {Pod:table<number, table>}

--- Main GUI database aggregate. Detailed aircraft, weapon, and surface descriptor
--- schemas belong to their owning plugin skills and stubs.
---@type GuiDatabase
db = {}

--- CLSID payload/loadout catalog; not the surface-unit `GT.WS[*].LN` hierarchy.
---@type table<string, GuiLoadout>
launcher = {}

--- Weapon-family database arrays.
---@type table<number, table>
bombs = {}
---@type table<number, table>
guns_by_wstype = {}
---@type table<number, table>
torpedoes = {}
---@type table<number, table>
rockets = {}

--- Named aircraft pylon/adapter templates.
---@type table<string, table>
Pylons = {}

--- Surface-unit templates; detailed schema is owned by the plugin/surface-unit stubs.
---@type GT_t
GT_t = {}

--- Unit type names mapped to country/service-life data.
---@type table<string, table>
dbYears = {}

--- Loadout CLSIDs mapped to `{in_service, out_of_service}` ranges.
---@type table<string, {in_service:number, out_of_service:number}>
dbYearsLaunchers = {}

---@type {FARP_objects:table<string, table>}
FARP_data = {}

--- Registered object descriptors indexed by type name.
---@type table<string, table>
Objects = {}

--- Installed theatre descriptors indexed by theatre name.
---@type table<string, table>
theatresByName = {}

--- Named warhead definitions.
---@type table<string, table>
warheads = {}

--- Fuze metadata used by `predefined_fuze` and the payload UI.
---@type table<string, table>
SchemeFuzeParameters = {}
---@type table
FuzeDescriptions = {}
---@type table
IndividualFuzeGUISettings = {}

---@param name string
---@return table
function predefined_fuze(name) end

---@type lfs
lfs = {}

---@type iolib
io = {}

---@type oslib
os = {}

---@type net
net = {}

------------------------------------------------------------------------------
--- GUI and Mission Editor module globals
--- MissionEditor/modules/*.lua and Scripts/UI modules loaded with `module(...)`
--- are globals in the GUI environment; source: $DCS_GAME_ROOT/MissionEditor/modules/<name>.lua.
------------------------------------------------------------------------------

---@type table
me_mission = {}
---@type table
me_map_window = {}
---@type table
me_menubar = {}
---@type table
me_toolbar = {}
---@type table
me_startEditor = {}
--- `require('dxgui')`, set by Scripts/UserHooks.lua.
---@type dxgui
Gui = {}
--- `require('dxguiWin')`, set by Scripts/UserHooks.lua; `dxgui` falls back to it through a metatable.
---@type table
GuiWin = {}
--- `require('Options.Data')`, set by Scripts/UserHooks.lua.
---@type table
OptionsData = {}
--- `require('RPC')`, set by Scripts/UserHooks.lua.
---@type table
RPC = {}
---@type table
me_db = {}
---@type table
me_db_api = {}
---@type table
MainMenu = {}
---@type table
GameMenu = {}
---@type table
BriefingDialog = {}
---@type table
MsgWindow = {}
---@type table
panel_debriefing = {}
---@type table
panel_server_list = {}
---@type table
panel_autobriefing = {}
---@type table
panel_route = {}
---@type table
panel_vehicle = {}
---@type table
panel_openfile = {}
---Same table as require("terrain").
---@type Terrain
terrain = {}
---@type boolean
openMainMenu = false
---Mission Editor OK-button callback of the active dialog.
---@type function
onChange_Ok = nil

------------------------------------------------------------------------------
--- DCS Control API
------------------------------------------------------------------------------

---DCS Control API
---@class DCS
---@field S_EVENT_AI_ABORT_MISSION number 38
---@field S_EVENT_BASE_CAPTURED number 10
---@field S_EVENT_BDA number 37
---@field S_EVENT_BIRTH number 15
---@field S_EVENT_CRASH number 5
---@field S_EVENT_DAYNIGHT number 39
---@field S_EVENT_DEAD number 8
---@field S_EVENT_DETAILED_FAILURE number 17
---@field S_EVENT_DISCARD_CHAIR_AFTER_EJECTION number 33
---@field S_EVENT_EJECTION number 6
---@field S_EVENT_EMERGENCY_LANDING number 43
---@field S_EVENT_ENGINE_SHUTDOWN number 19
---@field S_EVENT_ENGINE_STARTUP number 18
---@field S_EVENT_FLIGHT_TIME number 40
---@field S_EVENT_HIT number 2
---@field S_EVENT_HUMAN_AIRCRAFT_REPAIR_FINISH number 60
---@field S_EVENT_HUMAN_AIRCRAFT_REPAIR_START number 59
---@field S_EVENT_HUMAN_FAILURE number 16
---@field S_EVENT_INVALID number 0
---@field S_EVENT_KILL number 28
---@field S_EVENT_LAND number 4
---@field S_EVENT_LANDING_AFTER_EJECTION number 31
---@field S_EVENT_LANDING_QUALITY_MARK number 36
---@field S_EVENT_MAC_EXTRA_SCORE number 51
---@field S_EVENT_MAC_LMS_RESTART number 56
---@field S_EVENT_MARK_ADDED number 25
---@field S_EVENT_MARK_CHANGE number 26
---@field S_EVENT_MARK_REMOVED number 27
---@field S_EVENT_MAX number 61
---@field S_EVENT_MISSION_END number 12
---@field S_EVENT_MISSION_RESTART number 52
---@field S_EVENT_MISSION_START number 11
---@field S_EVENT_MISSION_WINNER number 53
---@field S_EVENT_PARATROOPER_LENDING number 32
---@field S_EVENT_PILOT_DEAD number 9
---@field S_EVENT_PLAYER_CAPTURE_AIRFIELD number 42
---@field S_EVENT_PLAYER_COMMENT number 22
---@field S_EVENT_PLAYER_ENTER_UNIT number 20
---@field S_EVENT_PLAYER_LEAVE_UNIT number 21
---@field S_EVENT_PLAYER_SELF_KILL_PILOT number 41
---@field S_EVENT_REFUELING number 7
---@field S_EVENT_REFUELING_STOP number 14
---@field S_EVENT_RUNWAY_TAKEOFF number 54
---@field S_EVENT_RUNWAY_TOUCH number 55
---@field S_EVENT_SCORE number 29
---@field S_EVENT_SHOOTING_END number 24
---@field S_EVENT_SHOOTING_START number 23
---@field S_EVENT_SHOT number 1
---@field S_EVENT_SIMULATION_FREEZE number 57
---@field S_EVENT_SIMULATION_START number 46
---@field S_EVENT_SIMULATION_UNFREEZE number 58
---@field S_EVENT_TAKEOFF number 3
---@field S_EVENT_TOOK_CONTROL number 13
---@field S_EVENT_TRIGGER_ZONE number 35
---@field S_EVENT_UNIT_CREATE_TASK number 44
---@field S_EVENT_UNIT_DELETE_TASK number 45
---@field S_EVENT_UNIT_LOST number 30
---@field S_EVENT_UNIT_TASK_COMPLETE number 49
---@field S_EVENT_UNIT_TASK_STAGE number 50
---@field S_EVENT_WEAPON_ADD number 34
---@field S_EVENT_WEAPON_DROP number 48
---@field S_EVENT_WEAPON_REARM number 47
---@field UNIT_CALLSIGN number 9
---@field UNIT_CATEGORY number 5
---@field UNIT_COALITION number 11
---@field UNIT_COUNTRY_ID number 12
---@field UNIT_GROUPCATEGORY number 8
---@field UNIT_GROUPNAME number 7
---@field UNIT_GROUP_MISSION_ID number 6
---@field UNIT_HIDDEN number 10
---@field UNIT_INVISIBLE_MAP_ICON number 16
---@field UNIT_MISSION_ID number 2
---@field UNIT_NAME number 3
---@field UNIT_PLAYER_NAME number 14
---@field UNIT_ROLE number 15
---@field UNIT_RUNTIME_ID number 1
---@field UNIT_TASK number 13
---@field UNIT_TYPE number 4
---@field dModeFinish number 6
---@field dModeInit number 0
---@field dModePostStart number 3
---@field dModeStart number 2
---@field dModeStop number 5
---@field dModeUser number 1
---@field dModeWork number 4
DCS = {}

function DCS.HMD_isActive() end

function DCS.LMSGetRemainingTimeBeforeZoneShrink() end

function DCS.LMSRestart() end

function DCS.LMSSetWaitForMinimalPlayers() end

function DCS.MACSavePSData() end

function DCS.RCD_selectMenuItem() end

function DCS.UIDeclutterOnOff() end

function DCS.UIRequestOverlayWidgetPosition() end

function DCS.activateGroup() end

function DCS.activateSteamOverlayToStore() end

function DCS.add_dyn_group() end

---@param takeOffType string
---@param id number
---@param isAirdrome boolean
---@param unitId number|string
---@param type string
function DCS.checkMultiplayerSpawnConflict(takeOffType, id, isAirdrome, unitId, type) end

function DCS.conquestCoalitionsScore() end

function DCS.create_client_aircraft() end

function DCS.dispatchAnalogAction() end

function DCS.dispatchDigitalAction() end

function DCS.enter_with_dyngroup() end

--- Enumerates available mission persistence data entries. Exact return shape needs verification.
---@return table
function DCS.enumMissionPersistenceData() end

--- Commands to close the DCS application.
function DCS.exitProcess() end

--- Exports the current mission state to a valid .miz archive and returns no values.
--- When omitted, the stock game UI uses the interactive export flow.
---@param filename? string Destination path for a direct export.
function DCS.exportToMiz(filename) end

function DCS.getATCradiosData() end

function DCS.getAchievementsUiInfo() end

function DCS.getAirTankerID() end

---@param type string
---@param id number
---@param isAirdrome boolean
---@return number
function DCS.getAircraftAmountInAirportWarehouse(type, id, isAirdrome) end

function DCS.getAirdromesCoalition() end

function DCS.getAirdromesState() end

--- Returns a list of coalitions with client slots available.
---@return table
function DCS.getAvailableCoalitions() end

--- Returns a table of slots available to a given coalition. array of {unitId, type, role, callsign, groupName, country}. the returned unitID is actually a slotID, which for multi-seat units is 'unitID_seatID'
---@param coaId number|string
---@return table
function DCS.getAvailableSlots(coaId) end

--- Reads a value from config state.
---@param cfg_path_string string
---@return any
function DCS.getConfigValue(cfg_path_string) end

function DCS.getConquestAirbaseState() end

---@return number
function DCS.getCurrentFOV() end

--- Returns the table of the mission as stored in the mission file.
---@return table
function DCS.getCurrentMission() end

function DCS.getDefaultFOV() end

---@param id number
---@param isAirdrome boolean
function DCS.getDynamicSpawnSettings(id, isAirdrome) end

function DCS.getFarpsAndCarriersMissionData() end

function DCS.getGameDuration() end

function DCS.getGamePattern() end

function DCS.getGeneratedParams() end

function DCS.getHumanUnitInputName() end

function DCS.getInputNameByUnitType() end

function DCS.getInputProfiles() end

function DCS.getInstalledTheatres() end

--- Gets localized strings for a path.
---@param path string
function DCS.getLocalizedStrings(path) end

--- Returns last log messages starting from a given index. logHistory, logIndex = DCS.getLogHistory(logIndex)
---@param from number
---@return table logHistory Array of `{ abstime, level, subsystem, message }` entries.
---@return number lastIndex
function DCS.getLogHistory(from) end

function DCS.getMainPilot() end

---@return string
function DCS.getManualPath() end

function DCS.getMaxFPS() end

---@return string
function DCS.getMissionDescription() end

--- Returns GUI `START_PARAMS.realMissionPath`, which can still name a previous
--- mission after `DCS.startMission(path)` loads another file directly.
--- Not an independent check of the loaded mission's filename.
---@return string
function DCS.getMissionFilename() end

function DCS.getMissionLoaded() end

--- Returns the name of the current mission.
---@return string
function DCS.getMissionName() end

---@class DCS.MissionOptions
---@field playerName string
---@field difficulty table
---@field miscellaneous table
---@field graphics table
---@field sound table
---@field VR table
---@field views table
---@field plugins table
---@field format number

--- Returns the options loaded from the current mission's `.miz` options chunk.
---@return DCS.MissionOptions
function DCS.getMissionOptions() end

--- Returns persisted mission data for a key. Exact keying/shape needs verification.
---@param key string|nil
---@return table|nil
function DCS.getMissionPersistenceData(key) end

function DCS.getMissionResourcesDialogData() end

--- Returns the current result for a given coalition as defined by mission goals.
---@param side string
---@return number
function DCS.getMissionResult(side) end

---@return string
function DCS.getMissionTheatre() end

function DCS.getModelNameByShapeTableIndex() end

--- Returns the DCS simulation time in seconds since the game started.
---@return number
function DCS.getModelTime() end

function DCS.getMoonAzimuthElevationPhase() end

function DCS.getObjectLiveriesNames() end

--- Returns the pause state of the server. True if paused, false otherwise.
---@return boolean
function DCS.getPause() end

function DCS.getPilotAchievements() end

function DCS.getPilotStatistics() end

function DCS.getPilotsSummaryStatistics() end

---@return table
function DCS.getPlayerBriefing() end

---@return string
function DCS.getPlayerCoalition() end

--- Returns the local player's mission unit ID as a string, or nil when no local unit is occupied.
---@return string|nil
function DCS.getPlayerUnit() end

--- Returns the local player's unit type name, or nil when no local unit is occupied.
---@return string|nil
function DCS.getPlayerUnitType() end

--- Returns the current time in a mission relative to the DCS start time.
---@return number
function DCS.getRealTime() end

function DCS.getServerStartTime() end

function DCS.getServerStartTimeRemain() end

---@return number
function DCS.getSimulatorMode() end

---@param lat number
---@param long number
---@param year number
---@param month number
---@param day number
---@param hour number
---@return number azimuth
---@return number elevation
function DCS.getSunAzimuthElevation(lat, long, year, month, day, hour) end

--- Returns found flag plus sunrise/sunset seconds.
---@param lat number
---@param long number
---@param year number
---@param month number
---@param day number
---@return boolean
---@return number
---@return number
function DCS.getSunriseSunsetSecond(lat, long, year, month, day) end

--- Integrity-check taint per category.
---@return {models:boolean, textures:boolean, scripts:boolean, others:boolean}
function DCS.getTaintedCategories() end

--- Integrity-check tainted files as lowercase install-relative paths (e.g. `mods/aircraft/f-15c/entry.lua`); nil when no file is tainted.
---@return string[]|nil
function DCS.getTaintedFiles() end

function DCS.getTheatreID() end

--- Returns the specified property for the given unit. (see UNIT_ properties above)
---@param unitId number
---@param propertyId string
---@return string
function DCS.getUnitProperty(unitId, propertyId) end

--- Returns object position as x, y, z.
---@param objectId number
---@return number
---@return number
---@return number
function DCS.getUnitPositionByObjectId(objectId) end

--- Returns the type of the unit identified by missionId. a shortcut for DCS.getUnitProperty(missionId, DCS.UNIT_TYPE)
---@param missionId number
---@return string
function DCS.getUnitType(missionId) end

--- Returns the attribute of the specified type for the specified unit type. Returns a value from Database: Objects[typeId][attr]. e.g: DCS.getUnitTypeAttribute("Ural", "DisplayName")
---@param typeId string
---@param attribute string
---@return string
---@return number
---@return table
function DCS.getUnitTypeAttribute(typeId, attribute) end

---@return table
function DCS.getUserOptions() end

---@return boolean
function DCS.hasMultipleSlots() end

function DCS.isHumanSeatAvailable() end

function DCS.isMetricSystem() end

--- Returns whether the game is in multiplayer mode.
---@return boolean
function DCS.isMultiplayer() end

function DCS.isRoleAvailable() end

--- Returns whether the game is running as a server or in single-player mode.
---@return boolean
function DCS.isServer() end

function DCS.isSlotFlyable() end

function DCS.isSteamVersion() end

function DCS.isSupercarrierRoleAvailable() end

---@return boolean
function DCS.isTrackPlaying() end

function DCS.lockAllKeyboardInput() end

function DCS.lockAllMouseInput() end

function DCS.lockKeyboardInput() end

function DCS.lockMouseInput() end

---@param filename string
function DCS.makeScreenShot(filename) end

function DCS.onShowDialog() end

function DCS.onShowStatusBar() end

function DCS.onUserLogin() end

function DCS.openHomePage() end

function DCS.preloadCockpit() end

function DCS.refreshPilotStatistics() end

function DCS.reloadOptions() end

function DCS.restartMission() end

--- saves mission to filename (saveMission gets called with miz object for modifications)
---@param filename string
---@param saveMission function
---@param pathOrigMiz string
function DCS.saveMissionTo(filename, saveMission, pathOrigMiz) end

function DCS.selfKillPilot() end

function DCS.sendRCD_Callback() end

function DCS.setBoardNumResourcesDialogData() end

function DCS.setCameraToAirdrome() end

---@param fov number
function DCS.setCurrentFOV(fov) end

function DCS.setDebriefingShow() end

function DCS.setDefaultFOV() end

function DCS.setLiveryNameResourcesDialogData() end

function DCS.setMainPilot() end

function DCS.setMaxFPS() end

function DCS.setMissionResourcesDialogData() end

function DCS.setNeedRestartApplication() end

--- Pauses or resumes the simulation. Server-side only.
---@param paused boolean
function DCS.setPause(paused) end

---@param coalition_id number
function DCS.setPlayerCoalition(coalition_id) end

---@param misId number
function DCS.setPlayerUnit(misId) end

function DCS.setScreenShotExt() end

--- Adds functions to be run for specified GameGUI events.
---@param hook Hook
function DCS.setUserCallbacks(hook) end

---@param toggle boolean
function DCS.setViewPause(toggle) end

function DCS.setViewRearm() end

function DCS.setViewRearmAnimationTime() end

function DCS.setViewRearmPositionType() end

function DCS.spawnPlayer() end

--- Starts a mission by filename. Implementation/availability depends on runtime mode and build.
---@param filename string
function DCS.startMission(filename) end

--- Commands to stop the mission.
function DCS.stopMission() end

function DCS.takeTrackControl() end

---@param unitType string|nil
---@param onOff boolean
---@param unknown boolean
function DCS.toggleDTC(unitType, onOff, unknown) end

function DCS.unlockKeyboardInput() end

function DCS.unlockMouseInput() end

function DCS.unsetViewRearm() end

function DCS.updaterOperation() end

--- Writes a custom string to the debriefing file
---@param str string
function DCS.writeDebriefing(str) end

--- Rearm & Refuel window (Ground Crew > Rearm & Refuel), `Scripts/UI/MissionResourcesDialog.lua`.
---@class MissionResourcesDialog
---@field listBoxPreset table Loadout combo; item 0 is empty, `getItem(i).name` is the preset name. Select as a click does: `listBoxPreset:selectItem(item)`, then `listBoxPreset.onChange(listBoxPreset, item)`.
---@field sldrFuel table Fuel slider in percent: `sldrFuel:setValue(pct)`.
---@field currentPayload table Pylons shown in the window: `currentPayload.pylons[n] = {clsid, count}`.
MissionResourcesDialog = {}

---@return boolean
function MissionResourcesDialog.isVisible() end

--- OK button: sends one ground-crew request per changed part ("request refueling" when the fuel slider changed, "request rearming" when the loadout changed) and closes the window.
function MissionResourcesDialog.onButtonOk() end

function MissionResourcesDialog.onButtonCancel() end

------------------------------------------------------------------------------
--- Hook callbacks
------------------------------------------------------------------------------

---Optional callbacks registered with DCS.setUserCallbacks. A non-nil return stops dispatch to later hook files.
---@class Hook
---@field onMissionLoadBegin? fun()
---@field onMissionLoadProgress? fun(progress:number, message?:string) Progress is normalized from 0 to 1.
---@field onMissionLoadEnd? fun()
---@field onSimulationStart? fun()
---@field onSimulationStop? fun()
---@field onSimulationFrame? fun() Runs every simulation frame; throttle expensive work.
---@field onSimulationPause? fun()
---@field onSimulationResume? fun()
---@field onGameEvent? fun(eventName:string, ...:any) Arguments depend on the event name.
---@field onNetConnect? fun(localPlayerId:number)
---@field onNetMissionChanged? fun(missionName:string, fullPath?:string)
---@field onNetMissionEnd? fun()
---@field onNetDisconnect? fun(reason?:string, errCode?:number)
---@field onPlayerConnect? fun(id:number, name?:string)
---@field onPlayerDisconnect? fun(id:number, errCode:number)
---@field onPlayerStart? fun(id:number)
---@field onPlayerStop? fun(id:number)
---@field onPlayerChangeSlot? fun(id:number)
---@field onPlayerChangeCoalition? fun(playerId:number, side:number)
---@field onPlayerTryConnect? fun(addr:string, name:string, ucid:string, playerId:number):(boolean?, string?)
---@field onPlayerTrySendChat? fun(playerId:number, message:string, all:boolean):string?
---@field onPlayerTryChangeSlot? fun(playerId:number, side:number, slotId:string):boolean?
---@field onPlayerTryChangeCoalition? fun(playerId:number, side:number):(boolean?, string?, number?)
---@field onTriggerMessage? fun(message:string, duration:number, clearView:boolean)
---@field onRadioMessage? fun(message:string, duration:number, subtitles?:string, subtitlesDuration?:number)
---@field onRadioCommand? fun(commandMessage:any)
---@field onChatMessage? fun(message:string, from:number, to?:number)
---@field onShowMainInterface? fun()
---@field onShowIntermission? fun()
---@field onShowGameMenu? fun()
---@field onShowBriefing? fun()
---@field onShowPool? fun()
---@field onShowChatAll? fun()
---@field onShowChatTeam? fun()
---@field onShowChatRead? fun()
---@field onShowScores? fun()
---@field onShowResources? fun()
---@field onShowGameInfo? fun(text:string, duration:number)
---@field onShowMessage? fun(text:string, duration:number)
---@field onShowChatPanel? fun()
---@field onHideChatPanel? fun()
---@field onServerRegistrationFail? fun(code:number)
---@field onShowRadioMenu? fun(size:number)
---@field onActivatePlane? fun(unitType:string)
---@field onATCTerminalAcquireChanged? fun()
---@field onCreateAircraftDataNotification? fun(result:boolean)
---@field onInitCoalitionBlockerParams? fun(active:boolean, delay:number, saveBetweenSessions:boolean)
---@field resetJoinCooldownEndForAll? fun()
---@field resetJoinCooldownEndForPlayer? fun(playerId:number)
---@field onWebServerRequest? fun(actionName:string, paramsJson:string):string
