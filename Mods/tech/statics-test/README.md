# Statics Test

Rudimentary but working static objects, each a small example of one kind of static: drivable road surfaces,
objects placed on water, heliports and hardened shelters. Simple models built from Blender scripts, meant
for testing collision, placement and weapon effects.

## Statics

Mission Editor: Static objects → Fortifications (the two heliports: → Heliports), all named
**[ops] Statics Test …**.

| Static | What |
| --- | --- |
| Road, Road Loop, Ski Jump | drivable surfaces with collision, following the terrain slope |
| Offshore | platform placed on water |
| Offshore Heliport | oil-platform heliport with one pad |
| Invisible Oilrig | heliport with four places and no visible model |
| Bunker, Bunker Concrete, Shelter, Shelter (6 m roof) | hardened shelters around a 32 x 24 x 8 m space (two fighters) |

## Ground units

**Not statics:** Mission Editor: Ground units → Fortification.

| Unit | What |
| --- | --- |
| Stock Shelter (unit) | the stock DCS shelter as a ground unit: DCS draws statics with all model arguments at 0, a ground unit drives them, so here the alarm state opens and closes the door |
| Stock Shelter (unit, 0.5 m armour) | the same with 0.5 m armour, to compare weapon effects |

## Scripts

`Scripts/strike_test.lua` is a mission-script harness for weapon effects: it lines up targets on the
Kobuleti runway, attacks them with one aircraft per lane and reports the average damage per round. The other
scripts in `Scripts/` are test series for it; the camera script sets a view of the lanes.

## Notes

- Model builds: `Shapes/Sources/`.
