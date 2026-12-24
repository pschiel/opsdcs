---@meta

---@class avSimpleRWRPosition
---@field x number Forward in metres.
---@field y number Up in metres.
---@field z number Right in metres.

---@class avSimpleRWROrientation
---@field azimuth number Radians.
---@field elevation number Radians.

---@class avSimpleRWREye
---@field position avSimpleRWRPosition
---@field orientation avSimpleRWROrientation
---@field field_of_view number Radians.

--- Built-in simple radar-warning receiver.
---@class avSimpleRWR: avLuaDevice
avSimpleRWR = {}

---@param self avSimpleRWR
---@return boolean
function avSimpleRWR.get_power(self) end

---@param self avSimpleRWR
function avSimpleRWR.reset(self) end

---@param self avSimpleRWR
---@param status boolean
function avSimpleRWR.set_power(self, status) end

--- Script-global timer interval in seconds for this creator's Lua update().
--- When both timers are set, this value controls update() cadence.
---@type number|nil
device_timer_dt = nil

--- Cockpit parameter that powers the device: on while its value is above 0.
--- Read only by avSimpleRWR and avSimpleRadar.
---@type string|nil
power_bus_handle = nil

--- Sensors in aircraft coordinates.
---@type avSimpleRWREye[]|nil
eyes = nil

--- Number of contact slots; stock 16.
---@type integer|nil
MaxThreats = nil

--- Seconds a contact stays without new data; stock 7 or 11.
---@type number|nil
EmitterLiveTime = nil

--- Detection range factor; stock 0.85.
---@type number|nil
RWR_detection_coeff = nil

---@enum avSimpleRWRSignal
avSimpleRWRSignal = {
    UNKNOWN = 0,
    SEARCH = 1,
    LOCK = 2,
    LAUNCH = 3,
}

---@enum avSimpleRWRGeneralType
avSimpleRWRGeneralType = {
    UNKNOWN = 0,
    AIR = 1,
    GROUND = 2,
    NAVY = 3,
    WEAPON = 4,
}

--- Contact names use `string.format('RWR_CONTACT_%02d_', index) .. suffix`.
---@alias avSimpleRWRContactParamSuffix
---| 'TIME' # Seconds since the contact data was updated.
---| 'AZIMUTH' # Emitter bearing relative to the aircraft, in radians.
---| 'ELEVATION' # Emitter elevation relative to the aircraft, in radians.
---| 'UNIT_TYPE' # Emitter unit type name as a string.
---| 'SIGNAL' # Signal state from avSimpleRWRSignal.
---| 'POWER' # Relative received signal strength, from 0 to 1.
---| 'PRIORITY' # Signal tier + emitter-class weight + POWER. Tiers: search 100, lock 200, launch 300.
---| 'SOURCE' # Emitter object identifier.
---| 'GENERAL_TYPE' # Emitter class from avSimpleRWRGeneralType.

-- Set by many modules, effect on avSimpleRWR unknown:
-- EmitterSoundTime, LaunchSoundDelay, DefaultType, and render_debug_info.

-- Creator example:
-- creators[devices.RWR] = {
--     "avSimpleRWR",
--     LockOn_Options.script_path .. "RWR/rwr.lua",
-- }
