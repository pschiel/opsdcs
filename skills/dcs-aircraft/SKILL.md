---
name: dcs-aircraft
description: |
  Load for aircraft descriptors registered with add_aircraft (AI aircraft and the base of every flyable): identity, shapes, masses and AI limits, gear, crew and ejection, mechanimations, lights, radios, AAR, cargo and paratroopers, carrier ops, helicopters, damage cells and X-ray model, effects.
---

## Model

- An aircraft is one Lua table passed to `add_aircraft(data)` from a descriptor file that `entry.lua` `dofile`s. Schema: `references/stubs/aircraft*.lua`, one file per topic (the list is in the `aircraft.lua` header). `data.Name` is the type name every other layer keys on (naming: `dcs-plugin`). Installed modules do not always show the `add_aircraft` call in visible Lua.
- The table is everything the AI aircraft needs: identity and shapes, masses and AI limits, gear reference points, crew seats, `mechanimations`, pylons and tasks, sensors and radios, damage cells, lights, effects, and `SFM_Data` (`dcs-fm`). `make_flyable` adds the player layer (cockpit, FM, `comm.lua`) on top of the same table (`dcs-flyable`).
- DCS writes many exterior draw arguments itself from this table and the mission unit: gear struts and nosewheel, the onboard number (mission `onboard_num`), AI lights, the procedural rotor, canopy and ejection. Lights it writes for AI aircraft only; on a player aircraft a cockpit device or the EFM writes them. The refuelling probe: below.
- Hits resolve through EDM collision shells named like the `Damage` cells; `XRayShape` adds a ray-cast innard model.
- Descriptor changes are startup state (reload: `dcs`).

## Identity and shape

- `attribute = {wsType_Air, wsType_Airplane, <role>, <type-id-or-placeholder>, ...}`: `attribute[4]` is the aircraft's Level-4 `wsType` ID, and `WorldID` supplies that ID at registration. Use `WSTYPE_PLACEHOLDER` where a numeric ID is not required; do not copy an assigned ID from another aircraft or DCS installation. Rules: `dcs-plugin`.
- `shape_table_data[*].index` belongs to a shape record, not the aircraft record; the shape record's `file` names its EDM. The top-level aircraft `index` is separate from `WorldID` and shape-record `index`; normal mods omit it.
- Descriptor references with fields, units and nested table shapes: `$DCS_GAME_ROOT/CoreMods/aircraft/F-4E/Entry/F-4E.lua`, `$DCS_GAME_ROOT/CoreMods/aircraft/F-100D/Entry/F-100D.lua`, `$DCS_GAME_ROOT/Mods/aircraft/C130J/Entry/C_130J_30.lua`; the repo's full example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua`.

## AI limits and AI flight

- AI takeoff: rotates to `AOA_take_off` (limited by gear geometry), lifts off at
  `V = sqrt(2·m·g / (ρ·wing_area·(Cy0 + Cya·AoA_deg + flaps_maneuver·cy_flap)))`.
- AI final approach, flaps fully down:
  `V_approach ≈ 1.2 × sqrt(2·m·g / (ρ·wing_area·CL))`, `CL = min(Cy0 + Cya·AOA_take_off_deg + cy_flap, cy_flap + 0.85·Cymax)`.
  The speed varies about ±5% from landing to landing, heavier aircraft toward the upper end, and is capped at about 141 m/s. With too little lift the flare climbs and the AI goes around instead of touching down.
- An AI aircraft with no remaining tasks returns to its airfield and lands.
- With `has_interceptors = true` the AI deflects roll spoilers (args 120–122 right, 123–125 left, mirrored) with the roll command. Below `V_take_off` the gain is high and the spoilers saturate; above about 1.5 × `V_take_off` they follow the aileron.
- With `has_speedbrake = true` the AI drives the speed brake (args 21 and 182, 0.5 per second): out in descents, on final and on the rollout, in for the flare.
- With `has_thrustReverser = true` the AI sets arg 290 (291 second engine, 294/295 engines 3-4) to 1 at touchdown and back to 0 below ~21 m/s, and never deploys the drag chute.
- On a route the AI flies the waypoint speed, capped by `V_max_sea_level` (indicated) and `Mach_max`. Without a waypoint speed it holds 1.1 × V_min:
  `V_min² = 1.1·2·m·g / (ρ·wing_area·(Cy0 + 0.85·Cymax + flaps·cy_flap))`.
