---@meta
---@diagnostic disable: missing-fields
---------------------------------------------------------------------------
--- Environment: plugin entry.lua
--- Used by: plugin `entry.lua` files
---
--- Globals/modules: _G, dofile, loadfile, math, pairs, string, table, tostring, type
--- Missing globals: error, getmetatable, log, net, pcall
---------------------------------------------------------------------------

--- Writes a DEBUG Scripting log line. DEBUG output may be hidden unless DCS is configured for DEBUG/FULL logging.
---@param ... any
function print(...) end

---------------------------------------------------------------------------
--- Declaring plugin
---------------------------------------------------------------------------

--- Starts plugin declaration.
---@param name string name of the plugin
---@param props PluginProperties plugin properties
function declare_plugin(name, props) end
--- Finalizes plugin declaration.
function plugin_done() end
--- Absolute path to current plugin
current_mod_path = ""

--- Localization helper used in module files.
---@param text string
---@return string
function _(text) return text end

---------------------------------------------------------------------------
--- Add stuff
---------------------------------------------------------------------------

--- Adds an NPC aircraft
---Note: Aircraft typename is `data.Name`.
---@param data AircraftData aircraft data
function add_aircraft(data) end
------------------------------------------------------------------------------
--- Constants (plugin environment; values read from the GUI environment)
------------------------------------------------------------------------------

---Level-4 wsType placeholder; DCS assigns the concrete ID at registration. Plugin environment only (nil in GUI).
---@type integer
WSTYPE_PLACEHOLDER = nil

---Canopy visibility, first argument of makeAirplaneCanopyGeometry/makeHelicopterCanopyGeometry.
LOOK_BAD = 1
LOOK_AVERAGE = 2
LOOK_GOOD = 3
LOOK_AVERAGE_UH = 4
LOOK_EXELLENT_B17 = 5
LOOK_GOOD_MI8 = 6

---Radio modulation.
MODULATION_AM = 0
MODULATION_FM = 1
MODULATION_AM_AND_FM = 2

---Store categories (`category` in declare_weapon/declare_loadout).
CAT_BOMBS = 1
CAT_MISSILES = 2
CAT_ROCKETS = 3
CAT_AIR_TO_AIR = 4
CAT_FUEL_TANKS = 5
CAT_PODS = 6
CAT_SHELLS = 7
CAT_GUN_MOUNT = 8
CAT_CLUSTER_DESC = 9
CAT_SERVICE = 10
CAT_TORPEDOES = 11
CAT_ADAPTER = 12

---Aircraft task IDs for aircraft_task(...) and DefaultTask.
Intercept = 10
CAP = 11
Refueling = 13
AWACS = 14
Nothing = 15
AFAC = 16
Reconnaissance = 17
Escort = 18
FighterSweep = 19
GAI = 20
SEAD = 29
AntishipStrike = 30
CAS = 31
GroundAttack = 32
PinpointStrike = 33
RunwayAttack = 34
Transport = 35
Airborne = 36

--- Adds a launcher
---@param ws_data GTWeaponStation
---@param data GTLauncher
---@return GTLauncher
function add_launcher(ws_data, data) end
--- Unknown.
function add_navpoint() end
---@class PluginSystemUnitData
---@field enable_options_key_for_unit? string "disabled" blocks the overlay; otherwise a Special Option key of this plugin's first Options entry: off blocks, a missing key does not

