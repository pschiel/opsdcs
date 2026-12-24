-- infantry_dog: rigged dog infantry unit.
--
-- Loaded from entry.lua (plugin env) after mount_vfs_model_path(".../Shapes").
-- Model: Shapes/infantry_dog.edm; built by Shapes/Sources/build_infantry_dog.py.
-- Change -> full DCS restart (plugin registration is startup-only).

---------------------------------------------------------------------------
-- Templates
---------------------------------------------------------------------------
-- GT is the global descriptor table consumed by add_surface_unit(GT) at the end.
-- Infantry inherits almost everything from three stock templates; only
-- overrides are written here. set_recursive_metatable() makes the template
-- the __index fallback, so inherited values are invisible to pairs().
GT = {}
GT.animation = {}

GT_t.ws = 0 -- reset the weapon-station counter used by GT_t.inc_ws()

-- generic_human: human_figure flag, morale, agony/death timing, hit sound
-- ("Damage/FleshBulletHit"), armour_scheme, and animation_arguments:
--   infantry_first_step = 2, alarm_state = 3, agony_animation = 5, wheels_rotation = 8
set_recursive_metatable(GT, GT_t.generic_human)

-- CH_t.HUMAN chassis: mass 90 kg, life 1.04, max_road_velocity 4 m/s,
-- rotation_speed 6, max_slope 1, max_vert_obstacle 1 m, gear_type 3.
set_recursive_metatable(GT.chassis, GT_t.CH_t.HUMAN)
GT.chassis.max_road_velocity = 45 / 3.6 -- 45 km/h in the chassis' m/s units

-- CH_t.HUMAN_ANIMATION: model arguments DCS drives for locomotion.
-- Phases are argument values; *_distance is metres travelled per phase.
--   walk   arg 5   start 0..0.05, cycle 0.05..0.15 (template: 1.3 m), stop 0.15..0.206,
--                  to_run 0.213..0.286
--   run    arg 7 (human_argument) / arg 6 (bot_argument)
--                  start 0..0.043, cycle 0.043..0.113 (template: 2.3 m), stop 0.113..0.2,
--                  to_walk 0.214..0.285
--   knee   arg 4   down 0..0.05 (0.6 s), up 0.117..0.167 (0.8 s)
--   dead   arg 8   0..0.25 over 2.5 s
--   breath arg 15  0..1 over 10 s (loops)
--   idle   arg 16  left_right 0..0.5, to_left 0.5..0.77, to_right 0.77..1
-- Observed: this unit (unarmed and armed) drives arg 6 while moving; the stock
-- WWII M1 soldier drives arg 7. The EDM animates both 6 and 7 identically.
-- The dog EDM uses alarm-state arg 3 (GREEN=0 standing, RED~0.34 sitting).
-- Human knee arg 4 is still driven by the inherited template but has no dog
-- EDM animation: DCS held its stand-up value 0.167 while resuming the gait,
-- and the skinned arg-4 animation left the dog visibly seated in that state.
set_recursive_metatable(GT.animation, GT_t.CH_t.HUMAN_ANIMATION)
-- Walk cycle distance controls low-speed gait cadence.
GT.animation.walk = {}
set_recursive_metatable(GT.animation.walk, GT_t.CH_t.HUMAN_ANIMATION.walk)
GT.animation.walk.cycle_distance = 0.9
-- Run cycle distance controls gait frequency at a given ground speed.
-- The alternating run gait uses 3.0 m per cycle; tune against the route.
GT.animation.run = {}
set_recursive_metatable(GT.animation.run, GT_t.CH_t.HUMAN_ANIMATION.run)
GT.animation.run.cycle_distance = 3.0
GT.animation.run.to_walk_distance = 4.0 -- extend the run-to-walk gait transition

---------------------------------------------------------------------------
-- Visual
---------------------------------------------------------------------------
-- EDM/.lods basename resolved through the mounted model path (no extension).
-- shape_dstr is the destroyed model; reusing the live model is fine for tests.
-- Stock alternative: "soldier_ge_00" / "soldier_ge_00_d" (Bazar/World/Shapes).
-- The EDM contains a COLLISION_SHELL; without one bullets pass through the
-- unit (no hits, cannot be killed).
GT.visual.shape = "infantry_dog"
GT.visual.shape_dstr = "infantry_dog"