- `SFM_Data` is a root field; its coefficients, engine tables and tuning: `dcs-fm`.

## Stores and tasks

- `Pylons` (`pylon(...)` stations with their allowed stores), `Tasks` (`aircraft_task(...)` roles), `DefaultTask` and `Guns` (`gun_mount(...)`): `references/stubs/aircraft-weapons.lua`; weapon and loadout definitions: `dcs-weapons`.

## Landing gear

- `nose_gear_pos` and `main_gear_pos` are `{x,y,z}` reference coordinates in metres: `+x` forward, `+y` up, `+z` right. A conventional main reference on one side is mirrored for the opposite main gear. These fields influence initial ground placement, not the number of visible wheels or independent FM contacts.
- For AI airplanes (AI helicopters: `references/helicopter.md`), `*_amortizer_*_stroke` values are signed offsets of the wheel contact point from `*_gear_pos`; negative moves it up (compression). `direct_stroke` is full extension (0 = contact point at `*_gear_pos`), `reversal_stroke` full compression, and `normal_weight_stroke` parked compression. A parked AI or static sets strut args `1`/`4`/`6` to `(direct_stroke - normal_weight_stroke) / (direct_stroke - reversal_stroke)` and sits with its origin `-gear_pos.y + normal_weight_stroke` above ground; airborne, it sets them to 0. Set `-gear_pos.y + normal_weight_stroke` to the distance from the model origin down to the tire bottom at the parked strut arg, at least 0.02 m. AI strut compression grows with mass above the parked stance; leave body ground clearance for the compression at maximum mass, because the AI aircraft is destroyed when its body touches the runway on the braking rollout.
- `nose_gear_wheel_diameter` and `main_gear_wheel_diameter` are conventional wheel diameters in metres; they do not generate EDM mesh wheels. Keep diameter consistent with EDM geometry and an explicitly configured FM `wheel_radius` (`diameter / 2`).
- `tand_gear_max` is the conventional nosewheel steering factor `tan(maximum steering angle)`; zero corresponds to no configured nosewheel steering travel. Nosewheel steering draws on exterior arg 2; a player on the built-in SFM leaves it at 0 under rudder input. With an EFM it shows the actual angle of post 0's wheel, steered (`ED_FM_SUSPENSION_0_WHEEL_YAW`) or self-orienting: arg 2 = wheel yaw / `wheel_steering_angle_max` (rad), or / atan(`tand_gear_max`) without it, not clamped; set `wheel_steering_angle_max` to the EDM steering angle at arg ±1, or, below 90°, `tand_gear_max` to its tangent.
- `nose_gear_hiking`: the AI nose strut extends by this length over 6.5 s on the takeoff roll (arg 474 = extension fraction). Include it in `nose_gear_amortizer_normal_weight_stroke`. Example: `$DCS_GAME_ROOT/CoreMods/aircraft/F-5E/F-5E.lua`.
- `tandem_gear_pos`: AI and statics write arg 342 = aft gear extension (follows 0/3/5) and arg 343 = aft strut compression (copies the 4/6 value).
- These descriptor fields do not assign exterior wheel-spin arguments. For per-contact `collision_shell_name`, `arg_amortizer` and `arg_wheel_rotation`, see `dcs-suspension`; for EDM Actions see `dcs-edm`.

## Crew, canopy and ejection

Player sequence (eject command `iCommandPlaneEject`, 83, pressed three times):

