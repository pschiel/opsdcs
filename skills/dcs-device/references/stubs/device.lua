---@meta
---------------------------------------------------------------------------
--- Environment: cockpit device/mainpanel
--- Shared cockpit functions used by `device_init.lua`, `sounds_init.lua`,
--- `mainpanel_init.lua`, and device scripts. Script-specific data:
--- `../dcs-cockpit/references/stubs/device-init.lua`
--- `../dcs-cockpit/references/stubs/mainpanel-init.lua`
---
--- Globals/modules: io, lfs, log, LockOn_Options, math, os, require
--- Missing globals: net
--- Notes:
--- - device_init.lua, sounds_init.lua, and clickabledata.lua share _G.
--- - mainpanel_init.lua has a separate _G.
--- - avLuaDevice scripts have separate _G tables.
--- - create_sound, create_sound_host, get_external_lights_reference, and
---   make_default_activity exist in avLuaDevice, avSimpleElectricSystem,
---   avSimpleRWR, avSimpleRadar and avSimpleWeaponSystem scripts, not in
---   avUHF_ARC_164 or avIntercom scripts.
---------------------------------------------------------------------------

---@type boolean
ED_PUBLIC_AVAILABLE = true
---@type boolean
ED_FINAL_VERSION = true
---@type boolean
USE_TERRAIN4 = true
---@type string
_APP_VERSION = ""
---@type string
_ARCHITECTURE = ""

--- Writes a DEBUG log line. DEBUG output may be hidden unless DCS is configured for DEBUG/FULL logging.
---@param ... any
function print(...) end

--- Writes a COCKPITBASE error-level debug line.
---@param ... any
function dbg_print(...) end

--- true: DCS closes this script's Lua state after initialization (devices: right after post_initialize());
--- no callback runs afterwards, the native device keeps running. false or unset (avLuaDevice): state stays open.
need_to_be_closed = true

------------------------------------------------------------------------------
--- Device functions (only available in devices)
------------------------------------------------------------------------------

--- Creates a sound
---@param sdef string refers to sdef file, and sdef file content refers to sound file, see $DCS_GAME_ROOT/Doc/Sounds/example.sdef
---@return table
function create_sound(sdef) end

--- Creates a sound host
---@param name string
---@param type string # "2D", "3D", "HEADPHONES"
---@param x number
---@param y number
---@param z number
---@return table
function create_sound_host(name, type, x, y, z) end

--- Returns the device with this cockpit device ID, or no value if there is none (`tostring(GetDevice(id))` then raises an error).
--- Device 0 (mainpanel) exists only when the aircraft defines `MainPanel`; some modules (FC3: Su-25T, F-15C, Su-33) have none.
--- Overlay scripts (add_plugin_systems): the overlay's devices and MainPanel while scripts load, the host's from `post_initialize()` on.
---@param id number Device ID; overlay device: 256 * overlay number + device ID.
---@return avDevice|nil
---@overload fun(id: 0): ccMainPanel
function GetDevice(id) end

--- Returns the current device
---@return avDevice
function GetSelf() end

--- Calls update() every time_step seconds of model time; first call right after post_initialize().
--- Call it while the script loads or in post_initialize().
---@param time_step number
function make_default_activity(time_step) end

--- Arguments and effect unknown.
function SetGlobalCommand() end

--- Creates a cockpit coroutine identified by a numeric key.
--- The returned routine exposes next_event, start(delay), and kill_me().
---@param id number
---@return CockpitCoroutine
function coroutine_create(id) end

---@class CockpitCoroutine
---@field next_event? fun(self:CockpitCoroutine, time:number):boolean, number?
---@field start fun(self:CockpitCoroutine, delay:number)
---@field kill_me fun(self:CockpitCoroutine)

--- Gets an exterior-light reference; arguments and return value are unverified.
function get_external_lights_reference(...) end

--- Resolves an installed simulator plugin ID to its filesystem directory.
---@param plugin_id string
---@return string
function get_sim_plugin_path(plugin_id) end

--- Loads an optional Lua module; callers check the result before using it.
---@param module_name string
---@return any|nil
function safe_require(module_name) end

------------------------------------------------------------------------------
--- MainPanel specific
------------------------------------------------------------------------------

--- Creates a gauge
---@param type string|nil nil, "parameter", "cycled" or "external_arg" (see Gauge for usage)
---@return Gauge
function CreateGauge(type) end

