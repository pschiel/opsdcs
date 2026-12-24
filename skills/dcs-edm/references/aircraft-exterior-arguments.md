# Aircraft exterior EDM draw arguments

## Using these arguments

- Conventional assignments (gear `0..6`, flaps `9/10`, ailerons `11/12`, slats `13/14`, elevators `15/16`, rudder `17`, SFM air brake `21`, tail hook `25`, chute `35..37`, canopy `38`, wheel rotation `76/77`, individual wheels `101..110`, and the rest of `0..336`) are indexed with values and sources below. They are community conventions, not engine-reserved slots. Which systems write them: `dcs-edm` "Who writes an argument in DCS".
- Brake chutes: `35` attached-chute deployment, `36` vertical sway, `37` lateral sway. Animate the attached model with these; resetting `35` does not by itself create a released world object.
- A written wheel channel does not imply an independent physical contact: AI aircraft write nose-wheel rotation to `76`, one shared main-wheel value to `77` and `101..110`, and one shared value to main struts `4` and `6`; EDM wheels on `101..110` all spin together. Airborne, AI strut args go to 0 and wheel args hold their last value. Argument reuse can likewise produce apparent suspension motion from an unrelated AI/control-surface writer. The EFM/SFM example and its exact assignments live under `$OPSDCS_ROOT/Mods/aircraft/debug-mod/` (`DebugMod`, `DebugMod-SFM`).
- Inventory EDM Actions and FM `arg_amortizer`/`arg_wheel_rotation` assignments together. Probe NPC exterior channels with `Unit:getDrawArgumentValue(n)` and the local player's channels with Export `LoGetAircraftDrawArgumentValue(n)` during the same motion. Update Actions, EDM export, FM assignment, and telemetry together when remapping. Cockpit arguments and command IDs are separate.
- Infantry model arguments (walk, run, dead, aim, fire), required `COLLISION_SHELL`, and `POINT_TOWER`/`POINT_GUN` connectors are documented in `../../dcs-surface-unit/references/infantry.md`.

This is an offline index of **every assignment, listed value, and state/action in the community aircraft argument table (0–336)**, plus extra A-4E entries and repo-verified assignments. Ranges group consecutive IDs with identical value/state rules: `101–110` means wheel #1 at 101 through wheel #10 at 110. These are **reported conventions, not reserved engine slots or verified behavior**. Actual writers and meanings depend on aircraft, FM, AI/player mode, descriptor, and model. Cockpit arguments are a separate namespace. A number absent from this index is not necessarily free.

## Sources and use

