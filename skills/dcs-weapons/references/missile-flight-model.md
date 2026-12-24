# Guided-weapon flight models

Field types and units: `stubs/weapons.lua`. Loadable structures (values are not tuning defaults): `../examples/weapon-fm-config.lua`. Keep a donor's units, arrays and orientation fields together. The three families have different fields.

| Family | Recognize by |
| --- | --- |
| Classic `fm` | `cx_coeff`, `I`; often `Sw`, `dCydA` |
| Extended-fin `fm` | `S`, `Ix`/`Iy`/`Iz`, Mach tables `Cx0` ... `A2trim` |
| Positional `ModelData` | array starting with `58` |

Classic guided families often use `Sw`, extended fins use `S`; some rockets and bombs use neither. Stock missiles do not use the aircraft field `wing_span`. Some families mix forms: `AGM_84H` (`AircraftWeaponPack/cruise_missiles.lua`) has `cx_coeff` and a `Cx0` Mach table.

## Classic `fm`

- `mass`, `caliber`, `L` (reference length), `I` (transverse inertia) and sometimes `I_x` describe the body. Donor values are not always measured.
- `cx_coeff`: five-slot axial-drag curve. Slot 5 affects drag; the complete slot meaning is unknown. Keep the whole array.
- Only in some guided families: `Sw` (reference area), `dCydA` (normal-force slope per degree), `A` (polar/induced-drag coupling), `maxAoa`, `finsTau`.
- `Ma` (moment from angle of attack), `Mw` (moment from angular rate), their axis variants, `lockRoll` and the wind fields differ per scheme. Exact formulas are unknown; do not treat them as physical derivatives. Stock comments describe `wind_time` and `wind_sigma` as dispersion (time of action, standard deviation).

## Extended-fin `fm`

- `S` is the aerodynamic reference area (often frontal area). `L` is the moment reference length (often the caliber, not the missile length). `Ix` is roll inertia, `Iy` and `Iz` are transverse.
- All coefficient arrays share one Mach grid: Lua sample `i` is Mach `(i - 1) * table_scale`.
- `table_degree_values = 1` means the tables use degrees:

| Fields | Factor |
| --- | --- |
| `Cya`, `Cza`, `Mya`, `Mza`, `Myw`, `Mzw` | `180/pi` |
| `K1`, `K2` | `(180/pi)^2` |
| `A1trim`, `A2trim` | `pi/180` |
| `Cx0`, `CxB` | none |

| Fields | Effect |
| --- | --- |
| `Cx0` | baseline **body-axis** axial force; not the total drag along the velocity |
| `CxB` | reduces axial force while the motor burns; not a drag-polar term |
| `K1` | axial force from fin deflection squared |
| `K2` | couples fin deflection with body incidence |
| `Cya`, `Cza` | transverse-force slopes |
| `Mya`, `Mza` | static transverse-moment slopes; the sign alone does not show stability without the coordinate convention |
| `Myw`, `Mzw` | damping from angular rate |
| `Mxd`, `Mxw` | roll command, roll-rate damping |
| `A1trim`, `A2trim` | body incidence that full fin command can trim; **not** fin-angle limits |
| `tail_first` | control-sign layout |
| `rotated_fins_inp` | fin-axis input mixing |

- Three different fin scales: FM `delta_max` normalizes the fin position, actuator `max_delta` limits the reached angle, autopilot `fins_limit` limits the commanded angle.
- Copy `draw_fins_conv`, `model_roll`, `fins_part_val`, `fins_stall` and `wing_lift_factor` from a donor with the same orientation; some of their exact roles are unknown. The conversion of body forces to other axes is untested.

## Electromechanical actuator

- Follows the commanded fin position: `Tf` lead time constant, `D` forward gain (not damping ratio), `T1`/`T2` lag time constants, `max_omega` rate limit (rad/s), `max_delta` angle limit (rad), `sim_count` integration steps per update.
- `fin_stall` options include holding the previous output and zero output.
- Tune the rate and angle limits together with the FM fin normalization.

## Positional `ModelData`

All active stock arrays have this layout: slot 0 = `58` (number of values that follow), then slots 1-58. In Lua, slot `n` is `ModelData[n + 1]`. Most stock comments agree; when they differ, the table follows the majority. A named `fm` does not replace the array. When a missile has both, which values the simulation uses depends on the scheme. AIM-120B: drag from `fm` (`Cx0`), not thrust from `ModelData`. Other schemes and slots are unknown.

| Slot | Meaning |
| --- | --- |
| 1 | characteristic area |
| 2-6 | Cx: subsonic level, transonic peak height, steepness before the peak, supersonic level, steepness after the peak |
| 7 | polar coefficient (proportional to `sqrt(M^2 - 1)`) |
| 8-10 | Cy: subsonic level, supersonic level, steepness after the transonic peak |
| 11 | maximum trimmed angle of attack, rad |
| 12 | turn rate from gas vanes; "Alfa_max by thrust vectoring" in some files |
| 13-19 | stage times, s: start, `t_b`, accel, march, inertial, break, end |
| 20-26 | fuel flow per stage, kg/s |
| 27-33 | thrust per stage, N |
| 34 | self-destruct timer, s |
| 35 | power supply time, s |
| 36 | absolute self-destruct altitude, m; one R-27 array: distance to the surface at which the radio fuze triggers |
| 37 | control delay after launch, s |
| 38 | loft when the target range at launch is above this, m |
| 39 | loft ends and pure proportional navigation starts at this target range, m. Comments say at least slot 38, but stock values are on both sides: AIM-120 25000/15000, AIM-7 5000/15000. Two arrays in `Matra_A2A.lua` swap the labels of 38 and 39 |
| 40 | sine of the loft climb angle |
| 41 | longitudinal acceleration that arms the fuze |
| 42 | ejection speed (catapult, ejector charge) |
| 43-45 | autopilot: second-order filter K0, K1, control bandwidth |
| 46-58 | launch range data for the sight, below; all `0` in some SAMs |

| Slot | Launch range data |
| --- | --- |
| 46 | change of range with launcher speed at 1 km, head-on |
| 47 | change of range with target speed at 1 km, tail chase |
| 48 | change of slot 47 with altitude |
| 49, 50 | range at 5000 m and 900 km/h, m: head-on (180 deg), tail chase (0 deg) |
| 51, 52 | the same at 10000 m |
| 53, 54 | the same at 1000 m |
| 55 | backward offset of the rear point of the reachable zone |
| 56 | guaranteed share of the head-on range at 1 km |
| 57 | change of slot 56 with altitude |
| 58 | change of the curve slopes (upper and lower hemisphere) with launcher altitude |

Some arrays have other labels; follow the donor's comments:

- 54 (three arrays in `R3_family.lua`, `aim9_family.lua`): less range when the launcher's velocity is off the line of sight.
- 55-57 (four arrays, also in a `Weapons.lua`): range slope downward (55) and upward (56), angle where the two slopes meet (57).

Commented examples: `$DCS_GAME_ROOT/CoreMods/aircraft/AircraftWeaponPack/aim120_family.lua`, `r27_family.lua`.