---@class Gauge
---@field arg_number number argument number to be animated
---@field input table input range from controller or parameter, e.g. {0,1}
---@field output table output range for argument, e.g. {0,1}
---@field controller userdata|nil controller from LoRegisterPanelControls (for type=nil and type="cycled")
---@field params table|nil parameters for controller function
---@field parameter_name string|nil parameter name (for type="parameter")
---@field cycle_value number|nil cycle value (for type="cycled")
---@field external_arg number|nil external argument number (for type="external_arg")

--- Returns controllers
---@return MainPanelControls
function LoRegisterPanelControls() end

---@class MainPanelControls
---@field Panel_Rot_X userdata
---@field Panel_Shake_Y userdata
---@field Panel_Shake_Z userdata
---@field base_gauge_AngleOfAttack userdata
---@field base_gauge_AngleOfSlide userdata
---@field base_gauge_BarometricAltitude userdata
---@field base_gauge_CanopyPos userdata
---@field base_gauge_CanopyState userdata
---@field base_gauge_EngineLeftFuelConsumption userdata
---@field base_gauge_EngineLeftRPM userdata
---@field base_gauge_EngineLeftTemperatureBeforeTurbine userdata
---@field base_gauge_EngineRightFuelConsumption userdata
---@field base_gauge_EngineRightRPM userdata
---@field base_gauge_EngineRightTemperatureBeforeTurbine userdata
---@field base_gauge_FlapsPos userdata
---@field base_gauge_FlapsRetracted userdata
---@field base_gauge_Heading userdata
---@field base_gauge_HelicopterCollective userdata
---@field base_gauge_HelicopterCorrection userdata
---@field base_gauge_HorizontalAcceleration userdata
---@field base_gauge_IndicatedAirSpeed userdata
---@field base_gauge_LandingGearHandlePos userdata
---@field base_gauge_LateralAcceleration userdata
---@field base_gauge_LeftMainLandingGearDown userdata
---@field base_gauge_LeftMainLandingGearUp userdata
---@field base_gauge_MachNumber userdata
---@field base_gauge_MagneticHeading userdata
---@field base_gauge_NoseLandingGearDown userdata
---@field base_gauge_NoseLandingGearUp userdata
---@field base_gauge_Pitch userdata
---@field base_gauge_RadarAltitude userdata
---@field base_gauge_RateOfPitch userdata
---@field base_gauge_RateOfRoll userdata
---@field base_gauge_RateOfYaw userdata
---@field base_gauge_RightMainLandingGearDown userdata
---@field base_gauge_RightMainLandingGearUp userdata
---@field base_gauge_Roll userdata
---@field base_gauge_RudderPosition userdata EFM: value of ed_fm_get_param(ED_FM_FC3_RUDDER_PEDALS); 0 when the EFM does not handle that index
---@field base_gauge_SpeedBrakePos userdata
---@field base_gauge_StickPitchPosition userdata EFM: value of ed_fm_get_param(ED_FM_FC3_STICK_PITCH)
---@field base_gauge_StickRollPosition userdata EFM: value of ed_fm_get_param(ED_FM_FC3_STICK_ROLL)
---@field base_gauge_ThrottleLeftPosition userdata
---@field base_gauge_ThrottleRightPosition userdata
---@field base_gauge_TotalFuelWeight userdata
---@field base_gauge_TrueAirSpeed userdata
---@field base_gauge_VerticalAcceleration userdata
---@field base_gauge_VerticalVelocity userdata
---@field base_gauge_WOW_LeftMainLandingGear userdata
---@field base_gauge_WOW_NoseLandingGear userdata
---@field base_gauge_WOW_RightMainLandingGear userdata
---@field canopy userdata
---@field day_night_texture_switcher userdata
---@field head_shift_X userdata
---@field head_shift_Y userdata
---@field head_shift_Z userdata
---@field mirrors_draw userdata Mainpanel mirror value 0..1: `iCommandToggleMirrors` (1625) flips it, ramped at `mirrors_data.animation_speed` per second; 1 = mirrors out.
---@field pilot_draw userdata Crew-1 body state: 0.1 shown on the own client (body without head), 0 full body on another crew client, 1 hidden; `iCommandCockpitShowPilotOnOff` (835) cycles it.
---@field Pilot_Model? userdata Module controller (UH-1H, Mi-8MTV2), role as `pilot_draw`; UH-1H: 0.1 shown, 1 hidden.
---@field ShowCrewBody? userdata Module controller (CH-47F, F-14, AH-64D, Mi-24P), role as `pilot_draw`, with params `{crew index}`.

