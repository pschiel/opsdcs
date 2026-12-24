---
name: dcs-suspension
description: |
  Load for aircraft landing-gear contact and suspension: EDM wheel collision lines, descriptor gear positions and strokes, the FM suspension table (strut springs, dampers, tires, brakes, castering), EFM steering, anti-skid and suspension feedback, weight on wheels, gear collapse and repair, body ground contact (belly landing, rollover), and stance, bounce or rocking problems.
---

## Model

A wheel touches the ground in two independent systems:

- AI aircraft, statics, a player on the built-in SFM, and initial placement use the aircraft descriptor: `*_gear_pos` (contact point at full extension when `direct_stroke` = 0) and the signed `*_amortizer_*_stroke` offsets (`dcs-aircraft` "Landing gear"); AI helicopters use `lead_stock_*` instead of the stroke offsets (`../dcs-aircraft/references/helicopter.md`).
- A player aircraft with an FM table (EFM) uses the FM `suspension` table: one entry per gear post, mapped by `collision_shell_name` to an EDM `COLLISION_LINE` whose lower end is the contact.
- Each post is a strut spring (preload + factor · compression^rate, faded in over `amortizer_reduce_length`) with compression and rebound dampers, an optional end-stage second spring, and a tire with friction, brake and damage.
- DCS writes each post's draw arguments (`arg_amortizer`, `arg_wheel_rotation`, `arg_wheel_yaw`, `arg_post`, `arg_wheel_damage`); they show motion and damage, not contact.
- An EFM steers, brakes and casters posts through `ED_FM_SUSPENSION_<n>_*` (n = zero-based table position) and gets per-post forces back in `ed_fm_suspension_feedback`.
- Player-EFM weight on wheels reads strut args 1/4/6, gear extended reads 0/3/5, wheel chocks need weight on the arg-6 wheel; over-travel beyond `allowable_hard_contact_length` collapses a leg and lowers its `arg_post`.

Visual stance, physical support and AI stance are separate results. Reference fixture: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/`, a three-contact EFM (`DebugMod`) and the same aircraft on the built-in SFM (`DebugMod-SFM`); its dimensions, arguments, post order and coefficients are fixture values, not defaults.

## EDM contact helpers

- The wheel contact is the lower end of its `COLLISION_LINE` with the gear down, whatever the vertex order. A line extended below the tire bottom raises that side of the aircraft by the extension; keep the lower end at the fully extended tire bottom. The body contact lines and `COLLISION_SHELL` floor stay above tire contact level at full compression; a lower body supports the aircraft instead, producing sinking, bounce, negative spawn AGL, or breakage.
- The EDM strut Action spans the FM stroke (`amortizer_max_length` − `amortizer_min_length`) between arg 0 and 1, because DCS writes `arg_amortizer` = (`amortizer_max_length` − current length) / stroke; with `direct_stroke` = 0, the descriptor `*_amortizer_reversal_stroke` uses the same travel. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Shapes/Sources/build_debug_mod.py` `landing_gear()` (extension, strut, steering and spin Actions; `WHEEL_*` lines and tire shells).
- Retractable gear: parent the wheel line to the gear-extension control, not to the strut control, because the FM strut already models compression along the line. Extended, its lower end is at the tire bottom; folded, the whole line is inside the body, above the body floor. A collapsed leg then lowers the aircraft, and a gear-up landing rests on the body. A static line keeps the aircraft at normal height in both cases while the struts carry its load.
- Parent the tire `COLLISION_SHELL` to the strut control (steered wheel: the steering control). In Blender, parent the line and shell before keying the controls; parenting to a control that is keyed and evaluated folded reverses their poses.
- Gear that swings outboard with strut compression: the line follows the wheel sideways, stays vertical and keeps its lower end at the virtual-ground height (`../dcs-edm/references/collision-gear-cargo.md`).

## Descriptor stance and ground contact

