---@meta

--- Built-in pilot hearing effects: adds the G-load sounds, a beep under negative G.
--- The visual G-effect does not depend on this device.
--- Creator: creators[devices.X] = {"avBasicHearingSensitivityInterface", nil, {{"OXYGEN", devices.OXYGEN}}}
--- Without the OXYGEN link ({}) the device works; dcs.log reports `unable to find link source 'OXYGEN'`.
--- Example: $OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/device_init.lua
---@class avBasicHearingSensitivityInterface: avDevice
avBasicHearingSensitivityInterface = {}