--- Purpose unknown.
gaugemeta = {}

------------------------------------------------------------------------------
--- Functions available in device and indicator env
------------------------------------------------------------------------------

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

--- Executes the file in the calling cockpit script's Lua state.
--- Globals assigned by the file remain available there.
--- Embeds the file in the track; replay prefers that copy over the local file.
---@param path string Local Lua file path.
---@return boolean|nil success True on success; nil on failure. Does not return the file's value.
function copy_to_mission_and_dofile(path) end

--- Returns the file as an unexecuted Lua function. Call chunk() to evaluate.
--- setfenv(chunk, env) can change its execution environment.
--- Embeds the file in the track; replay prefers that copy over the local file.
---@param path string Local Lua file path.
---@return function|nil chunk Call it to execute the file and obtain its return value; nil if loading fails.
function copy_to_mission_and_get_buffer(path) end

--- Queues a command; it is delivered after the current callback returns.
--- Command IDs outside 3000-3999 ignore device_id and reach all listeners.
--- With a device ID: a clickable with this device and command moves like with `performClickableAction`; without one, only SetCommand runs.
---@param device_id number|nil Target device ID in the host cockpit (0 = mainpanel); nil for aircraft input actions such as iCommandPlaneParachute.
---@param command number
---@param value number With device_id nil, listening devices receive 0 for on/off actions and the value for axes.
function dispatch_action(device_id, command, value) end

--- Loads mission file
---@param file string
function do_mission_file(file) end

--- Finds viewport by name
---@param name string
---@return table
function find_viewport(name) end

--- Converts lat/lon to local coordinates, e.g. `geo_to_lo_coords(lat, lon).x` (Scripts/Aircrafts/_Common/Cockpit/tools.lua)
---@param lat number degrees
---@param lon number degrees
---@return { x: number, z: number }
function geo_to_lo_coords(lat, lon) end

--- Returns the time of day in seconds, with fractions (28800 = 08:00)
---@return number
function get_absolute_model_time() end

--- Returns aircraft draw argument value
---@param arg number
---@return number
function get_aircraft_draw_argument_value(arg) end

--- Returns aircraft mission data
--- "Radio": Mission Editor presets of the aircraft's `panelRadio` radios, indexed in `panelRadio` order:
--- `{ [radio] = { channels = { [n] = MHz }, modulations = { [n] = 0 AM / 1 FM } } }`; nil for a unit saved without them.
--- Examples: A-4E-C `Cockpit/Scripts/utils.lua` GetRadioChannels, `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/Common/radio_presets.lua`
---@param key string e.g. "Radio"
---@return table
function get_aircraft_mission_data(key) end

--- Returns the mission unit's AddPropAircraft value for property `name`; 0 for an unknown name. Aircraft definition fields are not readable.
---@param name string AddPropAircraft property id, e.g. "NetCrewControlPriority"
---@return any
function get_aircraft_property(name) end

--- Returns the mission unit's AddPropAircraft value for property `name`; nil for an unknown name.
---@param name string AddPropAircraft property id
---@return any
function get_aircraft_property_or_nil(name) end

--- Returns aircraft type
---@return string
function get_aircraft_type() end

--- Returns aircraft base-sensor data, also exposed as `BASE_SENSOR_*` cockpit parameters.
---@return BaseData
function get_base_data() end
--- Returns clickable element reference
---@param point_name string see point name in clickabledata.lua, index of elements
---@return table # methods: set_hint(text), update() (moves the click point to its animated connector), hide
function get_clickable_element_reference(point_name) end

--- Returns cockpit draw argument value
---@param arg number
---@return number
function get_cockpit_draw_argument_value(arg) end

--- Returns path for plugin
---@param name string plugin name
---@return string
function get_dcs_plugin_path(name) end

--- Arguments and return value unknown.
function get_input_devices() end

--- Returns mission route
---@return table[] # waypoints as in the mission file: x, y (map, m), alt (m), alt_type, speed (m/s), ETA, type, action, task, properties, ...
function get_mission_route() end

--- Returns time in seconds since mission launched
---@return number
function get_model_time() end

--- Returns multi-monitor preset name
---@return string
function get_multimonitor_preset_name() end

