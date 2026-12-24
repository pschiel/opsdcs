## Heliports and FARP ground services

### Heliport object types

Types in `db.Units.Heliports.Heliport`:

- FARP (`FARP`), 4 parking places. The object position (ME placement point, `Airbase:getPoint()`) is beside pad 1; the pad layout centre is at about (+2, +33) m (x north, z east) from it.
- Helipad Single (`SINGLE_HELIPAD`), 1 parking place
- Invisible FARP (`Invisible FARP`), 1 parking place
- PAD Single (`FARP_SINGLE_01`), 1 parking place

### Rules

- All distances are measured from the FARP object position.
- Service objects count within 150 m (`FARP_data.search_radius`) plus the object's own size: a UAZ-469 counts at 153 m, an ATZ-10 at 161 m.
- The aircraft must be within about 150 m of the FARP object position; the ground crew does not answer at 160 m. ATC answers at 300 m.
- The ground crew answers only with the rotor stopped (engines off). With the rotor turning, requests get no reply.
- A service object serves only FARPs of its own coalition. Every object in the list below works for any coalition; which ones a coalition can place depends on its countries.
- Fuel and munitions come from the FARP warehouse. With limited stock, a missing item is refused ("No can do - We don't have this in stock") even with every service object present; rearm loads only what is in stock.
- Objects spawned at runtime (`coalition.addGroup`, `coalition.addStaticObject`) count for the ground crew and its services, not for ATC. ATC counts a runtime static only when it was spawned before a runtime-spawned FARP.
- After a static at the FARP is removed with `StaticObject.destroy()`, statics spawned there later no longer count; vehicles still count.

### Services

| Service | Requires | Reply when a requirement is missing |
|---|---|---|
| Ground crew | one ground-crew object | no reply to any ground-crew request |
| Repair | ground crew; completes about 3 minutes after rotor stop | no reply (no ground crew) |
| Rearm | ground crew and warehouse munitions; no further object | no ground crew: no reply; no stock: "No can do - We don't have this in stock" |
| Refuel | ground crew, one fuel object and warehouse fuel | no ground crew: no reply; otherwise "No can do - We don't have this in stock" |
| Ground power | ground crew and one ground-power object | no ground crew: no reply; otherwise "No can do - We don't have this in stock" |
| ATC | one ATC object placed in the mission; radio tuned to the FARP frequency | no reply |

- The Rearm & Refuel window (Ground Crew > Rearm & Refuel) sends one request per changed part: "request refueling" when the fuel slider changed, "request rearming" when the loadout changed. Each gets its own reply.

### Objects

Display name (ME type name). (mod) marks Saved Games mods.