--- Adds a cockpit overlay to aircraft.
---@param name string unique overlay name; a second overlay with the same name does not load
---@param match string "*" = every flyable aircraft, or the exact type name of a mod aircraft registered earlier; an official type name makes DCS skip the whole plugin
---@param cockpit_path string overlay script root (with device_init.lua), ending in "/"
---@param per_unit_data? table<string, PluginSystemUnitData> by host type name; aircraft without an entry get the overlay
function add_plugin_systems(name, match, cockpit_path, per_unit_data) end
--- Adds a surface unit
---@param gt_data GTData
function add_surface_unit(gt_data) end
--- Unknown.
function add_unit_to_country() end
--- Unknown.
function declare_callbackME() end
--- Declares a drop system.
---@param data table requires Name; optional index and _file metadata
---@return string? name when registered outside a plugin declaration
function declare_drop_system(data) end
--- Builds a gun mount without a template from its own gun and supply; fills missing trigger, effects, drop_cartridge, short_name and display_name
---@param name string
---@param gun_data AircraftGunMount gun and supply are removed from this table
---@return AircraftGunMount
function declare_gun_mount(name, gun_data) end
--- Declares a loadout
---@param loadout_data WeaponLoadoutData
function declare_loadout(loadout_data) end
--- Declares a sensor
---@param sensor_data table
function declare_sensor(sensor_data) end
--- Declares service life for an object
---@param obj_name string name of the object
---@param country_name string name of the country
---@param from_year number start year
---@param to_year number end year
function declare_service_life(obj_name, country_name, from_year, to_year) end
--- Declares a weapon
---@param weapon_data WeaponData
function declare_weapon(weapon_data) end
--- Makes an object flyable
---@param obj_name string aircraft typename (must match AircraftData.Name used in add_aircraft)
---@param cockpit_path string path to the cockpit scripts (optional)
---@param fm FM? FM provider/configuration; nil supplies no external-FM provider/binary selector (built-in SFM from SFM_Data)
---@param comm_path? string path to the comm.lua script (radio menu); stock modules always pass one, nil loads (spacex, kitt)
function make_flyable(obj_name, cockpit_path, fm, comm_path) end
--- Calls make_flyable with the same arguments and sets `_MAC_compatible = true` (used by the F-15C and Su-25T).
---@param obj_name string name of the object
---@param cockpit_path string path to the cockpit scripts (optional)
---@param fm FM? FM provider/configuration; nil supplies no external-FM provider/binary selector (built-in SFM from SFM_Data)
---@param comm_path? string path to the comm.lua script (radio menu); stock modules always pass one, nil loads (spacex, kitt)
function MAC_flyable(obj_name, cockpit_path, fm, comm_path) end
--- Makes a payload rules list
---@param stations number[] stations requiring CLSIDs
---@param clsids string[] required CLSIDs
function make_payload_rules_list(stations, clsids) end
--- Sets AircraftData.ViewSettings and SnapViews of a registered aircraft; the same as setting both fields in the descriptor
---@param obj_name string aircraft typename (must match AircraftData.Name used in add_aircraft)
---@param viewSettings table view settings table
---@param snapViews table snap views table
function make_view_settings(obj_name, viewSettings, snapViews) end
---------------------------------------------------------------------------
--- Resource paths
---------------------------------------------------------------------------

--- Mounts an animations path
---@param path string path
function mount_vfs_animations_path(path) end
--- Mounts a liveries path
---@param path string path
function mount_vfs_liveries_path(path) end
--- Mounts a model path
---@param path string path
function mount_vfs_model_path(path) end
--- Mounts a sound path (obsolete)
---@param path string path
function mount_vfs_sound_path(path) end
--- Mounts a texture path
---@param path string path
function mount_vfs_texture_path(path) end
---------------------------------------------------------------------------
--- Effect parameters
---------------------------------------------------------------------------

--- Returns fire effect parameters
---@param fire_arg integer draw argument
---@param duration? number e.g. 0.02, 0.05
---@param attenuation? number e.g. 2, 4
---@param light_pos? table light position { x, y, z }
function fire_effect(fire_arg, duration, attenuation, light_pos) end
--- Returns gatling effect parameters
---@param gatling_arg table gatling argument
---@param duration number duration
function gatling_effect(gatling_arg, duration) end
--- Returns smoke effect parameters
---@return table # smoke effect parameters
function smoke_effect() end
--- Returns recoil effect parameters
---@param arg integer draw argument
---@param spring number
---@param recoil number
function recoil_effect(arg, spring, recoil) end
--- Returns shell-movement effect parameters
---@param arg integer draw argument
function shells_movement_effect(arg) end
--- Returns {name = "HeatEffectExt", shot_heat, barrel_k, body_k}
---@param shot_heat number
---@param barrel_k number
---@param body_k number
function heat_effect(shot_heat, barrel_k, body_k) end
---------------------------------------------------------------------------
--- Warhead parameters
---------------------------------------------------------------------------