1. DCS runs the `Door0` transition `{"Any", "Bailout"}`. The default canopy from `DefaultMechTiming.lua` jettisons there (`JettisonCanopy`, canopy arg to 1). A descriptor `mechanimations` table replaces that default, so it must define `Door0` with a `Bailout` transition; without it the player cannot eject. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua` (`Door0`).
2. Each crew member leaves once its `bailout_arg` reaches about 0.9; the default is `canopy_arg`, about 0.3 s after the jettison.
3. On exit DCS sets `pilot_body_arg` to 1 and fires `S_EVENT_EJECTION` with the pilot object as target; the seat separates about 2.7 s later (`S_EVENT_DISCARD_CHAIR_AFTER_EJECTION`).

Setups:

- Seat ejection: `ejection_seat_name` and `drop_canopy_name` set. Bail-out without a seat: `ejection_seat_name = 0`.
- Through a closed canopy: `ejection_through_canopy = true` with a `mech_timing` table in the descriptor (`ejection_play_arg` animates the break-through): at load DCS replaces that crew member's `Door{n-1}` `{"Any", "Bailout"}` sequence with `Arg(ejection_play_arg, 1)` (`Sleep` without it) and sets `bailout_arg = -1`. Or `bailout_arg = -1` and a `Bailout` transition without `JettisonCanopy`/`TearCanopy` (e.g. `Sleep`).
- Aft-facing seat: `ejection_rotation`.

Field details: `AircraftCrewMember` in `references/stubs/aircraft-crew.lua`. Model arguments 38 (canopy) and 50 (pilot/seat): `../dcs-edm/references/aircraft-exterior-arguments.md`. A flyable with `fm = nil` and a cockpit `MainPanel` crashes on ejection: `dcs-flyable`.

- The ground crew hears the pilot over the intercom wire or through an open canopy. Each seat has an openness: with `canopy_args`, the largest weight × arg; without, the largest of own `canopy_arg` × 1.1 and every other seat's `canopy_arg` × 0.5. Weights do not add up.
- Cockpit sound uses the same openness: closed is fully muffled, and a small opening is already clearly audible (openness 0.1 sounds about a quarter open).
- Through the canopy the crew hears the pilot from openness ≈ 0.085, i.e. arg ≥ 0.085 / weight (own seat without `canopy_args`: arg ≥ 0.08). Weights in stock aircraft: own canopy 1–2 (F-4E, Mi-24P), large door at the seat 5–10 (UH-1H), other cockpit 0.15–0.4 (Mi-24P, Yak-52), distant opening 0.1 (Mi-24P cabin doors).
- A seat without `canopy_arg` counts as fully open for itself and every other seat, except seats with `canopy_args`, so the crew always hears the pilot. Give every seat a `canopy_arg` or `canopy_args`.
- The intercom wire to the crew is off with a plain `avIntercom`; a closed-canopy ground-crew call needs native code that switches the intercom's wired line on. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/cockpit/radio.cpp`.

## Mechanical animations

- `brakeshute_name` selects the separately rendered chute shape after native release; it does not command deployment or set chute drag. A mounted model path must resolve the named shape. AI can deploy the attached chute when this field is `0`.
- `mechanimations` maps mechanism names such as `LeftStrut`, `RightStrut`, `CentralStrut`, and `CargoBayGates` to transitions. Each transition has `Transition = {from, to}` and `Sequence = {steps}`; each step's `C = {commands}` is its command list. Types, the commands and the `VelType`/`PosType` multipliers: `AircraftMechanimations` in `references/stubs/aircraft-crew.lua`.
- `undercarriage_movement = 2` moves the gear only through `LeftStrut`, `RightStrut` and `CentralStrut` (nose) with `{"Retract", "Extend"}` and `{"Extend", "Retract"}`; without those entries the gear stays down.
- `propellorShapeNames`: the argument of the `"PropellorType"` property can also switch the model's hub and blades. Example: `$DCS_GAME_ROOT/CoreMods/aircraft/Yak-52/Yak-52.lua`.
- `Door0` `{"Any", "Bailout"}` is the ejection step ("Crew, canopy and ejection").
- AI post-flight: after landing and shutdown at parking the AI raises `CrewLadder` (`{"Dismantle", "Erect"}`) and opens `ServiceHatches` (`{"Close", "Open"}`). Without a `CrewLadder` entry the crew stays aboard; with it the crew dismounts once `boarding_arg` is open and a pilot figure stands next to the aircraft. Examples: `$DCS_GAME_ROOT/CoreMods/aircraft/FA-18C/FA-18C_hornet.lua`, `$USERPROFILE/Saved Games/DCS/Mods/aircraft/AI_Lancaster/Lancaster.lua`.
- `Arg` sets or moves an exterior draw argument (`"in"` specifies a duration; `"speed"` specifies a rate); `Sleep` delays a step. Gear mechanisms sequence gear and door arguments. `InternalCargo.out_door.mechanicals` requests cargo-gate states.
- Installed references: `$DCS_GAME_ROOT/Mods/aircraft/C130J/Entry/C_130J_30.lua` (gear and cargo), `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/DefaultMechTiming.lua` (default canopy and `DuplicateOf`), `$DCS_GAME_ROOT/CoreMods/WWII Units/SpitfireLFMkIX/SpitfireLFMkIX.lua` (`Weight`), `$DCS_GAME_ROOT/CoreMods/aircraft/Ka-50/Ka-50.lua` (gear, wipers, and bailout), `$DCS_GAME_ROOT/CoreMods/WWII Units/MosquitoFBMkVI/MosquitoFBMkVI.lua` (wiper and sound), and `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/flying-carpet.lua` (logical cargo gate).

