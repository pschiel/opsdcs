---@meta
---------------------------------------------------------------------------
--- Environment: input profile `Input/<Unit>/<device>/default.lua`
--- Built by setupEnv in $DCS_GAME_ROOT/Scripts/Input/Data.lua: the env table is
--- require("Input").getEnvTable().Actions (iCommand* IDs, see
--- ../dcs-lua/references/iCommands.lua) plus the helpers below; __index falls back to the GUI _G.
---------------------------------------------------------------------------

---Folder of the profile being loaded; external_profile temporarily replaces it.
---@type string
folder = ""

---Path of the profile file being loaded.
---@type string
filename = ""

---Device name the profile is loaded for (e.g. "Keyboard", joystick name).
---@type string
deviceName = ""

---Loads another profile file with the same device and returns its table.
---@param filename string Profile path, e.g. "Config/Input/Aircrafts/common_keyboard_binding.lua".
---@param folder_new? string Folder used while loading; default: current `folder`.
---@return table profile { keyCommands = {...}, axisCommands = {...}, ... }
function external_profile(filename, folder_new) end

---Default force-feedback settings for the device (wizard or default_assignments).
---@return { trimmer: number, shake: number, swapAxes: boolean, invertX: boolean, invertY: boolean }|{ ignore: true } ffb { ignore = true } for throttles, pedals and aux panels
function defaultFFB() end

---Default assignment from the device wizard or default_assignments. A device name without an entry uses `unknown_throttle` when it contains "throttle", `unknown_pedals` when it contains "rudder" or "pedals", else `default`.
---@param assignment_name string e.g. "roll", "pitch", "rudder", "thrust", "thrust_left", "thrust_right", "fire", "weapon_release_button".
---@param fallback_key? string returned as {{key = fallback_key}} when the device has no assignment; a device value "NIL" returns nil and suppresses it (throttles, pedals and panels set weapon_release_button = "NIL")
---@return table[]? combos { {key = ..., filter = ...} } or nil when unassigned.
function defaultDeviceAssignmentFor(assignment_name, fallback_key) end

---Resolves an installed simulator plugin ID to its filesystem directory.
---@param plugin_id string
---@return string
function get_sim_plugin_path(plugin_id) end

---Thrust assignment: (nil, left, right) when separate left/right axes exist, else (common, nil, nil).
---@return table[]? common
---@return table[]? left
---@return table[]? right
function MultiEngineDefaultDeviceAssignmentForThrust() end

---Appends the array `from` to `to` and returns `to`.
---@param to table
---@param from table
---@return table
function join(to, from) end

---Removes commands whose `features` contain any of `features`.
---@param commands table[]
---@param features string[]
function ignore_features(commands, features) end

---Returns the default mouse profile with the unit's keyboard commands appended (combos cleared).
---@param unitInputFolder string Unit input folder ending in "/".
---@return table profile
function bindKeyboardCommandsToMouse(unitInputFolder) end
