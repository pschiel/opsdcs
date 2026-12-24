---@meta
---@diagnostic disable: missing-fields
------------------------------------------------------------------------------
--- Environment: mission scripting
--- Used by: ME `DO SCRIPT`, `DO SCRIPT FILE`, and `a_do_script()` from internal mission state
---
--- Globals/modules: math, table, string, net
--- os, io, lfs, require, loadlib, package: present only when $DCS_GAME_ROOT/Scripts/MissionScripting.lua
--- does not sanitize them (stock removes them).
--- Missing globals: math.randomseed (math.random exists).
------------------------------------------------------------------------------

---@type log
log = {}

------------------------------------------------------------------------------
--- Utility classes
------------------------------------------------------------------------------

---@class vec2
---@field x number distance north-south
---@field y number distance east-west

---@class vec3
---@field x number distance north-south
---@field y number distance above height 0
---@field z number distance east-west

---@class Position3
---@field p vec3 position
---@field x vec3 forward direction vector
---@field y vec3 upward direction vector
---@field z vec3 right direction vector

---@class Box3
---@field min vec3
---@field max vec3

--- Runtime circular zone view returned by `trigger.misc.getZone`.
---@class TriggerZone
---@field point vec3 Circle center or quad enclosing-circle center.
---@field radius number Circle radius or farthest quad-corner distance from `point`.

---@class MGRS
---@field UTMZone string
---@field MGRSDigraph string
---@field Easting number
---@field Northing number

------------------------------------------------------------------------------
--- env
------------------------------------------------------------------------------

---env contains basic logging functions useful for debugging scripting commands. The input text is automatically added to dcs.log in your saved games folder
---@class env
---@field mission env.mission The mission file is a lua table present within a .miz file that is accessible to the scripting engine via the table env.mission. This table is almost the entirety of the contents of a given mission.
---@field warehouses env.warehouses The warehouses file is a lua table present within a .miz file that is accessible to the scripting engine.
env = {}

--- Prints the passed string to the dcs.log with a prefix of 'info'. The optional variable defines whether or not a message box will pop up when the logging occurs
---@param log string
---@param showMessageBox? boolean
function env.info(log, showMessageBox) end

--- Prints the passed string to the dcs.log with a prefix of 'warning'. The optional variable defines whether or not a message box will pop up when the logging occurs.
---@param log string
---@param showMessageBox? boolean
function env.warning(log, showMessageBox) end

--- Prints the passed string to the dcs.log with a prefix of 'error'. The optional variable defines whether or not a message box will pop up when the logging occurs.
---@param log string
---@param showMessageBox? boolean
function env.error(log, showMessageBox) end

--- Internal/unstable runtime-only helper; no contract is exposed in current plaintext scripts.
function env.crash() end

--- Returns the current mission name, or nil when unavailable.
---@return string|nil
function env.getMissionName() end

--- Returns the current mission runtime mode identifier.
---@return number
function env.getMode() end

--- Internal/unstable runtime-only helper; no contract is exposed in current plaintext scripts.
function env.showTraining() end

--- Sets the value for whether or not an error message box will be displayed if a lua error occurs. By default the error message box will appear.
---@param toggle boolean
function env.setErrorMessageBoxEnabled(toggle) end

--- Returns a string associated with the passed dictionary key value. If the key is not found within the miz the function will return the string that was passed.
---@param value string
---@return string
function env.getValueDictByKey(value) end

---helper class for env.mission table
---@class env.mission
---@field coalition table Contains all coalition specific data including bullseye, nav_points, and all units.
---@field coalitions table Contains a list of country ids that belong to a given coalition.
---@field currentKey number Mission Editor internal map/object key allocator; not a dictionary or runtime unit ID allocator.
---@field date table The date the mission takes place at with Year, Month, and Day entries.
---@field descriptionText string Mission briefing defined under the "Situation" page on the briefing panel.
---@field descriptionBlueTask string Blue coalition task defined on the briefing panel.
---@field descriptionNeutralsTask string Neutral coalition task defined on the briefing panel.
---@field descriptionRedTask string Red coalition task defined on the briefing panel.
---@field drawings? env.mission.drawings Table containing drawings placed in the editor; absent from a pristine new mission.
---@field failures table Only valid for single player missions. Lists failure parameters for whichever aircraft is set to player. If none are set to player it still populates.
---@field forcedOptions table Options that are forced by the mission and their corresponding settings.
---@field groundControl table Data on the number of Combined Arms slots and their respective coalitions is found here.
---@field map table Last position of the map view the user was looking at when the mission was saved.
---@field maxDictId number Highest Mission Editor dictionary key ID, managed by the editor dictionary module.
---@field pictureFileNameN table Neutral coalition briefing images.
---@field pictureFileNameB table Blue coalition briefing images.
---@field pictureFileNameR table Red coalition briefing images.
---@field requiredModules table Table of mod names whose units are present within the mission.
---@field result table Conditions and actions defined by mission goals in the editor to decide if a mission is "won".
---@field start_time number Time in seconds since midnight for the date set when the mission starts.
---@field sortie string Name of the mission as defined in the briefing panel.
---@field theatre string Name of the map the mission takes place on.
---@field triggers env.mission.triggers Contains table of trigger zones.
---@field trig env.mission.trig Table containing every single trigger (actions, conditions, events, flag, func).
---@field trigrules trigrule[] Another table containing data on triggers (actions, predicate, eventlist, rules).
---@field version number Value used by the mission editor to know roughly which iteration of the editor the mission was saved in. Used for compatibility warning messages if you open a newer mission in an older editor.
---@field weather table Table with weather data.
env.mission = {}

---@class missionPylonData
---@field CLSID string Authored loadout identifier.

---@class missionPayloadData
---@field pylons table<integer, missionPylonData> Pylons keyed by station number.

---@class missionUnitData
---@field name string
---@field payload? missionPayloadData

---@class missionDrawingPoint
---@field x number
---@field y number

---@class missionDrawingObject
---@field name string
---@field primitiveType 'Line'|'Polygon'|'TextBox'|'Icon'
---@field thickness? number
---@field colorString? string RGBA encoded as `0xRRGGBBAA`.
---@field fillColorString? string RGBA encoded as `0xRRGGBBAA`.
---@field angle? number
---@field style? string
---@field polygonMode? 'circle'|'oval'|'rect'|'free'|'arrow'
---@field lineMode? 'segments'|'segment'|'free'
---@field points? missionDrawingPoint[]
---@field width? number
---@field height? number
---@field radius? number
---@field r1? number
---@field r2? number
---@field length? number
---@field text? string
---@field font? string
---@field fontSize? number
---@field borderThickness? number
---@field scale? number
---@field file? string

---@class missionDrawingLayer
---@field name string
---@field mapX number
---@field mapY number
---@field objects missionDrawingObject[]

---@class env.mission.drawings
---@field layers missionDrawingLayer[]
env.mission.drawings = {}

---contains table of trigger zones
---@class env.mission.triggers
---@field zones zone[] Table of trigger zones indexed numerically.
env.mission.triggers = {}

--- Authored Mission Editor trigger zone.
---@class zone
---@field color number[]
---@field heading number
---@field hidden boolean
---@field name string
---@field properties missionZoneProperty[]
---@field radius number
---@field type number 0 circle; 1 rectangle; 2 polygon (Mission Editor quad).
---@field x number World horizontal x for static zones; unit-local x offset for linked zones.
---@field y number World horizontal z for static zones; unit-local z offset for linked zones.
---@field zoneId number
---@field linkUnit? number Linked mission unit ID.
---@field verticies? vec2[] Quad corners; world coordinates when static, unit-local offsets when linked.
---@class missionZoneProperty
---@field key string
---@field value any

---@type zone[]
env.mission.triggers.zones = {}

---contains triggers
---@class env.mission.trig
---@field actions table actions lua, alphanumeric indexed
---@field conditions table conditions lua, alphanumeric indexed
---@field custom table
---@field customStartup table
---@field events table
---@field flag table flags
---@field func table condition/action lua functions, alphanumeric indexed
---@field funcStartup table startup condition/action lua functions, alphanumeric indexed
env.mission.trig = {}

---mission trigrule
---@class trigrule
---@field actions table action objects, alphanumeric indexed
---@field comment string
---@field eventlist string
---@field predicate string trigger, triggerOnce, triggerContinious, triggerStart, triggerFront
---@field rules table rule objects, alphanumeric indexed

---@type trigrule[]
env.mission.trigrules = {}

---Contents of the `.miz` warehouses chunk exposed to SSE.
---@class env.warehouses
---@field airports table<integer, warehousesAirport> Sparse table keyed by terrain airbase ID.
---@field warehouses table<integer, warehousesWarehouse> Table keyed by mission warehouse object ID.
env.warehouses = {}

---Saved warehouse settings for one terrain airbase.
---@class warehousesAirport
---@field aircrafts table
---@field allowHotStart boolean
---@field coalition string Saved coalition name such as `NEUTRAL`, `BLUE`, or `RED`.
---@field diesel warehouseFuel
---@field dynamicCargo boolean
---@field dynamicSpawn boolean
---@field gasoline warehouseFuel
---@field jet_fuel warehouseFuel
---@field methanol_mixture warehouseFuel
---@field OperatingLevel_Air number
---@field OperatingLevel_Eqp number
---@field OperatingLevel_Fuel number
---@field periodicity number
---@field size number
---@field speed number
---@field suppliers table
---@field unlimitedAircrafts boolean
---@field unlimitedFuel boolean
---@field unlimitedMunitions boolean
---@field weapons table
---@type table<integer, warehousesAirport>
env.warehouses.airports = {}

---Saved warehouse settings for a mission-placed warehouse object.
---@class warehousesWarehouse

---@type table<integer, warehousesWarehouse>
env.warehouses.warehouses = {}

---@class warehouseFuel
---@field InitFuel number initial fuel in tonnes (gasoline, methanol_mixture, diesel, jet_fuel); the world inventory reports kilograms

------------------------------------------------------------------------------
--- timer
------------------------------------------------------------------------------

---The timer singleton has two important uses. 1. Return the mission time. 2. To schedule functions.
---@class timer
timer = {}

--- Returns the game world time in seconds since the mission started. If the value is above 86400, it represents the next day after the mission started.
---@return number
function timer.getAbsTime() end

--- Returns whether the simulation is paused.
---@return boolean
function timer.getPause() end

--- Returns the model time in seconds to three decimal places since the mission has started. Time pauses with the game.
---@return number
function timer.getTime() end

--- Returns the mission start time in seconds. Useful for calculating elapsed time with timer.getAbsTime().
---@return number
function timer.getTime0() end

--- Removes a scheduled function by its functionId, preventing it from executing.
---@param functionId number
function timer.removeFunction(functionId) end

--- Schedules a function to run at a specified future model time. The callback receives `(functionArgs, modelTime)`. If the callback returns a number, DCS reschedules it for that model time; returning nil/nothing stops the schedule. Returns a functionId.
---@param functionToCall fun(functionArgs:any, modelTime:number):number|nil
---@param functionArgs any
---@param modelTime number
---@return number
function timer.scheduleFunction(functionToCall, functionArgs, modelTime) end

--- Reschedules an already scheduled function to run at a different model time.
---@param functionId number
---@param modelTime number
function timer.setFunctionTime(functionId, modelTime) end

------------------------------------------------------------------------------
--- land
------------------------------------------------------------------------------

---The land singleton contains functions used to get information about the terrain geometry of a given map. Functions include getting data on the type and height of terrain at a specific points and raytracing functions.
---@class land
land = {}