## Lights

- Player-visible lights (own cockpit): EDM fake lights or emissive geometry on an argument set by a cockpit device via `set_aircraft_draw_argument_value(arg, value)`. A cockpit device does not run for AI aircraft.
- AI-visible lights: the same EDM lights, with each argument listed as `argumentlight` under its `WOLALIGHT_*` category in `lights_data`. The AI switches categories by flight phase. Schema: `lights_data` in `references/stubs/aircraft.lua`.
- `Spot` and `Omni` entries light nearby surfaces for the AI only, which switches them per category and sets their argument; a player cockpit setting the argument does not light them. They draw no visible source or glare. Add them only to illuminate surroundings.
- Stock light commands (`iCommandPlaneLightsOnOff` 175, `iCommandPlaneFormation` 116, `iCommandPlaneFormationLights` 521) and `lights_data` write no light argument on the player aircraft.

## Exterior numbers

- Mission unit `onboard_num` supplies exterior bort-number digits. With an EDM `NUMBER_TYPE` decal atlas using `xScale=1` and draw arguments 443–445, `onboard_num = "137"` maps to `443=0.1`, `444=0.3`, and `445=0.7` without cockpit Lua.
- DCS writes each digit as `digit / 10` (blank `-0.1`) on several layouts at once (443–445, 463–466, 52/31/32, 442) and arg 27 = country ID / 100: `../dcs-edm/references/aircraft-exterior-arguments.md`. Exterior values: Export `LoGetAircraftDrawArgumentValue(n)`; number mesh, Decal material and atlas: `dcs-edm`.

## Air-to-air refuelling

In the aircraft descriptor passed to `add_aircraft(...)`, `tanker_type` selects the **receiver** interface: `0` no AAR, `1` boom, `2` or `4` probe-and-drogue. A boom receiver refuels only from boom tankers (KC-135); a probe receiver refuels only from drogue tankers (KC135MPRS, IL-78M). `is_tanker` separately marks a fuel-providing aircraft.

The receiver's `CAS_min` sets the AI tanker's minimum speed (stub); with a value too high, the receiver cannot catch the tanker.

The refuelling point for AI receivers and player drogue contact comes from an EDM `CONNECTOR`:

- `tanker_type` 1: `AIR_REFUELING_RECEPTACLE`.
- `tanker_type` 2 or 4: `AIR_REFUELING_PROBE`, else `AIR_REFUELING_RECEPTACLE`.
- No matching connector: `air_refuel_receptacle_pos = {x, y, z}`.

DCS extends the refuelling probe (arg 22) only on AI receivers and on a player SFM, which toggles it with `iCommandPlaneAirRefuel` (155) and writes arg 22 every frame; an EFM aircraft writes arg 22 itself (`$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/aircraft.cpp` toggles it on 155). Parent the connector to the probe node so it follows the extended probe. Examples: `$DCS_GAME_ROOT/CoreMods/aircraft/F-4E/Entry/F-4E.lua`, `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Shapes/Sources/build_debug_mod.py` (connector under the arg 22 probe node).

## Radios

