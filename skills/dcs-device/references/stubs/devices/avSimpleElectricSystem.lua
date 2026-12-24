---@meta

--- Built-in electrical-system device configured and controlled by Lua.
---@class avSimpleElectricSystem: avLuaDevice
avSimpleElectricSystem = {}

--- Script-global timer interval in seconds for this creator's Lua update().
--- When make_default_activity() is also called, its interval controls update().
---@type number|nil
device_timer_dt = nil

--- Generator 1: 115 V on AC bus 1 and 28 V on DC bus 1, only while engine 1 RELATED_RPM is above 0.5.
---@param self avSimpleElectricSystem
---@param onoff boolean
function avSimpleElectricSystem.AC_Generator_1_on(self, onoff) end

--- Generator 2: 115 V on AC bus 2 and 28 V on DC bus 2, only while engine 2 RELATED_RPM is above 0.5.
---@param self avSimpleElectricSystem
---@param onoff boolean
function avSimpleElectricSystem.AC_Generator_2_on(self, onoff) end

--- Battery: 28 V on both DC buses, no AC.
---@param self avSimpleElectricSystem
---@param onoff boolean
function avSimpleElectricSystem.DC_Battery_on(self, onoff) end

---@param self avSimpleElectricSystem
---@return number # 115 V when powered, else 0.
function avSimpleElectricSystem.get_AC_Bus_1_voltage(self) end

---@param self avSimpleElectricSystem
---@return number # 115 V when powered, else 0.
function avSimpleElectricSystem.get_AC_Bus_2_voltage(self) end

---@param self avSimpleElectricSystem
---@return number # 28 V when powered, else 0.
function avSimpleElectricSystem.get_DC_Bus_1_voltage(self) end

---@param self avSimpleElectricSystem
---@return number # 28 V when powered, else 0.
function avSimpleElectricSystem.get_DC_Bus_2_voltage(self) end

-- Creator example:
-- creators[devices.ELECTRICS] = {
--     "avSimpleElectricSystem",
--     LockOn_Options.script_path .. "Systems/Electrics.lua",
-- }

-- Minimal device-script pattern:
-- local dev = GetSelf() --[[@as avSimpleElectricSystem]]
-- function post_initialize()
--     dev:DC_Battery_on(true)
--     dev:AC_Generator_1_on(true)
-- end