- AI airplanes take their stance and strut args from the descriptor strokes (formulas: `dcs-aircraft` "Landing gear"), AI helicopters from `lead_stock_support`/`lead_stock_main` (`../dcs-aircraft/references/helicopter.md`); the FM `suspension` contacts apply to a player with an FM table.
- Wheels touch the ground for AI airplanes, statics, the player SFM and a player EFM when `*_amortizer_direct_stroke` is 0, `*_gear_pos` y equals the EDM's fully extended tire bottom (the lower end of the wheel `COLLISION_LINE`), `*_amortizer_reversal_stroke` equals the EDM strut travel at strut arg 1, and `-y + normal_weight_stroke` is at least 0.02 m. The tire bottom then sits below the model origin. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/` (`GEAR_GROUND_Z` -0.04 in `build_debug_mod.py`; `debug-mod.lua` y -0.04, reversal -0.35, normal_weight -0.005).

## FM suspension table

Each `suspension` entry is one gear post; fields, units, defaults and official values: `references/stubs/suspension.lua`.

- Strut force with an EFM:

  ```text
  current_length = amortizer_basic_length - contact depth, limited to amortizer_min_length..amortizer_max_length
                   (contact depth: how far the line's lower end is below the surface, along the line; 0 in the air)
  fade         = min(1, (amortizer_max_length - current_length) / amortizer_reduce_length)
  compression  = amortizer_basic_length - current_length
  spring_force = fade * (amortizer_static_force
                         + amortizer_spring_force_factor * compression ^ amortizer_spring_force_factor_rate)
  damper_force = damper factor * strut speed, against the motion
  ```

  The fade counts from full extension (`amortizer_max_length`) and also scales the preload. Keep `amortizer_basic_length` = `amortizer_max_length` (the default). With a shorter basic length, the strut stays at that length in the air: `arg_amortizer` shows (max − basic) / stroke, and the post pushes with fade × `amortizer_static_force` without ground contact, which can throw the aircraft into the air. With a longer basic length, the first (basic − max) of contact depth carries no load. Without a second spring and with default damper smoothing, shifting min, max and basic by the same amount does not change the strut force formula. With `amortizer_reduce_length` above the settled compression, force is lower than the plain spring term and the aircraft sits lower; near zero (0.01) the fade is a short ramp (where the strut rests: resting-compression rule below). `amortizer_spring_force_factor` is in N/m when `rate = 1`. The dampers are linear in strut speed (N*s/m): `amortizer_direct_damper_force_factor` while compressing, scaled by the smoothing ramp (stub), and `amortizer_back_damper_force_factor` while extending. Both skip a step that follows one where the strut carried no force, so the first contact step at full extension is undamped. With both damper factors 0, `acting_force` equals the spring force also while the strut moves.
