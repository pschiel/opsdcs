---@meta
-------------------------------------------------------------------------------
--- Schema: aircraft descriptor (add_aircraft), crew seats, canopy, cockpit and external views, input profile, mechanical animations.
--- AircraftData fields of this topic; the other topics: aircraft.lua header.
-------------------------------------------------------------------------------

---@class AircraftData
--- Crew seats, cockpit and views
---@field mech_timing? number[][] player canopy (arg 38) speeds: {{stage, open speed, ...}, {stage, close speed, ...}}; speed in arg units per second from that stage on; default {{0, 1/9}, {0, 1/6}}
---@field ViewSettings? AircraftViewSettings per-seat cockpit cameras and external views; make_view_settings(...) sets it, or set it here
---@field SnapViews? table<integer, AircraftSnapView[]> snap views per seat; make_view_settings(...) sets it, or set it here
---@field HumanCockpit? boolean legacy direct human-cockpit flag; modern flyables commonly use make_flyable(...)
---@field HumanCockpitPath? string|false legacy cockpit script path, or false for no human cockpit
---@field net_animation? integer[] exterior draw arguments sent over the network: to other players and, from seat 1 only, to the other crew clients; no size limit
---@field CanopyGeometry? AircraftCanopyGeometry AI pilot field-of-view geometry
---@field crew? any no effect; 1903 Wright Flyer mod only
---@field pilot_animation_params? table core database only
--- Crew, input and mechanical animation
---@field crew_size? integer no effect: seat count (Unit.getSeats()) and ejection follow crew_members; most ED aircraft omit it
---@field crew_stations? AircraftCrewStations multiplayer seat switching; unset: none. Single player always switches
---@field carried_members? AircraftCrewMember[] no effect: seats, ejection, ground crew and paratroopers use crew_members only
---@field crew_members? AircraftCrewMember[] crew seats; [1] is seat 1 (cockpit runtime crew index 0)
---@field input_profile_entry? string primary input-profile key; must match a plugin InputProfiles entry. Unset: shape_table_data[1].username is the key; a key without an InputProfiles entry falls back to the Su-25T profile
---@field mechanimations? AircraftMechanimations|string mechanical-animation state machines or an inherited/default selector

---@class AircraftCanopyGeometry
---@field azimuth number[] AI pilot horizontal view limits in degrees
---@field elevation number[] AI pilot vertical view limits in degrees

