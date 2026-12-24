---@meta
---@diagnostic disable: missing-fields
---------------------------------------------------------------------------
--- Environment: cockpit composition (`device_init.lua`)
--- Globals shared with `sounds_init.lua` and `clickabledata.lua`.
--- Shared cockpit functions: `../dcs-device/references/stubs/device.lua`.
--- Device behavior: dcs-device; indicator init/pages: dcs-indicator.
---------------------------------------------------------------------------

---@class CockpitMainPanelEntry
---@field [1] string class_name: mainpanel creator class; normally "ccMainPanel" (device ID 0).
---@field [2] string init_script: path to `mainpanel_init.lua`.
---@field [3] CockpitLinkedDeviceInterface[]|nil linked_devices: as in `creators`.

---@class CockpitLinkedDeviceInterface
---@field [1] string slot_name: exact, case-sensitive link-slot name declared by the creator class.
---@field [2] integer id: referenced `creators[id]` device ID.
---@field isSoft? boolean Optional link: a missing device leaves the slot empty.

---@class CockpitDeviceCreator
---@field [1] string class_name: built-in or plugin-registered device creator class.
---@field [2] string|nil device_script: device Lua script path; nil when no script is supplied.
---@field [3] CockpitLinkedDeviceInterface[]|nil linked_devices: fills the link slots the class declares; plain device IDs are ignored.
---@field [4] string|nil command_event_file: Lua file defining subscribed `KeyCommands` and/or `Events`.

---@class CockpitCreatorKeyCommand
---@field command integer Command ID.
---@field animation_data? table[] Animation data associated with the command.

---@class CockpitCreatorCommandFile
---@field KeyCommands? CockpitCreatorKeyCommand[] Commands subscribed by the creator device.
---@field Events? string[] Cockpit events subscribed by the creator device.

---@class CockpitIndicatorGeometry
---@field [1] string[] connectors: cockpit EDM connector names {center, down, right}; {} if unused.
---@field [2] CockpitIndicatorCorrections|nil corrections: connector geometry adjustments; {} for defaults.
---@field [3] integer|nil render_target_id: one-based target (1 -> render_target_1 / mfd0).

---@class CockpitIndicatorCorrections
---@field sx_l? number Centre forward/back correction in metres.
---@field sy_l? number Centre up/down correction in metres.
---@field sz_l? number Centre left/right correction in metres.
---@field sh? number Half-height correction in metres, added to the CENTER-to-DOWN distance.
---@field sw? number Half-width correction in metres, added to the CENTER-to-RIGHT distance.
---@field rx_l? number Rotation in degrees; positive rolls a front-facing page counterclockwise as seen from the seat.
---@field ry_l? number Rotation in degrees; positive tilts the right edge of a front-facing page toward the seat.
---@field rz_l? number Rotation in degrees; positive tilts the bottom edge of a front-facing page toward the seat.

---@class CockpitIndicatorEntry
---@field [1] string class_name: built-in or plugin-registered indicator creator class.
---@field [2] string init_script: indicator Lua init-script path.
---@field [3] integer|nil parent_device: associated `creators[id]` ID; nil if none.
---@field [4] CockpitIndicatorGeometry|nil geometry: connector positioning and render-target selection; nil if unused.

---@type CockpitMainPanelEntry
MainPanel = {}

---@type table<integer, CockpitDeviceCreator> creators[id], where id is the cockpit device ID.
creators = {}

---@type CockpitIndicatorEntry[] indicators[index], where index starts at 1.
indicators = {}

--- "support_for_cws" is required for Flaming Cliffs (FC) avionics.
---@type string[]|nil
attributes = nil
