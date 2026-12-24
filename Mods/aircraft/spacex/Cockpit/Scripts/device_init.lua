-- MainPanel = {class_name, init_script}
-- creators[id] = {class_name, device_script, linked_devices, command_event_file}
-- indicators[index] = {class_name, init_script, parent_device, geometry}
-- Schemas: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/device-init.lua
dofile(LockOn_Options.script_path .. "devices.lua")

-- Flight program version (Systems/FlightPrograms/<name>.lua); all use the same EFM interface (SH_ST_*,
-- SH_CMD_*). original: commit 3775ccef (per-engine control); gate: gate approach + catch tests.
-- Switch: change the name, copy this file, restart the mission.
local flight_program = "gate"

MainPanel = { "ccMainPanel", LockOn_Options.script_path .. "mainpanel_init.lua" }

creators = {
    -- Ship separation through emergency_jettison: needs the weapon system class.
    [devices.STAGING] = { "avSimpleWeaponSystem", LockOn_Options.script_path .. "Systems/Staging.lua" },
    -- Flight program (key A); drives the EFM through SH_CMD_* params.
    [devices.FLIGHT_PROGRAM] = { "avLuaDevice",
        LockOn_Options.script_path .. "Systems/FlightPrograms/" .. flight_program .. ".lua" },
    [devices.TELEMETRY] = { "avLuaDevice", LockOn_Options.script_path .. "Displays/Telemetry/device/Telemetry.lua" },
}

-- Stream-style booster telemetry bar, screenspace in cockpit and external views.
indicators = {
    { "ccIndicator", LockOn_Options.script_path .. "Displays/Telemetry/indicator/Telemetry_init.lua", devices.TELEMETRY },
}

layoutGeometry = {}
attributes = {}