- A `COLLISION_LINE` ending at the tire bottom sinks into the surface by the strut's static compression. On the thin Supercarrier jet blast deflector plates the player contact is then lost and the gear falls through the deck; AI aircraft are unaffected. Keep static compression near zero: `amortizer_static_force` above each wheel's static load and `amortizer_reduce_length` = 0.01. With `amortizer_basic_length` = `amortizer_max_length` (the default) and `amortizer_static_force` above the wheel load, the strut always rests within `amortizer_reduce_length`; when the spring term there is also small against `amortizer_static_force`, it rests at (`amortizer_max_length` − length) ≈ `amortizer_reduce_length` × load / `amortizer_static_force`.
- Steered wheel: the EFM returns the wheel angle through `ED_FM_SUSPENSION_<n>_WHEEL_YAW`; `filter_yaw` smooths it, `yaw_limit` bounds the physical wheel angle, and DCS draws it on `arg_wheel_yaw` (default arg 2 on post 0) as yaw / `wheel_steering_angle_max` (rad), or yaw / atan(`tand_gear_max`) when the descriptor has no `wheel_steering_angle_max`; the value is not clamped (it exceeds ±1 past that angle) and `yaw_limit` does not scale it. Set the field to the EDM steering angle at arg ±1.
- Castering wheel: `self_attitude = true`, or the EFM returns 1 for `ED_FM_SUSPENSION_<n>_WHEEL_SELF_ATTITUDE`; DCS draws its actual angle on `arg_wheel_yaw`, scaled as for a steered wheel; the swivel keys (stub) act in both cases. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/aircraft.cpp` (`DEBUG_MOD_NOSE_CASTER`).
- Wheel damage: give every post its own `damage_element` (the wheel's aircraft `Damage` cell). Posts without it share one element: damage to one wheel damages every post, and each damaged contact point moves up about 0.15 m, so the wheels sink into the ground. `wheel_damage_speedX`/`wheel_damage_delta_speedX` set overspeed damage. FM `arg_wheel_damage` and the aircraft `Damage` cell `args` of the post's `damage_element` are separate writers; both receive the wheel damage value. An omitted `arg_wheel_damage` defaults to 134 + post index and overwrites any `Damage` cell argument with the same number every frame; set it explicitly to the wheel cell's argument, or to an argument that nothing else uses. **Never use -1: DCS crashes when the mission ends.** `arg_post` and `arg_wheel_yaw` can be -1.
- Several systems write the gear argument channels (AI and SFM write gear 0–6 every frame): owner per argument in `dcs-edm` "Who writes an argument in DCS".

## Body contact

- Name each body `COLLISION_LINE` after a damage cell (`../dcs-aircraft/references/damage.md`). DCS keeps one ground contact per cell: when all body lines share one cell, the body rests on a single point, tips, sinks into the ground and keeps rocking. Use a separate cell for each corner that has to carry weight. Keep corners in different cells more than 1 m apart: closer contacts can replace each other, and the body keeps rocking.
- Cover the roof corners too, so an overturned aircraft rests on them. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Shapes/Sources/build_debug_mod.py` `BODY_LINES` (the 12 body box edges split at their middles into four cells), with the cells in `debug-mod.lua` `Damage`.
- Keep folded wheel lines and the stowed `HOOK` line above the body floor. A retracted post still pushes when its line reaches the ground, and a hook line below the floor takes the belly impact first. Example: `tail_hook()` in the same script raises only the hook's line while it is stowed.

## Hard contact and gear collapse

- The strut has no end stop. On the first step past `amortizer_min_length` the post pushes with the spring force at `min_length`, then its spring force no longer grows with depth; `struct_compression` stays 1. When that force is below the post's load, the aircraft sinks until the body contact lines touch. Size stroke, spring and dampers so the hardest landing stops within the stroke.
- Over-travel beyond `allowable_hard_contact_length` collapses that leg, also on a nearly vertical touchdown without ground speed (helicopter), from 3 s after spawn: DCS sets the post's `arg_post` (default by table position: post 0 → `0`, 1 → `5`, 2 → `3`) to 1 − excess / (`amortizer_max_length` − `amortizer_min_length`), never below 0, overriding the EFM's writes to that arg, and keeps the largest excess until a ground-crew repair. The collapsed leg's `arg_post` stays frozen and ignores `GEAR_POST_STATE`: a gear cycle moves only the undamaged legs. An immortal unit takes no damage, so its gear does not collapse. Sink rate sets no fixed limit: set `allowable_hard_contact_length` to the over-travel the gear should survive; mass, stroke, spring and dampers decide which sink rate reaches it.
- A collapsed post keeps supporting the aircraft at its `COLLISION_LINE`. While the struts carry its load, a static line keeps it at normal height with the gear drawn retracted; a line on the gear-extension control follows `arg_post` and lowers the aircraft. The collapse itself changes neither unit life nor `integrity_factor` and sends no `ed_fm_on_damage`; a body impact damages its own cells. `LoGetMechInfo().gear.value` is the mean of args 0, 3 and 5.
- Ground-crew "Request Repair" needs the engines shut down and the aircraft at rest, and the crew must hear the request (open canopy or intercom wire: `dcs-aircraft`). About 3 minutes later DCS levels the aircraft and raises it to about 0.5 m above its normal standing height, also from its belly, so the extended gear has room. About 10 s after the lift starts it resets every post (`arg_post` back to the gear-post state) and the damaged cells (`ed_fm_on_damage` with integrity 1) and calls `ed_fm_repair`; about 10 s later it lowers the aircraft within a few seconds. DCS does not extend an EFM's retracted gear: set it fully down in `ed_fm_repair` (no travel animation needed), otherwise the aircraft is lowered back onto its belly.