- `HumanRadio` is the aircraft-table default radio block; `panelRadio` lists the named radios with ranges and preset channels. Fields, the MHz rule for `displayUnits = "kHz"`, and the Mission Editor meaning of `modulation` and `connect`: `references/stubs/aircraft-systems.lua` (source: `$DCS_GAME_ROOT/MissionEditor/modules/me_panelRadio.lua`).
- Cockpit scripts read the Mission Editor presets with `get_aircraft_mission_data("Radio")`; index `i` is `panelRadio[i]` (`dcs-device` stub). Descriptor radio tables do not power or select a cockpit transmitter. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua` (`panelRadio` UHF1, UHF2, VHF AM, VHF FM) with `Cockpit/Scripts/Common/radio_presets.lua`.

## Internal cargo and paratroopers

- A fixed-wing transport descriptor uses `wsType_Cruiser`, the `"Transports"` attribute, `openRamp = 1`, and `aircraft_task(Transport)`.
- Define `InternalCargo` with mass capacities, `unit_point`, `para_unit_point`, cargo geometry, matching EDM connector names, and an `out_door` exit. `unit_point` is the embarked infantry capacity reported by `Unit.getDescentCapacity()`. A larger infantry group does not board at all (`Embarking`), and the helicopter skips the embark point. An AI `ParatroopersDrop` drops min(`unit_point`, floor(`area` length / `unit_block[1]`) × floor(`area` width / `unit_block[2]`)) jumpers; `para_unit_point` and the connector fields do not change it. Helicopters do not execute `ParatroopersDrop`.
- `aircraft_task(Airborne)` (36) is dropped at registration because `db.Units.Planes.Tasks` ends at `Transport` (35), so the Mission Editor offers "Drop of paratroopers" for no aircraft. Assign `ParatroopersDrop` from Lua to a `Transport` group instead (`../dcs-sse/examples/task-air-paratroopers-drop.lua`).
- Ground-crew loading (Alt+') requires a ready cargo bay ("CARGO BAY IS NOT READY, CHECK THE DOOR"): an `out_door` `boardable` mechanism in a listed state, or unit property `CargoHalfdoor = false` (Mi-8 clamshell doors removed). `Unit.openRamp`, Lua draw arguments and the canopy command do not set mechanism states of a player aircraft; a doorless transport declares `AddPropAircraft = { { id = "CargoHalfdoor", control = "checkbox", label = _("Cargo half door"), defValue = false } }`.
- Loaded cargo lines up in one row along the centre line from `far_wall_pos` towards the rear. Ground crew refuses cargo that would extend past `far_wall_pos.x` - `area` length.
- Internal cargo loading has no mass limit: AI `CargoTransportationPlane` and ground-crew loading (Alt+') accept cargo beyond `maximalCapacity`. The ground-crew list shows cargo within about 20 m of the aircraft.
- EDM connector names such as `CARGO_VOLUME`, `RAMPA_PLATFORM`, `SIT_POINT`, and the selected airdrop connector must match the descriptor exactly. Use `dcs-edm` for their placement and export.

## Carrier operations

- AI catapult launch needs `mechanimations.LaunchBar` and `mechanimations.FoldableWings`; a player Supercarrier launch and arrested landing with an EFM need EDM connectors `launch_bar_point` and `hook_point`, a `HOOK` collision line (damage cell 98), EFM catapult events and the deck-crew salute input.
- Read `references/carrier.md` to make an aircraft carrier-capable (AI or player catapult launch, arrested landing, deck crew).

## Helicopters

- `rotor_animation` makes DCS draw the main rotor from FBX blades on a hub EDM; the AI helicopter is tuned through mass, `MOI`/`moment_of_inertia`, `thrust_correction`, `centering` and the helicopter fields in `references/stubs/aircraft-helicopter.lua`.
- Read `references/helicopter.md` to build a procedural rotor or tune an AI helicopter (parked stance, inertia, ceilings, cold start, sling-load hook).

## Damage

- Each `Damage` cell (named or numbered, `Damage.lua` `damage_cells`) is hit through the EDM collision shell or line of the same name; shell and cell names match one to one, otherwise `dcs.log` reports `Corrupt damage model`. A destroyed `droppable` cell breaks off and spawns debris; `XRayShape` adds innards (crew, fuel tanks, engine parts, spars) with `skin`/`wall` penetration.
- Read `references/damage.md` to define damage cells, collision shells, breakoff debris, fire slots or an X-ray model, including the measured X-ray penetration limits.
- Aircraft structural `Damage` and flyable cockpit-device `Damage` tables are separate definitions; suspension `damage_element` uses the aircraft map (wheel cells 83–85: `references/damage.md`).

## Effects

- Read `references/effects.md` for `effects_presets` (startup flame, over-wing vapor), the afterburner flame of `engines_nozzles`, piston stack fire, and the EFM events and args that drive them.

## Where

- Install helpers: `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/Damage.lua` (damage cells and presets), `Lights.lua` (light patterns, connectors, arguments).

## Routing

- Player layer, cockpit stack, `comm.lua`, FC3 profile: `dcs-flyable`. FM and `SFM_Data`: `dcs-fm`. Gear contacts and suspension: `dcs-suspension`. Pylons, loadouts, weapons: `dcs-weapons`. Models, connectors, arguments, damage meshes: `dcs-edm`. Liveries: `dcs-livery`. Native cockpit creators: `dcs-cpp`.