--- Returns a path as a table of vec2 points from a start to a destination along specified road type.
---@param roadType string
---@param xCoord number
---@param yCoord number
---@param destX number
---@param destY number
---@return table
function land.findPathOnRoads(roadType, xCoord, yCoord, destX, destY) end

--- Returns the closest road coordinate (x, y) from a given point based on specified road type ('roads' or 'railroads').
---@param roadType string
---@param xCoord number
---@param yCoord number
---@return number
---@return number
function land.getClosestPointOnRoads(roadType, xCoord, yCoord) end

--- Returns the distance from sea level (y-axis) at a given vec2 point.
---@param point vec2
---@return number
function land.getHeight(point) end

--- Returns an intercept point where a ray from origin in the specified direction for a given distance intersects with terrain.
---@param origin vec3
---@param direction vec3
---@param distance number
---@return vec3
function land.getIP(origin, direction, distance) end

--- Returns both the surface height and the seabed depth at a point.
---@param point vec2
---@return number
---@return number
function land.getSurfaceHeightWithSeabed(point) end

--- Returns a numeric land.SurfaceType value at a vec2 point. This is not
--- classification-equivalent to GUI Terrain.GetSurfaceType(); a current runway
--- probe returned RUNWAY here while GUI Terrain returned "land".
---@param point vec2
---@return number
function land.getSurfaceType(point) end

--- Determines if a line from origin to destination intersects terrain, used for line of sight.
---@param origin vec3
---@param destination vec3
---@return boolean
function land.isVisible(origin, destination) end

--- Returns a profile of the land between two points as a table of vec3 vectors.
---@param start_ vec3
---@param end_ vec3
---@return table
function land.profile(start_, end_) end

---surface types
---@class land.SurfaceType
---@field LAND number Land (1)
---@field SHALLOW_WATER number Shallow Water (2)
---@field WATER number Water (3)
---@field ROAD number Road (4)
---@field RUNWAY number Runway (5)
land.SurfaceType = {}

------------------------------------------------------------------------------
--- atmosphere
------------------------------------------------------------------------------

---atmosphere is a singleton whose functions return atmospheric data about the mission. Currently limited only to wind data.
---@class atmosphere
atmosphere = {}

--- Returns the temperature (Kelvins) and pressure (Pascals) at a given 3D point.
---@param point vec3
---@return number
---@return number
function atmosphere.getTemperatureAndPressure(point) end

--- Returns a velocity vector of the wind at a specified 3D point, excluding wake turbulence.
---@param point vec3
---@return vec3
function atmosphere.getWind(point) end

--- Returns a velocity vector of the wind at a specified 3D point, including wake turbulence.
---@param point vec3
---@return vec3
function atmosphere.getWindWithTurbulence(point) end

------------------------------------------------------------------------------
--- world
------------------------------------------------------------------------------

---The world singleton contains functions centered around two different but extremely useful functions. 1. Events and event handlers are all governed within world. 2. A number of functions to get information about the game world.
---@class world
---@field event world.event Event IDs; definitions and observed payloads in references/stubs/events.lua.
---@field weather world.weather
world = {}

--- Adds a function as an event handler that executes when a simulator event occurs.
---@param handler EventHandler
function world.addEventHandler(handler) end

--- Returns a table of airbase objects for a specified coalition or all airbases if no coalition is specified. (coalition.side)
---@param coalitionId number|nil
---@return table
function world.getAirbases(coalitionId) end

--- Returns a table of mark panels and shapes drawn within the mission.
---@return table
function world.getMarkPanels() end

--- Read persistence data identified by name. Returns Lua-value stored in this miz/sav by a given name or nil if no value found.
---@param name string
---@return any|nil
function world.getPersistenceData(name) end

--- Returns a table representing the single unit object in the game set as "Player".
---@return Unit
function world.getPlayer() end

--- Calls all world event handlers onEvent() with given event
---@param event table
function world.onEvent(event) end

--- Removes the specified event handler from handling events.
---@param handler EventHandler
function world.removeEventHandler(handler) end

--- Registered handlers, keyed by the handler table itself (Scripts/World/EventHandlers.lua).
---@type table<EventHandler, EventHandler>
world.eventHandlers = {}

--- Searches a defined area to remove craters, wreckage, and debris within the volume, excluding scenery objects. (world.VolumeType)
---@param searchVolume table
---@return number
function world.removeJunk(searchVolume) end

--- Calls each registered zero-argument persistence handler, then passes its result to storageFunc(name, data).
--- Handler order is unspecified. Errors from handlers and storageFunc propagate to the caller.
---@param storageFunc fun(name:string, data:any)
function world.runPersistenceHandlers(storageFunc) end

--- Searches a defined volume for specified objects and can execute a function on each found object. (Object.Category, world.VolumeType)
---@param category table|number
---@param searchVolume table
---@param handler function
---@param data any
---@return table
function world.searchObjects(category, searchVolume, handler, data) end

--- Registers or replaces a zero-argument handler that generates persistent data.
--- Names may contain letters, digits, underscores, spaces, and hyphens only.
---@param name string
---@param handler fun():any
function world.setPersistenceHandler(name, handler) end

--- Internal/unstable runtime-only persistence helper; no contract is exposed in current plaintext scripts.
function world.setPersistencePassthrough() end

--- Event IDs and payloads are documented in references/stubs/events.lua.
---@type world.event
world.event = {}

---@class world.weather
world.weather = {}

---@class world.FogAnimationKey
---@field [1] number Time in seconds relative to the call; keys must use increasing times.
---@field [2] number Visibility in meters; zero disables fog, otherwise use 100 to 100000.
---@field [3] number Thickness in meters; zero disables fog, otherwise use 100 to 5000.

--- Get the current fog thickness in meters. Returns zero if fog is not present.
---@return number
function world.weather.getFogThickness() end

--- Get the current maximum visibility distance in meters. Returns zero if fog is not present.
---@return number
function world.weather.getFogVisibilityDistance() end

--- Gradually changes fog visibility and thickness through ordered animation keys.
--- Times are relative to the current simulation time and must increase between keys.
--- An empty table discards the current animation while retaining the current fog values.
--- Calling this function always replaces the previous animation.
---@param animation world.FogAnimationKey[]
function world.weather.setFogAnimation(animation) end

--- Instantly sets fog thickness in meters. The current fog animation is always discarded. Set zero to disable the fog. Actual limits: [100; 5000]
---@param thickness number
function world.weather.setFogThickness(thickness) end

--- Instantly sets the maximum visibility distance of fog at sea level when looking at the horizon. In meters. The current fog animation is always discarded. Set zero to disable the fog. Actual limits: [100, 100;000]
---@param visibility number
function world.weather.setFogVisibilityDistance(visibility) end

---birth places
---@class world.BirthPlace
---@field wsBirthPlace_Air number Air (1)
---@field wsBirthPlace_Ship number Ship (3)
---@field wsBirthPlace_RunWay number Runway (4)
---@field wsBirthPlace_Park number Park (5)
---@field wsBirthPlace_Heliport_Hot number Heliport Hot (9)
---@field wsBirthPlace_Heliport_Cold number Heliport Cold (10)
---@field wsBirthPlace_Ship_Cold number Ship Cold (11)
---@field wsBirthPlace_Ship_Hot number Ship Hot (12)
world.BirthPlace = {}

---volume types
---@class world.VolumeType
---@field SEGMENT number Segment (0)
---@field BOX number Box (1)
---@field SPHERE number Sphere (2)
---@field PYRAMID number Pyramid (3)
world.VolumeType = {}

------------------------------------------------------------------------------
--- coalition
------------------------------------------------------------------------------

---The coalition singleton contains functions that gets information on the all of the units within the mission. It also has two of the most powerful functions that are capable of spawning groups and static objects into the mission.
---@class coalition
coalition = {}

--- Adds a group of the specified category for the specified country using provided group data. (country.id, Group.Category)
---@param countryId number
---@param groupCategory number
---@param groupData table
---@return Group
function coalition.addGroup(countryId, groupCategory, groupData) end

--- Adds a reference point for the specified coalition, used by JTACs. (coalition.side)
---@param coalitionId number
---@param refPoint table
function coalition.addRefPoint(coalitionId, refPoint) end

--- Dynamically spawns a static object for the specified country based on the provided group data. (country.id)
--- A cargo static without `mass` gets a type default mass (uh1h_cargo 10000 kg, ammo_cargo 2000 kg, M92_MRE_Pallet 112 kg), not the units.Cargos mass.
---@param countryId number
---@param groupData table
---@return StaticObject
function coalition.addStaticObject(countryId, groupData) end

function coalition.add_dyn_group() end

--- Reports whether the unit is currently choosing cargo through DCS's internal radio UI.
---@param unitObjectId number Runtime object ID from Unit.getObjectID().
---@return boolean
function coalition.checkChooseCargo(unitObjectId) end

--- Internal/unstable helper used by DCS's descent radio UI.
function coalition.checkDescent() end

--- Returns a table of airbase objects for the specified coalition or all airbases if no coalition is specified. (coalition.side)
---@param coalitionId number|nil
---@return table
function coalition.getAirbases(coalitionId) end

--- Returns infantry groups available through DCS's internal transport radio UI.
---@param unitObjectId number Runtime object ID from Unit.getObjectID().
---@param forEmbarking boolean True selects groups offered by the Embarking submenu; false selects groups offered by the Mark submenu.
---@return Group[]|nil
function coalition.getAllDescents(unitObjectId, forEmbarking) end

--- Returns the coalition ID that a specified country belongs to. (country.id)
---@param countryId number
---@return number
function coalition.getCountryCoalition(countryId) end

--- Returns embarked groups through DCS's internal transport radio UI.
---@param unitObjectId number Runtime object ID from Unit.getObjectID().
---@return Group[]|nil
function coalition.getDescentsOnBoard(unitObjectId) end

--- Returns a table of group objects within the specified coalition and optionally filtered by group category. (coalition.side)
--- A group with several CLIENT units is listed once per unit spawned into it.
---@param coalitionId number
---@param groupCategory number|nil
---@return table
function coalition.getGroups(coalitionId, groupCategory) end

--- Returns the position of the main reference point ("bullseye") for the specified coalition. (coalition.side)
---@param coalitionId number
---@return vec3
function coalition.getMainRefPoint(coalitionId) end

--- Returns a table of unit objects currently occupied by players within the specified coalition. (coalition.side)
---@param coalitionId number
---@return table
function coalition.getPlayers(coalitionId) end

--- Returns a table of reference points defined for the specified coalition, used by JTACs. (coalition.side)
---@param coalitionId number
---@return table
function coalition.getRefPoints(coalitionId) end

--- Returns a table of unit objects that provide a specified service (ATC, AWACS, TANKER, FAC) within the specified coalition. (coalition.side, coalition.service)
---@param coalitionId number
---@param service number
---@return table
function coalition.getServiceProviders(coalitionId, service) end

--- Returns a table of static objects within the specified coalition. (coalition.side)
---@param coalitionId number
---@return table
function coalition.getStaticObjects(coalitionId) end

function coalition.remove_dyn_group() end

---coalition sides
---@class coalition.side
---@field NEUTRAL number Neutral (0)
---@field RED number Red (1)
---@field BLUE number Blue (2)
---@field ALL number All (-1)
coalition.side = {}

