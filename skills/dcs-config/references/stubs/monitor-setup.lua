---@meta
---@diagnostic disable: missing-fields
---------------------------------------------------------------------------
--- Environment: monitor setup `Config/MonitorSetup/*.lua`
--- ($DCS_GAME_ROOT/Config/MonitorSetup, Saved Games/DCS/Config/MonitorSetup).
--- The file defines name, Description, Viewports, exported displays
--- (e.g. LEFT_MFCD) and UIMainView / GU_MAIN_VIEWPORT; see ../../SKILL.md.
---------------------------------------------------------------------------

---Full render resolution set in the graphics options.
---@class MonitorSetupScreen
---@field x number
---@field y number
---@field width number
---@field height number
---@field aspect number width / height

---@type MonitorSetupScreen
screen = {}
