# Missile Stand

Ground launcher for testing guided missiles. A single static unit carries a complete SAM site: search radar,
tracking radar and a four-rail launcher with its own test missile. It finds, tracks and shoots at enemy
aircraft on its own, so missile flight, guidance and fuzing can be watched and recorded without building a
full air defence site. Needs no other mod.

## Units

Mission Editor: Ground units → Air Defence → **[ops] Missile Stand SAM**. Put it in a red or blue group; it
starts in alarm state RED and engages enemy aircraft by itself.

| Unit | Missile | Sensors |
| --- | --- | --- |
| `MissileStand-SAM` | `OPS_STAND_SAM`: radar command guided, 1.5–10 km, targets at 25–5000 m | search radar (25 km), one-channel tracking radar |

Four missiles, each reloaded after 60 s.

## Scripts

`skills/dcs-weapons/examples/weapon-test.lua` from the opsdcs skills, with the preset `sam`, spawns the stand
with a target and records each shot: launch data, closest distance, hit or miss.

## Notes

- The missile and radar values are placeholders copied from stock units (Osa missile, Tor M2 radars): a
  working base for tests, to tune or to copy into test variants.
- Model build: `Shapes/Sources/build_missile_stand.py`.