---coalition services
---@class coalition.service
---@field ATC number ATC (0)
---@field AWACS number AWACS (1)
---@field TANKER number Tanker (2)
---@field FAC number FAC (3)
coalition.service = {}

------------------------------------------------------------------------------
--- trigger
------------------------------------------------------------------------------

---The trigger singleton contains a number of functions that mimic actions and conditions found within the mission editor triggers.
---@class trigger
---@field action trigger.action trigger actions
---@field misc trigger.misc some misc getters
---@field smokeColor trigger.smokeColor smoke colors
---@field flareColor trigger.flareColor flare colors
trigger = {}

---smoke colors
---@class trigger.smokeColor
---@field Green number Green (0)
---@field Red number Red (1)
---@field White number White (2)
---@field Orange number Orange (3)
---@field Blue number Blue (4)
trigger.smokeColor = {}

---flare colors
---@class trigger.flareColor
---@field Green number Green (0)
---@field Red number Red (1)
---@field White number White (2)
---@field Yellow number Yellow (3)
trigger.flareColor = {}

---trigger actions
---@class trigger.action
trigger.action = {}

--- Activates the specified group if set up for "late activation."
---@param Group Group
function trigger.action.activateGroup(Group) end

--- Adds a command to the "F10 Other" radio menu to set flags within the mission.
---@param name string
---@param userFlagName string
---@param userFlagValue number
function trigger.action.addOtherCommand(name, userFlagName, userFlagValue) end

--- Adds a coalition-specific command to the "F10 Other" menu.
---@param coalition number
---@param name string
---@param userFlagName string
---@param userFlagValue string
function trigger.action.addOtherCommandForCoalition(coalition, name, userFlagName, userFlagValue) end

--- Adds a group-specific command to the "F10 Other" menu.
---@param groupId number
---@param name string
---@param userFlagName string
---@param userFlagValue string
function trigger.action.addOtherCommandForGroup(groupId, name, userFlagName, userFlagValue) end

--- Creates an arrow on the F10 map.
---@param coalition number
---@param id number
---@param startPoint vec3
---@param endPoint vec3
---@param color table
---@param fillColor table
---@param lineType number
---@param readOnly? boolean
---@param message? string
function trigger.action.arrowToAll(coalition, id, startPoint, endPoint, color, fillColor, lineType, readOnly, message) end

--- Creates a circle on the F10 map.
---@param coalition number
---@param id number
---@param center vec3
---@param radius number
---@param color table
---@param fillColor table
---@param lineType number
---@param readOnly? boolean
---@param message? string
function trigger.action.circleToAll(coalition, id, center, radius, color, fillColor, lineType, readOnly, message) end

--- Creates a smoke plume behind a specified aircraft.
---@param unitName string
---@param smokeColor number
function trigger.action.ctfColorTag(unitName, smokeColor) end

--- Deactivates the specified group.
---@param Group Group
function trigger.action.deactivateGroup(Group) end

--- Creates a large smoke effect at a specified position.
---@param position vec3
---@param preset number
---@param density number
---@param name? string
function trigger.action.effectSmokeBig(position, preset, density, name) end

--- Stops a smoke effect with a specified name.
---@param name string
function trigger.action.effectSmokeStop(name) end

--- Creates an explosion at a specified position with a specified power.
---@param position vec3
---@param power number
function trigger.action.explosion(position, power) end

--- Orders the specified ground group to resume moving.
---@param Group Group
function trigger.action.groupContinueMoving(Group) end

--- Orders the specified ground group to stop moving.
---@param Group Group
function trigger.action.groupStopMoving(Group) end

--- Creates an illumination bomb at a specified position with a specified power.
---@param position vec3
---@param power number
function trigger.action.illuminationBomb(position, power) end

--- Creates a line on the F10 map.
---@param coalition number
---@param id number
---@param startPoint vec3
---@param endPoint vec3
---@param color table
---@param lineType number
---@param readOnly? boolean
---@param message? string
function trigger.action.lineToAll(coalition, id, startPoint, endPoint, color, lineType, readOnly, message) end

--- Adds a mark point to all on the F10 map.
---@param id number
---@param text string
---@param point vec3
---@param readOnly? boolean
---@param message? string
function trigger.action.markToAll(id, text, point, readOnly, message) end

--- Adds a mark point to a coalition on the F10 map.
---@param id number
---@param text string
---@param point vec3
---@param coalitionId number
---@param readOnly? boolean
---@param message? string
function trigger.action.markToCoalition(id, text, point, coalitionId, readOnly, message) end

--- Adds a mark point to a group on the F10 map.
---@param id number
---@param text string
---@param point vec3
---@param groupId number
---@param readOnly? boolean
---@param message? string
function trigger.action.markToGroup(id, text, point, groupId, readOnly, message) end

--- Creates a defined shape on the F10 map.
---@param shapeId number
---@param coalition number
---@param id number
---@param point1 vec3
---@param color table
---@param fillColor table
---@param lineType number
---@param readOnly? boolean
---@param message? string
function trigger.action.markupToAll(shapeId, coalition, id, point1, color, fillColor, lineType, readOnly, message) end

--- Plays a sound file to all players.
---@param soundfile string
function trigger.action.outSound(soundfile) end

function trigger.action.outSoundStop() end

--- Plays a sound file to all players in the specified coalition.
---@param coalition number
---@param soundfile string
function trigger.action.outSoundForCoalition(coalition, soundfile) end

--- Plays a sound file to all players in the specified country.
---@param country number
---@param soundfile string
function trigger.action.outSoundForCountry(country, soundfile) end

--- Plays a sound file to all players in the specified group.
---@param groupId number
---@param soundfile string
function trigger.action.outSoundForGroup(groupId, soundfile) end

--- Plays a sound file to all players in the specified unit.
---@param unitId number
---@param soundfile string
function trigger.action.outSoundForUnit(unitId, soundfile) end

--- Displays text to all players for the specified time.
---@param text string
---@param displayTime number
---@param clearview? boolean
function trigger.action.outText(text, displayTime, clearview) end

--- Displays text to players in a specified coalition for a set time.
---@param coalition number
---@param text string
---@param displayTime number
---@param clearview? boolean
function trigger.action.outTextForCoalition(coalition, text, displayTime, clearview) end

--- Displays text to players in a specified country for a set time.
---@param country number
---@param text string
---@param displayTime number
---@param clearview? boolean
function trigger.action.outTextForCountry(country, text, displayTime, clearview) end

--- Displays text to players in a specified group for a set time.
---@param groupId number
---@param text string
---@param displayTime number
---@param clearview? boolean
function trigger.action.outTextForGroup(groupId, text, displayTime, clearview) end

--- Displays text to players in a specified unit for a set time.
---@param unitId number
---@param text string
---@param displayTime number
---@param clearview? boolean
function trigger.action.outTextForUnit(unitId, text, displayTime, clearview) end

--- Pushes the specified task index to the front of the tasking queue for the group.
---@param Group Group
---@param taskIndex number
function trigger.action.pushAITask(Group, taskIndex) end

--- Creates a quadrilateral on the F10 map.
---@param coalition number
---@param id number
---@param point1 vec3
---@param point2 vec3
---@param point3 vec3
---@param point4 vec3
---@param color table
---@param fillColor table
---@param lineType number
---@param readOnly? boolean
---@param message? string
function trigger.action.quadToAll(coalition, id, point1, point2, point3, point4, color, fillColor, lineType, readOnly, message) end

--- Transmits an audio file from a specific point on a given frequency.
---@param filename string
---@param point vec3
---@param modulation number
---@param loop boolean
---@param frequency number
---@param power number
---@param name? string
function trigger.action.radioTransmission(filename, point, modulation, loop, frequency, power, name) end

--- Creates a rectangle on the F10 map.
---@param coalition number
---@param id number
---@param startPoint vec3
---@param endPoint vec3
---@param color table
---@param fillColor table
---@param lineType number
---@param readOnly? boolean
---@param message? string
function trigger.action.rectToAll(coalition, id, startPoint, endPoint, color, fillColor, lineType, readOnly, message) end

--- Removes a mark from the F10 map.
---@param id number
function trigger.action.removeMark(id) end

--- Removes the specified command from the "F10 Other" radio menu.
---@param name string
function trigger.action.removeOtherCommand(name) end

--- Removes a coalition-specific command from the "F10 Other" menu.
---@param coalitionId number
---@param name string
function trigger.action.removeOtherCommandForCoalition(coalitionId, name) end

--- Removes a group-specific command from the "F10 Other" menu.
---@param groupId number
---@param name string
function trigger.action.removeOtherCommandForGroup(groupId, name) end

--- Sets the specified task index as the only active task for the group.
---@param Group Group
---@param taskIndex number
function trigger.action.setAITask(Group, taskIndex) end

--- Turns the group's AI off, only for ground and ship groups.
---@param Group Group
function trigger.action.setGroupAIOff(Group) end

--- Turns the group's AI on, only for ground and ship groups.
---@param Group Group
function trigger.action.setGroupAIOn(Group) end

--- Updates the color of an existing mark.
---@param id number
---@param color table
function trigger.action.setMarkupColor(id, color) end

--- Updates the fill color of an existing mark.
---@param id number
---@param colorFill table
function trigger.action.setMarkupColorFill(id, colorFill) end

--- Updates the font size of text on an existing mark.
---@param id number
---@param fontSize number
function trigger.action.setMarkupFontSize(id, fontSize) end

--- Updates the endpoint of an existing line or shape mark.
---@param id number
---@param vec3 table
function trigger.action.setMarkupPositionEnd(id, vec3) end

--- Updates the start point of an existing line or shape mark.
---@param id number
---@param vec3 table
function trigger.action.setMarkupPositionStart(id, vec3) end

--- Updates the radius of an existing circular mark.
---@param id number
---@param radius number
function trigger.action.setMarkupRadius(id, radius) end

--- Updates the text of a markup drawing (textToAll and other *ToAll shapes) on the F10 map. On a mark point (markToAll/markToCoalition/markToGroup or a player mark) it changes only the stored text that world.getMarkPanels() returns: the mark's window keeps its displayed text, and no S_EVENT_MARK_CHANGE fires. To change a mark point's text on screen, remove it and add a new mark.
---@param id number
---@param text string
function trigger.action.setMarkupText(id, text) end

--- Updates the line type of an existing mark.
---@param id number
---@param typeLine number
function trigger.action.setMarkupTypeLine(id, typeLine) end

--- Sets the internal cargo mass for a specified unit.
---@param unitName string
---@param mass number
function trigger.action.setUnitInternalCargo(unitName, mass) end

--- Sets the value of a user flag.
---@param flag string
---@param value number|boolean
function trigger.action.setUserFlag(flag, value) end

--- Creates a signal flare at a specified position with a specified color and azimuth.
---@param position vec3
---@param color number
---@param azimuth number
function trigger.action.signalFlare(position, color, azimuth) end

--- Creates a smoke plume at a specified position with a specified color.
---@param position vec3
---@param color number
function trigger.action.smoke(position, color) end

--- Stops the named radio transmission.
---@param name string
function trigger.action.stopRadioTransmission(name) end

--- Creates text on the F10 map.
---@param coalition number
---@param id number
---@param point vec3
---@param color table
---@param fillColor table
---@param fontSize number
---@param readOnly boolean
---@param text string
function trigger.action.textToAll(coalition, id, point, color, fillColor, fontSize, readOnly, text) end

--- Internal/unstable runtime-only helper; no contract is exposed in current plaintext scripts.
function trigger.action.userEvent() end

---trigger misc
---@class trigger.misc
trigger.misc = {}

