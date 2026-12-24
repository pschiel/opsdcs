---@meta

--- Weapon type tuple returned in station information.
---@class avSimpleWeaponType
---@field level2 number
---@field level3 number
---@field level4 number

--- Information returned for a zero-based weapon station.
---@class avSimpleWeaponStationInfo
---@field CLSID string
---@field count number
---@field weapon avSimpleWeaponType

--- Built-in weapons and countermeasures device.
---@class avSimpleWeaponSystem: avLuaDevice
avSimpleWeaponSystem = {}

---@param self avSimpleWeaponSystem
---@param count integer|nil Defaults to 1.
---@param dispenser integer|nil Zero-based index into the descriptor's `chaff_flare_dispenser` (entry [1] = 0); default 255.
function avSimpleWeaponSystem.drop_chaff(self, count, dispenser) end

---@param self avSimpleWeaponSystem
---@param count integer|nil Defaults to 1.
---@param dispenser integer|nil Zero-based index into the descriptor's `chaff_flare_dispenser` (entry [1] = 0); default 255.
function avSimpleWeaponSystem.drop_flare(self, count, dispenser) end

---@param self avSimpleWeaponSystem
---@param station integer Zero-based station index.
function avSimpleWeaponSystem.emergency_jettison(self, station) end

---@param self avSimpleWeaponSystem
---@param station integer Zero-based station index.
function avSimpleWeaponSystem.emergency_jettison_rack(self, station) end

---@param self avSimpleWeaponSystem
---@return boolean
function avSimpleWeaponSystem.get_ECM_status(self) end

---@param self avSimpleWeaponSystem
---@return number
function avSimpleWeaponSystem.get_chaff_count(self) end

---@param self avSimpleWeaponSystem
---@return number
function avSimpleWeaponSystem.get_flare_count(self) end

---@param self avSimpleWeaponSystem
---@param station integer Zero-based station index.
---@return avSimpleWeaponStationInfo|nil
function avSimpleWeaponSystem.get_station_info(self, station) end

---@param self avSimpleWeaponSystem
---@return number
function avSimpleWeaponSystem.get_target_range(self) end

---@param self avSimpleWeaponSystem
---@return number
function avSimpleWeaponSystem.get_target_span(self) end

--- Launches from a station. Passes radar missiles only the target that avSimpleRadar tracks (RADAR_MODE 3).
---@param self avSimpleWeaponSystem
---@param station integer Zero-based station index.
---@param mode number|nil Optional release mode; meaning unknown.
function avSimpleWeaponSystem.launch_station(self, station, mode) end

---@param self avSimpleWeaponSystem
---@param station integer Zero-based station index.
function avSimpleWeaponSystem.select_station(self, station) end

--- No effect and no error on an aircraft without ECM; `Countermeasures = { ECM = "AN/ALQ-135" }` in the aircraft descriptor enables it (pods untested).
---@param self avSimpleWeaponSystem
---@param status boolean
function avSimpleWeaponSystem.set_ECM_status(self, status) end

---@param self avSimpleWeaponSystem
---@param range number Target range, e.g. for a gyro gunsight; unit depends on the native weapon implementation.
function avSimpleWeaponSystem.set_target_range(self, range) end

---@param self avSimpleWeaponSystem
---@param span number
function avSimpleWeaponSystem.set_target_span(self, span) end

--- Parameter names published by `avSimpleWeaponSystem` instances.
---@alias avSimpleWeaponSystemParam
---| 'WS_GUN_PIPER_AVAILABLE'
---| 'WS_GUN_PIPER_AZIMUTH'
---| 'WS_GUN_PIPER_ELEVATION'
---| 'WS_GUN_PIPER_SPAN'
---| 'WS_TARGET_RANGE'
---| 'WS_TARGET_SPAN'
---| 'WS_ROCKET_PIPER_AVAILABLE'
---| 'WS_ROCKET_PIPER_AZIMUTH'
---| 'WS_DLZ_MIN' # m; AIM-120B: its D_min
---| 'WS_DLZ_MAX' # m; AIM-120B: its Range_max, with or without a lock
---| 'WS_IR_MISSILE_LOCK' # above 0.5 = IR seeker lock
---| 'WS_IR_MISSILE_TARGET_AZIMUTH'
---| 'WS_IR_MISSILE_TARGET_ELEVATION'
---| 'WS_IR_MISSILE_SEEKER_DESIRED_AZIMUTH' # rad, 0 = straight ahead; writable
---| 'WS_IR_MISSILE_SEEKER_DESIRED_ELEVATION' # rad, 0 = straight ahead; writable

-- Creator example:
-- creators[devices.WEAPONS] = {
--     "avSimpleWeaponSystem",
--     LockOn_Options.script_path .. "Systems/Weapons.lua",
-- }
