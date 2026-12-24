---@meta

---@class avMechCompassGauge
---@field arg_number number Cockpit draw argument the device writes.
---@field input number[] Two-element minimum/maximum source range in radians.
---@field output number[] Two-element minimum/maximum argument value; `input` maps linearly to `output`.

---@class avMechCompassGauges
---@field heading avMechCompassGauge Compass heading, 0..2pi.
---@field pitch? avMechCompassGauge Compass card pitch.
---@field bank? avMechCompassGauge Compass card bank.

--- Built-in standby magnetic compass. Writes the compass reading to cockpit draw arguments.
--- Creator: creators[devices.X] = {"avMechCompass", script, {}}
--- Example: $OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/Systems/Standby_Compass.lua
---@class avMechCompass: avDevice
avMechCompass = {}

--- Update interval in seconds; stock 0.02.
---@type number|nil
device_timer_dt = nil

--- Compass position {x, y, z} in aircraft coordinates, metres.
---@type number[]|nil
deviceLocalPos = nil

--- Radians; stock math.rad(1).
---@type number|nil
heading_threshold = nil

--- Radians; stock math.rad(20).
---@type number|nil
max_pitch_bank = nil

--- Dimensionless; F-5E 0.01.
---@type number|nil
force_K = nil

--- Dimensionless; F-5E 0.015.
---@type number|nil
damper_K = nil

--- Deviation table in radians: heading, deviation, heading, deviation, ...
---@type number[]|nil
deviation = nil

--- Effect unknown. Stock: false F-5E; true UH-1H, F/A-18C.
---@type boolean|nil
panelReferencedPitchBankAnimation = nil

---@type avMechCompassGauges
gauge = nil