--- Returns the value of a user flag.
---@param flag string
---@return number
function trigger.misc.getUserFlag(flag) end

--- Returns a runtime circle; quads use an enclosing circle. Exact corners are in
--- `env.mission.triggers.zones[*].verticies`. Linked centers follow unit position and heading.
---@param zoneName string
---@return TriggerZone|nil
function trigger.misc.getZone(zoneName) end

--- Adds a trigger zone to the mission with the provided data, e.g. `{name, type = 0, x, y, radius, hidden}`.
--- Returns `{name, zoneId}`; AI tasks reference the zone by `zoneId`.
---@param zoneData table
---@return { name: string, zoneId: integer }
function trigger.misc.addZone(zoneData) end

--- Adds a trigger to the mission.
---@param trig env.mission.trig|table
---@return env.mission.trig
function trigger.misc.addTrigger(trig) end

------------------------------------------------------------------------------
--- coord
------------------------------------------------------------------------------

---The coord singleton contains functions used to convert coordinates between the game's XYZ, Longitude and Latitude, and the MGRS coordinate systems.
---@class coord
coord = {}

--- Converts latitude, longitude, and altitude to game world coordinates (vec3).
---@param latitude number
---@param longitude number
---@param altitude number
---@return vec3
function coord.LLtoLO(latitude, longitude, altitude) end

--- Converts game world coordinates (vec3) to latitude, longitude, and altitude.
---@param point vec3
---@return number
---@return number
---@return number
function coord.LOtoLL(point) end

--- Returns an MGRS table from the latitude and longitude coordinates provided.
---@param latitude number
---@param longitude number
---@return MGRS
function coord.LLtoMGRS(latitude, longitude) end

--- Converts an MGRS table to latitude, longitude, and altitude.
---@param mgrs MGRS
---@return number
---@return number
---@return number
function coord.MGRStoLL(mgrs) end

------------------------------------------------------------------------------
--- missionCommands
------------------------------------------------------------------------------

---The missionCommands singleton allows for greater access and flexibility of use for the F10 Other radio menu. Added commands can contain sub-menus and directly call lua functions.
---@class missionCommands
missionCommands = {}

--- Adds a command to the "F10 Other" menu.
---@param name string
---@param path table|nil
---@param functionToRun function
---@param arg any
---@param ... any
---@return table
function missionCommands.addCommand(name, path, functionToRun, arg, ...) end

--- Adds a coalition-specific command to the F10 menu.
---@param coalitionSide number
---@param name string
---@param path table|nil
---@param functionToRun function
---@param arg any
---@param ... any
---@return table
function missionCommands.addCommandForCoalition(coalitionSide, name, path, functionToRun, arg, ...) end

--- Adds a group-specific command to the F10 menu. It is shown to every client in the group; the callback
--- receives only its argument, not the clicking player.
---@param groupId number
---@param name string
---@param path table|nil
---@param functionToRun function
---@param arg any
---@param ... any
---@return table
function missionCommands.addCommandForGroup(groupId, name, path, functionToRun, arg, ...) end

--- Creates a submenu in the F10 radio menu.
---@param name string
---@param path table|nil
---@return table
function missionCommands.addSubMenu(name, path) end

--- Creates a coalition-specific submenu in the F10 menu.
---@param coalitionSide number
---@param name string
---@param path table|nil
---@return table
function missionCommands.addSubMenuForCoalition(coalitionSide, name, path) end

--- Creates a group-specific submenu in the F10 menu.
---@param groupId number
---@param name string
---@param path table|nil
---@return table
function missionCommands.addSubMenuForGroup(groupId, name, path) end

--- Executes the action for the menu item with specified index in the F10 menu.
---@param index number
function missionCommands.doAction(index) end

--- Removes an item or submenu from the F10 radio menu.
---@param path string|table|nil
function missionCommands.removeItem(path) end

--- Removes a coalition-specific item or submenu from the F10 menu.
---@param coalitionSide number
---@param path table|nil
function missionCommands.removeItemForCoalition(coalitionSide, path) end

--- Removes a group-specific item or submenu from the F10 menu.
---@param groupId number
---@param path table|nil
function missionCommands.removeItemForGroup(groupId, path) end

------------------------------------------------------------------------------
--- VoiceChat
------------------------------------------------------------------------------

--- VoiceChat definitions are maintained at `../dcs-lua/references/stubs/packages/VoiceChat.lua`.

------------------------------------------------------------------------------
--- net
------------------------------------------------------------------------------

--- net package definitions are maintained in `../dcs-lua/references/stubs/packages/net.lua`.
---@type net
net = {}

------------------------------------------------------------------------------
--- EventHandler
------------------------------------------------------------------------------

---helper class for world.addEventHandler functions
---@class EventHandler
---@field onEvent fun(self:EventHandler, event:Event) Called as handler:onEvent(event) for every event (Scripts/World/EventHandlers.lua).

--- Event payload types are documented in references/stubs/events.lua.

------------------------------------------------------------------------------
--- Object
------------------------------------------------------------------------------

---Represents an object with body, unique name, category and type.
---@class Object
---@field Category Object.Category
---@field Desc Object.Desc
Object = {}

--- Cancels cargo previously selected with StaticObject.chooseCargo.
---@param self Object
function Object.cancelChoosingCargo(self) end

--- Destroys the object, physically removing it from the game world without creating an event.
---@param self Object|table
function Object.destroy(self) end

--- Returns the object's descriptor attributes, or nil if it has none.
---@param self Object
---@return table<string, boolean>|nil
function Object.getAttributes(self) end

--- Returns the category of the object as an enumerator.
---@param self Object
---@return Object.Category
function Object.getCategory(self) end

--- Returns the name of the object.
---@param self Object
---@return string
function Object.getName(self) end

--- Returns the object's position.
---@param self Object
---@return vec3
function Object.getPoint(self) end

--- Returns the object's current position and orientation.
---@param self Object
---@return Position3
function Object.getPosition(self) end

--- Returns the type name of the object.
---@param self Object
---@return string
function Object.getTypeName(self) end

--- Returns the object's velocity vectors.
---@param self Object
---@return vec3
function Object.getVelocity(self) end

--- Returns true if the object has the specified attribute.
---@param self Object
---@param attribute string
---@return boolean
function Object.hasAttribute(self, attribute) end

--- Returns true if the object is in the air.
---@param self Object
---@return boolean
function Object.inAir(self) end

--- Returns true if the object currently exists in the mission. A damaged client aircraft (life 1, MP server) returns false while it is still flown; see dcs-sse Events.
---@param self Object
---@return boolean
function Object.isExist(self) end

---All objects description tables contain these values. Every other value is dependent on the type of object it is; aircraft, building, ground unit, airbase, etc.
---@class Object.Desc
---@field life number initial life level
---@field box Box3 bounding box of collision geometry

---Enumerator for object categories.
---@class Object.Category
---@field UNIT number Unit (1)
---@field WEAPON number Weapon (2)
---@field STATIC number Static object (3)
---@field BASE number Base (4)
---@field SCENERY number Scenery object (5)
---@field CARGO number Cargo (6)
Object.Category = {}

------------------------------------------------------------------------------
--- SceneryObject
------------------------------------------------------------------------------

---Represents all objects placed on the map. Bridges, buildings, etc.
---Object.getName() on scenery returns the map object ID, e.g. "251068745".
---@class SceneryObject:Object
SceneryObject = {}

--- Returns the scenery object's descriptor.
---@param self SceneryObject
---@return Object.Desc
function SceneryObject.getDesc(self) end

--- Returns the current "life" of the scenery object.
---@param self SceneryObject
---@return number
function SceneryObject.getLife(self) end

--- Returns a description table of the specified Object type.
---@param typename string
---@return Object.Desc
function SceneryObject.getDescByName(typename) end

------------------------------------------------------------------------------
--- CoalitionObject
------------------------------------------------------------------------------

---Represents all objects that may belong to a coalition: units, airbases, static objects, weapon.
---@class CoalitionObject:Object
CoalitionObject = {}

--- Returns the coalition that the object currently belongs to.
---@param self CoalitionObject
---@return number
function CoalitionObject.getCoalition(self) end

--- Returns the object's internal communicator handle.
---@param self CoalitionObject
---@return table
function CoalitionObject.getCommunicator(self) end

--- Returns the country that the object currently belongs to.
---@param self CoalitionObject
---@return number
function CoalitionObject.getCountry(self) end

--- Returns the object's force category name.
---@param self CoalitionObject
---@return string
function CoalitionObject.getForcesName(self) end

------------------------------------------------------------------------------
--- Unit
------------------------------------------------------------------------------

---Represents units: airplanes, helicopters, vehicles, ships and armed ground structures.
---@class Unit:CoalitionObject
---@field Category Unit.Category
---@field Desc Unit.Desc
---@field OpticType Unit.OpticType
---@field RadarType Unit.RadarType
---@field RefuelingSystem Unit.RefuelingSystem
---@field SensorType Unit.SensorType
Unit = {}

--- Loads cargo previously selected with StaticObject.chooseCargo onto this unit.
---@param self Unit
function Unit.LoadOnBoard(self) end

--- Reports whether the legacy carrier radio menu should be shown.
---@param self Unit
---@return boolean
function Unit.OldCarrierMenuShow(self) end

--- Unloads one of the cargo objects returned by Unit.getCargosOnBoard.
---@param self Unit
---@param cargo StaticObject
function Unit.UnloadCargo(self, cargo) end

--- Reports whether the unit can use ship landing communications.
---@param self Unit
---@return boolean
function Unit.canShipLanding(self) end

--- Reports the ramp flag set by Unit.openRamp; independent of mechanimations states.
---@param self Unit
---@return boolean
function Unit.checkOpenRamp(self) end

--- Starts disembarking the onboard group with the given group ID.
---@param self Unit
---@param groupId number
function Unit.disembarking(self, groupId) end

--- Sets radar emissions on or off.
---@param self Unit
---@param setting boolean
function Unit.enableEmission(self, setting) end

--- Returns the airbase associated with a unit that represents an airbase, or nil for an ordinary unit.
--- This does not return the airfield where an aircraft is currently parked or based.
---@param self Unit
---@return Airbase|nil
function Unit.getAirbase(self) end

--- Returns ammunition details.
---@param self Unit
---@return table
function Unit.getAmmo(self) end

--- Returns the unit with the specified name.
---@param name string
---@return Unit
function Unit.getByName(name) end

--- Returns the callsign of the unit.
---@param self Unit
---@return string
function Unit.getCallsign(self) end

--- Returns cargo objects currently loaded on board, or nil when unavailable.
---@param self Unit
---@return StaticObject[]|nil
function Unit.getCargosOnBoard(self) end

--- Returns the category of the unit.
---@param self Unit
---@return Unit.Category
function Unit.getCategoryEx(self) end

--- Returns the controller of the unit.
---@param self Unit
---@return Controller
function Unit.getController(self) end

--- Returns the unit's descriptor.
---@param self Unit
---@return Unit.Desc
function Unit.getDesc(self) end

--- Returns a description table of the specified Object type.
---@param typename string
---@return Unit.Desc
function Unit.getDescByName(typename) end

--- Returns the unit's troop-transport capacity, or nil if not applicable.
---@param self Unit
---@return number|nil
function Unit.getDescentCapacity(self) end

--- Returns the number of embarked troops (Embarking) and reserve, or nil values when unsupported. Embarked units keep isExist() and isActive() true.
---@param self Unit
---@return number|nil count
---@return number|nil reserve
function Unit.getDescentOnBoard(self) end

