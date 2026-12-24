---@meta
---@diagnostic disable: missing-fields
------------------------------------------------------------------------------
--- Environment: config
--- Used by: install `Config/main.cfg`, Saved Games `Config/autoexec.cfg`, and `net.dostring_in("config", ...)`
--- See also: `$DCS_GAME_ROOT/Config/main.cfg`
---
--- Globals/modules: package, require, io, lfs, os, math, table, string, log, options, input, net, sound, ConfigHelper
--- Missing globals: DCS, Export, world, trigger, GetSelf
--- Notes:
--- - Holds the global DCS configuration state (options, input, sound, autoexec globals); no gameplay or cockpit control.
--- - Do not confuse this with cockpit/device/indicator/module config Lua files loaded by other runtimes.
------------------------------------------------------------------------------

---@type table
package = {}

---@param module string
function require(module) end

---@type iolib
io = {}

---@type lfs
lfs = {}

---@type oslib
os = {}

---@type log
log = {}

--- Main DCS options table assembled from user options and install `Config/*.lua` defaults.
---@type table
options = {}

--- Input configuration/logging table initialized by install `Config/main.cfg`.
---@type table
input = {}

--- Network/config table initialized by install `Config/main.cfg`.
---@type table
net = {}

--- Sound configuration table loaded from install `Config/sound.lua`.
---@type table
sound = {}

--- Config helper module loaded by install `Config/main.cfg`.
---@type table
ConfigHelper = {}

--- Install-side DLL preload list loaded from `Config/main_autoexec.cfg`.
---@type string[]
main_dll_preload = {}

--- Background plugin loading toggle loaded from `Config/main_autoexec.cfg`.
---@type boolean
bkg_load_plugins = false

--- Signed plugin background-loading toggle loaded from `Config/main_autoexec.cfg`.
---@type boolean
bkg_load_signed_plugins = true

--- Unsigned plugin background-loading toggle loaded from `Config/main_autoexec.cfg`.
---@type boolean
bkg_load_unsigned_plugins = false

--- Per-plugin background-loading override table loaded from `Config/main_autoexec.cfg`.
---@type table
bkg_load_plugins_override = {}

--- Debug-geometry gate; external FM debug geometry also requires EFM DLL opt-in.
---@type boolean
drawDebugGeometry = false

--- Crash reporter mode. `"silent"`: no crash dialog, and DCS uploads the crash report automatically. Any other value shows the crash dialog, where sending is optional.
---@type string|nil
crash_report_mode = nil

--- Optional visible debug console toggle.
---@type boolean
show_debug_output_console = false

--- Profiler startup toggle.
---@type boolean
startProfiler = false

--- GUI debug drawing toggle.
---@type boolean
guiDebugDraw = false

--- Build/runtime metadata observed in config state.
---@type string
build_number = ""

---@type string
dcs_revision = ""

---@type string
renderer_revision = ""

---@type string
terrain_revision = ""

--- Reloads user options and config defaults.
function reloadOptions() end

--- Updates selected local user options into global config.
function updateLocalUserOptions() end

---@return boolean|nil
function getPermissionToCollectStatistics() end

---@return any
function getAutoLogin() end

---@param autologin any
function setAutoLogin(autologin) end

---@param val any
---@return string
function value2string(val) end

---@param val any
---@return string
function value2code(val) end
