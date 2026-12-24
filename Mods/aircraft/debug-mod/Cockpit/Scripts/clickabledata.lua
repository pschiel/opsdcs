-- clickabledata.lua: cockpit EDM hitboxes, commands, animation and click sounds.
-- Schema: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/clickabledata.lua
-- Shares _G with device_init.lua and sounds_init.lua, not device scripts.
log.info("[debug-mod] clickabledata.lua")

-- Dump globals (Debug Mod diagnostic only).
local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
dump("clickabledata", _G)

dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "clickable_defs.lua")

-- elements["PNT_name"] = clickable definition; key matches an EDM clickable point.
-- element.device = creators[id]; element.action sends a command to that device.
elements = {}

-- Controls on devices.SYNC (the clickable_defs.lua default) run on every crew client (Systems/Sync.lua registers
-- their commands). Controls that act on the flight model or fire weapons go straight to their device, so only the
-- clicking seat sends them.
-- Front panel: one block per MFD (L/C/R), points PNT_<block>_<Switch|Button|Rotary>_<n> (arguments.FRONT_PANEL).
-- Source: Cockpit/Shape/Sources/build_debug_cockpit.py. Labels: Cockpit/Textures/cockpit_debug-mod_front-panel.png.
local cmd = device_commands.FRONT_PANEL
local radio = cmd.RADIO
local arg = arguments.FRONT_PANEL

-- Left block: systems, UHF radios (columns UHF1 / UHF2 / UHF G; guard has no preset knob).
elements["PNT_L_Switch_1"] = clickable.two_position_switch("Landing gear: down / up", cmd.GEAR_SWITCH, arg.L_SWITCH_1, devices.FRONT_PANEL)
elements["PNT_L_Switch_2"] = clickable.two_position_switch("Launch bar: down / up", cmd.LAUNCH_BAR_SWITCH, arg.L_SWITCH_2, devices.FRONT_PANEL)
elements["PNT_L_Switch_3"] = clickable.two_position_switch("Arresting hook: down / up", cmd.HOOK_SWITCH, arg.L_SWITCH_3, devices.FRONT_PANEL)
elements["PNT_L_Button_1"] = clickable.push_button("Battery on / off", device_commands.ELECTRICS.BATTERY_TOGGLE, arg.L_BUTTON_1)
elements["PNT_L_Button_2"] = clickable.push_button("Generator on / off", device_commands.ELECTRICS.GENERATOR_TOGGLE, arg.L_BUTTON_2)
elements["PNT_L_Button_3"] = clickable.push_button("Engines start / stop", cmd.ENGINE_START_STOP, arg.L_BUTTON_3, devices.FRONT_PANEL)
elements["PNT_L_Button_4"] = clickable.push_button("UHF1 power on / off", radio.UHF1.POWER, arg.L_BUTTON_4)
elements["PNT_L_Button_5"] = clickable.push_button("UHF2 power on / off", radio.UHF2.POWER, arg.L_BUTTON_5)
elements["PNT_L_Button_6"] = clickable.push_button("UHF guard power on / off", radio.UHF_GUARD.POWER, arg.L_BUTTON_6)
elements["PNT_L_Button_7"] = clickable.push_button("UHF1 transmit select", radio.UHF1.TX, arg.L_BUTTON_7)
elements["PNT_L_Button_8"] = clickable.push_button("UHF2 transmit select", radio.UHF2.TX, arg.L_BUTTON_8)
elements["PNT_L_Button_9"] = clickable.push_button("UHF guard transmit select", radio.UHF_GUARD.TX, arg.L_BUTTON_9)
elements["PNT_L_Rotary_1"] = clickable.detent_knob("UHF1 preset 1-5", radio.UHF1.PRESET, arg.L_ROTARY_1, 0.5)
elements["PNT_L_Rotary_2"] = clickable.detent_knob("UHF2 preset 1-5", radio.UHF2.PRESET, arg.L_ROTARY_2, 0.5)

