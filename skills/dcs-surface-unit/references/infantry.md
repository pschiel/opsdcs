# Infantry units

Example: `$OPSDCS_ROOT/Mods/tech/infantry-dog/Database/infantry_dog.lua` (templates, gait, launcher, ammunition). Same template chain as stock, CH and Massun92 infantry:

```lua
GT = {}
GT.animation = {}
GT_t.ws = 0
set_recursive_metatable(GT, GT_t.generic_human)
set_recursive_metatable(GT.chassis, GT_t.CH_t.HUMAN)
set_recursive_metatable(GT.animation, GT_t.CH_t.HUMAN_ANIMATION)
GT.sensor = {}
set_recursive_metatable(GT.sensor, GT_t.SN_visual)
GT.mobile = true
GT.attribute = {wsType_Ground, wsType_Tank, wsType_Gun, WSTYPE_PLACEHOLDER,
    "Infantry", "New infantry", "Skeleton_type_A"}
GT.category = "Infantry"
```

- The unit EDM needs a `COLLISION_SHELL`. Without it rounds pass through the unit: no `S_EVENT_HIT`, no kill.

## Model arguments

Defaults of `GT_t.CH_t.HUMAN_ANIMATION` and `GT_t.generic_human.animation_arguments`; phases are argument values:

| Use | Arg | Phases |
| --- | --- | --- |
| walk | 5 | start 0..0.05, cycle 0.05..0.15 (1.3 m), stop 0.15..0.206, to_run 0.213..0.286 |
| run (`human_argument`) | 7 | start 0..0.043, cycle 0.043..0.113 (2.3 m), stop 0.113..0.2, to_walk 0.214..0.285 |
| run (`bot_argument`) | 6 | same phases as arg 7 |
| knee | 4 | down 0..0.05 (0.6 s), up 0.117..0.167 (0.8 s) |
| dead | 8 | 0..0.25 over 2.5 s |
| breath | 15 | 0..1 over 10 s |
| idle | 16 | left_right 0..0.5, to_left 0.5..0.77, to_right 0.77..1 |
| infantry_first_step | 2 | |
| alarm_state | 3 | |
| aim azimuth / elevation | 0 / 1 | `GT.WS[n].drawArgument1/2` |
| fire | 23 | `LN.fireAnimationArgument` |

- Infantry runs use argument 6 for the bot path and 7 for the human path: animate both when the model serves both.

## Gait

- `animation.walk`: `argument`, and for each of `start`, `cycle`, `stop`, `to_run` the fields `<phase>_begin`, `<phase>_end`, `<phase>_distance`. `animation.run`: `bot_argument` and `human_argument` instead of `argument`, and `to_walk` instead of `to_run`.
- `cycle_distance` is the metres travelled per gait cycle: cycles per second = speed (m/s) / `cycle_distance`. Tune it until the planted foot stays in place. `to_run_distance` and `to_walk_distance` set the travel during the transitions.
- There is no field for the speed at which walking changes to running.
- Chassis (`GT_t.CH_t.HUMAN`): movement `max_road_velocity`, `max_acceleration`, `rotation_speed`, `min_turn_radius`, `max_slope`, `max_vert_obstacle`, `fordingDepth`, `engine_power`; body and ground contact `mass`, `length`, `width`, `r_max`, `life`, `human_figure`, `armour_thickness`, `gear_type`, `X/Y/Z_gear_1`, `X/Y/Z_gear_2`.

## Weapons

- `GT_t.LN_t` launchers (`carabine_M4`, `AK74`, `M4A1`, `machinegun_M249`, `machinegun_MG3`, ...) contain only gameplay data. The rifle mesh is part of the unit EDM.
- Station pivot: `GT.WS[n].center = "POINT_TOWER"` (EDM connector) or `GT.WS[n].pos = {x, y, z}`. Muzzle: `LN.BR[1] = {connector_name = "POINT_GUN"}` or `LN.BR[1] = {pos = {x, y, z}}`.
- More magazines: `for i = 2, n do LN.PL[i] = {}; set_recursive_metatable(LN.PL[i], LN.PL[1]) end`.
- `GT.WS[n].canSetTacticalDir = true` is required: without it, only units whose azimuth arc already covers a detected target fire.
