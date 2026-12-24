---@meta
-- SSE world.event IDs and SP-observed payload shapes; the world.event global is
-- declared in sse.lua. Observed fields may vary by producer or object category.
-- MP payloads and delivery are unverified except where noted (MP: yes/no = dedicated
-- server, client aircraft). Manually calling
-- world.onEvent does not prove native event delivery.

---@class Event
---@field id number Event ID from world.event.
---@field time number Model time in seconds.
---@field initiator? Object|table Object that initiated the event; sometimes already destroyed, and sometimes a non-object table.
---@field target? Object Target object, when supplied.
---@field weapon? Weapon Weapon reference, which may no longer be live at callback time.
---@field weapon_name? string Internal weapon identifier, when supplied.
---@field place? Object Place reference; not necessarily an airbase or even a live object.
---@field subPlace? number Birth/parking place value where supplied.
---@field comment? string
---@field idx? integer Marker ID.
---@field text? string Marker text.
---@field coalition? number
---@field groupID? integer
---@field pos? vec3 Marker position.

---@class world.event
---@field S_EVENT_INVALID number Sentinel (0), not an event.
---@field S_EVENT_SHOT number Weapon release (1); see EventShot.
---@field S_EVENT_HIT number Weapon hit (2); see EventHit.
---@field S_EVENT_TAKEOFF number Takeoff (3); see EventTakeoff.
---@field S_EVENT_LAND number Landing, including off-field (4); see EventLand.
---@field S_EVENT_CRASH number Aircraft crash (5); see EventCrash.
---@field S_EVENT_EJECTION number Pilot ejection (6); see EventEjection.
---@field S_EVENT_REFUELING number Aerial refueling connection (7); see EventRefueling.
---@field S_EVENT_DEAD number Object destroyed (8); see EventDead.
---@field S_EVENT_PILOT_DEAD number Pilot death (9); see EventPilotDead.
---@field S_EVENT_BASE_CAPTURED number Base captured (10); see EventBaseCaptured.
---@field S_EVENT_MISSION_START number Mission start (11); not delivered to a user SSE handler in SP.
---@field S_EVENT_MISSION_END number Mission ended (12); see EventMissionEnd.
---@field S_EVENT_TOOK_CONTROL number Took control (13); no event on tested SP player Su-25T re-entry.
---@field S_EVENT_REFUELING_STOP number Aerial refueling disconnect (14); see EventRefuelingStop.
---@field S_EVENT_BIRTH number Unit/object birth (15); see EventBirth.
---@field S_EVENT_HUMAN_FAILURE number Player-aircraft failure (16); see EventHumanFailure.
---@field S_EVENT_DETAILED_FAILURE number Detailed player-aircraft failure (17); see EventDetailedFailure.
---@field S_EVENT_ENGINE_STARTUP number Engine startup (18); see EventEngineStartup.
---@field S_EVENT_ENGINE_SHUTDOWN number Engine shutdown (19); see EventEngineShutdown.
---@field S_EVENT_PLAYER_ENTER_UNIT number Player entered unit (20); see EventPlayerEnterUnit.
---@field S_EVENT_PLAYER_LEAVE_UNIT number Player left unit (21); see EventPlayerLeaveUnit.
---@field S_EVENT_PLAYER_COMMENT number Player/LSO comment (22); see EventPlayerComment. SP chat input did not trigger it.
---@field S_EVENT_SHOOTING_START number Automatic gunfire started (23); see EventShootingStart.
---@field S_EVENT_SHOOTING_END number Automatic gunfire ended (24); see EventShootingEnd.
---@field S_EVENT_MARK_ADDED number F10 mark added (25); see EventMarkAdded.
---@field S_EVENT_MARK_CHANGE number F10 mark edited (26); see EventMarkChange.
---@field S_EVENT_MARK_REMOVED number F10 mark removed (27); see EventMarkRemoved.
---@field S_EVENT_KILL number Kill credited (28); see EventKill.
---@field S_EVENT_SCORE number Score awarded (29); see EventScore.
---@field S_EVENT_UNIT_LOST number Unit lost (30); see EventUnitLost.
---@field S_EVENT_LANDING_AFTER_EJECTION number Ejected pilot landed (31); see EventLandingAfterEjection.
---@field S_EVENT_PARATROOPER_LENDING number Paratrooper landing (32); no event after five C-17A/Soldier M4 touchdowns with examples/task-air-paratroopers-drop.lua. DCS spells it LENDING.
---@field S_EVENT_DISCARD_CHAIR_AFTER_EJECTION number Ejection seat separation (33); see EventDiscardChairAfterEjection.
---@field S_EVENT_WEAPON_ADD number Store/weapon added (34); see EventWeaponAdd.
---@field S_EVENT_TRIGGER_ZONE number Trigger zone (35); no event in SP.
---@field S_EVENT_LANDING_QUALITY_MARK number Carrier landing grade (36); see EventLandingQualityMark.
---@field S_EVENT_BDA number Battle damage assessment (37); see EventBDA.
---@field S_EVENT_AI_ABORT_MISSION number AI abort (38); see EventAIAbortMission.
---@field S_EVENT_DAYNIGHT number Day/night transition (39); no event across tested SP sunrise and sunset.
---@field S_EVENT_FLIGHT_TIME number Flight time (40); payload not yet observed.
---@field S_EVENT_PLAYER_SELF_KILL_PILOT number Player self-kill (41); payload not yet observed.
---@field S_EVENT_PLAYER_CAPTURE_AIRFIELD number Player airfield capture (42); payload not yet observed.
---@field S_EVENT_EMERGENCY_LANDING number Emergency landing (43); no event from tested survivable off-field or gear-up landings.
---@field S_EVENT_UNIT_CREATE_TASK number Unit create task (44); no event in SP or MP SSE.
---@field S_EVENT_UNIT_DELETE_TASK number Unit delete task (45); no event in SP or MP SSE.
---@field S_EVENT_SIMULATION_START number Simulation started (46); see EventSimulationStart.
---@field S_EVENT_WEAPON_REARM number Ground-crew rearm completed (47); see EventWeaponRearm.
---@field S_EVENT_WEAPON_DROP number Weapon drop (48); no event from tested player bomb/store jettison or AI bombing.
---@field S_EVENT_UNIT_TASK_COMPLETE number Task completed (49); no event in SP or MP SSE.
---@field S_EVENT_UNIT_TASK_STAGE number Task stage (50); no event in SP or MP SSE.
---@field S_EVENT_MAC_EXTRA_SCORE number MAC score (51); unknown.
---@field S_EVENT_MISSION_RESTART number Mission restarted (52); see EventMissionRestart.
---@field S_EVENT_MISSION_WINNER number Mission winner (53); no event in SP.
---@field S_EVENT_RUNWAY_TAKEOFF number Takeoff-stage event (54); also emitted by ground-hot helicopters; see EventRunwayTakeoff.
---@field S_EVENT_RUNWAY_TOUCH number Touchdown, including off-field (55); see EventRunwayTouch.
---@field S_EVENT_MAC_LMS_RESTART number MAC LMS restart (56); unknown.
---@field S_EVENT_SIMULATION_FREEZE number Simulation paused (57); see EventSimulationFreeze.
---@field S_EVENT_SIMULATION_UNFREEZE number Simulation resumed (58); see EventSimulationUnfreeze.
---@field S_EVENT_HUMAN_AIRCRAFT_REPAIR_START number Player-aircraft repair started (59); see EventHumanAircraftRepairStart.
---@field S_EVENT_HUMAN_AIRCRAFT_REPAIR_FINISH number Player-aircraft repair finished (60); see EventHumanAircraftRepairFinish.
---@field S_EVENT_GROUP_CHANGE_OPTION number AI group option changed (61); see EventGroupChangeOption.
---@field S_EVENT_MAX number Sentinel (62), not an event.