-- Centre block: MFD pages, ground intercom, VHF radios (columns VHF AM / VHF FM).
elements["PNT_C_Switch_1"] = clickable.three_position_switch("Left MFD page: previous / next", cmd.MFD_PAGE.LEFT, arg.C_SWITCH_1)
elements["PNT_C_Switch_2"] = clickable.three_position_switch("Center MFD page: previous / next", cmd.MFD_PAGE.CENTER, arg.C_SWITCH_2)
elements["PNT_C_Switch_3"] = clickable.three_position_switch("Right MFD page: previous / next", cmd.MFD_PAGE.RIGHT, arg.C_SWITCH_3)
elements["PNT_C_Button_1"] = clickable.push_button("Ground intercom on / off", cmd.GROUND_INTERCOM_TOGGLE, arg.C_BUTTON_1)
elements["PNT_C_Button_4"] = clickable.push_button("VHF AM power on / off", radio.VHF_AM.POWER, arg.C_BUTTON_4)
elements["PNT_C_Button_5"] = clickable.push_button("VHF FM power on / off", radio.VHF_FM.POWER, arg.C_BUTTON_5)
elements["PNT_C_Button_7"] = clickable.push_button("VHF AM transmit select", radio.VHF_AM.TX, arg.C_BUTTON_7)
elements["PNT_C_Button_8"] = clickable.push_button("VHF FM transmit select", radio.VHF_FM.TX, arg.C_BUTTON_8)
elements["PNT_C_Rotary_1"] = clickable.detent_knob("VHF AM preset 1-5", radio.VHF_AM.PRESET, arg.C_ROTARY_1, 0.5)
elements["PNT_C_Rotary_2"] = clickable.detent_knob("VHF FM preset 1-5", radio.VHF_FM.PRESET, arg.C_ROTARY_2, 0.5)

-- Right block: weapons, air radar, mirrors, canopy.
elements["PNT_R_Switch_1"] = clickable.two_position_switch("Master arm: off / on", device_commands.WEAPONS.MASTER_ARM_SWITCH, arg.R_SWITCH_1)
elements["PNT_R_Switch_2"] = clickable.three_position_switch("Weapon station: previous / next", cmd.STATION_SELECT, arg.R_SWITCH_2)
elements["PNT_R_Button_1"] = clickable.push_button("Weapon release", device_commands.WEAPONS.RELEASE, arg.R_BUTTON_1, devices.WEAPONS)
elements["PNT_R_Button_2"] = clickable.push_button("Emergency jettison (all stations)", device_commands.WEAPONS.JETTISON, arg.R_BUTTON_2, devices.WEAPONS)
-- Right column: air radar controls, straight to the radar device (Sensors/Radar.lua).
local radar_cmd = device_commands.RADAR
elements["PNT_R_Switch_3"] = clickable.three_position_switch("Radar range: down / up", radar_cmd.RANGE, arg.R_SWITCH_3, devices.RADAR)
elements["PNT_R_Button_3"] = clickable.push_button("Radar azimuth scan width", radar_cmd.AZIMUTH_WIDTH, arg.R_BUTTON_3, devices.RADAR)
elements["PNT_R_Button_6"] = clickable.push_button("Radar antenna elevation up", radar_cmd.ELEVATION_UP, arg.R_BUTTON_6, devices.RADAR)
elements["PNT_R_Button_9"] = clickable.push_button("Radar antenna elevation down", radar_cmd.ELEVATION_DOWN, arg.R_BUTTON_9, devices.RADAR)
elements["PNT_R_Rotary_1"] = clickable.rotary_knob("Center mirror tilt", cmd.MIRROR_TILT, arg.R_ROTARY_1)
elements["PNT_R_Rotary_2"] = clickable.rotary_knob("Side mirror yaw", cmd.MIRROR_YAW, arg.R_ROTARY_2)
elements["PNT_R_Rotary_3"] = clickable.rotary_knob("Canopy position", cmd.CANOPY_KNOB, arg.R_ROTARY_3)

-- Clickable debug globals (Debug Mod diagnostic only); all default to false in clickable_common.lua.
show_element_boxes = true
show_element_parent_boxes = true
show_indicator_borders = true
show_other_pointers = true
show_tree_boxes = true
enable_commands_log = true