## EFM control and feedback

- In `ed_fm_get_param(unsigned index)`, `ED_FM_SUSPENSION_<n>_*` indexes request a post's relative brake moment, gear-post state, up/down locks, wheel yaw, or self-attitude. `ED_FM_SUSPENSION_<n>_RELATIVE_BRAKE_MOMENT` selects the braked posts and the brake level (torque capacity: `wheel_brake_moment_max`). `<n>` is the zero-based position in the `suspension` table; keep each helper name and animation argument paired with its wheel when reordering posts. `GEAR_POST_STATE` drives the `arg_post` of an undamaged post and does not switch its contact off: the post supports the aircraft wherever its `COLLISION_LINE` is, so with a static line a gear-up landing rolls on undrawn wheels. DCS anti-skid acts only on posts with `anti_skid_installed = true` while the EFM returns a positive `ED_FM_ANTI_SKID_ENABLE`; either alone leaves the wheels free to lock. Active anti-skid holds braked wheels at 0.7–0.85 slip (1 − rim speed / ground speed; higher the further the brake moment exceeds the lock limit): it prevents lock but does not shorten the stop. Example of per-post brakes, steering, caster mode and the anti-skid switch: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/aircraft.cpp`.
- `ed_fm_suspension_feedback(int idx, const ed_fm_suspension_info *info)` supplies suspension state to an EFM. `idx` is the zero-based suspension-table position. `acting_force` is in newtons and `acting_force_point` in metres, both in body axes; the point is where the force is applied, and it keeps its position and jumps to the wheel's ground contact once that is more than 0.15 m away. `struct_compression` is `0..1` and equals the `arg_amortizer` value. `integrity_factor` and `wheel_speed_X` are also supplied; `integrity_factor` reads 0 undamaged.
- With `amortizer_basic_length` >= `amortizer_max_length`, count physical contacts from nonzero `acting_force`, not from draw arguments (with a shorter basic length the force can be nonzero in the air). Distinguish wheel contact from wheel support. At a ramp edge, a fully compressed post can report a backward `acting_force` with no upward component. To measure support, project the body-axis force onto world up. Neither `struct_compression == 1` nor a nonzero force magnitude alone establishes that the wheel is carrying weight.
- `arg_wheel_rotation` is a visual spin arg, and AI aircraft write one shared value to all main-wheel spin args (`../dcs-edm/references/aircraft-exterior-arguments.md`). `wheel_speed_X` follows ground speed also on a locked wheel; detect lock from the `arg_wheel_rotation` draw argument, which stops changing. SSE `getDrawArgumentValue` returns a new wheel value only once per rendered frame; average slip over 0.1 s or longer.

## Weight on wheels and wheel chocks

- A player EFM aircraft has weight on a wheel when that strut's draw arg exceeds 0.1 or `(direct_stroke - normal_weight_stroke) / (direct_stroke - reversal_stroke)` of its descriptor gear: nose strut arg 1, main strut args 4 and 6. Gear counts as extended when args 0, 3 and 5 exceed 0.9. Ground crew wheel chocks need weight on the strut-arg-6 (left main) wheel and otherwise answer "unable to comply". With near-zero static compression (Supercarrier bullet under "FM suspension table") the resting strut arg is the resting compression / strut stroke; set `normal_weight_stroke` so its threshold sits below that arg (example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua`, -0.005).

## Tuning