--- Uniform random number 0..1, not from the simulation's random sequence.
---@return number
function get_non_sim_random_evenly() end

--- Returns option value
---@param option string option name "difficulty.hideStick"
---@param env string # "local"
---@return any
function get_option_value(option, env) end

--- Returns the handle of a named cockpit parameter, shared by all cockpit scripts, indicators, gauges and the EFM; creates it if needed.
---@param param string
---@return ParamHandle
function get_param_handle(param) end

--- Returns the local player's zero-based crew seat index (first seat is 0).
---@return integer
function get_player_crew_index() end

--- Arguments unknown; use get_plugin_option_value.
function get_plugin_option() end

--- Returns plugin option value
---@param plugin string nameId of the plugin's Options entry
---@param option string option key
---@param env string "local", or "track" while track_is_reading() is true
function get_plugin_option_value(plugin, option, env) end

--- Uniform random number 0..1.
---@return number
function get_random_evenly() end

--- Normally distributed random number (mean 0, standard deviation 1).
---@return number
function get_random_orderly() end

---@class terrainAirdromeBeacon
---@field beaconId number
---@field runwayId number
---@field runwayName string
---@field runwaySide string

---@class terrainAirdromeReferencePoint
---@field x number
---@field y number

---@class terrainAirdromeReferencePointGeo
---@field lat number
---@field lon number

---@class terrainAirdrome
---@field id number
---@field code string
---@field display_name string
---@field reference_point terrainAirdromeReferencePoint
---@field reference_point_geo terrainAirdromeReferencePointGeo
---@field roadnet string
---@field beacons terrainAirdromeBeacon[]
---@field radio? table

--- Returns terrain-related cockpit data. This global is not available in the GUI environment; GUI code can use `require("terrain")` but must obtain airdrome records from a GUI-owned source.
--- `"name"` is nil on some maps (Cold War Germany); the map's theatre ID comes from `require("terrain").GetTerrainConfig("id")`.
---@overload fun(file: 'Airdromes'): terrainAirdrome[]
---@param file string # "beacons", "beaconsFile", "Airdromes", "name", "TAD_vfs_archives", "TAD_chart_map_set_file", "edterrainVersion", "KNEEBOARD"
---@return any
function get_terrain_related_data(file) end

--- Returns UI main view
---@return number, number, number, number, number # start_x, start_y, main_w, main_h, gui_scale
function get_UIMainView() end

--- Returns all viewports
---@return table
function get_Viewports() end

--- Returns local cockpit parameters, including `BASE_SENSOR_*` base-sensor values, as newline-delimited `name:value` text.
---@return string
function list_cockpit_params() end

--- Returns list indication
---@param indicator_id number
---@return string # indication text
function list_indication(indicator_id) end

--- Converts local x/z to lat/lon, e.g. `lo_to_geo_coords(0, 0).lat` (Scripts/Aircrafts/_Common/Cockpit/tools.lua)
---@param x number
---@param z number
---@return { lat: number, lon: number } # degrees
function lo_to_geo_coords(x, z) end

--- Loads a Lua chunk from the mission archive without executing it.
---@param file string Archive-relative path.
---@return function|false chunk False if the entry is absent.
function load_mission_file(file) end

--- Makes a font material from a built-in, TTF or texture-atlas font and returns its name for `Element.material`;
--- without material_name: `font_<font name>_RRR_GGG_BBB_AAA`, e.g. `font_font_dejavu_lgc_sans_22_000_255_000_255`.
---@param font_data DXUnicodeFontDescription|TTFFontDescription|TextureFontDescription e.g. {used_DXUnicodeFontData = "font_dejavu_lgc_sans_22"}
---@param rgba number[] {r, g, b, a}, 0..255
---@param material_name? string
---@return string material_name
function MakeFont(font_data, rgba, material_name) end

--- Makes a material and returns its name for `Element.material`.
--- `MakeMaterial(nil, rgba)` makes a plain color material named `_RRRGGGBBBAAA` (zero-padded, e.g. `_000000000255`).
---@param texture_path string? texture path (dds, tga); nil for a plain color material
---@param rgba number[] {r, g, b, a}, 0..255
---@return string material_name
function MakeMaterial(texture_path, rgba) end

--- Mounts a model path.
---@param path string The path.
function mount_vfs_model_path(path) end
--- Mounts a path to a mountpoint
---@param mount_point string e.g. "/textures/tad/"
---@param path string
function mount_vfs_path_to_mount_point(mount_point, path) end

