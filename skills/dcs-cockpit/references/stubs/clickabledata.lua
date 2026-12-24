---@meta
---------------------------------------------------------------------------
--- Environment: `clickabledata.lua`; shares _G with `device_init.lua` and `sounds_init.lua`.
--- Element keys are cockpit EDM clickable-point names (`"PNT_name"`).
--- Class constants: `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/Cockpit/clickable_common.lua`.
--- Shared cockpit functions: `../dcs-device/references/stubs/device.lua`.
--- Missing globals: net
---------------------------------------------------------------------------

---@class ClickableElement
---@field class integer[] Up to three interaction types (`class_type`); each position matches the other per-action fields.
---@field hint string Hover tooltip.
---@field device integer Cockpit device ID (`creators[id]`); 0 selects the mainpanel.
---@field action integer[] Device command IDs by mouse action.
---@field stop_action? integer[] Commands sent on release to reset the control to its neutral value; not used with `class_type.LEV`.
---@field arg? integer[] Cockpit animation argument IDs; without one the clickable cannot retain its argument state.
---@field arg_value number[] Per-action step for BTN/TUMB; LEV: no effect on start value or wheel step.
---@field arg_lim number[][] Per-action `{min, max}` argument/command-value limits.
---@field cycle? boolean false stops at the limits; true/omitted wraps (switches and LEV).
---@field gain? number[] LEV: one wheel notch = gain * 0.15; negative reverses.
---@field relative? boolean[] true sends increments; false/omitted sends absolute values.
---@field use_release_message? boolean|boolean[] BTN: per-action list, e.g. `{true, true}`, sends `stop_action` on release, which a control that acts while held needs to stop (spring-loaded switch, window switch); with a single `true`, a two-action BTN sends nothing on release. TUMB sends it regardless.
---@field sound? integer[][] Per-action sound ID lists from `sounds_init.lua`; scalar IDs do not play. Non-animated one-action BTN: `{{RELEASE, PRESS}}`, `{{ID}}` = both; `-2` = silent, e.g. press only `{{-2, PRESS}}`.
---@field updatable? boolean Follow an animated EDM clickable-point connector.
---@field use_OBB? boolean Filter hit candidates by oriented bounds without changing final mouse-hit geometry; false by default.
---@field animated? boolean[] Time animation via `animation_speed`; false/omitted snaps.
---@field animation_speed? number[] Per-action animation speed in argument units per second.
---@field stop_value? number[] Per-action value sent with `stop_action`; `arg` stays at this value.
---@field is_repeatable? boolean[] Per-action: repeats the action about every 0.02 s while held.
---@field crew_member_access? integer[] Zero-based seats allowed to use the control by mouse/VR (`{0}` first, `{1}` second).
---@field class_vr? integer[] VR: per-action override of `class`; nil keeps it, 0 = off. Stock: BTN_FIX (latching button, cover), MULTY_TUMB (rotary switch).
---@field side? integer[][] VR: per-action click-box sides (`BOX_SIDE_*`), {} = none. Stock: push Y_bottom; two-way Z_top, Z_bottom; rotary all X and Z.
---@field turn_box? number[] VR: click-box rotation {x, y, z} in degrees, mostly multiples of 90.
---@field attach_left? number[] VR: left-hand angles on rotary controls, two values in degrees; stock e.g. {90, -135}.
---@field attach_right? number[] VR: right-hand angles on rotary controls, two values in degrees; stock e.g. {90, -45}.

---@type table<string, ClickableElement> elements["PNT_name"] must match a cockpit EDM clickable-point name.
elements = {}

---@type integer|nil Starting cursor mode: 0 clickable, 1 clickable plus camera, 2 camera.
clickable_mode_initial_status = nil

---@type boolean|nil Default true; leave unset for named EDM clickables.
use_pointer_name = nil

---@type boolean Default false (`clickable_common.lua`).
use_click_and_pan_mode = false

--- Debug globals; `clickable_common.lua` sets each to false.
---@type boolean
show_element_boxes = false
---@type boolean
show_element_parent_boxes = false
---@type boolean
show_tree_boxes = false
---@type boolean
show_other_pointers = false
---@type boolean
show_indicator_borders = false
---@type boolean
enable_commands_log = false