GT.mobile = true -- can be given routes (generic_human default is false)

---------------------------------------------------------------------------
-- Sensor
---------------------------------------------------------------------------
-- Plain eyesight. height = eye height above the unit origin (m), used for LOS.
GT.sensor = {}
set_recursive_metatable(GT.sensor, GT_t.SN_visual)
GT.sensor.height = 1.8
GT.sensor.max_range_finding_target = 200

---------------------------------------------------------------------------
-- Weapon system
---------------------------------------------------------------------------
-- GT.WS[n] = weapon station (aimable mount); GT.WS[n].LN[m] = launcher on it.
-- The launcher has no mesh: the dog EDM supplies the visible body.
GT.WS = {}
GT.WS.maxTargetDetectionRange = 200 -- m, target search radius for the WS
GT.WS.fire_on_march = false -- does not control RED mobility on infantry

local ws = GT_t.inc_ws()
GT.WS[ws] = {}
-- No EDM connectors; explicit pivot in forward/up/right metres.
GT.WS[ws].pos = {0.28, 0.62, 0}
-- Traverse limits {azimuth left/max, azimuth right/min, elevation min, elevation max} (rad).
GT.WS[ws].angles = {
    {math.rad(45), math.rad(-45), math.rad(-15), math.rad(30)},
}
-- Required for infantry: lets the AI turn the whole body toward a target
-- outside the azimuth arc. Without it only units already facing the enemy fire.
GT.WS[ws].canSetTacticalDir = true
-- Model arguments written with the station's aim: 1 = azimuth, 2 = elevation.
GT.WS[ws].drawArgument1 = 0
GT.WS[ws].drawArgument2 = 1
-- Slew rates (rad/s) and aim PID gains for azimuth (Y) and elevation (Z).
GT.WS[ws].omegaY = math.rad(100)
GT.WS[ws].omegaZ = math.rad(100)
GT.WS[ws].pidY = {p = 100, i = 1.5, d = 9, inn = 10}
GT.WS[ws].pidZ = {p = 100, i = 1.5, d = 9, inn = 10}

-- Keep the stock infantry launcher behavior; override its range and ammunition.
local ln = add_launcher(GT.WS[ws], GT_t.LN_t.carabine_M4)
ln.distanceMax = 3
ln.max_trg_alt = 3
ln.PL[1].shell_name = {"infantry_dog_bite"}
ln.maxShootingSpeed = 0
ln.fireAnimationArgument = 23
ln.connectorFire = false
ln.BR[1] = {pos = {0.26, 0.09, 0.03}} -- offset from WS.pos to the mouth

---------------------------------------------------------------------------
-- Identity and Mission Editor
---------------------------------------------------------------------------
GT.Name = "InfantryDog"                  -- type name (mission "type", Unit:getTypeName())
GT.DisplayName = _("[ops] Infantry Dog")      -- ME list name
GT.DisplayNameShort = _("Infantry Dog")
GT.Rate = 1                               -- destruction score/priority value

GT.DetectionRange = 200 -- ME detection ring (m)
GT.ThreatRange = 3      -- ME threat ring (m); launcher range
GT.mapclasskey = "P0091000201" -- map symbol (stock infantry icon)

-- wsType tuple (level 4 auto-assigned) followed by string attributes.
-- "Infantry" / "New infantry" / "Skeleton_type_A" match stock animated soldiers;
-- DCS adds derived attributes (Ground Units, Armed ground units, ...).
GT.attribute = {wsType_Ground, wsType_Tank, wsType_Gun, WSTYPE_PLACEHOLDER,
    "Infantry",
    "New infantry",
    "Skeleton_type_A",
}
GT.category = "Infantry" -- ME category fallback; this unit has no GT.tags

-- No GT.Countries: the unit is offered to all countries.

add_surface_unit(GT)