--- Mounts a texture archives path.
---@param path string The directory path.
function mount_vfs_texture_archives(path) end

--- Mounts a texture path.
---@param path string The path.
function mount_vfs_texture_path(path) end
--- Prints a message on screen ingame
---@param text string
---@param timeout? number Display time in seconds.
function print_message_to_user(text, timeout) end

--- Saves a file into the mission/track; `load_mission_file` reads it back (Scripts/Aircrafts/_Common/Cockpit/mission_prepare.lua)
---@param file string Archive-relative path.
---@param content string content
function save_to_mission(file, content) end

--- Sets aircraft draw argument value (equivalent to ed_fm_set_draw_args)
---@param argument number 0-1023. A higher number writes past the end of the list: DCS crashes later.
---@param value number
function set_aircraft_draw_argument_value(argument, value) end

--- Arguments unknown.
function set_crew_member_seat_adjustment() end

--- Shows param list
---@param enable boolean
function show_param_handles_list(enable) end

--- Turns off the unit labels (CH-47F `arcade_device.lua`, post_initialize).
function switch_labels_off() end

--- Checks if track file is reading
---@return boolean
function track_is_reading() end

--- Checks if track file is writing
---@return boolean
function track_is_writing() end

--- Number of UTF-8 characters.
---@param text string
---@return integer
function UTF8_strlen(text) end

---@param text string
---@param start integer First character, zero-based.
---@param count integer Number of characters.
---@return string
function UTF8_substring(text, start, count) end

------------------------------------------------------------------------------
--- avDevice functions
------------------------------------------------------------------------------

---@class avDevice
---@field link any userdata
avDevice = {}

--- Runs the device's SetCommand handler at once; needs no subscription or clickable and moves no clickable.
---@param self avDevice
---@param command number
---@param value number
function avDevice.SetCommand(self, command, value) end

--- Subscribes this device to command delivery; does not intercept clickables owned by another device.
---@param self avDevice
---@param command integer
function avDevice.listen_command(self, command) end

--- Named cockpit events with established delivery; availability varies by aircraft.
---@alias CockpitEventName
---| 'GroundPowerOn' | 'GroundPowerOff'
---| 'WheelChocksOn' | 'WheelChocksOff'
---| 'GroundAirOn' | 'GroundAirOff'
---| 'GroundAirApplyOn' | 'GroundAirApplyOff'
---| 'WeaponRearmFirstStep' | 'WeaponRearmSingleStepComplete'
---| 'WeaponRearmComplete' | 'initChaffFlarePayload'
---| 'refuel' | 'repair' | 'cockpit_release'
---| 'setup_NVG' | 'setup_HMS'
---| 'switch_datalink' | 'LinkNOPtoNet'

---@class CockpitRefuelPayload
---@field [1] number
---@field [2] number

---@class CockpitHelmetSetupPayload
---@field [1] number
---@field [2] number
---@field [3] number

---@class CockpitDatalinkSwitchPayload
---@field [1] number

--- Subscribes this device to a cockpit event. Names without confirmed delivery: "DisableTurboGear", "EnableTurboGear",
--- "OnNewNetHelicopter", "OnNewNetPlane"; also subscribed by mods: "damage", "Failure", "UnlimitedWeaponStationRestore".
---@param self avDevice
---@param event CockpitEventName|string
function avDevice.listen_event(self, event) end

--- Moves this device's clickable for `command` to `value` and runs SetCommand.
--- Not animated: argument = value (ignores `arg_value` and `arg_lim`), SetCommand runs inside this call.
--- Animated BTN/TUMB: moves in whole `arg_value` steps; SetCommand gets the reached value when the movement ends, none without movement.
---@param self avDevice
---@param command number
---@param value number
---@param echo boolean SetCommand runs with true and false.
function avDevice.performClickableAction(self, command, value, echo) end

---@class avLuaDevice:avDevice
avLuaDevice = {}

--- Inherited native Lua method registered by avLuaDevice.
---@param self avLuaDevice
---@param command number|nil
---@param value number|nil
function avLuaDevice.SetDamage(self, command, value) end