---@class AircraftCrewMember
---@field pilot_name? string|integer model of the crew member after seat separation (parachutist with its parachute): free-fall object ID (e.g. 11, 19) or any model name
---@field drop_parachute_name? string name of the parachutist object, not its model (model: pilot_name); default "pilot_f15_parachute" ("pilot_su27_parachute" with pilot_name 11)
---@field pos? AircraftVec3 crew position, aircraft frame {forward, up, right}; seat ejection origin
---@field role? string runtime seat role identifier
---@field role_display_name? string localized role label
---@field can_be_playable? boolean seat can be occupied by a player (multicrew)
---@field ejection_seat_name? string|integer ejected seat model: free-fall object ID from Scripts/Database/wsTypes.lua (e.g. 17 PILOT_ACER, seat with pilot figure) or any model name; 0 = no seat: the crew member bails out at the aircraft's velocity
---@field drop_canopy_name? string|integer jettisoned canopy model: free-fall object ID (e.g. 12 FONAR_OTK) or any model name; with 0 a seat ejection does not start
---@field canopy_arg? integer exterior canopy draw argument of this seat (jettison and openness), also the default bailout_arg and boarding_arg; default 38 for the first crew member
---@field boarding_arg? integer arg the crew dismount waits for after an AI shutdown (needs mechanimations CrewLadder); default canopy_arg
---@field bailout_arg? integer exterior arg the crew waits for on ejection or bail-out: they leave once it reaches about 0.9; default canopy_arg; -1 = no wait; an arg nothing animates blocks ejection
---@field canopy_pos? AircraftVec3 position where the jettisoned canopy appears
---@field canopy_ejection_dir? AircraftVec3 jettisoned canopy direction, aircraft frame {forward, up, right}, e.g. {0, 0, 1} = to the right
---@field ejection_added_speed? AircraftVec3 # {fwd, up, right} m/s per crew seat, e.g. {-5, 15, 0}; downward seats use negative up (B-52H lower deck {0, -30, 0.3}); no effect on player seat ejection or seatless bail-out; otherwise effect unknown
---@field ejection_through_canopy? boolean true: ejection through the closed canopy; acts only when the descriptor has mech_timing
---@field ejection_play_arg? integer exterior arg set to 1 at the Bailout step when ejection_through_canopy acts (e.g. canopy break-through animation)
---@field canopy_args? number[] # {arg, weight, ...} pairs: this seat's openness = max(weight * arg), capped at 1, instead of using canopy_arg and the other seats; DCS does not animate the args
---@field ejection_order? integer order of crew exits in a multi-crew ejection (1 first); a player ejection removes only the player's crew member
---@field ejection_rotation? AircraftVec3 degrees; second value = yaw of the ejected seat and its ejection push: {0, 180, 0} = aft-facing seat (B-52H EW officer); other components untested
---@field g_suit? number anti-G suit protection of crew member 1 with realistic G-effects, 0..1: 0 = no suit (much earlier grey-out at 5-6 G), 1 = full suit; default 0.96
---@field pilot_body_arg? integer exterior arg set to 1 once this crew member has left the aircraft (hide the pilot model); default 50 for crew member 1
---@field canopy_pos_rotation_pitch? number deg; pitch rotation applied to canopy_pos for the jettisoned canopy; A-10C only (-10.46)
---@field canopy_ejection_no_smoke? boolean true: the jettisoned canopy leaves no smoke; unused in installed aircraft
---@field can_control? boolean default true; unknown; core database only
---@field dismount_play? number[] unknown; AH-64D only ({1, 0.496, 0.500, 0.600})
---@field bailout_play? number[] unknown; unused in installed aircraft
---@field ejection_seat_connector? string unknown; FA-18C only
---@field skeleton_crew_class_name? string unknown; FA-18C only
---@field skeleton_crew_unit_name? string unknown; FA-18C only
---@field skeleton_crew_connector? string unknown; FA-18C only

---@alias AircraftCrewStations
---| "HumanOrchestra" # seat-1 player moves to free seats in their own slot, back to seat 1 when a human takes that seat
---| "CaptainExclusive" # players in other seats re-slot to another free seat except seat 1
---| "Hybrid" # both

--- Views (ViewSettings / SnapViews; usually Views.lua passed to make_view_settings)
---@class AircraftCockpitView
---@field CockpitLocalPoint number[] # {forward, up, right} m from the model origin: head pivot of this seat. Cockpit[1]: also the default cockpit EDM origin. Cockpit[n], n >= 2: camera only
---@field CockpitLocalPointAzimuth? number deg, positive = left; turns the seat's view frame (default view, head angles, head-translation axes); 90 / -90 for side-facing door gunners
---@field CameraViewAngleLimits number[] # {min FOV, max FOV} deg: zoom range
---@field CameraAngleLimits number[] # {yaw, down, up} deg: down/up are the head pitch limits; head yaw stops below the yaw value (200 -> about +/-171 deg, 90 -> +/-75 deg)
---@field CameraAngleRestriction? table # {enabled, V, k}; stock {false, 90, 0.4|0.5}: no effect. true: look-down limit deg = |CameraAngleLimits down| + 0.4*(V - 60 - |head yaw|) - 18.75*k, replacing the CameraAngleLimits down stop (it can exceed it); C-130J loadmaster {true, 270, 0.4}
---@field EyePoint? number[] # {forward, up, right} m: eye offset from the head pivot (neck lever); the eye swings around the pivot when the head turns or tilts; the up value has no effect
---@field ShoulderSize? number m; extra eye displacement when looking far to the side or back; 0 on gunner seats
---@field Allow360rotation? boolean stock false; true on the C-130J loadmaster and CH-47F seats with free 360 deg movement
---@field limits_6DOF? {x: number[], y: number[], z: number[], roll: number} eye-position limits around this seat's CockpitLocalPoint: {min, max} m per axis (x forward, y up, z right) and roll deg
---@field ExternalShapeUsed? boolean draw the exterior model in this seat's view (UH-1H door gunners)