-- The shapes below are SP examples, not exhaustive schemas.

--- S_EVENT_SHOT (1): weapon released.
--- Example: examples/task-air-strike.lua (AI Mk-82 release).
---@class EventShot:Event
---@field id 1
---@field time number
---@field weapon_name string Other fields may also be present.

--- S_EVENT_HIT (2): weapon hit an object.
--- Example: examples/task-ground-combat.lua (Abrams M2 against Ural).
---@class EventHit:Event
---@field id 2
---@field time number
---@field weapon_name? string Absent on cargo collisions.
---@field initiator Object
---@field target Object May already be destroyed.
---@field weapon Weapon|StaticObject Cargo collisions can report the cargo itself as weapon.

--- S_EVENT_TAKEOFF (3): aircraft took off. MP: yes.
--- Example: examples/task-airfield-sortie.lua.
---@class EventTakeoff:Event
---@field id 3
---@field time number
---@field place? Object Absent on ground-hot helicopter takeoff.
---@field initiator Object

--- S_EVENT_LAND (4): aircraft landed, including off-field. MP: yes.
--- Example: examples/task-airfield-sortie.lua; player off-field landing.
---@class EventLand:Event
---@field id 4
---@field time number
---@field initiator Object
---@field place? Object Airbase when supplied, absent in off-field case.