--- Returns the value of an animation argument.
---@param self Unit
---@param arg number
---@return number
function Unit.getDrawArgumentValue(self, arg) end

--- Returns the current fuel level as a percentage.
---@param self Unit
---@return number
function Unit.getFuel(self) end

--- Returns the low-fuel threshold fraction, or nil when unavailable.
---@param self Unit
---@return number|nil
function Unit.getFuelLowState(self) end

--- Returns the group the unit belongs to.
---@param self Unit
---@return Group
function Unit.getGroup(self) end

--- Returns the unique mission id of the unit.
---@param self Unit
---@return number|string Dynamic SSE IDs can be decimal strings; use tonumber for numeric task fields.
function Unit.getID(self) end

--- Returns the current life of the unit.
---@param self Unit
---@return number
function Unit.getLife(self) end

--- Returns the initial life value of the unit.
---@param self Unit
---@return number
function Unit.getLife0(self) end

--- Returns the helicopter's F6 cargo list: cargo statics with canCargo = true closer than the descriptor's cargo_radius_in_menu (default 2000 m) and at most cargo_max_weight (default 5000 kg); any cargo type. Returns an empty list for airplanes.
---@param self Unit
---@return StaticObject[]|nil
function Unit.getNearestCargos(self) end

--- Returns nearby cargo objects loadable into this aircraft.
---@param self Unit
---@return StaticObject[]|nil
function Unit.getNearestCargosForAircraft(self) end

--- Returns the unit's default index within its group.
---@param self Unit
---@return number
function Unit.getNumber(self) end

--- Returns the runtime object ID of the unit.
---@param self Unit
---@return number
function Unit.getObjectID(self) end

--- Returns the player's name if controlled by a player.
---@param self Unit
---@return string|nil
function Unit.getPlayerName(self) end

--- Returns radar status and the tracked object.
---@param self Unit
---@return boolean
---@return Object
function Unit.getRadar(self) end

--- Returns the unit's seat status records.
---@param self Unit
---@return table
function Unit.getSeats(self) end

--- Returns installed sensor descriptors/capabilities, not live readings or contacts.
---@param self Unit
---@return table
function Unit.getSensors(self) end

--- Reports whether the unit currently has an associated carrier.
---@param self Unit
---@return boolean
function Unit.hasCarrier(self) end

--- Returns true if the unit has the specified sensor capability; it does not query live sensor state.
---@param self Unit
---@param sensorType number
---@param subCategory number
---@return boolean
function Unit.hasSensors(self, sensorType, subCategory) end

--- Returns true if the unit is activated.
---@param self Unit
---@return boolean
function Unit.isActive(self) end

--- Returns whether the unit is alive; a severely damaged broken unit can still be alive.
---@param self Unit
---@return boolean
function Unit.isAlive(self) end

--- Returns whether damage has made the unit functionally disabled; this can be true while `isAlive()` is true and `isDead()` is false.
---@param self Unit
---@return boolean
function Unit.isBroken(self) end

--- Returns whether the unit is dead; this is distinct from a living but broken unit.
---@param self Unit
---@return boolean
function Unit.isDead(self) end

--- Returns whether the unit remains operationally functional. Current runtime tests support `isEffective() == isAlive() and not isBroken()`.
---@param self Unit
---@return boolean
function Unit.isEffective(self) end

--- Adds a smoke marker at the configured disembarkation area for the onboard group with the given group ID.
--- Requires a Disembarking task configured for that group.
---@param self Unit
---@param groupId number
function Unit.markDisembarkingTask(self, groupId) end

--- Sets the ramp flag reported by Unit.checkOpenRamp. Does not change mechanimations states such as CargoBayGates.
---@param self Unit
---@param open boolean
function Unit.openRamp(self, open) end

--- Returns whether the unit supports VTOL landing areas.
---@param self Unit
---@return boolean
function Unit.vtolableLA(self) end

---@class Unit.Desc:Object.Desc
---@field attributes table<string, boolean> Named semantic classifications exposed by Unit.getAttributes and Unit.hasAttribute.
---@field category Unit.Category Unit subtype such as airplane, helicopter, ground unit, ship, or structure.
---@field fuelMassMax number Maximum internal fuel mass in kilograms.
---@field typeName string Exact database unit type name.

---Enumerator for unit categories.
---@class Unit.Category
---@field AIRPLANE number Airplane (0)
---@field HELICOPTER number Helicopter (1)
---@field GROUND_UNIT number Ground unit (2)
---@field SHIP number Ship (3)
---@field STRUCTURE number Structure (4)
Unit.Category = {}

---Enumerator for refueling systems.
---@class Unit.RefuelingSystem
---@field BOOM_AND_RECEPTACLE number Boom and receptacle (0)
---@field PROBE_AND_DROGUE number Probe and drogue (1)
Unit.RefuelingSystem = {}

---Enumerator for sensor types.
---@class Unit.SensorType
---@field OPTIC number Optic (0)
---@field RADAR number Radar (1)
---@field IRST number IRST (2)
---@field RWR number RWR (3)
Unit.SensorType = {}

---Enumerator for optic types.
---@class Unit.OpticType
---@field TV number TV (0)
---@field LLTV number LLTV (1)
---@field IR number IR (2)
Unit.OpticType = {}

---Enumerator for radar types.
---@class Unit.RadarType
---@field AS number Air-to-surface (0)
---@field SS number Surface-to-surface (1)
Unit.RadarType = {}

------------------------------------------------------------------------------
--- Airbase
------------------------------------------------------------------------------

---Represents airbases: airdromes, helipads and ships with flying decks or landing pads.
---@class Airbase:CoalitionObject
Airbase = {}

--- Enables or disables auto capture.
---@param self Airbase
---@param setting boolean
function Airbase.autoCapture(self, setting) end

--- Returns the auto capture setting.
---@param self Airbase
---@return boolean
function Airbase.autoCaptureIsOn(self) end

--- Returns the airbase with the specified name.
---@param name string
---@return Airbase
function Airbase.getByName(name) end

--- Returns the callsign.
---@param self Airbase
---@return string
function Airbase.getCallsign(self) end

--- Returns the category.
---@param self Airbase
---@return Airbase.Category
function Airbase.getCategoryEx(self) end

--- Returns the airbase's descriptor.
---@param self Airbase
---@return Airbase.Desc
function Airbase.getDesc(self) end

--- Returns a description table for the type.
---@param typename string
---@return Airbase.Desc
function Airbase.getDescByName(typename) end

--- Returns generated-task tower data containing `pos`.
---@param self Airbase
---@return Airbase.DispatcherTowerPosition
function Airbase.getDispatcherTowerPos(self) end

--- Returns the mission ID.
---@param self Airbase
---@return number
function Airbase.getID(self) end

--- Returns the nearest airbase belonging to the specified coalition.
---@param point vec3
---@param coalitionId number
---@return Airbase|nil
function Airbase.getNearest(point, coalitionId) end

--- Returns parking data.
---@param self Airbase
---@param available? boolean
---@return table
function Airbase.getParking(self, available) end

--- Returns whether ATC is radio silent.
---@param self Airbase
---@return boolean
function Airbase.getRadioSilentMode(self) end

--- Returns runway information.
---@param self Airbase
---@return table
function Airbase.getRunways(self) end

--- Returns the associated unit or static object.
---@param self Airbase
---@param unitIndex number
---@return Unit|nil
function Airbase.getUnit(self, unitIndex) end

--- Returns the associated warehouse.
---@param self Airbase
---@return Warehouse
function Airbase.getWarehouse(self) end

--- Returns the airbase's internal world ID.
---@param self Airbase
---@return number
function Airbase.getWorldID(self) end

--- Sets the coalition.
---@param self Airbase
---@param coalition number
function Airbase.setCoalition(self, coalition) end

--- Sets ATC radio silent mode.
---@param self Airbase
---@param silent boolean
function Airbase.setRadioSilentMode(self, silent) end

---Airbase description table.
---@class Airbase.Desc:Object.Desc
---@field category Airbase.Category

---@class Airbase.DispatcherTowerPosition
---@field pos vec3

---Enumerator for airbase categories.
---@class Airbase.Category
---@field AIRDROME number Airdrome (0)
---@field HELIPAD number Helipad (1)
---@field SHIP number Ship (2)
Airbase.Category = {}

------------------------------------------------------------------------------
--- Weapon
------------------------------------------------------------------------------

---Represents a weapon object: shell, rocket, missile and bomb
---@class Weapon:CoalitionObject
---@field flag Weapon.Flag Bitmask values used by task fields such as FireAtPoint.params.weaponType.
Weapon = {}

--- Returns the category.
---@param self Weapon
---@return Weapon.Category
function Weapon.getCategoryEx(self) end

--- Returns the weapon's descriptor.
---@param self Weapon
---@return Weapon.Desc
function Weapon.getDesc(self) end

--- Returns the launching unit.
---@param self Weapon
---@return Unit|nil
function Weapon.getLauncher(self) end

--- Returns the target object.
---@param self Weapon
---@return Object|nil
function Weapon.getTarget(self) end

---Runtime weapon-type bitmasks. Composite values can be used directly or combined from category flags.
---@class Weapon.Flag
---@field AR_AAM number 134217728
---@field AllWeapon number # -1
---@field AntiRadarMissile number 32768
---@field AntiRadarMissile2 number 1073741824
---@field AntiShipMissile number 65536
---@field AntiTankMissile number 131072
---@field AnyAAM number 264241152
---@field AnyAAWeapon number 1069547520
---@field AnyAGWeapon number 2956984318
---@field AnyASM number 4161536
---@field AnyAutonomousMissile number 36012032
---@field AnyBomb number 2147485694
---@field AnyMissile number 268402688
---@field AnyRocket number 30720
---@field AnyShell number 258503344128
---@field AnyTorpedo number 4294967296
---@field AnyUnguidedBomb number 2147485680
---@field AnyWeapon number 265214230526
---@field ArmWeapon number 213674609662
---@field BuiltInCannon number 536870912
---@field CandleBomb number 1024
---@field CandleRocket number 8192
---@field Cannons number 805306368
---@field ClusterBomb number 256
---@field ConventionalShell number 206963736576
---@field CruiseMissile number 2097152
---@field Decoys number 8589934592
---@field Dispencer number 512
---@field FAEBomb number 128
---@field FireAndForgetASM number 262144
---@field GUN_POD number 268435456
---@field GuidedASM number 1572864
---@field GuidedBomb number 14
---@field GuidedShell number 137438953472
---@field GuidedWeapon number 137707356174
---@field HEBomb number 16
---@field HeavyRocket number 16384
---@field IR_AAM number 33554432
---@field IlluminationShell number 34359738368
---@field LGB number 2
---@field LRAAM number 16777216
---@field LaserASM number 524288
---@field LightRocket number 2048
---@field MRAAM number 8388608
---@field MarkerRocket number 4096
---@field MarkerShell number 51539607552
---@field MarkerWeapon number 51539620864
---@field NapalmBomb number 64
---@field NoWeapon number 0
---@field ParachuteBomb number 2147483648
---@field Penetrator number 32
---@field SAR_AAM number 67108864
---@field SNSGB number 8
---@field SRAAM number 4194304
---@field SmokeShell number 17179869184
---@field SubmunitionDispenserShell number 68719476736
---@field TacticASM number 1835008
---@field TeleASM number 1048576
---@field Torpedo number 4294967296
---@field TvGB number 4
---@field UnguidedWeapon number 2952822768
Weapon.flag = {}

