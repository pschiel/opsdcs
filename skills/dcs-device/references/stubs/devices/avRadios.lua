---@meta

---@class avRadioRange
---@field min number Frequency in Hz.
---@field max number Frequency in Hz.
---@field step number Frequency step in Hz.

--- Radio-menu registration. A radio without `GUI` is not listed as a communicator.
--- Required: displayName; unless `interphone`: AM or FM, and range, ranges or channels.
---@class avRadioGUI
---@field range? avRadioRange
---@field ranges? avRadioRange[] Several frequency bands.
---@field channels? table<integer, number> Preset channel -> frequency in Hz.
---@field displayName string
---@field AM? boolean
---@field FM? boolean
---@field interphone? boolean Wired intercom communicator; the radio menu reaches Ground Crew through it.

---@class avRadioGoniometerBias
---@field valmin number Start of the bearing range in radians.
---@field valmax number End of the bearing range in radians.
---@field bias number Bearing error in radians.

---@class avRadioGoniometer
---@field isLagElement boolean Lag filter with time constant `T1`.
---@field T1 number Seconds.
---@field bias avRadioGoniometerBias[]

---@class avRadioAGR
---@field input_signal_deviation number dB; `rangeUtoDb(min, max)`.
---@field output_signal_deviation number dB.
---@field input_signal_linear_zone number dB; stock 10.
---@field regulation_time number Seconds.

---@class avBaseRadio: avDevice
avBaseRadio = {}

---@param self avBaseRadio
---@return number Frequency in Hz.
function avBaseRadio.get_frequency(self) end

---@param self avBaseRadio
---@return integer modulation 0 = MODULATION_AM; 1 = MODULATION_FM.
function avBaseRadio.get_modulation(self) end

---@param self avBaseRadio
---@param frequency_hz number
---@return boolean
function avBaseRadio.is_frequency_in_range(self, frequency_hz) end

---@param self avBaseRadio
---@return boolean
function avBaseRadio.is_on(self) end

---@param self avBaseRadio
---@param channel integer First channel (0 or 1) unknown.
function avBaseRadio.set_channel(self, channel) end

---@param self avBaseRadio
---@param frequency_hz number
function avBaseRadio.set_frequency(self, frequency_hz) end

---@param self avBaseRadio
---@param modulation number Usually `MODULATION_AM` or `MODULATION_FM`.
function avBaseRadio.set_modulation(self, modulation) end

---@class avUHF_ARC_164: avBaseRadio
avUHF_ARC_164 = {}

---@class avVHF_ARC_186: avBaseRadio
avVHF_ARC_186 = {}

--- avVHF_ARC_186 device-script configuration:
--- `radio_type`: 0 AM radio (116-151.975 MHz), 1 FM radio (30-87.975 MHz); one band per device.
--- Either type transmits the modulation set by `set_modulation`.
--- `frequency_dialer = {{arg, 20.0}, {arg, 10.0}, {arg, 10.0}, {arg, 100.0}}`: four cockpit args hold
--- the frequency digits (digit = arg value * k); spare args without geometry work. Without it
--- `get_frequency` stays near 0 and `set_frequency` has no effect.
--- `innerNoise`, `frequency_accuracy`, `band_width`, `power`, `agr`: as `avUHF_ARC_164`; helpers
--- `getInnerNoise`, `rangeUtoDb` from `LockOn_Options.common_script_path .. "Radio.lua"`.
--- Example: $OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/Radio/VHF_Radio.lua

--- `avUHF_ARC_164` / `avVHF_ARC_186` have no Lua power method: `is_on()` stays false
--- until native code powers the radio (bus wiring and power switch), even with the
--- electric system at 28 V.

--- Lua-powered radio with the full `avBaseRadio` Lua set.
---@class avDefaultLuaRadio: avBaseRadio
avDefaultLuaRadio = {}

--- Switches the radio and its communicator on or off.
---@param self avDefaultLuaRadio
---@param on boolean
function avDefaultLuaRadio.set_on_off(self, on) end

--- Common native-radio script configuration globals follow. Exact support can
--- vary by creator and DCS version.
---@type integer|nil
radio_type = nil

---@type table[]|nil
frequency_dialer = nil

--- V/m; `getInnerNoise(sensitivity, dB S+N/N)`.
---@type number|nil
innerNoise = nil

--- Noise factor for 108-116 MHz; stock 1.2.
---@type number|nil
innerNoise_108_116_MHz_coeff = nil

--- Hz.
---@type number|nil
frequency_accuracy = nil

--- Hz, at 6 dB selectivity.
---@type number|nil
band_width = nil

--- Transmitter power in watts.
---@type number|nil
power = nil

---@type avRadioGoniometer|nil
goniometer = nil

---@type avRadioAGR|nil
agr = nil

---@type avRadioGUI|nil
GUI = nil

-- Creator examples:
-- creators[devices.UHF_RADIO] = {"avUHF_ARC_164", LockOn_Options.script_path .. "Radios/uhf_radio.lua"}
-- creators[devices.VHF_RADIO] = {"avVHF_ARC_186", LockOn_Options.script_path .. "Radios/vhf_radio.lua"}
