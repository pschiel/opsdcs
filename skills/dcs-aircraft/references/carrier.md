# Carrier operations

- AI catapult launch requires `mechanimations.LaunchBar` and `mechanimations.FoldableWings`. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua`.
- Player catapult launch on the Supercarrier with an EFM:
  - The EDM needs a `CONNECTOR` named `launch_bar_point` at the nose gear; without it the shuttle never hooks up and DCS sends no catapult event.
  - Exterior arg 85 at 1 lowers the launch bar for the deck crew hookup; DCS holds arg 85 while the bar is seated in the shuttle.
  - DCS pushes `ED_FM_EVENT_CARRIER_CATAPULT` with `event_params[0] = 1` when the aircraft is on the catapult; the EFM answers from `ed_fm_pop_simulation_event` with `event_params[0] = 0` (not ready), then `1` (ready) at launch power.
  - The deck crew waits for running engines at "Awaiting engine startup" before taxi, and for full power at catapult run-up before "Awaiting salute gesture"; every engine reports throttle-following `ED_FM_ENGINE_<n>_CORE_RPM`, `_CORE_RELATED_RPM`, `_CORE_THRUST` and `_CORE_RELATED_THRUST`.
  - Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/aircraft.cpp`.
- Player arrested landing with an EFM:
  - The EDM needs a `CONNECTOR` named `hook_point` at the hook tip and a `COLLISION_LINE` named `HOOK` from the hook pivot to the tip, both animated on exterior arg 25. Stowed, keep the line above the body floor (`dcs-suspension` "Body contact"). Lowered, the tip sits behind the main wheels just below deck level.
  - `HOOK` is damage cell 98 (`damage_cells["HOOK"]`); add `[98]` to the aircraft `Damage` table.
  - `iCommandPlaneHook` (69, LAlt+G on the Su-33) reaches `ed_fm_set_command`; the EFM writes arg 25 in `ed_fm_set_draw_args_v2`. `net_animation = { 25 }` shows the hook on other clients.
  - Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Shapes/Sources/build_debug_mod.py` (`tail_hook()`) and `EFM/src/aircraft.cpp`.
- Deck crew salute: `iCommandPilotGestureSalute` (238), default LCtrl+LShift+LAlt+S. Mod input profiles do not inherit it; add it to the mod's keyboard and joystick `default.lua`. At taxi start the crew needs two salute commands at least one frame apart; the first switches the message to "Awaiting salute gesture".
- `mechanimations.Crewman0Gestures` animates the pilot salute and is optional for the deck crew sequence. DCS runs `GestureSaluteTaxi` on each taxi-start salute, `GestureSaluteLeft` on the launch salute and `GestureSaluteTakeOffFinalize` after the launch. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua`.