---Warhead description table.
---@class Weapon.Warhead
---@field type Weapon.WarheadType
---@field caliber number|nil
---@field explosiveMass number|nil for HE and AP(+HE) warheads only
---@field mass number|nil
---@field shapedExplosiveArmorThickness number|nil for shaped explosive warheads only
---@field shapedExplosiveMass number|nil for shaped explosive warheads only

---Weapon description table.
---@class Weapon.Desc:Object.Desc
---@field category Weapon.Category
---@field warhead.type Weapon.WarheadType
---@field warhead.mass number Mass

---Missile description table.
---@class Weapon.DescMissile:Weapon.Desc
---@field guidance Weapon.GuidanceType
---@field rangeMin number
---@field rangeMaxAltMin number
---@field rangeMaxAltMax number
---@field altMin number
---@field altMax number
---@field Nmax number
---@field fuseDist number

---Rocket description table.
---@class Weapon.DescRocket:Weapon.Desc
---@field distMin number
---@field distMax number

---Bomb description table.
---@class Weapon.DescBomb:Weapon.Desc
---@field guidance Weapon.GuidanceType
---@field altMin number
---@field altMax number

---Enumerator for weapon categories.
---@class Weapon.Category
---@field SHELL number Shell (0)
---@field MISSILE number Missile (1)
---@field ROCKET number Rocket (2)
---@field BOMB number Bomb (3)
Weapon.Category = {}

---Enumerator for weapon guidance types.
---@class Weapon.GuidanceType
---@field INS number INS (1)
---@field IR number IR (2)
---@field RADAR_ACTIVE number Active Radar (3)
---@field RADAR_SEMI_ACTIVE number Semi-Active Radar (4)
---@field RADAR_PASSIVE number Passive Radar (5)
---@field TV number TV (6)
---@field LASER number LASER (7)
---@field TELE number TELE (8)
Weapon.GuidanceType = {}

---Enumerator for missile categories.
---@class Weapon.MissileCategory
---@field AAM number AAM (1)
---@field SAM number SAM (2)
---@field BM number BM (3)
---@field ANTI_SHIP number Anti-Ship (4)
---@field CRUISE number Cruise (5)
---@field OTHER number Other (6)
Weapon.MissileCategory = {}

---Enumerator for warhead types.
---@class Weapon.WarheadType
---@field AP number AP (0)
---@field HE number HE (1)
---@field SHAPED_EXPLOSIVE number Shaped Explosive (2)
Weapon.WarheadType = {}

------------------------------------------------------------------------------
--- StaticObject
------------------------------------------------------------------------------

---Represents static objects added in the Mission Editor or via scripting commands.
---@class StaticObject:CoalitionObject
StaticObject = {}

--- Selects this cargo for the calling unit's subsequent cargo operation.
---@param self StaticObject
function StaticObject.chooseCargo(self) end

--- Returns the static object with the specified name.
---@param name string
---@return StaticObject
function StaticObject.getByName(name) end

--- Returns the static object's descriptor.
---@param self StaticObject
---@return Object.Desc
function StaticObject.getDesc(self) end

--- Returns a cargo display name.
---@param self StaticObject
---@return string
function StaticObject.getCargoDisplayName(self) end

--- Returns cargo mass in kg.
---@param self StaticObject
---@return number
function StaticObject.getCargoWeight(self) end

--- Returns a description table for the type.
---@param typename string
---@return Object.Desc
function StaticObject.getDescByName(typename) end

--- Returns an animation argument value.
---@param self StaticObject
---@param arg number
---@return number
function StaticObject.getDrawArgumentValue(self, arg) end

--- Returns the mission ID.
---@param self StaticObject
---@return number|string Dynamic SSE IDs can be decimal strings; use tonumber for numeric task fields.
function StaticObject.getID(self) end

--- Returns current life.
---@param self StaticObject
---@return number
function StaticObject.getLife(self) end

---Enumerator for static object categories.
---@class StaticObject.Category
---@field VOID number Void (0)
---@field UNIT number Unit (1)
---@field WEAPON number Weapon (2)
---@field STATIC number Static object (3)
---@field BASE number Base (4)
---@field SCENERY number Scenery object (5)
---@field CARGO number Cargo (6)
StaticObject.Category = {}

------------------------------------------------------------------------------
--- Group
------------------------------------------------------------------------------

---Represents a group of units.
---@class Group
Group = {}

--- Activates the group.
---@param self Group
function Group.activate(self) end

--- Destroys the group.
---@param self Group
function Group.destroy(self) end

--- Begins embarking this group onto the unit identified by its runtime object ID.
---@param self Group
---@param helicopterObjectId number
function Group.embarking(self, helicopterObjectId) end

--- Sets radar emissions.
---@param self Group
---@param setting boolean
function Group.enableEmission(self, setting) end

--- Returns the group with the specified name.
---@param name string
---@return Group
function Group.getByName(name) end

--- Returns the category.
---@param self Group
---@return Group.Category
function Group.getCategory(self) end

--- Returns the category.
---@param self Group
---@return Group.Category
function Group.getCategoryEx(self) end

--- Returns the coalition.
---@param self Group
---@return number
function Group.getCoalition(self) end

--- Returns the controller.
---@param self Group
---@return Controller
function Group.getController(self) end

--- Returns the mission ID.
---@param self Group
---@return number
function Group.getID(self) end

--- Returns the initial size. No usable value for CLIENT groups (e.g. 0, 1651404578).
---@param self Group
---@return number
function Group.getInitialSize(self) end

--- Returns the name.
---@param self Group
---@return string
function Group.getName(self) end

--- Returns the current size. A dead CLIENT unit stays counted until its player leaves the slot or respawns.
---@param self Group
---@return number
function Group.getSize(self) end

--- Returns a unit by index.
---@param self Group
---@param unitIndex number
---@return Unit|nil
function Group.getUnit(self, unitIndex) end

--- Returns all units. A dead CLIENT unit stays listed (isExist() false) until its player leaves the slot or respawns.
---@param self Group
---@return table
function Group.getUnits(self) end

--- Returns whether the group exists.
---@param self Group
---@return boolean
function Group.isExist(self) end

--- Adds or removes a smoke marker at this group's position.
--- Requires an EmbarkToTransport task configured for the group.
---@param self Group
---@param marked boolean
function Group.markGroup(self, marked) end

---Enumerator for group categories.
---@class Group.Category
---@field AIRPLANE number Airplane (0)
---@field HELICOPTER number Helicopter (1)
---@field GROUND number Ground (2)
---@field SHIP number Ship (3)
---@field TRAIN number Train (4)
Group.Category = {}

------------------------------------------------------------------------------
--- Controller
------------------------------------------------------------------------------

---Represents a controller of a unit or group.
---@class Controller
Controller = {}

--- Returns detected targets.
---@param self Controller
---@param detectionType1 number
---@param detectionType2 number
---@param detectionType3 number
---@param ... any
---@return table
function Controller.getDetectedTargets(self, detectionType1, detectionType2, detectionType3, ...) end

--- Returns true if the controller has a task; this does not confirm execution, movement, or incomplete objectives.
---@param self Controller
---@return boolean
function Controller.hasTask(self) end

--- Returns detection details.
---@param self Controller
---@param target Object
---@param detectionType1 number
---@param detectionType2 number
---@param detectionType3 number
---@param ... any
---@return table
function Controller.isTargetDetected(self, target, detectionType1, detectionType2, detectionType3, ...) end

--- Forces awareness of a target.
---@param self Controller
---@param object Object
---@param type boolean
---@param distance boolean
function Controller.knowTarget(self, object, type, distance) end

--- Removes the top task.
---@param self Controller
function Controller.popTask(self) end

--- Pushes a task.
---@param self Controller
---@param task Task
function Controller.pushTask(self, task) end

--- Resets the current task.
---@param self Controller
function Controller.resetTask(self) end

--- Sets altitude.
---@param self Controller
---@param altitude number
---@param keep boolean
---@param altType string
function Controller.setAltitude(self, altitude, keep, altType) end

--- Sets an instant command.
---@param self Controller
---@param command Command
function Controller.setCommand(self, command) end

--- Enables or disables the controller.
---@param self Controller
---@param value boolean
function Controller.setOnOff(self, value) end

--- Sets a behavior option.
---@param self Controller
---@param optionId number
---@param optionValue number
function Controller.setOption(self, optionId, optionValue) end

--- Sets speed.
---@param self Controller
---@param speed number
---@param keep boolean
function Controller.setSpeed(self, speed, keep) end

--- Sets a task.
---@param self Controller
---@param task Task
function Controller.setTask(self, task) end

---Enumerator for detection types.
---@class Controller.Detection
---@field VISUAL number Visual (1)
---@field OPTIC number Optic (2)
---@field RADAR number Radar (4)
---@field IRST number IRST (8)
---@field RWR number RWR (16)
---@field DLINK number DLINK (32)
Controller.Detection = {}

------------------------------------------------------------------------------
--- Task
------------------------------------------------------------------------------

---Represents a task that can be assigned to a unit or group.
---@class Task
---@field id AITaskId|string
---@field params table
-- Wrapper and concrete task types: references/stubs/ai-tasking.lua

------------------------------------------------------------------------------
--- Route
------------------------------------------------------------------------------

---@class Route
---@field points Waypoint[]

------------------------------------------------------------------------------
--- Waypoint
------------------------------------------------------------------------------

---Waypoint `action` strings, paired with the waypoint `type` the Mission Editor writes.
---Source: MissionEditor/data/MissionGenerator/GeneratorData/others.lua `actionsFromPoints`,
---MissionEditor/modules/me_exportToMiz.lua.
---@alias WaypointAction
---| "Turning Point" # type "Turning Point"
---| "Fly Over Point" # type "Turning Point"; AI.Task.TurnMethod.FLY_OVER_POINT
---| "Fin Point" # AI.Task.TurnMethod.FIN_POINT
---| "From Runway" # type "TakeOff"
---| "From Parking Area" # type "TakeOffParking"
---| "From Parking Area Hot" # type "TakeOffParkingHot"
---| "From Ground Area" # type "TakeOffGround"
---| "From Ground Area Hot"
---| "Landing" # type "Land"
---| "Off Road" # ground units
---| "On Road" # ground units

---Each waypoint has a number of parameters that define how the group will handle the route.
---@class Waypoint
---@field x vec2 required - x coordinate waypoint will be placed at
---@field y vec2 required - y coordinate waypoint will be placed at. If converted from Vec3 this is the z coordinate.
---@field type AI.Task.WaypointType required - Waypoint type.
---@field speed number required, speed in meters per second
---@field action WaypointAction required - Waypoint action type.
---@field alt number required - Altitude of waypoint. If converted from Vec3 this is the y coordinate. This item is required for Aircraft, but is optional for ground vehicles. As of 2.5.6 this value can be set to negative numbers. Specifically this will submerge submarines.
---@field speed_locked boolean optional - boolean value that will determine if units will attempt to travel at the specified speed
---@field eta number optional - Time-On-Target of the waypoint. Has effect only if ETA_locked is true. AI will adjust speed to reach TOT accordingly.
---@field eta_locked boolean optional - boolean value that will determine if AI will attempt to reach the waypoint at a specified time.
---@field alt_type AI.Task.AltitudeType optional - Altitude type; Radio or Barometric. Defaults to barometric. If specified the altitude of the waypoint can be defined as AGL or MSL. Only applies to aircraft.
---@field task ComboTask optional - Ordered tasks, enroute tasks, commands, and options for this waypoint.
---@field helipadId number optional - Used when the waypoint is associated with the a static object or a unit placed in the mission editor. Needs to be the unitId associated with the object.
---@field linkUnit number optional - Used when the waypoint is associated with the a static object or a unit placed in the mission editor. Value is identical to helipadId, but it is required.
---@field airdromeId number optional - Specifies the airbaseId the aircraft group will attempt to use. AI will only land if airbase is friendly. If not provided the AI will land at the nearest valid base to the coordinates.
---@field timeReFuAr number optional - If the waypoint type is a landReFuAr this value determines how long in minutes the unit will be stationary for.

