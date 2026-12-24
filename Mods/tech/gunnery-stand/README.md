# Gunnery Stand

Ground guns for testing damage models. A tester sits in the gun through Combined Arms and hits an exact
spot on a target aircraft or vehicle (a damage cell, an X-ray part, a breakoff point), without depending on
AI gunners or air combat. Scripts aim and fire the gun automatically and report each hit.

Single player only. Needs Combined Arms; the scripts also need the opsdcs-api hook.

## Units

Mission Editor: Ground units → Air Defence → **[ops] Gunnery Stand …**. All share one simple turret model
whose sight sits on the barrel axis, so the gunner view looks along the trajectory.

| Unit | Gun |
| --- | --- |
| `GunneryStand-Flak18` | 88 mm Flak 18, HE impact fuze |
| `GunneryStand-KS19` | 100 mm KS-19, HE |
| `GunneryStand-KS19AP` | 100 mm KS-19, AP |
| `GunneryStand-S60` | 57 mm S-60, HE-T |
| `GunneryStand-M2` | 12.7 mm M2 |

## Scripts

`Scripts/gunnery.py` controls a running single-player mission. Body points are metres in the target's frame:
forward, up, right.

```text
python gunnery.py load                                   load the hook and mission scripts
python gunnery.py enter UNIT fwd,up,right [dist]         place the gun in front of that point and jump in
python gunnery.py shoot UNIT N p1 [p2 ...]               aim at each point, fire N rounds, print the hits
python gunnery.py break UNIT fwd,up,right ARG            fire until draw argument ARG reaches 1
```

More commands and options are listed at the top of `gunnery.py`.

## Notes

- AI aircraft spawned on the ground take no damage for about 27 s; `shoot` and `break` wait 30 s.
- X-ray damage to engines and crew needs an aircraft with engines running; a cold one only takes cell damage.
- The gunner view keeps the mouse even when DCS is not focused. Click into DCS, then Alt+C
  (`gunnery.py mouse`).
