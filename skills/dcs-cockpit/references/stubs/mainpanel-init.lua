---@meta
---------------------------------------------------------------------------
--- Environment: `mainpanel_init.lua` (device ID 0; separate _G from device_init.lua).
--- Mainpanel functions (`CreateGauge`, `LoRegisterPanelControls`) and gauge
--- types: `../dcs-device/references/stubs/device.lua`.
--- Cockpit model/argument authoring: dcs-edm; cockpit composition: device-init.lua.
--- Declarations only; do not load this file in DCS.
---------------------------------------------------------------------------

---@type string|nil Mounted cockpit EDM basename; the model must have valid bounds.
shape_name = nil

---@type boolean|nil Default true; no known effect.
parse_shape_to_render = nil

---@type integer|nil Exterior canopy argument (stock: 38). No effect with the stock mainpanel.
external_model_canopy_arg = nil

---@type boolean|nil Default true: DCS calls the EFM's `ed_fm_set_fc3_cockpit_draw_args_v2` each frame after gauges; false skips the call.
fc3_cockpit_draw_args = nil

---@type boolean|nil Initial pilot draw level; Options `show_pilot_body` overrides it.
draw_pilot = nil

---@type boolean|nil
use_external_views = nil

---@type any
use_external_shape = nil

---@type number[]|nil {forward, up, right} m, aircraft frame. Without CockpitAnchorPoint: cockpit EDM origin and seat-1 head pivot; effect on the cabin light untested. With CockpitAnchorPoint: moves only the rendered mirror views and the cabin light. If not set, seat 1's CockpitLocalPoint is used for the same things.
cockpit_local_point = nil

---@class MainPanelSeatPoint
---@field point number[] # {forward, up, right} m: head pivot offset from the cockpit EDM origin; model coordinates with `absolute_position = true` inside the array.
---@field hAngle? number deg, positive = left: added to SnapViews[n][13].hAngle.
---@field vAngle? number deg, positive = up: added to SnapViews[n][13].vAngle.
---@field limits? {x: number[], y: number[], z: number[]} # {min, max} m: eye limits; replaces the seat's limits_6DOF.

---@type MainPanelSeatPoint[]|nil Head pivot per seat; camera only. Read as a sequence: without [1] the whole table is ignored.
seat_points = nil

---@type any
flashlight = nil

---@type boolean|nil
draw_arcade = nil

---@type boolean|nil Default true; false disables mirrors.
mirrors_present = nil

---@type string|nil Cockpit livery name.
livery = nil

---@type table|nil Cockpit light-source records; no known effect.
lights = nil

---@type table<integer, number>|nil Cockpit draw-argument start values, `{[arg] = value}`.
args_initial_state = nil

---@type string|nil Plugin-system overlay: connector in the host cockpit EDM; overrides attachment_position if it resolves.
attachment_point_connector = nil

--- Plugin-system overlay transform in DCS axes, not Blender or camera/view axes.
---@class CockpitAttachmentPosition
---@field yaw? number Radians; positive turns left, negative turns right.
---@field pitch? number Radians; positive tilts up, negative tilts down.
---@field roll? number Radians; positive rolls counterclockwise, negative clockwise.
---@field x? number Metres; positive forward, negative back.
---@field y? number Metres; positive up, negative down.
---@field z? number Metres; positive right, negative left.

---@type CockpitAttachmentPosition|nil Plugin-system overlay position if no host connector resolves.
attachment_position = nil

---@type number|nil
shaking_dt = nil

---@type number|nil
rot_x_k = nil

---@type number|nil
cross_accel = nil

--- Panel-shake filter (stock: TF-51D, CH-47F).
---@class CockpitPanelShakeFilter
---@field IsHPF? boolean
---@field B? number
---@field C? number
---@field Freq0? number
---@field K? number

---@type CockpitPanelShakeFilter|nil
shake_filter_Y_Left_ = nil

---@type CockpitPanelShakeFilter|nil
shake_filter_Y_Right_ = nil

---@type CockpitPanelShakeFilter|nil
shake_filter_Z_ = nil

---@class CockpitMirrorView
---@field elem_name string EDM element name; a visible view stays black if omitted or only in clickabledata.
---@field connector? string EDM connector name: position and plane of the mirror. Its Blender axes: -X = direction the mirror faces, +Z = up. DCS reflects the line from the eyes to the connector on this plane. Unresolved names fall back to `center_point`.
---@field center_point? number[] Camera position when no connector resolves.
---@field connector_correction? number[] Connector-relative offset; axis semantics unverified.
---@field connector_flip? boolean Default true; effect unknown. Debug Mod, KITT and the stock MiG-29 set false.
---@field target? integer Numbered mirror texture index (`N` selects `mirrorsN`), 0 to 2. A higher target overwrites other mirror settings.
---@field viewport? number[] Four-element viewport rectangle.
---@field availability_arg? integer Cockpit draw argument gating this mirror. Without it, the view is always on.
---@field availability_arg_range? number[] `{min, max}`: view on when `min < availability_arg value <= max`.
---@field aspect? number Mirror-view aspect ratio.
---@field width? number Per-view projection width; larger values widen the view, which also depends on the distance from the eyes to the mirror. Units unverified.
---@field rotation? number rad; camera correction; falls back to `rotation_z` when absent.
---@field rotation_x? number rad; camera roll with `connector`, positive clockwise.
---@field rotation_y? number rad; camera yaw with `connector`, positive toward aircraft right.
---@field rotation_z? number rad; camera pitch with `connector`, positive down.

---@class CockpitMirrorConfig
---@field center_point? number[] Shared fallback position.
---@field width? number Shared projection width; see CockpitMirrorView.
---@field aspect? number Shared mirror-view aspect ratio.
---@field rotation? number rad; shared camera correction.
---@field near_clip? number Near clipping distance.
---@field middle_clip? number Occurs in installed configs; current parser consumption unverified.
---@field far_clip? number Far clipping distance.
---@field animation_speed? number Mirror value (`controllers.mirrors_draw`, 0..1) change per second.
---@field arg_value_when_on? number Stock aircraft set 1.0 (mirror value 1 = mirrors out).
---@field use_z_correction? boolean Default true: tilts the image of flaps_data views with a turned connector. false keeps it level. Other setups are untested.
---@field side_hinged_canopy_arg? integer Cockpit argument whose value x 90 deg turns the mirror cameras, for mirrors on a canopy that opens sideways. Default -1 (off). Untested.
---@field flaps_data? CockpitMirrorView[] One record per mirror view.
---@field flaps? string[] Legacy element-name list; folding behavior unverified.

---@type CockpitMirrorConfig|nil
mirrors_data = nil