-- Specialized built-in creator classes are documented under
-- devices/*.lua.

---@class ccMainPanel:avDevice
ccMainPanel = {}

--- Returns a cockpit argument value.
---@param self avDevice
---@param argument integer
---@return number
function ccMainPanel.get_argument_value(self, argument) end

--- Arguments and effect unknown.
---@param self avDevice
function ccMainPanel.get_light_reference(self) end

--- Sets a cockpit argument value.
---@param self avDevice
---@param argument integer
---@param value number
function ccMainPanel.set_argument_value(self, argument, value) end

--- Arguments and effect unknown.
---@param self avDevice
function ccMainPanel.update_arguments(self) end

---@class ccIndicator
ccIndicator = {}

--- Arguments and effect unknown.
function ccIndicator.add_purpose() end

--- Arguments and effect unknown.
function ccIndicator.assign_dedicated_viewport() end

--- Arguments and effect unknown.
function ccIndicator.get_dedicated_viewport() end

--- Arguments and effect unknown.
function ccIndicator.remove_purpose() end

--- Arguments and effect unknown.
function ccIndicator.set_page() end

------------------------------------------------------------------------------
--- Param handle
------------------------------------------------------------------------------

---@class ParamHandle
ParamHandle = {}

--- Returns the parameter value; 0 if nothing has set it. Text that reads as a number returns a number ("001" -> 1, "0x10" -> 16).
---@param self ParamHandle
---@return any # number or string
function ParamHandle.get(self) end

--- Sets the parameter value (text e.g. for indicators, AJS37 `debugmsg:set("")`). A boolean is ignored without an error.
---@param self ParamHandle
---@param value number|string
function ParamHandle.set(self, value) end

------------------------------------------------------------------------------
--- Base data
------------------------------------------------------------------------------

--- Own aircraft sensor data; call the functions with `.` or `:`.
---@class BaseData
BaseData = {}

--- Angle of attack in radians.
---@return number
function BaseData.getAngleOfAttack() end

--- Sideslip angle in radians.
---@return number
function BaseData.getAngleOfSlide() end

--- Gets the current barometric altitude in meters.
---@return number
function BaseData.getBarometricAltitude() end

--- Canopy position.
---@return number
function BaseData.getCanopyPos() end

--- Canopy state.
---@return number
function BaseData.getCanopyState() end

--- Left engine fuel flow in kg/s.
---@return number
function BaseData.getEngineLeftFuelConsumption() end

--- Left engine RPM. SFM: percent. EFM: its ED_FM_ENGINE_1_RELATED_RPM value (0..1).
---@return number
function BaseData.getEngineLeftRPM() end

--- Left engine temperature before the turbine in degrees C.
---@return number
function BaseData.getEngineLeftTemperatureBeforeTurbine() end

--- Right engine fuel flow in kg/s.
---@return number
function BaseData.getEngineRightFuelConsumption() end

--- Right engine RPM. SFM: percent. EFM: its ED_FM_ENGINE_2_RELATED_RPM value (0..1).
---@return number
function BaseData.getEngineRightRPM() end

--- Right engine temperature before the turbine in degrees C.
---@return number
function BaseData.getEngineRightTemperatureBeforeTurbine() end

--- Flap position.
---@return number
function BaseData.getFlapsPos() end

--- 1 = flaps retracted.
---@return number
function BaseData.getFlapsRetracted() end

--- True heading in radians, 0..2pi, counterclockwise from north (compass heading = 2pi - value).
---@return number
function BaseData.getHeading() end

--- Collective position.
---@return number
function BaseData.getHelicopterCollective() end

--- Throttle correction position.
---@return number
function BaseData.getHelicopterCorrection() end

--- Longitudinal acceleration in g, positive forward.
---@return number
function BaseData.getHorizontalAcceleration() end

--- Gets the current indicated airspeed in m/s.
---@return number
function BaseData.getIndicatedAirSpeed() end

--- Gear handle position. SFM: 1 = down.
---@return number
function BaseData.getLandingGearHandlePos() end

--- Lateral acceleration in g.
---@return number
function BaseData.getLateralAcceleration() end

--- 1 = down.
---@return number
function BaseData.getLeftMainLandingGearDown() end

--- 1 = up.
---@return number
function BaseData.getLeftMainLandingGearUp() end

--- Mach number.
---@return number
function BaseData.getMachNumber() end

--- Magnetic heading in radians, 0..2pi, clockwise.
---@return number
function BaseData.getMagneticHeading() end

--- 1 = down.
---@return number
function BaseData.getNoseLandingGearDown() end

--- 1 = up.
---@return number
function BaseData.getNoseLandingGearUp() end

--- Pitch in radians, positive nose up.
---@return number
function BaseData.getPitch() end

--- Gets the current radar altitude in meters.
---@return number
function BaseData.getRadarAltitude() end

--- Body pitch rate in rad/s, positive nose up.
---@return number
function BaseData.getRateOfPitch() end

--- Body roll rate in rad/s, positive right wing down.
---@return number
function BaseData.getRateOfRoll() end

--- Body yaw rate in rad/s.
---@return number
function BaseData.getRateOfYaw() end

--- 1 = down.
---@return number
function BaseData.getRightMainLandingGearDown() end

--- 1 = up.
---@return number
function BaseData.getRightMainLandingGearUp() end

--- Roll in radians, positive right wing down.
---@return number
function BaseData.getRoll() end

--- Pedal position. SFM: percent scale, full pedal below 100 on some aircraft (DebugMod-SFM: 85). EFM: its ED_FM_FC3_RUDDER_PEDALS value.
---@return number
function BaseData.getRudderPosition() end

--- Own airspeed vector in world axes (m/s); equals getSelfVelocity() without wind.
---@return number vx
---@return number vy
---@return number vz
function BaseData.getSelfAirspeed() end

--- Own position in world coordinates (m); y is height. Works as `.` or `:` call.
---@return number x
---@return number y
---@return number z
function BaseData.getSelfCoordinates() end

--- Own velocity in world axes (m/s). Works as `.` or `:` call.
---@return number vx
---@return number vy
---@return number vz
function BaseData.getSelfVelocity() end

--- Speed brake position.
---@return number
function BaseData.getSpeedBrakePos() end

--- SFM: stick ROLL position (axis 2002), -100..100; swapped with getStickRollPosition(). EFM: its ED_FM_FC3_STICK_PITCH value.
---@return number
function BaseData.getStickPitchPosition() end

--- SFM: stick PITCH position (axis 2001), -100..100; swapped with getStickPitchPosition(). EFM: its ED_FM_FC3_STICK_ROLL value.
---@return number
function BaseData.getStickRollPosition() end

--- Left throttle. SFM: 0..1.
---@return number
function BaseData.getThrottleLeftPosition() end

--- Right throttle. SFM: 0..1.
---@return number
function BaseData.getThrottleRightPosition() end

--- Total fuel in kg.
---@return number
function BaseData.getTotalFuelWeight() end

--- True airspeed in m/s.
---@return number
function BaseData.getTrueAirSpeed() end

--- Vertical acceleration in g; 1 in level flight.
---@return number
function BaseData.getVerticalAcceleration() end

--- Vertical speed in m/s, positive up.
---@return number
function BaseData.getVerticalVelocity() end

--- 1 = weight on this wheel.
---@return number
function BaseData.getWOW_LeftMainLandingGear() end

--- 1 = weight on this wheel.
---@return number
function BaseData.getWOW_NoseLandingGear() end

--- 1 = weight on this wheel.
---@return number
function BaseData.getWOW_RightMainLandingGear() end

------------------------------------------------------------------------------
--- Callbacks
------------------------------------------------------------------------------

--- Receives events registered through `GetSelf():listen_event(name)`.
--- Ground-power, wheel-chock, ground-air, rearm, repair, LinkNOPtoNet,
--- and cockpit_release events use empty table payloads.
--- `refuel`, helmet-setup, and switch_datalink payload shapes are listed above.
---@param event string
---@param payload table
function CockpitEvent(event, payload) end

--- Called with each command delivered to this device.
---@param command number
---@param value number
function SetCommand(command, value) end

--- function called by DCS when damage is triggered (not working)
function SetDamage(command, value) end

--- function called by DCS when a failure is triggered (not working)
function SetFailure(command, value) end

--- Called once after the creator scripts have loaded.
function post_initialize() end

--- Called at the make_default_activity() interval.
function update() end

--- Called when the device is destroyed (mission end, death, slot change), after the `cockpit_release` event.
function release() end

--- Called when the script's Lua state closes: after release(), or after post_initialize() with need_to_be_closed = true.
function on_state_close() end

--- Cockpit livery selected in the plugin options (`CPLocalList`); from `common_script_path .. "tools.lua"`.
---@param type string Plugin options name.
---@param name string Fallback livery, e.g. "default".
---@return string
function find_custom_livery(type, name) end