------------------------------------------------------------------------------
--- Command
------------------------------------------------------------------------------

---Represents a command that can be assigned to a controller.
---@class Command
---@field id AICommandId|string
---@field params table

------------------------------------------------------------------------------
--- Spot
------------------------------------------------------------------------------

---Represents a spot from laser or IR-pointer.
---@class Spot
Spot = {}

--- Creates an infrared ray.
---@param source Object
---@param localRef vec3
---@param point vec3
---@return Spot
function Spot.createInfraRed(source, localRef, point) end

--- Creates a laser ray.
---@param source Object
---@param localRef vec3
---@param point vec3
---@param laserCode number|nil
---@return Spot
function Spot.createLaser(source, localRef, point, laserCode) end

--- Destroys the object.
---@param self Object
function Spot.destroy(self) end

--- Returns the category.
---@param self Object
---@return Spot.Category
function Spot.getCategory(self) end

function Spot.getCategoryEx() end

--- Returns the laser code.
---@param self Spot
---@return number
function Spot.getCode(self) end

--- Returns the position.
---@param self Object
---@return vec3
function Spot.getPoint(self) end

--- Sets the laser code.
---@param self Spot
---@param code number
function Spot.setCode(self, code) end

--- Sets the destination point.
---@param self Spot
---@param vec3 vec3
function Spot.setPoint(self, vec3) end

---Enumerator for spot categories.
---@class Spot.Category
---@field INFRA_RED number Infra-red (0)
---@field LASER number LASER (1)
Spot.Category = {}

------------------------------------------------------------------------------
--- Warehouse
------------------------------------------------------------------------------

---The warehouse class gives control over warehouses that exist in airbase objects. These warehouses can limit the aircraft, munitions, and fuel available to coalition aircraft.
---@class Warehouse
Warehouse = {}

--- Returns the warehouse with the specified internal warehouse name.
---@param name string
---@return Warehouse|nil
function Warehouse.getByName(name) end

--- Adds an item.
---@param self Warehouse
---@param itemName string|table
---@param count number
function Warehouse.addItem(self, itemName, count) end

--- Adds liquid.
---@param self Warehouse
---@param liquidType number
---@param count number
function Warehouse.addLiquid(self, liquidType, count) end

--- Returns the warehouse contained by a static or dynamic cargo object.
--- Returns nil when the object does not contain a cargo warehouse.
---@param cargo StaticObject|Unit
---@return Warehouse|nil
function Warehouse.getCargoAsWarehouse(cargo) end

--- Returns inventory.
---@param self Warehouse
---@param itemName string|table
---@return table
function Warehouse.getInventory(self, itemName) end

--- Returns an item count.
---@param self Warehouse
---@param itemName string|table
---@return number
function Warehouse.getItemCount(self, itemName) end

--- Returns a liquid amount.
---@param self Warehouse
---@param liquidType number
---@return number
function Warehouse.getLiquidAmount(self, liquidType) end

--- Returns the owner.
---@param self Warehouse
---@return Airbase
function Warehouse.getOwner(self) end

function Warehouse.getResourceMap() end

--- Removes an item.
---@param self Warehouse
---@param itemName string|table
---@param count number
function Warehouse.removeItem(self, itemName, count) end

--- Removes liquid.
---@param self Warehouse
---@param liquidType number
---@param count number
function Warehouse.removeLiquid(self, liquidType, count) end

--- Sets an item count.
---@param self Warehouse
---@param itemName string|table
---@param count number
function Warehouse.setItem(self, itemName, count) end

--- Sets a liquid amount.
---@param self Warehouse
---@param liquidType number
---@param count number
function Warehouse.setLiquidAmount(self, liquidType, count) end

------------------------------------------------------------------------------
--- country
------------------------------------------------------------------------------

---The country singleton contains enumerators for all countries in DCS World. These can be used to set the country of a unit or group, or to check the country of an object.
---@class country
---@field id country.id key country, value id
---@field names table key id, value country
---@field by_country table infos by country name
---@field by_idx table infos by idx
country = {}

---Enumerator for country IDs.
---@class country.id
---@field RUSSIA number Russia (0)
---@field UKRAINE number Ukraine (1)
---@field USA number USA (2)
---@field TURKEY number Turkey (3)
---@field UK number UK (4)
---@field FRANCE number France (5)
---@field GERMANY number Germany (6)
---@field AGGRESSORS number Aggressors (7)
---@field CANADA number Canada (8)
---@field SPAIN number Spain (9)
---@field THE_NETHERLANDS number The Netherlands (10)
---@field BELGIUM number Belgium (11)
---@field NORWAY number Norway (12)
---@field DENMARK number Denmark (13)
---@field ISRAEL number Israel (15)
---@field GEORGIA number Georgia (16)
---@field INSURGENTS number Insurgents (17)
---@field ABKHAZIA number Abkhazia (18)
---@field SOUTH_OSETIA number South Ossetia (19)
---@field ITALY number Italy (20)
---@field AUSTRALIA number Australia (21)
---@field SWITZERLAND number Switzerland (22)
---@field AUSTRIA number Austria (23)
---@field BELARUS number Belarus (24)
---@field BULGARIA number Bulgaria (25)
---@field CHEZH_REPUBLIC number Czech Republic (26)
---@field CHINA number China (27)
---@field CROATIA number Croatia (28)
---@field EGYPT number Egypt (29)
---@field FINLAND number Finland (30)
---@field GREECE number Greece (31)
---@field HUNGARY number Hungary (32)
---@field INDIA number India (33)
---@field IRAN number Iran (34)
---@field IRAQ number Iraq (35)
---@field JAPAN number Japan (36)
---@field KAZAKHSTAN number Kazakhstan (37)
---@field NORTH_KOREA number North Korea (38)
---@field PAKISTAN number Pakistan (39)
---@field POLAND number Poland (40)
---@field ROMANIA number Romania (41)
---@field SAUDI_ARABIA number Saudi Arabia (42)
---@field SERBIA number Serbia (43)
---@field SLOVAKIA number Slovakia (44)
---@field SOUTH_KOREA number South Korea (45)
---@field SWEDEN number Sweden (46)
---@field SYRIA number Syria (47)
---@field YEMEN number Yemen (48)
---@field VIETNAM number Vietnam (49)
---@field VENEZUELA number Venezuela (50)
---@field TUNISIA number Tunisia (51)
---@field THAILAND number Thailand (52)
---@field SUDAN number Sudan (53)
---@field PHILIPPINES number Philippines (54)
---@field MOROCCO number Morocco (55)
---@field MEXICO number Mexico (56)
---@field MALAYSIA number Malaysia (57)
---@field LIBYA number Libya (58)
---@field JORDAN number Jordan (59)
---@field INDONESIA number Indonesia (60)
---@field HONDURAS number Honduras (61)
---@field ETHIOPIA number Ethiopia (62)
---@field CHILE number Chile (63)
---@field BRAZIL number Brazil (64)
---@field BAHRAIN number Bahrain (65)
---@field THIRDREICH number Third Reich (66)
---@field YUGOSLAVIA number Yugoslavia (67)
---@field USSR number USSR (68)
---@field ITALIAN_SOCIAL_REPUBLIC number Italian Social Republic (69)
---@field ALGERIA number Algeria (70)
---@field KUWAIT number Kuwait (71)
---@field QATAR number Qatar (72)
---@field OMAN number Oman (73)
---@field UNITED_ARAB_EMIRATES number United Arab Emirates (74)
---@field SOUTH_AFRICA number South Africa (75)
---@field CUBA number Cuba (76)
---@field PORTUGAL number Portugal (77)
---@field GDR number GDR (78)
---@field LEBANON number Lebanon (79)
---@field CJTF_BLUE number CJTF Blue (80)
---@field CJTF_RED number CJTF Red (81)
---@field UN_PEACEKEEPERS number UN Peacekeepers (82)
---@field Argentina number Argentina (83)
---@field Cyprus number Cyprus (84)
---@field Slovenia number Slovenia (85)
---@field BOLIVIA number Bolivia (86)
---@field GHANA number Ghana (87)
---@field NIGERIA number Nigeria (88)
---@field PERU number Peru (89)
---@field ECUADOR number Ecuador (90)
country.id = {}

------------------------------------------------------------------------------
--- AI
------------------------------------------------------------------------------

---The AI singleton contains enumerators for AI tasks and skills, as well as options for air, ground, and naval units.
---@class AI
---@field Task AI.Task
---@field Skill AI.Skill
---@field Option AI.Option
AI = {}

---Enumerator for AI tasks.
---@class AI.Task
---@field AltitudeType AI.Task.AltitudeType
---@field Designation AI.Task.Designation
---@field OrbitPattern AI.Task.OrbitPattern
---@field TurnMethod AI.Task.TurnMethod
---@field VehicleFormation AI.Task.VehicleFormation
---@field WaypointType AI.Task.WaypointType
---@field WeaponExpend AI.Task.WeaponExpend
AI.Task = {}

---Enumerator for altitude types.
---@class AI.Task.AltitudeType
---@field RADIO string Radio ("RADIO")
---@field BARO string Barometric ("BARO")
AI.Task.AltitudeType = {}

---Enumerator for designations.
---@class AI.Task.Designation
---@field NO string No ("No")
---@field WP string Waypoint ("WP")
---@field IR_POINTER string IR-Pointer ("IR-Pointer")
---@field LASER string Laser ("Laser")
---@field AUTO string Auto ("Auto")
AI.Task.Designation = {}

---Enumerator for orbit patterns.
---@class AI.Task.OrbitPattern
---@field RACE_TRACK string Race-Track ("Race-Track")
---@field CIRCLE string Circle ("Circle")
AI.Task.OrbitPattern = {}

---Enumerator for turn methods. Waypoint take-off and landing actions: WaypointAction.
---@class AI.Task.TurnMethod
---@field FLY_OVER_POINT string Fly Over Point ("Fly Over Point")
---@field FIN_POINT string Fin Point ("Fin Point")
AI.Task.TurnMethod = {}

---Enumerator for vehicle formations.
---@class AI.Task.VehicleFormation
---@field VEE string Vee ("Vee")
---@field ECHELON_RIGHT string Echelon Right ("EchelonR")
---@field OFF_ROAD string Off Road ("Off Road")
---@field RANK string Rank ("Rank")
---@field ECHELON_LEFT string Echelon Left ("EchelonL")
---@field ON_ROAD string On Road ("On Road")
---@field CONE string Cone ("Cone")
---@field DIAMOND string Diamond ("Diamond")
AI.Task.VehicleFormation = {}

---Enumerator for waypoint types.
---@class AI.Task.WaypointType
---@field TAKEOFF string TakeOff ("TakeOff")
---@field TAKEOFF_PARKING string TakeOffParking ("TakeOffParking")
---@field TURNING_POINT string Turning Point ("Turning Point")
---@field TAKEOFF_PARKING_HOT string TakeOffParkingHot ("TakeOffParkingHot")
---@field LAND string Land ("Land")
AI.Task.WaypointType = {}