--- Returns an anti-ship warhead: expl_mass = 0.4 * power, cumulative_factor 2 up to 0.1 m, concrete_obj_factor 2, is_htp
---@param power number kg
---@param caliber number mm
---@return WeaponWarhead
function antiship_penetrating_warhead(power, caliber) end
--- Returns a shaped-charge warhead: expl_mass = 0.4 * power, cumulative_factor 3 up to 0.2 m
---@param power number kg
---@param caliber number mm
---@return WeaponWarhead
function cumulative_warhead(power, caliber) end
--- Returns a directional A2A warhead: expl_mass = 3.5 * power
---@param power number kg
---@return WeaponWarhead
function directional_a2a_warhead(power) end
--- Returns an enhanced A2A warhead: expl_mass = 1.7 * power
---@param power number kg
---@param caliber number mm
---@return WeaponWarhead
function enhanced_a2a_warhead(power, caliber) end
--- Returns an HE penetrating warhead: expl_mass = 0.4 * power, cumulative_factor 1 up to 0.12 m, concrete_obj_factor 0.1
---@param power number kg
---@param caliber number mm
---@return WeaponWarhead
function HE_penetrating_warhead(power, caliber) end
--- Returns a penetrating warhead: expl_mass = 0.4 * power, concrete_factors {5, 1, 10}, concrete_obj_factor 5, is_htp
---@param power number kg
---@param caliber number mm
---@return WeaponWarhead
function penetrating_warhead(power, caliber) end
--- Returns warheads[name] itself, not a copy; an unknown name returns a warhead with almost no explosive
---@param name string
---@return WeaponWarhead
function predefined_warhead(name) end
--- Returns an AA warhead: expl_mass = power
---@param power number kg
---@param caliber? number mm
---@return WeaponWarhead
function simple_aa_warhead(power, caliber) end
--- Returns a torpedo warhead: expl_mass = power, cumulative_factor 1 up to 0.15 m, concrete_obj_factor 0.25
---@param power number kg
---@param caliber number mm
---@return WeaponWarhead
function torpedo_warhead(power, caliber) end
--- Returns an HE warhead: expl_mass = 0.4 * power
---@param power number kg
---@param caliber? number mm
---@return WeaponWarhead
function simple_warhead(power, caliber) end
---------------------------------------------------------------------------
--- Fuze parameters
---------------------------------------------------------------------------

--- Returns predefined fuze parameters.
--- Preset names are sourced from `_G.SchemeFuzeParameters[name]` in the runtime fuze registry.
--- opsdcs-api: http://localhost:31491/db-fuzes
--- Current GUI runtime returns an empty table for an unknown name; this does not establish weapon fallback behavior.
--- In the GUI runtime, a known result is the registry table itself; do not modify it in place.
---@param name string name of the fuze
---@return table # fuze parameters.
function predefined_fuze(name) end
--- Returns specialized fuze parameters.
--- Usage: see stock bomb fuze overrides in `CoreMods/aircraft/AircraftWeaponPack/`, `common_bombs.lua`, `JDAM.lua`, `MOAB.lua`.
--- Current GUI runtime creates a new table, keeps unoverridden fields, and replaces overridden nested tables rather than recursively merging their fields.
---@param base_params table base fuze parameters
---@param params table modified parameters
---@return table # specialized fuze parameters
function specialize_fuze_parameters(base_params, params) end
---------------------------------------------------------------------------
--- Weapons
---------------------------------------------------------------------------

