---@meta

---@class avSimpleRadarGroundClutter
---@field sea number[] Clutter spot RCS {A, B, C}: A + B * random1 + C * random2.
---@field land number[] As `sea`.
---@field artificial number[] As `sea`, for buildings.
---@field max_distance number Meters.
---@field rays_density number Stock 0.15-0.5.

---@class avSimpleRadarPerformance
---@field tracking_azimuth number[] Two-element minimum/maximum range in radians; outside it the radar loses a tracked target.
---@field tracking_elevation? number[] Two-element minimum/maximum range in radians.
---@field roll_compensation_limits number[] Two-element minimum/maximum range in radians.
---@field pitch_compensation_limits number[] Two-element minimum/maximum range in radians.
---@field scan_volume_azimuth number Radians.
---@field scan_volume_elevation number Radians.
---@field scan_beam number Radians. A wide beam also returns targets outside the scan zone; use a few degrees.
---@field scan_speed? number Radians per second.
---@field dead_zone? number
---@field max_available_distance number Meters. Also scales detection range (not `Sensors.RADAR`): fighters head-on at about half of it, crossing 2/3 and tail-on 1/3 of that.
---@field ground_clutter avSimpleRadarGroundClutter

--- Built-in simple radar device. It handles these input actions itself:
--- iCommandPlane_LockOn_start/_finish (509/510): hold about 1 s to lock the return under the cursor (stays after release); again: unlock. 86, 100 and 285 do not unlock.
--- iCommandPlaneRadarLeft/Right/Up/Down (88-91), Stop (235): move the cursor 0.1 deg or 100 m per command; Up = farther.
---@class avSimpleRadar: avLuaDevice
avSimpleRadar = {}

---@param self avSimpleRadar
---@return boolean
function avSimpleRadar.get_power(self) end

--- `false` also ends a track.
---@param self avSimpleRadar
---@param status boolean
function avSimpleRadar.set_power(self, status) end

--- Prefix prepended to native radar output parameters.
---@type string|nil
export_prefix = nil

---@type boolean|nil
link_to_target_responder = nil

--- Cockpit parameter that powers the device: on while its value is above 0.
--- Read only when the creator has a device script; only avSimpleRWR and avSimpleRadar read it.
---@type string|nil
power_bus_handle = nil

---@type boolean|nil
render_debug_info = nil

--- Native spelling is `perfomance`.
---@type avSimpleRadarPerformance|nil
perfomance = nil

--- Values of the `RADAR_MODE` parameter.
---@enum avSimpleRadarMode
avSimpleRadarMode = {
    NONE = 0,
    SCAN = 1,
    ACQUISITION = 2,
    TRACKING = 3,
    BUILT_IN_TEST = 4,
}

--- Parameter suffixes published as `export_prefix .. suffix`.
---@alias avSimpleRadarParamSuffix
---| 'RADAR_TDC_RANGE' # cursor range, m; writable
---| 'RADAR_TDC_AZIMUTH' # cursor azimuth, rad from the nose, positive right; writable
---| 'RADAR_TDC_RANGE_CARRET_SIZE'
---| 'RADAR_STT_AZIMUTH' # tracked target, rad
---| 'RADAR_STT_ELEVATION' # tracked target, rad
---| 'RADAR_STT_RANGE' # tracked target, m; keeps the last value after the track ends
---| 'RADAR_STT_FRIENDLY'
---| 'RADAR_MODE' # avSimpleRadarMode
---| 'IFF_INTERROGATOR_STATUS'
---| 'SCAN_ZONE_ORIGIN_AZIMUTH' # rad, scan zone center; writable
---| 'SCAN_ZONE_ORIGIN_ELEVATION' # rad, antenna elevation; writable
---| 'SCAN_ZONE_VOLUME_AZIMUTH' # rad, full width; writable, narrower gives more returns per target
---| 'SCAN_ZONE_VOLUME_ELEVATION' # rad, full height; writing untested
---| 'RADAR_PITCH_BANK_STABILIZATION'
---| 'RADAR_PITCH_STABILIZATION'
---| 'RADAR_BANK_STABILIZATION'
---| 'ACQUSITION_ZONE_VOLUME_AZIMUTH'
---| 'SCAN_VOLUME_CUT_OFF_DISTANCE_MAX'
---| 'SCAN_VOLUME_CUT_OFF_DISTANCE_MIN'
---| 'RADAR_BIT'
---| 'CLOSEST_RANGE_RESPONSE'

--- Names: `export_prefix .. string.format('RADAR_CONTACT_%02d_', index) .. suffix`; one set per return, oldest first. One target in the scan beam fills about 50 slots.
---@alias avSimpleRadarContactParamSuffix
---| 'TIME' # age of the return, s; the slot is valid while TIME >= 0 and RANGE > 0, up to about 10 s
---| 'RANGE' # m
---| 'AZIMUTH' # rad from the nose, positive right
---| 'ELEVATION' # rad
---| 'FRIENDLY'
---| 'RCS'
---| 'NCTR'
---| 'VX'
---| 'VY'
---| 'VZ'
---| 'RND'
---| 'NOISE'
---| 'RCS_COEFF'

-- Set by some modules, effect on avSimpleRadar unknown:
-- range_scale and TDC_range_carret_size.

-- Creator example:
-- creators[devices.RADAR] = {
--     "avSimpleRadar",
--     LockOn_Options.script_path .. "Radar/Radar_init.lua",
-- }
