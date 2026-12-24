# Aircraft SFM (`SFM_Data`)

## Aerodynamic model

`aerodynamics.table_data` rows are `Mach, Cx0, Cya, B2, B4, Omxmax, Aldop, Cymax`, linearly interpolated by Mach.

- Lift: `Cy0` (zero-AoA lift/normal-force coefficient), `Cya` (lift/normal-force slope per degree of AoA) and `cy_flap` (lift increment at full flaps) affect lift/normal force, limited by `Cymax` (maximum lift/normal-force coefficient). In the linear range, `L = 0.5·ρ·V²·wing_area·(Cy0 + Cya·AoA°)`.
- Drag: `Cx = Cx0 + B2·Cy² + B4·Cy⁴ + cx_gear·gear + cx_flap·flap + cx_brk·brake`, plus `0.92·dcx_eng·engines_count` for a player whose engine has no fuel. `Cx0` is the zero-lift/profile drag coefficient; `B2`/`B4` shape drag as lift rises; `cx_gear`, `cx_flap`, `cx_brk` are the increments at full deployment, scaled by gear (arg 0), flap (arg 9) and speed-brake (arg 21) position.
- Pitch: `Mzalfa` is pitch stiffness (higher = faster AoA response to stick); `Mzalfadt` is pitch damping (lower = AoA overshoot and oscillation); `kjz` is the player pitch-response gain, multiplied by dynamic pressure. Lower `kjz` slows the AoA build-up and adds overshoot: at 150 m/s, 1000 m, a pitch step reaches 90% in 0.76 s with 0.01 and 1.75 s with 0.0001 (overshoot 10.7° → 13°). Typical values (0.001 and up) settle too fast for the difference to show.
- AoA limit: `Aldop` is the player AoA at full aft stick, in degrees. AI lift is not limited by it.
- Roll: `Omxmax` is the maximum roll rate in rad/s, reached at full roll stick; higher `kjx` builds roll rate up faster toward it.
- Side force: `n_z = Czbe · min(β°, 15) · q · wing_area / (m·g)`; negative `Czbe` opposes sideslip.
- Thrust acts along the body axis.
- Speed brake: the player's position comes from the FM DLL. With a nil FM, commands 147 (on), 148 (off) and 73 (toggle) don't move it, so `cx_brk` has no effect for that player. A cockpit Lua device can still animate args 21/182, visually only.

## Engine data

- Legacy `engine.table_data` rows are `Mach, Pmax, Pfor`, with thrust in newtons. Non-afterburning examples can omit `Pfor`.
- A player with a selected FM provider gets propulsion from that provider instead of `SFM_Data.engine`.
- `Nmg`, `MinRUD`, `MaksRUD`, and `ForsRUD` configure idle and normalized throttle regions.
- Engine path, identical for player and AI:

  | | Legacy (`table_data` only) | `extended` present |
  | --- | --- | --- |
  | Thrust | `Pmax`, afterburner `Pfor` | `thrust_max`, `thrust_afterburner` |
  | Fuel | built-in TSFC: dry ≈ 0.8 + 0.35·M kg/kgf/h at low altitude, ~6% lower at 6 km; afterburner ≈ 2.0 | `TSFC_max * thrust_kgf / 3600` kg/s, times `TSFC_throttle_responce` |
  | RPM | without afterburner `Nmg + (100 - Nmg)·throttle`; with `has_afteburner`: `Nmg + (100 - Nmg)·throttle / MaksRUD` up to 100 at `MaksRUD`, 100 until `ForsRUD`, then linear to 110 at full throttle | `rpm_throttle_responce` when set |
  | Thrust vs RPM | ~`((RPM - Nmg) / (100 - Nmg))^2` | `thrust_rpm_responce` when set |
  | RPM spool-up | RPM 20 to 90 in ~3.5 s | `rpm_acceleration_time_factor` when set |
  | RPM spool-down | RPM 99 to 30 in ~3.5 s | `rpm_deceleration_time_factor` when set |