--- Returns cluster description
---@param name string name of the cluster
---@param type number type of the cluster
---@param data table cluster data
---@return table # cluster description
function cluster_desc(name, type, data) end
--- Combines cluster parameters
---@param a table cluster a
---@param b table cluster b
---@param name string name of the cluster
---@return table # combined cluster
function combine_cluster(a, b, name) end
--- Returns the mounts of weapons_table.aircraft_gunpods[name]; an unknown name raises an error
---@param name string e.g. "M134_SIDE_R"
---@return AircraftGunMount[]
function get_predefined_aircraft_gunpod(name) end
--- Copies gun_mount_templates[name] (unknown name: error "Unknown aircraft gun mount template"), merges ammo_override into supply and mount_override over the mount; mount_override.max_burst_length / impulse_vec_rot go to gun; trigger_override replaces gun.trigger
---@param name string stock gun template, e.g. "M_230_new", "GSh_30_1", "M_61"
---@param ammo_override AircraftGunSupply e.g. { count = 90 }; {} = template ammunition, nil raises an error
---@param mount_override? AircraftGunMount
---@param trigger_override? table
---@return AircraftGunMount
function gun_mount(name, ammo_override, mount_override, trigger_override) end
--- Builds an aircraft pylon table; connector_data keys are copied onto the result.
---@param index integer station Number and default Order
---@param weapon_start number result Type; donor modes include 0 rail, 1 catapult, > 1 hatch
---@param x number result X in aircraft space; zero is common with a model connector
---@param y number result Y in aircraft space
---@param z number result Z in aircraft space
---@param connector_data AircraftPylonConnectorData required table (nil raises in the current helper)
---@param pylon_data? AircraftPylonLauncher[] result Launchers; nil omits the field
---@param order? number result Order; defaults to index when omitted
---@return AircraftPylon # Number, Type, X/Y/Z, Order, optional Launchers, plus connector_data keys
function pylon(index, weapon_start, x, y, z, connector_data, pylon_data, order) end
--- Returns predefined weapon engine parameters
---@param name string name of the engine
---@return table # engine parameters
function predefined_engine(name) end
--- Returns predefined weapon FM parameters
---@param name string name of the FM
---@return table # FM parameters
function predefined_fm(name) end
--- Returns specialized weapon engine parameters
---@param base_params table base engine parameters
---@param params table modified parameters
---@return table # specialized engine parameters
function specialize_engine_parameters(base_params, params) end
--- Returns specialized weapon FM parameters
---@param base_params table base FM parameters
---@param params table modified parameters
---@return table # specialized FM parameters
function specialize_fm_parameters(base_params, params) end
---------------------------------------------------------------------------
--- Misc
---------------------------------------------------------------------------

--- Creates aircraft task
---@param task integer task ID global: Nothing, SEAD, AntishipStrike, AWACS, CAS, CAP, Escort, FighterSweep, GAI, GroundAttack, Intercept, AFAC, PinpointStrike, Reconnaissance, Refueling, RunwayAttack, Transport, Airborne (see Constants)
---@return table # task data
function aircraft_task(task) end
--- Locks player interaction
---@param type string unit type
function lock_player_interaction(type) end
--- Unknown.
function make_aircraft_carrier_capable() end
--- Makes default mech animation
---@param preset string preset name
---@return table # mech animation data
function make_default_mech_animation(preset) end
--- Makes airplane canopy geometry. LOOK_BAD, LOOK_AVERAGE, LOOK_GOOD
---@param a number
---@param b number
---@param c number
---@return table # CanopyGeometry data
function makeAirplaneCanopyGeometry(a, b, c) end
--- Makes helicopter canopy geometry
---@param a number
---@param b number
---@param c number
---@return table # CanopyGeometry data
function makeHelicopterCanopyGeometry(a, b, c) end
--- Sets manual path
---@param obj_name string name of the object
---@param path string path to the manual
function set_manual_path(obj_name, path) end
--- Unknown.
function turn_on_waypoint_panel() end
--- Unlocks player interaction
---@param type string unit type
function unlock_player_interaction(type) end
--- Returns Damage parameters
---@param data table named cells
---@param alias_table? table<string, integer> extra name-to-cell mappings, used for names absent from `damage_cells` and merged into `cell_indices`
---@return table # damage parameters
function verbose_to_dmg_properties(data, alias_table) end
--- Returns Failures parameters
---@param data table
---@return table # failures parameters
function verbose_to_failures_table(data) end
---------------------------------------------------------------------------
--- GUI functions
---------------------------------------------------------------------------