- [DCS Modding Guideline: Animation Arguments for Aircraft](https://dcs-modding-guideline.fandom.com/wiki/Animation_Arguments_for_Aircraft) (community list, CC BY-SA; author explicitly has not confirmed every entry). The `0–336` index below is an adapted, condensed mapping of its entries, not a validation of each claim.
- [Community A-4E: External Model Arg List](https://github.com/Community-A-4E/community-a4e-c/blob/master/External%20Model%20Arg%20List) (incomplete A-4E-specific list). Differences and additions are called out separately; do not combine its labels with the broader list as if they agree.
- Repo sources: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Shapes/Sources/build_debug_mod.py` (`GEAR_ARGS`: gear extension, strut, nose steering and wheel assignments), `../dcs-aircraft/SKILL.md` (443–445), and `../dcs-surface-unit/references/cargo.md` (cargo 540).

The values below transcribe the page's Value/Action columns as `value = meaning`, with semicolons separating states. A range such as `0..1` is the reported range. Where the source gives no action, the table says so. Source-side inconsistencies and A-4E conflicts remain labeled. ModelViewer animation proves only that the EDM contains a channel; live probes are under "Using these arguments".

## 0–52: mechanism, crew, and primary equipment

| Arg | Reported function | Values and meanings from source |
| --- | --- | --- |
| 0 | Nose gear extension | 0 = retracted; 1 = extended |
| 1 | Nose strut compression | 0 = fully extended; 1 = fully compressed (full stroke); parked value: `dcs-aircraft` "Landing gear" (AI airplanes, statics), `../dcs-aircraft/references/helicopter.md` (AI helicopters), `dcs-suspension` (player EFM) |
| 2 | Nose gear steering | -1 = clockwise max; 1 = counterclockwise max. With an EFM the value is the actual wheel yaw of post 0 (steered or self-orienting) / `wheel_steering_angle_max`, or `/ atan(tand_gear_max)` without that field, not clamped, so an Action spanning ±1 covers ±that angle; `arg_wheel_yaw` moves it to another argument. |
| 3 | Right gear extension | 0 = retracted; 1 = extended |
| 4 | Right strut compression | 0 = fully extended; 1 = fully compressed (full stroke); parked value: `dcs-aircraft` "Landing gear" (AI airplanes, statics), `../dcs-aircraft/references/helicopter.md` (AI helicopters), `dcs-suspension` (player EFM) |
| 5 | Left gear extension | 0 = retracted; 1 = extended |
| 6 | Left strut compression | 0 = fully extended; 1 = fully compressed (full stroke); parked value: `dcs-aircraft` "Landing gear" (AI airplanes, statics), `../dcs-aircraft/references/helicopter.md` (AI helicopters), `dcs-suspension` (player EFM) |
| 7 | Variable-sweep wing **or chocks** (A-4E) | General list: 0 = minimum sweep; 1 = maximum sweep. A-4E: no value mapping supplied. |
| 8 | Wing fold | 0 = extended; 1 = folded |
| 9 | Right flap | 0 = retracted; 1 = extended |
| 10 | Left flap | 0 = retracted; 1 = extended |
| 11 | Right aileron | -1 = maximum down; 1 = maximum up |
| 12 | Left aileron | -1 = maximum down; 1 = maximum up |
| 13 | Right slat | 0 = retracted; 1 = extended |
| 14 | Left slat | 0 = retracted; 1 = extended |
| 15 | Right elevator / stabilator | -1 = trailing edge down; 1 = trailing edge up |
| 16 | Left elevator / stabilator | -1 = trailing edge down; 1 = trailing edge up |
| 17 | Right rudder (or single rudder) | -1 = counterclockwise; 1 = clockwise |
| 18 | Left rudder | -1 = counterclockwise; 1 = clockwise |
| 19 | Right canard | -1 = trailing edge down; 1 = trailing edge up |
| 20 | Left canard | -1 = trailing edge down; 1 = trailing edge up |
| 21 | Drag chute **or SFM airbrake** (A-4E) | General list: 0 = retracted; 1 = extended. A-4E does not specify states. |
| 22 | Refueling boom / probe | 0 = retracted; 1 = extended |
| 23 | Shoes / chocks | 0 = off; 1 = on |
| 24 | Intake closures | 0 = off; 1 = on |
| 25 | Tail hook | 0 = retracted; 1 = extended |
| 26 | Bomb-bay doors | 0 = closed; 1 = open |
| 27 | Country | DCS writes country ID / 100 (`country.id` in SSE). |
| 28 | Right afterburner | 0 = off; 1 = on |
| 29 | Left afterburner | 0 = off; 1 = on |
| 30 | KC-10 refueling boom | 0 = retracted; 1 = extended |
| 31 | Bort number tens digit | DCS writes `digit / 10` from `onboard_num`; blank `-0.1`. Four digits: first digit. |
| 32 | Bort number ones digit | DCS writes `digit / 10`; blank `-0.1`. Four digits: second digit. |
| 33 | Weapon-pylon display selector | 0 = off; 1 = on. Source also says 0.1 increments without specifying per-pylon states. |
| 34 | TV sight doors | 0 = closed; 1 = open |
| 35 | Parachute visibility / deployment stage | 0 = off; 0.5 = intermediate; 1 = on |
| 36 | Parachute vertical slew | -1 = down; 1 = up |
| 37 | Parachute lateral slew | -1 = left; 1 = right |
| 38 | Canopy | 0 = closed; 0.9 = raised; 1 = not drawn (DCS sets 1 when the canopy is jettisoned on ejection; descriptor `canopy_arg`) |
| 39 | Pilot head yaw | -1 = left; 1 = right. DCS writes it from the player's view direction; the AI writes it too. |
| 40 | Propeller rotation | 0..1 = 0..360° |
| 41 | Radar rotation | 0..1 = 0..360° |
| 42 | Refueling cone / pod | 0 = retracted; 1 = extended |
| 43 | Refueling cable #1 vertical slew | -1 = down; 1 = up |
| 44 | Refueling cable #1 lateral slew | -1 = left; 1 = right |
| 45 | Refueling cable #2 vertical slew **or A-4E white cockpit light** | General list: -1 = down; 1 = up. A-4E does not specify values. |
| 46 | Refueling cable #2 lateral slew **or A-4E red cockpit light** | General list: -1 = left; 1 = right. A-4E does not specify values. |
| 47 | Refueling cable #3 vertical slew | -1 = down; 1 = up |
| 48 | Refueling cable #3 lateral slew | -1 = left; 1 = right |
| 49 | Navigation lights master | 0 = off; 1 = on |
| 50 | Ejection-seat visibility | 0 = seat with pilot; 0.5 = empty seat; 1 = hidden (DCS sets 1 when crew member 1 has left; descriptor `pilot_body_arg`) |
| 51 | Landing lights master | 0 = off; 1 = on |
| 52 | Bort number hundreds digit | DCS writes `digit / 10`; blank `-0.1`. Four digits: last digit. |

## 53–133: damage, airframe, lights, wheels, detail surfaces

| Arg(s) | Reported function | Values and meanings from source |
| --- | --- | --- |
| 53–56 | Damage: left aileron, right aileron, left flap, right flap, respectively. | 0 = off; 1 = on (destruction animation). |
| 57–60 | Damage: left rudder, right rudder, left elevator, right elevator. | 0 = off; 1 = on (destruction animation). |
| 61–64 | Damage: left vertical stabilizer, right vertical stabilizer, left stabilizer, right stabilizer. | 0 = off; 1 = on (destruction animation). |
| 65–68 | Damage: canopy, AWACS radar, left wing, right wing. | 0 = off; 1 = on (destruction animation). |
| 69 | Night cockpit illumination. | 0 = off; 1 = on |
| 70 | Color/livery scheme selector. | `0..1` in `0.1` steps; source does not list variant-to-value mapping. |
| 71 | Tanker refueling cone #3. | 0 = retracted; 1 = extended |
| 72–74 | Refueling pod lights #1–3. | 0 = off; 1 = on |
| 75 | Tanker refueling cone #2. | 0 = retracted; 1 = extended |
| 76 | Nose wheel rotation. | 0..1 = 0..360° |
| 77 | Main wheel rotation. | 0..1 = 0..360° |
| 78 | Antisurge doors. | -1 = inward; 1 = outward |
| 79 | Gear truck/bogie pitch. | -1 = front wheel raised; 1 = front wheel lowered |
| 80 | Payload-editor hardpoint markers. | `0..1`; source gives no state/action mapping. |
| 81 | Tail-section destruction. | 0 = intact; 1 = destroyed |
| 82 | Nose-section damage. | 0 = intact; 0.01 = light damage; 1 = destroyed |
| 83 | Strobe lights. | 0 = off; 1 = on |
| 84 | Carrier landing-system indication (source labels this cockpit-used). | 0..0.1 = off; 0.1..0.2 = red; 0.2..0.4 = red+green; 0.4..0.6 = green; 0.6..0.8 = green+yellow; 0.8..1 = yellow. Boundary ownership is unspecified. |
| 85 | Catapult launch bar. | 0 = up; ~0.73 = touches the deck; 1 = fully down below the wheels (FA-18C) |
| 86 | Intake shock-wave devices. | 0 = retracted; 1 = extended |
| 87 | F-15 intake animation. | 0 = up; 1 = down |
| 88 | Formation lights master. | 0 = off; 1 = on |
| 89–90 | Right and left engine nozzle shutters. | 0 = closed; 1 = open |
| 91 | Folding ladder. | 0 = off; 1 = on |
| 92 | Tethering. | 0 = off; 1 = on |
| 93–94 | Su-27 left and right intake louvers. | 0 = retracted; 1 = extended |
| 95 | Control-surface parked/no-hydraulic-pressure state. | 0 = hydraulic pressure, neutral; 1 = no pressure, deflected |
| 96 | Pilot hands (seat handle / controls variants). | 0 = seat handle; 0.5 = controls variant 1; 1 = controls variant 2 |
| 97 | Ejection-seat / parachute belts. | 0 = empty seat; 0.5 = on pilot; 1 = on pilot after ejection |
| 98 | Helmet visor. | 0 = down; 1 = up |
| 99 | Pilot head pitch. | -1 = down; 1 = up. DCS writes it from the player's view direction. |
| 100 | Ejection-seat type/variant. | `0..1` in `0.01` steps; variant mapping unspecified. |
| 101–110 | Individual wheel rotation #1–10: wheel number = argument − 100. No universal wheel-position order. | 0..1 = 0..360° for each wheel; with an EFM, DCS increases it while the aircraft rolls forward, so key the Action as a forward roll for increasing values. |
| 111–113 | Ejection-seat, flight-suit, helmet skin variants, respectively. | `0..1` in `0.01` steps for each; variant mapping unspecified. |
| 114 | Hide the exterior parts that the player's cockpit EDM replaces, such as the cockpit and canopy ("Cockpit model" in `../SKILL.md`). | 0 (external view) and 0.5 (mirrors) = shown; 1 (cockpit view) = hidden. Switch at 0.95 |
| 115–116 | Right and left roll trim tabs. | -1 = trailing edge down; 1 = trailing edge up |
| 117–118 | Right and left pitch trim tabs. | -1 = trailing edge down; 1 = trailing edge up |
| 115–117 (AI) | AI aircraft write gear doors here, overlapping the trim-tab convention. | 0 = closed; 1 = open. Open during gear travel; stay open while the gear is down when `nose_gear_door_close_after_retract`/`main_gear_door_close_after_retract = false` |
| 119 | Right rudder trim tab. | -1 = right; 1 = left |
| 120–122 | Right spoiler sections #1–3. | 0 = retracted; 1 = extended |
| 123–125 | Left spoiler sections #1–3. | 0 = retracted; 1 = extended |
| 126–127 | Right flap center and outer sections. | 0 = retracted; 1 = extended |
| 128–129 | Left flap center and outer sections. | 0 = retracted; 1 = extended |
| 130–131 | Right slat center and outer sections. | 0 = retracted; 1 = extended |
| 132–133 | Left slat center and outer sections. | 0 = retracted; 1 = extended |

## 134–273: damage, brake flaps, and lights

For **every damage entry in this section** (134–181, odd IDs 183–189, and 213–273), the source lists values 0..1: 0 = no damage; 1 = destroyed, with 0.01 increments. Even IDs 182–188 are instead brake-flap animation: 0 = retracted; 1 = extended. Lights 190–212 use 0 = off; 1 = on. These shared mappings apply individually to each ID in the table below. Actual `Damage` cells, argument assignment, and animation are aircraft-specific. Labels preserve source gaps/oddities; do not infer missing parts from an apparent sequence.

| Arg(s) | Suggested damaged part; items correspond to IDs in order |
| --- | --- |
| 134–143 | Wheels #1–10 (wheel number = argument − 133). |
| 144–146 | Pitot probe; reserve pitot probe; nose cowl. |
| 147–150 | Nose fuselage: upper, lower, right, left. |
| 151–154 | Center fuselage: upper, lower, right, left. |
| 155–158 | Tail fuselage: upper, lower, right, left. |
| 159 | Tail cone. |
| 160–165 | Right engine nacelle/cowling #1: forward, aft, center upper, center lower, center right, center left. |
| 166–170 | Left engine nacelle/cowling #1: forward, aft, center upper, center lower, center left. Source does not list a center-right entry. |
| 171–176 | Right engine nacelle/cowling #2: forward, aft, center upper, center lower, center right, center left. |
| 177–181 | Left engine nacelle/cowling #2: forward, aft, center upper, center right, center left. Source does not list a center-lower entry. |
| 182, 184, 186, 188 | Brake flap #1, #2, #3, #4 animation (not damage). |
| 183, 185, 187, 189 | Brake flap #1, #2, #3, #4 damage. |
| 190–212 | Lights rather than damage; see next section. |
| 213–216 | Right wing: outer, center, inner, aileron. |
| 217–219 | Right flap: inner, center, outer. |
| 220–222 | Right slat: inner, center, outer. |
| 223–226 | Left wing: outer, center, inner, aileron. |
| 227–229 | Left flap: inner, center, outer. |
| 230–232 | Source labels these *right* slats again: inner, center, outer; likely intended left, but unverified. |
| 233–236 | Right stabilizer outer, right stabilizer inner, left stabilizer outer, left stabilizer inner. |
| 237–240 | Right elevator outer, right elevator inner, left elevator outer, left elevator inner. |
| 241–246 | Right fin upper/center/root, then left fin upper/center/root. |
| 247–248 | Right rudder, left rudder. |
| 249–252 | Right canard outer/inner, left canard outer/inner. |
| 253–254 | Nose gear leg #1–2. |
| 255–258 | Right gear leg #1–4. |
| 259–262 | Left gear leg #1–4. |
| 263–264 | Center gear leg, tail gear leg. |
| 265–268 | Nose/tail gear doors, right gear doors, left gear doors, center gear doors. |
| 269–273 | Right outer engine, right inner engine, center engine, left inner engine, left outer engine. |

### 190–212: individual light channels

| Arg(s) | Community mapping | Values and meanings | A-4E-specific mapping / qualification |
| --- | --- | --- | --- |
| 190–199 | Navigation lights #1–10 (number = argument − 189). | General list: 0 = off; 1 = on for each. | 190 left red tip; 191 right green tip; 192 white tail; 198 top nav bulb switch. A-4E does not specify values. |
| 200–207 | Formation lights #1–8 (number = argument − 199). | General list: 0 = off; 1 = on for each. | 200/201 top beacon brightness/motion; 202/203 bottom beacon brightness/motion; 205 bottom bulb switch. A-4E does not specify values. |
| 208–212 | Landing lamps #1–5 (number = argument − 207). | General list: 0 = off; 1 = on for each. | 208 taxi light on right main gear door. A-4E does not specify values. |

## 274–336: secondary systems

| Arg(s) | Reported function | Values and meanings from source |
| --- | --- | --- |
| 274–289 | Antisurge doors #1–16: door number = argument − 273. | -1 = open; 0 = closed. The AI writes 280 with the same load-factor value as 338. |
| 290–291 | Nozzle vertical rotation / thrust reverser #1–2. | 1 = up; -1 = down (source lists values in this order). |
| 292–293 | Nozzle horizontal rotation #1–2. | -1 = clockwise; 1 = counterclockwise |
| 294–295 | Nozzle vertical rotation / thrust reverser #3–4. | 1 = up; -1 = down |
| 296–305 | Access door / cowl panel damage #1–10: panel number = argument − 295. | 0 = no damage; 1 = destroyed. Source also says 0.01 increments. |
| 306 | Optical sensor vertical slew. | -1 = low; 0 = neutral; 1 = high |
| 307 | Optical sensor horizontal slew. | -1 = left; 0 = neutral; 1 = right |
| 308–322 | Weapon pylon #1–15 visibility: pylon number = argument − 307. | 0 = complete; 0.5 = without weapon holders; 1 = not drawn |
| 323 | Integral stairs. | 0 = retracted; 1 = extended |
| 324–331 | Engine fan/compressor/turbine rotation #1–8: engine number = argument − 323. | Rotation phase; DCS writes it from engine RPM (EFM `ED_FM_ENGINE_n_CORE_RPM`) and holds it with the engine stopped. |
| 332–333 | Adjustable stabilizers #1–2. | -1 = trailing edge down; 1 = trailing edge up |
| 334 | Brake-chute vertical slew. | -1 = down; 1 = up |
| 335 | Brake-chute horizontal slew. | -1 = left; 1 = right |
| 336 | Brake-chute cap. | 0 = closed; 1 = open |

## Additional cited assignments outside the 0–336 index

The A-4E list gives function names but **no value-to-state mappings** for 402, 499, 500, or 501. Do not infer their states from other aircraft's entries.

| Arg(s) | Scope / use |
| --- | --- |
| 370+ | Written per engine by DCS on piston aircraft (370 = engine 1); not used by the AI_Lancaster EDM. |
| 337 | Crew 2 head yaw: AI, and the crew-2 client from its view (stock cockpits name it `CPG_`/`Copilot_HeadTurnAz`). |
| 338–341 | AI wing flex 338 right / 339 left, about 0.25 per g (1 g ≈ 0.23); 340/341 right/left wing torsion = 0.1 × flex. Names: `$DCS_GAME_ROOT/CoreMods/aircraft/Mirage-F1/Mirage-F1.lua`. |
| 399 | Crew 2 head pitch: the crew-2 client writes it from its view. |
| 402 | A-4E huffer. |
| 459, 460 | Crew 1 / crew 2 wounded (stock `PLT_`/`CPG_Wounded`). |
| 407+ | Propeller rotation per engine on ED-style warbird propellers (407 = engine 1): 0..1 = 0..360°. |
| 413+ | Propeller blade angle per engine = pitch / 90° (413 = engine 1), clamped by `prop_pitch_min`/`prop_pitch_max`; the P-47D EDM animates it. DCS writes it on AI_Lancaster too (0.32 cruise, 0.44-0.56 descent idle); the AI_Lancaster EDM does not use it. |
| 457 | P-47D round valve/flap (aircraft-specific). |
| 442 | Bort number: first digit of a three-digit number, last digit of a four-digit number; `digit / 10`, blank `-0.1`. |
| 443–445 | Bort number, up to three digits right-aligned: `digit / 10`, blank `-0.1` (`onboard_num="137"` → `443=0.1`, `444=0.3`, `445=0.7`; four digits: first three). |
| 463–466 | Bort number, up to four digits left-aligned: `digit / 10`, blank `-0.1` (466 reads 0 for shorter numbers). |
| 481, 482 | Every aircraft model, including statics, holds 2.2 / 1.7 from creation; ground units 0. Reserved: keep Actions off them. |
| 500–509, 530–536 | F-16C pilot-model channels (stick, throttle, rudder, brakes, NVG, helmet kit, visor, body shift, mask hose; 500 is also the A-4E air brake below); named list: `$DCS_GAME_ROOT/Mods/aircraft/F-16C/Cockpit/Scripts/mainpanel_init.lua`. |
| 523 | Crew 1 breathing (F-16C `PLT_Breath`): DCS writes a 0..1 triangle wave with a 20 s period from mission time on player and AI aircraft (same value on every aircraft). Do not use it for other animations on aircraft models. |
| 524 | Crew 1 shaking (F-16C `PLT_Shaking`); 0 when parked. |
| 520–551 | Crew-animation channels (salute, catapult, look at watch, panels, seat-2 body/head tilt, take/leave controls); named lists in the `mainpanel_init.lua` of `AH-64D`, `Mi-24P`, `CH-47F`, `FA-18C` under `$DCS_GAME_ROOT/Mods/aircraft/`. |
| 475+ | Propeller speed value per engine written by DCS on piston aircraft (475 = engine 1), not 0..1: AI_Lancaster ~300 at descent idle, 1160-1400 at power. The AI_Lancaster EDM hides the solid blades above 0.1. |
| 499 | A-4E wheel chocks (its list also labels 7 as chocks). |
| 500 | A-4E model air brake. |
| 501 | A-4E RAT (ram air turbine). |
| 540 | Sling-cargo hook state, **not an aircraft-wide convention**: `0` unhooked, `1` hooked. On aircraft: crew 2 breathing, counterpart of 523 (same wave); do not use it for other animations. |
| 541 | Crew 2 shaking. |