| Object | ATC | Fuel | Power | Crew |
|---|---|---|---|---|
| Allies Rangefinder (DRT) (`Allies_Director`) | x | x |  | x |
| Truck Bedford (`Bedford_MWD`) | x | x |  | x |
| Truck Opel Blitz (`Blitz_36-6700A`) | x | x |  | x |
| FARP Command Post (`FARP CP Blindage`) | x |  |  | x |
| LUV HMMWV Jeep (`Hummer`) | x |  |  | x |
| M92 Tent 01 (`Tent01`) | x |  |  | x |
| M92 Tent 02 (`Tent02`) | x |  |  | x |
| M92 Tent 03 (`Tent03`) | x |  |  | x |
| M92 Tent 04 (`Tent04`) | x |  |  | x |
| M92 Tent 05 (`Tent05`) | x |  |  | x |
| Radio jammer (`GPS_Spoofer_Blue`, `GPS_Spoofer_Red`) | x |  |  | x |
| Truck GMC "Jimmy" 6x6 (`CCKW_353`) | x |  |  | x |
| Truck SKP-11 Mobile ATC (`SKP-11`) | x |  |  | x |
| LUV Land Rover 109 (`Land_Rover_109_S3`) | x |  |  |  |
| FARP Fuel Depot (`FARP Fuel Depot`) |  | x |  | x |
| M92 R11 Volvo (`r11_volvo`) |  | x |  | x |
| M92 R11 Volvo drivable (`r11_volvo_drivable`) |  | x |  | x |
| Refueler ATZ-10 (`ATZ-10`) |  | x |  | x |
| Refueler ATZ-5 (`ATZ-5`) |  | x |  | x |
| Refueler M978 HEMTT (`M978 HEMTT Tanker`) |  | x |  | x |
| M92 APFC fuel (`APFC fuel`) |  | x |  |  |
| M92 Cargo 05 (`Cargo05`) |  | x |  |  |
| Refueler ATMZ-5 (`ATMZ-5`) |  | x |  |  |
| Refueler ATZ-5 civil (`ural_atz5_civil`) |  | x |  |  |
| Refueler ATZ-60 Tank (`ATZ-60_TANK`), trailer |  | x |  |  |
| Refueler TZ-22 Tank (`TZ-22_TANK`), trailer |  | x |  |  |
| GPU APA-5D on Ural 4320 (`Ural-4320 APA-5D`) |  |  | x | x |
| GPU APA-80 on ZIL-131 (`ZiL-131 APA-80`) |  |  | x | x |
| Truck M939 Heavy / M818 (`M 818`) |  |  | x | x |
| M92 HESCO generator (`HESCO_generator`) |  |  | x |  |
| FARP Ammo Storage (`FARP Ammo Dump Coating`) |  |  |  | x |
| FARP Tent (`FARP Tent`) |  |  |  | x |
| LUV UAZ-469 Jeep (`UAZ-469`) |  |  |  | x |
| Truck KAMAZ 43101 (`KAMAZ Truck`) |  |  |  | x |
| Truck KrAZ-6322 6x6 (`KrAZ6322`) |  |  |  | x |
| Truck Land Rover 101 FC (`Land_Rover_101_FC`) |  |  |  | x |
| Truck M1083 A1P2 MTV [CH] (`CHAP_M1083`) (mod) |  |  |  | x |
| Truck Ural-4320 (`Ural-375`) |  |  |  | x |
| Truck Ural-4320-31 Arm'd (`Ural-4320-31`) |  |  |  | x |
| Truck Ural-4320T (`Ural-4320T`) |  |  |  | x |
| Truck ZIL-135 (`ZIL-135`) |  |  |  | x |

- x = the object provides the service.
- An object counts by its 3D model: any unit built on a listed model provides the same services (Radio jammer uses the HMMWV model, Allies Rangefinder the Bedford model).
- Fuel objects without a crew (ATMZ-5, ATZ-5 civil, ATZ-60 Tank, TZ-22 Tank) need a ground-crew object next to them.
- These provide nothing, although the manual or their name suggests otherwise:
  - GAZ-66 (manual: rearm)
  - Truck ZIL-131 (C2) (`ZIL-131 KUNG`) (manual: repair)
  - Refueler ATZ-60 Tractor (MAZ-7410) (`ATZ-60_Maz`) and Refueler TZ-22 Tractor (KrAZ-258B1) (`TZ-22_KrAZ`): only their tank trailers refuel

### `FARP_data` (GUI and simulation)

- `FARP_data.search_radius = 150`.
- `FARP_data.FARP_objects` has the keys `ATC`, `FARP` and `groundCrew`. Each is indexed by country ID, then by list number; every country holds the same lists.
- List entries are model shape names (unit `visual.shape` / `ShapeName`, compared case-insensitively), not unit type names.
- `FARP_data.FARP_objects.ATC[countryId][0]`: ATC objects.
- `FARP_data.FARP_objects.FARP[countryId][0]`: night-lighting objects.
- `FARP_data.FARP_objects.groundCrew[countryId][0]`: rearm list; player rearm does not use it, with an unlimited or a limited warehouse.
- `FARP_data.FARP_objects.groundCrew[countryId][1]`: ground power.
- `FARP_data.FARP_objects.groundCrew[countryId][2]`: ground crew.
- `FARP_data.FARP_objects.groundCrew[countryId][3]`..`[8]`: six identical fuel lists.
