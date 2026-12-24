# Multicrew

## Seats and input

- Seat definition/view indexes are 1-based, while `get_player_crew_index()` and `crew_member_access` are 0-based: first seat maps to `0`, second seat to `1`.
- `iCommandViewCockpitChangeSeat` (1602) with value n moves the player to descriptor seat n and its `ViewSettings.Cockpit[n]` view: always in single player, in multiplayer as `crew_stations` allows (`../../dcs-aircraft/references/stubs/aircraft-crew.lua`).
- `InputProfiles`, occupied-seat detection, clickable access, and multicrew state synchronization are separate systems.
- Standalone mods should use one shared input profile and branch on `get_player_crew_index()`; registering multiple profiles does not automatically bind them to seats.
- An EFM alone does not provide per-seat profile selection or multicrew synchronization.

## Runtime

- Each crew client runs its own complete cockpit. Device state, param handles, gauge and clickable arguments, and indicator pages change only on the client where they happen; DCS has no Lua cockpit sync between crew members. Official multicrew modules sync through compiled device classes. Native sync device for a mod: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/cockpit/sync_device.cpp` with `Cockpit/Scripts/Common/sync.lua` and `Systems/Sync.lua`.
- Exterior arguments listed in the aircraft `net_animation` reach the other crew clients, only from seat 1 (the FM master); values a crew seat writes stay on its client. Unlisted arguments, including EFM-written control surfaces (rudder 17) and the canopy (38), do not reach a crew seat. DCS sends 16 listed arguments per update, about every 30–40 ms, in turn: with 16 listed arguments a change arrives within about 50 ms, with 48 within about 110 ms. Between updates the receiving client extrapolates each argument from its last two values every frame and corrects on the next update, so a step overshoots briefly; decode states encoded in arguments with rounding. A crew seat drives its cockpit parts from received arguments with `CreateGauge("external_arg")` gauges.
- Multicrew data between crew clients (synced cockpit state, relayed controls) travels over UDP through the server's game port and is retransmitted: under packet loss every message arrives exactly once and in order. A complete outage of about 20–30 s disconnects the clients ("Server ping timeout").
- Pilot-to-crew state without native code: the seat-1 client (`get_player_crew_index() == 0`) writes it into spare exterior arguments listed in `net_animation`; the crew client reads them with `get_aircraft_draw_argument_value`. Crew-to-pilot state needs native code.
- Each client writes its own seat's head from its view: crew 1 yaw/pitch 39/99, crew 2 yaw/pitch 337/399. The other seat sees them only through `net_animation` (seat 1's head only).
- A Lua device receives crew changes with `listen_event("NetCrewMemberAttach")` (also `NetCrewMemberDetach`, `NetCrewMemberChangeSeat`); `CockpitEvent(event, params)` gets `params[1]` = zero-based seat, `params[2]` = player ID.
- Bind `iCommandNetCrewRequestControl` (1672) without `cockpit_device_id` to request aircraft control; `Export.LoSetCommand(1672)` does not invoke the request. `AddPropAircraft.NetCrewControlPriority` sets the zero-based priority seat (`0`, `1`, ...): that seat takes control directly, while another seat requests approval from the current controller. `-1` requires approval for either seat; `-2` grants requests directly. Declare the property as a `comboList`; example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua`.
- On a handover every crew client gets `CockpitEvent("NetCrewMemberTakeControl", params)` (`listen_event("NetCrewMemberTakeControl")`), `params[1]` = zero-based seat that now has control.
- Every crew client runs the EFM (`ed_fm_simulate`, draw args, `ed_fm_get_param`), but DCS applies forces and moments only on the client with control; the others take position and attitude from the network. A handover transfers position, velocity and orientation only; throttle and all other EFM state stay per client. Throttle commands reach only the local EFM.
- On a client without control, the controlling seat's stick and rudder arrive as commands 2001–2003 (see `dcs-fm` `ED_FM_FC3_*`), also in Lua `SetCommand` of devices with `listen_command`. That client's own axis input arrives too and is overwritten by the next relayed value.
- A crew seat's stock kneeboard render target stays empty until that client opens the kneeboard once; `render_target_always` does not change this.
- Clickable reach applies per seat: `dcs-cockpit` "Clickables".
