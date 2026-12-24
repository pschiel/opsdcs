---@meta

--- Built-in intercom and communicator-selection device. `avIntercom` itself
--- reports "on" at all times; it has no power input. It registers itself in the radio
--- menu as interphone communicator "INTERCOM", also with `GUI = {}`. Its wire to the
--- ground crew is off and has no Lua switch: only an open canopy reaches the crew.
---@class avIntercom: avDevice
avIntercom = {}

--- Returns true when Easy Communication tunes `communicator_id` regardless of the option.
---@param self avIntercom
---@param communicator_id number Cockpit device ID of a radio.
---@return boolean
function avIntercom.easy_comm_override(self, communicator_id) end

---@param self avIntercom
---@return number
function avIntercom.get_noise_level(self) end

---@param self avIntercom
---@return number
function avIntercom.get_signal_level(self) end

---@param self avIntercom
---@param communicator_id number Cockpit device ID of a radio.
---@return boolean
function avIntercom.is_communicator_available(self, communicator_id) end

--- Prepares the intercom for transmitting on `communicator_id`; false aborts the radio-menu transmission.
---@param self avIntercom
---@param communicator_id number Cockpit device ID of a radio.
---@return boolean
function avIntercom.make_setup_for_communicator(self, communicator_id) end

---@param self avIntercom
---@param communicator_id number Cockpit device ID.
function avIntercom.set_communicator(self, communicator_id) end

--- Intercom bound to one radio through the `VHF_Radio` link slot; makes that radio the
--- transmitting communicator while it is on. Its wire to the ground crew is always on,
--- independent of power.
---@class avIntercomWWII: avIntercom
avIntercomWWII = {}

-- Creator example:
-- creators[devices.INTERCOM] = {
--     "avIntercom",
--     LockOn_Options.script_path .. "Radios/Intercom.lua",
-- }
-- avIntercomWWII link slot: {{"VHF_Radio", devices.VHF_RADIO}}