--- Unknown.
---@param name string
function Get_Combined_GUISettings_Preset(name) end
--- Unknown.
---@param name string
function Get_Fuze_GUISettings_Preset(name) end
--- Unknown.
---@param name string
function Get_LGU_GUISettings_Preset(name) end
--- Unknown.
---@param name string
function Get_RFGU_GUISettings_Preset(name) end
---------------------------------------------------------------------------
--- Plugin properties
---------------------------------------------------------------------------

---plugin properties, many of these fields are optional.
---@class PluginProperties
---@field binaries? string[] strings representing names of binary executable files (.dll) to inject
---@field developerName? string name of developer
---@field developerLink? string link to developer
---@field dirName? string name of the directory containing the plugin
---@field displayName? string localized name of the plugin shown within UI elements. (exc. module viewer)
---@field encyclopedia_path? string file path pointing towards an Encyclopedia folder containing Plane/plugin_name.txt
---@field fileMenuName? string localized name of the file containing the flyable declaration
---@field info? string localized description of the plugin, shown in the main menu
---@field installed? boolean can the player can interact with the plugin? (e.g. settings, mission editor)
---@field load_immediately? boolean true: DCS loads the plugin's binaries at startup instead of when the module is first used (needed by mods that use this plugin as FC3 avionics donor, and by DLLs for AI aircraft or plugins without a player aircraft).
---@field registryPath? string e.g. "Eagle Dynamics\\NS430"
---@field rules? table e.g. { ["jsAvionics"] = {required = true} }
---@field shortName? string short name
---@field state? string string representing plugin accessibility state. ("installed" or "uninstalled")
---@field update_id? string id to check for in DCS updates
---@field version? string # __DCS_VERSION__
---@field InputProfiles? table<string,string> # {[type name] = input folder}; Controls menu opens the key equal to the unit type, else "General"; folder name free (F-16C_50 -> Input/F-16C/); types share a folder as separate keys (SpitfireLFMkIX, SpitfireLFMkIXCW); same name.lua label = same profile; not bound to multicrew seats
---@field LogBook? PluginLogBookTable defines the path and UI representation for the pilot logbook
---@field MAC_ignore? boolean
---@field Missions? PluginMissionsTable defines the path and UI representation for flyable missions
---@field Options? PluginOptionsTable option properties
---@field Skins? PluginSkinsTable defines the path and representation of UI elements

---Single skins entry
---@class PluginSkinsItem
---@field name string name of the plugin to show within most UI
---@field dir string folder path of elements used

---@alias PluginSkinsTable PluginSkinsItem[]

---Single missions entry
---@class PluginMissionsItem
---@field name string name of the plugin to show within most UI
---@field dir string folder path of mission files used
---@field CLSID? string customisable string text
---@field training_ids? table<string, string>

---@alias PluginMissionsTable PluginMissionsItem[]

---Single logbook entry
---@class PluginLogBookItem
---@field name string name of the plugin to show within most UI
---@field type string plugin type

---@alias PluginLogBookTable PluginLogBookItem[]

---@class PluginInputProfilesTable

---Single option entry
---@class PluginOptionsItem
---@field name string name of the plugin to show within most UI
---@field nameId string id of the plugin used for options
---@field dir string folder path of option settings used
---@field CLSID? string class id (any string); several stock entries (AH-64D, Ka-50_3, P-51D) omit it

---@alias PluginOptionsTable PluginOptionsItem[]

---------------------------------------------------------------------------
--- Surface-unit schema: `../dcs-surface-unit/references/stubs/gt.lua`.
---------------------------------------------------------------------------

---@type GT_t
GT_t = {}