- Legacy path: dry thrust = `max(Pmax − dpdh_m·H_km, 0)`, afterburner thrust = `max(Pfor − dpdh_f·H_km, 1.3 × dry thrust)`, with `H_km` up to 11; above 11 km both scale with `ρ / ρ(11 km)`. Player and AI. The `extended` tables have no altitude scaling beyond their own `H` axis.
- AI fuel burn follows the engine tables only on a route. A no-task AI that does not land circles and drains a fixed rate to 10% fuel, then returns.
- `Nominal_RPM` is the shaft speed at 100% RPM in rev/min; it sets the spin rate of engine-rotation args 324–331: `RPM% / 100 × Nominal_RPM / 60` rev/s. For a player's piston EFM, other clients also use it for the engine sound and stack fire (`../../dcs-aircraft/references/effects.md`).
- Engine `type` (overrides `typeng`): `"Piston"`, `"Radial"`, `"Inline"` and `typeng = 2` run the piston model for player and AI: power and fuel come from the piston fields, and `table_data` thrust is ignored. All other types, including `"TurboProp"`, use the thrust tables and ignore the piston fields; `has_afteburner` plus throttle above `ForsRUD` lights the afterburner with any of them. An unknown `type` string logs `Can not decipher engine type`. A piston type without piston engine data puts the AI at a NaN position.
- `LoGetEngineInfo()` reports RPM 100% at full throttle for piston types regardless of engine power.
- `k_adiab_1` sets supercharger boost below the stage switch (~4.5 km), `k_adiab_2` above it; each acts only in its own band. `k_adiab_2 = 0` removes stage 2.
- More boost gives the engine more air where the air is thin, but costs power where it already gets enough: raising a `k_adiab` value moves power to higher altitude, lowering it costs power.
- The best `k_adiab` value depends on the other piston fields. Start from 0.0379 / 0.0562 (P-51D family); installed descriptors use 0.006–0.038 / 0–0.056.
- `k_after_cool = 0` replaces both `k_adiab` values with built-in ones; set it above 0 (the Mosquito uses 0.001) to use the Lua values.
- Propeller governor (`k_reg`, `k_vel`, `k_boost`, `k_cfug`, `k_piston`, `P_oil`; switching values in the stub): all switch to the same alternate state. The blade angle (args 413+) stays fixed, within `prop_pitch_min`/`prop_pitch_max`, instead of following power; the angle itself does not change performance. Fuel use is much higher at the same speed; climb is faster low down (Lancaster) or slower above 5 km (P-51D family). Near the thresholds the switch applies only in some flight phases.
- Worked SFM fixture: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua` `SFM_Data`, flown as `DebugMod-SFM`.

## Piston engine overheating (AI)

- AI piston engines overheat only when the descriptor has `XRayShape`. The only visible sign is unit life dropping by 1; engine 1 then stops and the AI aborts its mission. With one engine DCS fires `S_EVENT_ENGINE_SHUTDOWN`; with several, no event.
- Engine type selects the behaviour:

  | Engine type | Overheats |
  | --- | --- |
  | `"Piston"`, `"Inline"` | at any `engines_count`; heat grows with `engines_count` and with power per engine |
  | `"Radial"`, or no `type` with `typeng = 2` | only with `engines_count = 1` |

- With `"Piston"`/`"Inline"`, stock-power Merlins at full power: 1 or 2 engines run indefinitely; 4 engines (AI_Lancaster) overheat about 20 s into a full-power climb.
- For 3+ engine piston aircraft use `typeng = 2` without `type` (or `"Radial"`): full power, no overheating. Lowering power instead (`Nu_1`, `Nu_2`, `N_fr_0`, smaller `D_prop`) prevents it only at about 60% of the climb rate.
- Fields that raise power per engine (`Displ`, `Nu_0`, `Nu_1`) bring the overheat earlier; `Nu_2` and `N_fr_0` delay it by costing power.
