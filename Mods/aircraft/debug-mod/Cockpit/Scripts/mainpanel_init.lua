-- mainpanel_init.lua: device 0 cockpit model and argument-driving gauge configuration.
-- Field stubs: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/mainpanel-init.lua
-- Gauge/Device stubs: $OPSDCS_ROOT/skills/dcs-device/references/stubs/device.lua
-- Uses separate _G from device_init.lua, sounds_init.lua and clickabledata.lua.
log.info("[debug-mod] mainpanel_init.lua")

-- Dump globals (Debug Mod diagnostic only).
local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
dump("mainpanel_init", _G)

dofile(LockOn_Options.script_path .. "argument_defs.lua")

-- Cockpit interior EDM; entry.lua mounts its model path. Non-degenerate bounds required.
shape_name = "cockpit_debug-mod"

-- Cockpit rudder bar (arguments.RUDDER_PEDALS): rudder position the EFM reports through
-- ed_fm_get_param(ED_FM_FC3_RUDDER_PEDALS). In multicrew every seat shows the pedals
-- of the client with aircraft control (DCS relays the value).
local controllers = LoRegisterPanelControls()
RudderPedals = CreateGauge()
RudderPedals.controller = controllers.base_gauge_RudderPosition
RudderPedals.arg_number = arguments.RUDDER_PEDALS
RudderPedals.input = {-1, 1}
RudderPedals.output = {-1, 1}

-- Multi-Mirror setup: three separately rendered views.
-- 
-- Blender/EDM:
--   Give each mirror a UV-mapped EDM Mirror material (e.g. "DebugLeftMirror") and a camera connector ("DebugLeftMirrorCamera").
-- 
-- Cockpit livery description.lua:
--   Map each exact EDM material name to the render targets "mirrorsN" for its target N (here: mirrors0..2)
-- 
-- Cockpit/Shape/cockpit_debug-mod.edm.lua:
--   MirrorsRenderScheme = 3 requests three views.
--   Confirmed animated-mirror setup: scheme >= 2 and at least two entries, targets 0 and 1.
--   Scheme 1 or a single entry animates the mesh without moving its rendered view.
-- 
-- mirrors_data.flaps_data:
--   One record per mirror.
--   connector: anchors the camera; target N selects mirrorsN.
--   elem_name: visible views need an EDM element; a dummy second entry can use an unresolved name.
--   availability_arg: gates each view; centre {-0.95, 1} enables its reflection above -0.95.
-- 
-- Notes:
--   Targets 0..2 only: since DCS 2.9.34.31370, target 3 or 4 corrupts the mirror state (tilted views, crash at mission start).
--   arguments.MIRRORS.TILT starts at 0 with the centre reflection on; at the -1 end stop it shows its silver fallback.
--   arguments.MIRRORS.TILT also tilts the centre mirror.
--   arguments.MIRRORS.YAW yaws both side mirrors and their camera connectors.
--   Restart DCS after changing cockpit-livery mirrorsN mappings.
mirrors_present = true
mirrors_data = {
    center_point = {1.955, .185, 0}, -- fallback when a connector does not resolve
    width = 5.0, -- larger values widen the view; units unverified
    aspect = 3.0, -- rendered-view aspect ratio, not necessarily mesh aspect
    rotation = math.rad(-15), -- shared Z correction; per-view rotation_z overrides it
    near_clip = .1,
    middle_clip = 10,
    far_clip = 60000,
    animation_speed = 2.0,
    arg_value_when_on = 1.0,
    use_z_correction = false,
    flaps_data = {
        -- Centre: EDM material DebugCenterMirror -> mirrors0.
        {
            elem_name = "DebugCenterMirrorCamera",
            connector = "DebugCenterMirrorCamera",
            connector_correction = {.028, 0, 0},
            availability_arg = arguments.MIRRORS.TILT,
            availability_arg_range = {-0.95, 1},
            connector_flip = false,
            target = 0,
            aspect = 3.0,
            rotation_x = math.rad(0), -- roll (+ clockwise)
            rotation_y = math.rad(0), -- yaw (+ right)
            rotation_z = math.rad(0), -- pitch (+ down)
        },
        -- Left: EDM material DebugLeftMirror -> mirrors1.
        {
            elem_name = "DebugLeftMirrorCamera",
            connector = "DebugLeftMirrorCamera",
            connector_correction = {.028, 0, 0},
            availability_arg = arguments.MIRRORS.YAW,
            availability_arg_range = {-1, 1},
            connector_flip = false,
            target = 1,
            aspect = 3.0,
            rotation_x = math.rad(0), -- roll (+ clockwise)
            rotation_y = math.rad(0), -- yaw (+ right)
            rotation_z = math.rad(-10), -- pitch (+ down)
        },
        -- Right: EDM material DebugRightMirror -> mirrors2.
        {
            elem_name = "DebugRightMirrorCamera",
            connector = "DebugRightMirrorCamera",
            connector_correction = {.028, 0, 0},
            availability_arg = arguments.MIRRORS.YAW,
            availability_arg_range = {-1, 1},
            connector_flip = false,
            target = 2,
            aspect = 3.0,
            rotation_x = math.rad(0), -- roll (+ clockwise)
            rotation_y = math.rad(0), -- yaw (+ right)
            rotation_z = math.rad(-10), -- pitch (+ down)
        },
    },
}