- Order: descriptor gear locations and strokes, FM strut lengths and tire radius, preload and spring response over light to heavy weights, then rolling friction, damping, other friction, brakes and anti-skid.
- Several EDM Actions on one argument do not create independent contacts; a visual stance match does not validate force or contact count.
- A very high `wheel_roll_friction_factor` used instead of brakes in a thrust-driven test resists backward at ground level and creates a pitch moment of about force × COM height, which can overload the nose suspension.
- Main-gear wheel load and brake force follow the nose-gear lateral offset: a nose post at body z `d` shifts `nose_load * d / main_track` between the mains, and the heavier main brakes harder and yaws the aircraft toward its side. Keep a conventional nose post on the centreline.
- For a tall independently sprung rig, compare `sum(k_i * lateral_offset_i^2)` for roll and `sum(k_i * longitudinal_offset_i^2)` for pitch with `weight * COM_height` (both per radian). `k_i` is each post's stiffness at its resting point (`dF/dc`; inside the fade length with `basic_length` = `max_length` about (`amortizer_static_force` + (rate + 1) · factor · c^rate) / `amortizer_reduce_length`), offsets count from the centre of stiffness (where `sum(k_i * offset_i) = 0`), and `COM_height` is above the contact plane. Spring stiffness below that gravity overturning slope allows small attitude perturbations to grow; separate that geometry/load-distribution issue from damping and solver transients.

## Telemetry

- To find what a suspension change affects, fly the same hands-off air-start landing before and after it and compare the force logs; the first different row shows when the change takes effect. Mission: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Missions/QuickStart/Debug Mod - Caucasus - Idle Throttle Landing.miz`.
- `LoGetMechInfo().gear` rods are draw args `1` (nose), `6` (left) and `4` (right), whichever system writes them (`ExportMechGear` in `../dcs-export/references/stubs/export.lua`); they do not enumerate the contacts of a multi-contact FM.
- `LoGetAircraftDrawArgumentValue(arg)` reads strut, extension and spin args; an arg that changes while the rendered part stands still points to the EDM Action or its export, not the suspension.
- Any aircraft, also third-party and SFM: `../dcs-export/examples/gear-suspension-csv/gear-suspension-csv.lua`, `dofile`d from Saved Games `Scripts/Export.lua` (active from the next mission start), writes gear status and value, strut rods, wheel brakes, AGL, vertical velocity and acceleration every frame to `Logs/gear_suspension_export.csv`.
- Cockpit view of one aircraft: the cockpit device `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/Systems/Suspension_Telemetry.lua` (an `avLuaDevice` in `device_init.lua`, local player only, no `Export.lua`) writes attitude, accelerations, weight on wheels, controls, and per wheel the extension, strut, compression and spin args every 0.02 s to `Logs/<type>-suspension-<time>.csv`; the debug mod's center display shows them on page 12 "SUSPENSION".
- Physical contacts of an EFM: the debug mod's EFM (`EFM/src/aircraft.cpp`) writes the mass state and `ed_fm_suspension_feedback` per contact at 20 Hz to `Logs/debug-mod-efm-forces-<time>.csv`; the user environment variable `DEBUG_MOD_FORCE_LOG_INTERVAL` (seconds, `0` = every step) sets the rate; the EFM reads it at each aircraft start from the environment DCS got at launch (`../dcs/references/dcs-control.md`).

## Where

- Fixture files under `$OPSDCS_ROOT/Mods/aircraft/debug-mod/`: `FM/config.lua` (EFM contacts), `debug-mod.lua` (descriptor gear), `variants.lua` (`DebugMod-SFM`).
- Installed suspension configurations, found by field:

```text
rg -l -g '*.lua' 'collision_shell_name|amortizer_spring_force_factor' "$DCS_GAME_ROOT/Mods/aircraft" "$DCS_GAME_ROOT/CoreMods/aircraft" "$USERPROFILE/Saved Games/DCS/Mods/aircraft"
```

## Routing

- Descriptor gear fields and AI stance: `dcs-aircraft`. Collision helpers, gear animation, argument owners: `dcs-edm`. EFM callbacks and lifecycle: `dcs-fm`. Flyable loading: `dcs-flyable`. Export telemetry: `dcs-export`. Native EFM code: `dcs-cpp`.