---Enumerator for weapon expenditures.
---@class AI.Task.WeaponExpend
---@field QUARTER string Quarter ("Quarter")
---@field TWO string Two ("Two")
---@field ONE string One ("One")
---@field FOUR string Four ("Four")
---@field HALF string Half ("Half")
---@field ALL string All ("All")
AI.Task.WeaponExpend = {}

---Enumerator for AI skills.
---@class AI.Skill
---@field PLAYER string Player ("PLAYER")
---@field CLIENT string Client ("CLIENT")
---@field AVERAGE string Average ("AVERAGE")
---@field GOOD string Good ("GOOD")
---@field HIGH string High ("HIGH")
---@field EXCELLENT string Excellent ("EXCELLENT")
AI.Skill = {}

---Enumerator for AI options.
---@class AI.Option
---@field Air AI.Option.Air
---@field Ground AI.Option.Ground
---@field Naval AI.Option.Naval
AI.Option = {}

---Enumerator for air unit options.
---@class AI.Option.Air
---@field id AI.Option.Air.id
---@field val AI.Option.Air.val
AI.Option.Air = {}

---Enumerator for air unit option IDs.
---@class AI.Option.Air.id
---@field NO_OPTION number No option (-1)
---@field ROE number ROE (0)
---@field REACTION_ON_THREAT number Reaction on threat (1)
---@field RADAR_USING number Radar using (3)
---@field FLARE_USING number Flare using (4)
---@field FORMATION number Formation (5)
---@field RTB_ON_BINGO number RTB on bingo (6)
---@field SILENCE number Silence (7)
---@field RTB_ON_OUT_OF_AMMO number RTB on out of ammo (10)
---@field ECM_USING number ECM using (13)
---@field PROHIBIT_AA number Prohibit AA (14)
---@field PROHIBIT_JETT number Prohibit Jett (15)
---@field PROHIBIT_AB number Prohibit AB (16)
---@field PROHIBIT_AG number Prohibit AG (17)
---@field MISSILE_ATTACK number Missile attack (18)
---@field PROHIBIT_WP_PASS_REPORT number Prohibit WP pass report (19)
---@field OPTION_RADIO_USAGE_CONTACT number Option radio usage contact (21)
---@field OPTION_RADIO_USAGE_ENGAGE number Option radio usage engage (22)
---@field OPTION_RADIO_USAGE_KILL number Option radio usage kill (23)
---@field JETT_TANKS_IF_EMPTY number Jett tanks if empty (25)
---@field FORCED_ATTACK number Forced attack (26)
---@field PREFER_VERTICAL number Prefer vertical (32)
---@field ALLOW_FORMATION_SIDE_SWAP number Allow formation side swap (35). Uses a boolean value; no corresponding runtime `val` table is exposed.
---@field LANDING_OPTIONS number Landing options (36). Uses 0=straight-in, 1=force pair, 2=restrict pair, 3=overhead break; no corresponding runtime `val` table is exposed.
---@field ALLOW_LINE_UP_RW number Allow runway line-up (37). Uses a boolean value; no corresponding runtime `val` table is exposed.
---@field DISENGAGE_AND_RTB number Disengage and return to base after formation loss (38). Uses a numeric value from 1 to 3; precise semantics and a runtime `val` table are not exposed.
AI.Option.Air.id = {}

---Enumerator for air unit option values.
---@class AI.Option.Air.val
---@field ROE AI.Option.Air.val.ROE
---@field REACTION_ON_THREAT AI.Option.Air.val.REACTION_ON_THREAT
---@field RADAR_USING AI.Option.Air.val.RADAR_USING
---@field FLARE_USING AI.Option.Air.val.FLARE_USING
---@field ECM_USING AI.Option.Air.val.ECM_USING
---@field MISSILE_ATTACK AI.Option.Air.val.MISSILE_ATTACK
AI.Option.Air.val = {}

---Enumerator for rules of engagement.
---@class AI.Option.Air.val.ROE
---@field WEAPON_FREE number Weapon free (0)
---@field OPEN_FIRE_WEAPON_FREE number Open fire weapon free (1)
---@field OPEN_FIRE number Open fire (2)
---@field RETURN_FIRE number Return fire (3)
---@field WEAPON_HOLD number Weapon hold (4)
AI.Option.Air.val.ROE = {}

---Enumerator for reactions on threat.
---@class AI.Option.Air.val.REACTION_ON_THREAT
---@field NO_REACTION number No reaction (0)
---@field PASSIVE_DEFENCE number Passive defence (1)
---@field EVADE_FIRE number Evade fire (2)
---@field BYPASS_AND_ESCAPE number Bypass and escape (3)
---@field ALLOW_ABORT_MISSION number Allow abort mission (4)
AI.Option.Air.val.REACTION_ON_THREAT = {}

---Enumerator for radar usage.
---@class AI.Option.Air.val.RADAR_USING
---@field NEVER number Never (0)
---@field FOR_ATTACK_ONLY number For attack only (1)
---@field FOR_SEARCH_IF_REQUIRED number For search if required (2)
---@field FOR_CONTINUOUS_SEARCH number For continuous search (3)
AI.Option.Air.val.RADAR_USING = {}

---Enumerator for flare usage.
---@class AI.Option.Air.val.FLARE_USING
---@field NEVER number Never (0)
---@field AGAINST_FIRED_MISSILE number Against fired missile (1)
---@field WHEN_FLYING_IN_SAM_WEZ number When flying in SAM WEZ (2)
---@field WHEN_FLYING_NEAR_ENEMIES number When flying near enemies (3)
AI.Option.Air.val.FLARE_USING = {}

---Enumerator for ECM usage.
---@class AI.Option.Air.val.ECM_USING
---@field NEVER_USE number Never use (0)
---@field USE_IF_ONLY_LOCK_BY_RADAR number Use if only lock by radar (1)
---@field USE_IF_DETECTED_LOCK_BY_RADAR number Use if detected lock by radar (2)
---@field ALWAYS_USE number Always use (3)
AI.Option.Air.val.ECM_USING = {}

---Enumerator for missile attack options.
---@class AI.Option.Air.val.MISSILE_ATTACK
---@field MAX_RANGE number Max range (0)
---@field NEZ_RANGE number NEZ range (1)
---@field HALF_WAY_RMAX_NEZ number Half way Rmax NEZ (2)
---@field TARGET_THREAT_EST number Target threat est (3)
---@field RANDOM_RANGE number Random range (4)
AI.Option.Air.val.MISSILE_ATTACK = {}

---Enumerator for ground unit options.
---@class AI.Option.Ground
---@field id AI.Option.Ground.id
---@field val AI.Option.Ground.val
AI.Option.Ground = {}

---Enumerator for ground unit option IDs.
---@class AI.Option.Ground.id
---@field NO_OPTION number No option (-1)
---@field ROE number ROE (0)
---@field FORMATION number Formation (5)
---@field DISPERSE_ON_ATTACK number Disperse on attack (8)
---@field ALARM_STATE number Alarm state (9)
---@field ENGAGE_AIR_WEAPONS number Engage air weapons (20)
---@field AC_ENGAGEMENT_RANGE_RESTRICTION number AC engagement range restriction (24)
---@field EVASION_OF_ARM number Evasion of ARM (31)
AI.Option.Ground.id = {}

---Enumerator for ground unit option values.
---@class AI.Option.Ground.val
---@field ALARM_STATE AI.Option.Ground.val.ALARM_STATE
---@field ROE AI.Option.Ground.val.ROE
AI.Option.Ground.val = {}

---Enumerator for alarm states.
---@class AI.Option.Ground.val.ALARM_STATE
---@field AUTO number Auto (0): readiness changes when enemy presence is sensed.
---@field GREEN number Green (1): not combat ready; no target search or engagement.
---@field RED number Red (2): combat ready; movement capability depends on the unit.
AI.Option.Ground.val.ALARM_STATE = {}

---Enumerator for rules of engagement.
---@class AI.Option.Ground.val.ROE
---@field OPEN_FIRE number Open fire (2)
---@field RETURN_FIRE number Return fire (3)
---@field WEAPON_HOLD number Weapon hold (4)
AI.Option.Ground.val.ROE = {}

---Enumerator for naval unit options.
---@class AI.Option.Naval
---@field id AI.Option.Naval.id
---@field val AI.Option.Naval.val
AI.Option.Naval = {}

---Enumerator for naval unit option IDs.
---@class AI.Option.Naval.id
---@field NO_OPTION number No option (-1)
---@field ROE number ROE (0)
AI.Option.Naval.id = {}

---Enumerator for naval unit option values.
---@class AI.Option.Naval.val
---@field ROE AI.Option.Naval.val.ROE
AI.Option.Naval.val = {}

---Enumerator for rules of engagement.
---@class AI.Option.Naval.val.ROE
---@field OPEN_FIRE number Open fire (2)
---@field RETURN_FIRE number Return fire (3)
---@field WEAPON_HOLD number Weapon hold (4)
AI.Option.Naval.val.ROE = {}

------------------------------------------------------------------------------
--- radio
------------------------------------------------------------------------------

---The radio singleton contains enumerators for radio modulation types.
---@class radio
---@field modulation radio.modulation
radio = {}

---Enumerator for radio modulation types.
---@class radio.modulation
---@field AM number AM (0)
---@field FM number FM (1)
radio.modulation = {}

------------------------------------------------------------------------------
--- Disposition
------------------------------------------------------------------------------

---Runtime-exposed position-generation helpers used extensively by DCS generated-task scripts.
---@class Disposition
Disposition = {}

--- Creates a safe route.
---@param pos1 vec3
---@param pos2 vec3
---@param coalitionId number
---@return vec3[]
function Disposition.DriftRoute(pos1, pos2, coalitionId) end

--- Returns zones around runway strips.
---@param numAreas number
---@param numPositions number
---@param perim table
---@param degrees number
---@param radiusRatio number
---@return table
function Disposition.getElipsSideZones(numAreas, numPositions, perim, degrees, radiusRatio) end

--- Returns terrain height.
---@param pos vec3
---@return number
function Disposition.getPointHeight(pos) end

--- Checks for water.
---@param pos vec3
---@param a number
---@param b number
---@return boolean
function Disposition.getPointWater(pos, a, b) end

--- Returns a random number.
---@param isFloat boolean
---@param min number
---@param max number
---@return number
function Disposition.getRandom(isFloat, min, max) end

function Disposition.getRandomIn() end

--- Randomly shuffles a table.
---@param t table
---@return table
function Disposition.getRandomSort(t) end

--- Checks whether a route crosses water.
---@param thresholdPos vec3
---@param pos vec3
---@param radius number
---@param step number
---@return boolean
function Disposition.getRouteAwayWater(thresholdPos, pos, radius, step) end

--- Returns the runway perimeter.
---@param runway table
---@return table
function Disposition.getRunwayPerimetr(runway) end

--- Finds clear positions.
---@param pos vec3
---@param radius number
---@param posRadius number
---@param numPositions number
---@param water boolean
function Disposition.getSimpleZones(pos, radius, posRadius, numPositions, water) end

--- Returns zones along runway edges.
---@param numPositions number
---@param perim table
---@return table
function Disposition.getThresholdFourZones(numPositions, perim) end

function Disposition.setMarkerPoint() end
