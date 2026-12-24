-- Cockpit_KITT.edm has the cockpit parts of kitt.edm at the same place: its origin is the driver's eyes
-- (CockpitLocalPoint in Views.lua). The mirrors need no cockpit_local_point then.
-- Both are built by Shapes/Sources/build_kitt.py. In the cockpit view, argument COCKPIT_VIEW hides these parts in kitt.edm.
-- Argument numbers: argument_defs.lua.
shape_name = "Cockpit_KITT"

-- Moves only the driver's camera: forward, up, right in metres from the origin of the cockpit model.
seat_points = {
    [1] = { point = { 0.05, 0, 0 } },
}

LoRegisterPanelControls()

-- Copies an exterior argument to the cockpit argument with the same number. Parts that move in both models
-- are then in the same position after a view change.
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local function copy_exterior(argument)
    local gauge = CreateGauge("external_arg")
    gauge.external_arg = argument
    gauge.arg_number = argument
    gauge.input = { -1, 1 } -- the same value, also for -1..1 (steering)
    gauge.output = { -1, 1 }
    return gauge
end

DoorLeft = copy_exterior(arguments.DOORS.DOOR_L)
DoorRight = copy_exterior(arguments.DOORS.DOOR_R)
WindowLeft = copy_exterior(arguments.DOORS.WINDOW_L)
WindowRight = copy_exterior(arguments.DOORS.WINDOW_R)
Wipers = copy_exterior(arguments.WIPERS)
-- The hatch with its side panels, nozzles and their glow (Systems/Wings.lua)
Hatch = copy_exterior(arguments.DOORS.HATCH)
Nozzles = copy_exterior(arguments.LIGHTS.NOZZLES)
-- The EFM moves the steering wheel and the pedals in the exterior model (ed_fm_set_draw_args_v2)
Steering = copy_exterior(arguments.WHEEL.STEERING)
WheelPitch = copy_exterior(arguments.WHEEL.PITCH) -- the wheel slides out (flying mode, EFM/src/fm/flight.h)
GasPedal = copy_exterior(arguments.PEDALS.GAS)
BrakePedal = copy_exterior(arguments.PEDALS.BRAKE)

-- Side mirrors: Shapes/Sources/build_kitt_mirrors.py has the connectors and materials, MirrorsRenderScheme is in
-- Shapes/Cockpit_KITT.edm.lua, Liveries/Cockpit_KITT/default/description.lua puts the images on the glass.
-- The connectors are already adjusted for the driver's eyes. Use these angles only to try small changes.
local OUTWARD = math.rad(0)
local DOWN = math.rad(0)

local function side_mirror(connector, target, yaw)
    return {
        elem_name = connector,
        connector = connector,
        connector_flip = false, -- default true
        target = target,
        rotation_y = yaw, -- positive = right
        rotation_z = DOWN,
    }
end

mirrors_present = true
mirrors_data = {
    center_point = { 0.23, 0.87, 0 }, -- only if a connector is missing
    width = 1.5, -- larger = wider view
    aspect = 2.22, -- of the glass (build_kitt_mirrors.py prints it)
    near_clip = 0.1,
    far_clip = 60000,
    use_z_correction = false, -- default true: it tilts the images when the connectors are turned
    flaps_data = {
        side_mirror("KITT_MIRROR_LEFT", 0, -OUTWARD),
        side_mirror("KITT_MIRROR_RIGHT", 1, OUTWARD),
    },
}