--- S_EVENT_CRASH (5): aircraft crashed. MP: yes.
--- Example: AI aircraft damaged by explosion; player aircraft crash.
---@class EventCrash:Event
---@field id 5
---@field time number
---@field initiator Object

--- S_EVENT_EJECTION (6): pilot ejected. MP: yes.
--- Example: player Su-25T ejection; damaged AI F-16 ejection.
---@class EventEjection:Event
---@field id 6
---@field time number
---@field initiator Object
---@field target? Object Ejected pilot in player case; AI variant not characterized.

--- S_EVENT_REFUELING (7): aerial receiver connected; ground-crew refueling does not trigger it.
--- Example: examples/task-air-refueling.lua.
---@class EventRefueling:Event
---@field id 7
---@field time number
---@field initiator Object Receiver.

--- S_EVENT_DEAD (8): object destroyed. MP: yes (units, statics, scenery); no for client aircraft.
--- Example: examples/task-ground-combat.lua; destroyed scenery object.
---@class EventDead:Event
---@field id 8
---@field time number
---@field initiator Object Can already report isExist()==false; destroyed scenery still returns its position via getPoint()/getPosition().

--- S_EVENT_PILOT_DEAD (9): pilot killed. MP: yes.
--- Example: AI F-16 pilot killed by a nearby explosion; player crash.
---@class EventPilotDead:Event
---@field id 9
---@field time number
---@field initiator Object

--- S_EVENT_BASE_CAPTURED (10): base captured.
--- Example: examples/task-ground-combat.lua (blue ground unit near Kobuleti).
---@class EventBaseCaptured:Event
---@field id 10
---@field time number
---@field subPlace number 0 in this case.
---@field place Object Captured base.
---@field initiator Object Capturing unit.

--- S_EVENT_MISSION_END (12): mission ended. MP: yes.
--- Example: end the mission normally or restart it.
---@class EventMissionEnd:Event
---@field id 12
---@field time number
---@field comment string E.g. "winner: blue" on normal mission end.

--- S_EVENT_REFUELING_STOP (14): aerial receiver disconnected.
--- Example: examples/task-air-refueling.lua.
---@class EventRefuelingStop:Event
---@field id 14
---@field time number
---@field initiator Object Receiver.

--- S_EVENT_BIRTH (15): object spawned or player entered a slot. MP: yes.
--- Example: examples/task-ground-combat.lua; player entering a parked aircraft.
---@class EventBirth:Event
---@field id 15
---@field time number
---@field initiator Object
---@field place? Object Airbase on parked player birth; absent for dynamically spawned ground units.
---@field subPlace? number Present on parked player birth.

--- S_EVENT_HUMAN_FAILURE (16): player aircraft failure.
--- Example: trigger a Mission Editor failure on a player Su-25T.
---@class EventHumanFailure:Event
---@field id 16
---@field time number
---@field initiator Object No failure-identifying scalar in this case.

--- S_EVENT_DETAILED_FAILURE (17): detailed player-aircraft failure.
--- Example: trigger a Mission Editor failure on a player F-5E 2024.
---@class EventDetailedFailure:Event
---@field id 17
---@field time number
---@field target Object Live aircraft in this case; no failure-identifying scalar.

--- S_EVENT_ENGINE_STARTUP (18): player or AI engine started. MP: yes.
--- Example: examples/task-airfield-sortie.lua.
---@class EventEngineStartup:Event
---@field id 18
---@field time number
---@field initiator Object
---@field place? Object Airbase when supplied.

--- S_EVENT_ENGINE_SHUTDOWN (19): engine stopped. MP: yes.
--- Example: examples/task-airfield-sortie.lua; player engine shutdown at Kobuleti.
---@class EventEngineShutdown:Event
---@field id 19
---@field time number
---@field place Object Airbase in parked player case.
---@field subPlace number
---@field initiator Object

