---@meta

---Native ADI base class of avBaseIKP.
---@class avADI

--- Built-in attitude indicator: writes pitch, bank and slip ball to the draw arguments in
--- `gauges`. Runs on avSimpleElectricSystem AC bus 1; without AC power pitch falls to about
--- 90 deg.
--- Creator: creators[devices.X] = {"avBaseIKP", script}
--- Example: $OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/Systems/ADI.lua
---@class avBaseIKP: avADI
avBaseIKP = {}

---@param self avBaseIKP
---@return number # pitch, radians, damped; includes the pitch trim offset
function avBaseIKP.get_pitch(self) end

---@param self avBaseIKP
---@return number # bank, radians, 0..2pi; pi = wings level
function avBaseIKP.get_bank(self) end

---@param self avBaseIKP
---@return number slip ball position, -1..1
function avBaseIKP.get_sideslip(self) end

---@param self avBaseIKP
---@return boolean attitude warning flag; true while the test button is held
function avBaseIKP.get_attitude_warn_flag_val(self) end

---@param self avBaseIKP
---@return boolean always true: no steering source in avBaseIKP
function avBaseIKP.get_steering_warn_flag_val(self) end

--- get_bank_steering, get_pitch_steering, get_airspeed_deviation, get_track_deviation,
--- get_height_deviation return 0 in avBaseIKP; steering values move only while the test button is held.

---@class avBaseIKPBias
---@field valmin number Start of the value range.
---@field valmax number End of the value range.
---@field bias number Error in this range, same unit as the value.

---@class avBaseIKPFilter
---@field isLagElement? boolean Lag filter with time constant `T1`.
---@field valmin number Minimum value.
---@field valmax number Maximum value.
---@field T1? number Time constant in seconds.
---@field wmax? number Maximum rate per second.
---@field bias? avBaseIKPBias[]
---@field dvalue? number Change rate (`warnFlags`; stock 11).

---@class avBaseIKPSlipBall
---@field dt number Time step in seconds.
---@field tubeLen number Tube length; stock 0.0582.
---@field tubeSector number Tube arc in radians.

---@class avBaseIKPGauge
---@field arg_number number Cockpit draw argument the device writes.
---@field input number[] {min, max} source value; maps linearly to `output`.
---@field output number[] {min, max} argument value.

---@class avBaseIKPGauges
---@field pitch? avBaseIKPGauge Input in radians.
---@field bank? avBaseIKPGauge Input in radians, 0..2pi.
---@field slipball? avBaseIKPGauge Input -1..1.

--- Pitch filter, radians.
---@type avBaseIKPFilter
pitch = nil

--- Bank filter, radians.
---@type avBaseIKPFilter
bank = nil

---@type avBaseIKPSlipBall
slipBall = nil

--- Steering bar filter, -1..1.
---@type avBaseIKPFilter
deviationBars = nil

--- Warning flag movement, 0..1.
---@type avBaseIKPFilter
warnFlags = nil

---@type avBaseIKPGauges
gauges = nil

-- Commands to the device: 3001 pitch trim (adds the value to pitch), 3003 test button (1 down, 0 up).