---@class AircraftExternalView
---@field LocalPoint number[] # {forward, up, right} m: camera pivot relative to the aircraft origin
---@field AnglesDefault number[] # {azimuth, elevation} deg: initial camera angles

---@class AircraftCockpitViews
---@field [integer] AircraftCockpitView per seat, same index as crew_members
---@field CockpitAnchorPoint? number[] # {x, y, z} m: cockpit EDM origin in the aircraft frame for all seats ({0, 0, 0} = exterior model origin); does not move the eye; no effect inside a seat table

---@class AircraftViewSettings
---@field Cockpit AircraftCockpitViews
---@field Chase? AircraftExternalView chase camera
---@field Arcade? AircraftExternalView arcade camera

--- SnapViews[seat][i], i: [1]-[10] snap view slots iCommandViewSnapView0-9 ("Custom Snap View 0-9", assignable;
--- default keys LWin+Num0-Num9, held until iCommandViewSnapViewStop), [11] left mirror, [12] right mirror,
--- [13] default cockpit view (start view of the seat), [14] default cockpit view in VR
---@class AircraftSnapView
---@field viewAngle number FOV deg
---@field hAngle number deg, positive = left
---@field vAngle number deg, positive = up
---@field rollAngle number deg
---@field x_trans number m forward
---@field y_trans number m up
---@field z_trans number m right
---@field cockpit_version? integer unknown; A-10, C-130J, MiG-29 only
---@field hAngleSeat? number unknown; CH-47F only (with vAngleSeat)
---@field vAngleSeat? number unknown; CH-47F only

--- Mechanical animations: mechanism name (Door0, LeftStrut, CargoBayGates, CrewLadder, ...) -> its transitions, or {DuplicateOf = "<mechanism>"}
---@alias AircraftMechanimations table<string, AircraftMechTransition[]|{DuplicateOf: string}>

---@class AircraftMechTransition
---@field Transition string[] # {from, to} state names, e.g. {"Close", "Open"}, {"Any", "Bailout"}
---@field Sequence AircraftMechStep[] steps in order
---@field Flags? string[] e.g. "Reversible", "StepsBackwards"

---@class AircraftMechStep
---@field C AircraftMechCommand[] commands of this step
---@field Width? number[] # {start, end}, e.g. {0.0, 0.25}
---@field Weight? number step weight (SpitfireLFMkIX)

--- One command, its name first:
--- {"Arg", arg, ["from", value,] "to", value, "in", seconds | "speed", rate | "at", n [, "sign", 1|2] [, "weight", w]}, {"Arg", arg, "set", value [, "weight", w]}:
--- set or move an exterior draw argument
--- {"Sleep", "for", seconds}: delay the step
--- {"VelType", n} / {"PosType", n} before the command they modify: pseudo-random multiplier per aircraft instance, VelType on Arg movement
--- speed, PosType on Sleep duration and moving-Arg target values; n 0-2: 0.9-1.1, 3-5: 0.75-1.25, 6-8: 0.5-1.5, 9-11: 0-1; without either 1.0
--- {"ChangeDriveTo", mode}: selects a drive mode (e.g. "Electrical"); {"TearCanopy", 0}, {"JettisonCanopy", 0}: canopy removal;
--- "Origin", "Impulse": accompany tear-off or bailout actions; "DamagePart": targets a named part; {"PokeSound", id}: numbered sound event;
--- "ValuePhase": repeats a sequence from a selected step; "ArgumentPhase": draw-argument condition
---@alias AircraftMechCommand any[]