--- S_EVENT_PLAYER_ENTER_UNIT (20): player entered a unit.
--- Example: leave and re-enter a player Su-25T; TOOK_CONTROL does not accompany it in SP.
---@class EventPlayerEnterUnit:Event
---@field id 20
---@field time number
---@field initiator Object

--- S_EVENT_PLAYER_LEAVE_UNIT (21): player left a unit. MP: yes.
--- Example: change player F-5E 2024 slot.
---@class EventPlayerLeaveUnit:Event
---@field id 21
---@field time number
---@field initiator Object Still live at callback in this case.

--- S_EVENT_PLAYER_COMMENT (22): LSO reported a no-communications grade.
--- Example: land on a Supercarrier without completing the carrier radio sequence.
---@class EventPlayerComment:Event
---@field id 22
---@field time number
---@field comment string E.g. "LSO: GRADE: NC : No proper communications"; SP chat input did not trigger this event.

--- S_EVENT_SHOOTING_START (23): automatic gunfire began.
--- Example: examples/task-ground-combat.lua (Abrams M2 burst).
---@class EventShootingStart:Event
---@field id 23
---@field time number
---@field weapon_name string
---@field initiator Object
---@field target Object No per-round weapon object in this case.

--- S_EVENT_SHOOTING_END (24): automatic gunfire ended.
--- Example: examples/task-ground-combat.lua (Abrams M2 burst).
---@class EventShootingEnd:Event
---@field id 24
---@field time number
---@field weapon_name string No target or weapon object in this case.
---@field initiator Object

--- S_EVENT_MARK_ADDED (25): F10 marker added.
--- Example: player adds a map mark; or trigger.action.markToAll(...).
---@class EventMarkAdded:Event
---@field id 25
---@field time number
---@field idx integer
---@field text string
---@field coalition number
---@field groupID integer
---@field pos vec3

--- S_EVENT_MARK_CHANGE (26): F10 marker edited.
--- Example: player edits a map mark; setMarkupText and markToAll with the same ID did not trigger it.
---@class EventMarkChange:Event
---@field id 26
---@field time number
---@field idx integer
---@field text string
---@field coalition number
---@field groupID integer
---@field pos vec3

--- S_EVENT_MARK_REMOVED (27): F10 marker removed.
--- Example: player removes a map mark; or trigger.action.removeMark(...).
---@class EventMarkRemoved:Event
---@field id 27
---@field time number
---@field idx integer
---@field text string
---@field coalition number
---@field groupID integer
---@field pos vec3

--- S_EVENT_KILL (28): kill credited. MP: yes.
--- Example: examples/task-ground-combat.lua (Abrams M2 kills Ural).
---@class EventKill:Event
---@field id 28
---@field time number
---@field weapon_name string Internal ID; cache display names while a weapon is live. Guns may HIT without a per-round SHOT.
---@field initiator Object
---@field target Object Target may already be destroyed.
---@field weapon Weapon May already be dead even when non-nil; method calls can fail, so guard with pcall.

--- S_EVENT_SCORE (29): score awarded.
--- Example: examples/task-ground-combat.lua (ground kill).
---@class EventScore:Event
---@field id 29
---@field time number
---@field comment string E.g. "ground"; no numeric score field in this case.
---@field initiator Object

--- S_EVENT_UNIT_LOST (30): unit or object lost. MP: yes.
--- Example: examples/task-ground-combat.lua; destruction of a scenery object.
---@class EventUnitLost:Event
---@field id 30
---@field time number
---@field initiator Object May be non-live; destroyed scenery still returns its position via getPoint()/getPosition().

--- S_EVENT_LANDING_AFTER_EJECTION (31): ejected pilot landed on land. MP: yes.
--- Example: eject from a player Su-25T and let the parachutist land.
---@class EventLandingAfterEjection:Event
---@field id 31
---@field time number
---@field place Object Non-live object named after the aircraft in this case, not a usable airbase.
---@field subPlace number
---@field initiator Object

--- S_EVENT_DISCARD_CHAIR_AFTER_EJECTION (33): ejection seat separated from pilot.
--- Example: player ejection; damaged AI F-16 ejection.
---@class EventDiscardChairAfterEjection:Event
---@field id 33
---@field time number
---@field initiator Object
---@field target? Object Ejected pilot in player case; AI variant not characterized.

--- S_EVENT_WEAPON_ADD (34): store or weapon loaded.
--- Example: examples/task-air-strike.lua (AI load); player F-5E 2024 slot entry.
---@class EventWeaponAdd:Event
---@field id 34
---@field time number
---@field weapon_name string One event per loaded store in player slot-entry case.
---@field initiator Object

--- S_EVENT_LANDING_QUALITY_MARK (36): LSO graded a carrier landing.
--- Example: recover an F/A-18C on a Supercarrier after the carrier radio sequence.
---@class EventLandingQualityMark:Event
---@field id 36
---@field time number
---@field comment string LSO grade; e.g. "LSO: GRADE:C : _EGIW_  WIRE# 1[BC]".
---@field subPlace number 0 in this case.
---@field place Object Carrier airbase object; CVN_75 in this case.
---@field initiator Object Landing F/A-18C.

--- S_EVENT_BDA (37): battle damage assessment.
--- Example: examples/task-ground-combat.lua (Abrams M2 damages Ural).
---@class EventBDA:Event
---@field id 37
---@field time number
---@field weapon_name string
---@field initiator Object
---@field target Object Already dead in this case.
---@field weapon Weapon Still live at callback in this case.

--- S_EVENT_AI_ABORT_MISSION (38): AI aircraft aborted its mission.
--- Example: damage an AI F-16 until it aborts or ejects.
---@class EventAIAbortMission:Event
---@field id 38
---@field time number
---@field initiator Object

--- S_EVENT_SIMULATION_START (46): simulation started.
--- Example: register a handler through a MISSION START trigger before simulation starts.
---@class EventSimulationStart:Event
---@field id 46
---@field time number Zero in this case.

--- S_EVENT_WEAPON_REARM (47): ground-crew rearm completed. MP: no (client aircraft; poll getAmmo()).
--- Example: rearm a player F-16C_50 at Kobuleti; combined rearm/refuel still emits only WEAPON_REARM.
---@class EventWeaponRearm:Event
---@field id 47
---@field time number
---@field initiator Object

--- S_EVENT_MISSION_RESTART (52): mission restarted.
--- Example: restart an active mission; MISSION_END may follow during the transition.
---@class EventMissionRestart:Event
---@field id 52
---@field time number
---@field comment string

--- S_EVENT_RUNWAY_TAKEOFF (54): takeoff-stage event, also emitted by ground-hot helicopters. MP: yes.
--- Example: examples/task-airfield-sortie.lua (Kobuleti runway departure).
---@class EventRunwayTakeoff:Event
---@field id 54
---@field time number
---@field place? Object Absent on ground-hot helicopter takeoff.
---@field initiator Object

--- S_EVENT_RUNWAY_TOUCH (55): touchdown, including off-field. MP: yes.
--- Example: examples/task-airfield-sortie.lua; player off-field landing.
---@class EventRunwayTouch:Event
---@field id 55
---@field time number
---@field initiator Object
---@field place? Object Airbase when supplied, absent in off-field case.

--- S_EVENT_SIMULATION_FREEZE (57): simulation paused.
--- Example: pause a running mission.
---@class EventSimulationFreeze:Event
---@field id 57
---@field time number

--- S_EVENT_SIMULATION_UNFREEZE (58): simulation resumed.
--- Example: unpause a mission, including at mission start.
---@class EventSimulationUnfreeze:Event
---@field id 58
---@field time number Can be zero at mission start.

--- S_EVENT_HUMAN_AIRCRAFT_REPAIR_START (59): player-aircraft repair began.
--- Example: request repair in a damaged player F-16C_50; fires after the pre-repair delay.
---@class EventHumanAircraftRepairStart:Event
---@field id 59
---@field time number
---@field initiator Object

--- S_EVENT_HUMAN_AIRCRAFT_REPAIR_FINISH (60): player-aircraft repair completed.
--- Example: wait for the repair above to complete.
---@class EventHumanAircraftRepairFinish:Event
---@field id 60
---@field time number About 24 seconds after START in the F-16C_50 case.
---@field initiator Object

--- S_EVENT_GROUP_CHANGE_OPTION (61): AI group option changed.
--- Example: examples/task-ground-combat.lua (ground-group option changes).
---@class EventGroupChangeOption:Event
---@field id 61
---@field time number
---@field initiator? table Sometimes absent, sometimes a non-object table; no option ID/value in these cases.
