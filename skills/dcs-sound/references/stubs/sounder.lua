---@meta
---------------------------------------------------------------------------
--- Environment: sounder `Sounds/Sounders/<key>.lua`, one instance per object.
--- Callbacks defined by the sounder: onInit(params), onUpdate(params), onEvent_<name>(...).
--- Values in `params`: the Sounder*Params classes; events: the Sounder*Events classes below.
--- Available: table, string, math, pairs, ipairs, next, select, unpack, type, tostring, tonumber,
--- assert, error, pcall, xpcall, getmetatable, setmetatable, rawequal, rawget, rawset, print
--- (does not write to dcs.log), dofile (root: Sounds/Sounders/) and ModelTime.
--- Missing: _G, getfenv, log, env, io, os, lfs, require.
--- `Tools.lua` and `GroundUnits/WeaponSystem/Tools/*.lua` are stock VFS scripts loaded with dofile;
--- they provide updateHost and weapons.
---------------------------------------------------------------------------

---Model time in seconds, the same value as params.timestamp.
---@type number
ModelTime = 0

---@class SoundHost
---@class SoundSource

---Native audio API. Functions without a description are listed by name only: arguments untested.
---@class ED_AudioAPI
---@field ContextHeadphones any Headphones.
---@field ContextCockpit any 3D cockpit context.
---@field ContextWorld any 3D world context (external sounds).
---@field ContextCockpit2D any Non-positional cockpit context.
---@field ContextWorld2D any Plays a source (tone test); non-positional by its name, not compared.
---@field ContextFaint any Use unknown.
---@field SonicBoomAircraft any Type for setHostSonicBoom.
---@field SonicBoomRocket any Type for setHostSonicBoom.
---@field SonicBoomShell any Type for setHostSonicBoom.
ED_AudioAPI = {}

---@param context any ED_AudioAPI.Context*.
---@param name string Host name.
---@return SoundHost
function ED_AudioAPI.createHost(context, name) end

---@param host SoundHost
function ED_AudioAPI.destroyHost(host) end

---@param host SoundHost
---@param x number params.posx; cockpit host: m from the cockpit origin, e.g. -0.7, -0.5, 0 (AI_Lancaster)
---@param y number params.posy
---@param z number params.posz
function ED_AudioAPI.setHostPosition(host, x, y, z) end

---@param host SoundHost
---@param a number params.orienta
---@param b number params.orientb
---@param c number params.orientc
---@param d number params.orientd
function ED_AudioAPI.setHostOrientation(host, a, b, c, d) end

---Doppler; independent of the host position.
---@param host SoundHost
---@param x number params.velx
---@param y number params.vely
---@param z number params.velz
function ED_AudioAPI.setHostVelocity(host, x, y, z) end

---Not required for basic position updates.
---@param host SoundHost
---@param timestamp number params.timestamp
function ED_AudioAPI.setHostTimestamp(host, timestamp) end

---@param host SoundHost
---@param kind any ED_AudioAPI.SonicBoom*.
---@param value number 1.0 in AI_Lancaster; meaning unknown.
function ED_AudioAPI.setHostSonicBoom(host, kind, value) end

function ED_AudioAPI.setHostGain(...) end

---A missing key is logged: `source_add(host:..., proto:<key>, ...): can't find proto`.
---@param host SoundHost
---@param key string sdef key under `Sounds/sdef/`, without `.sdef`.
---@return SoundSource
function ED_AudioAPI.createSource(host, key) end

---@param source SoundSource
function ED_AudioAPI.destroySource(source) end

---@param source SoundSource
function ED_AudioAPI.playSourceOnce(source) end

---@param source SoundSource
function ED_AudioAPI.playSourceLooped(source) end

function ED_AudioAPI.playSourceDetached(...) end

---@param source SoundSource
function ED_AudioAPI.stopSource(source) end

---@param source SoundSource
---@return boolean
function ED_AudioAPI.isSourcePlaying(source) end

---Used for an APU's outside and cockpit source (AI_Lancaster `BasicAPU.lua`); effect untested.
---@param source SoundSource
---@param other SoundSource
function ED_AudioAPI.linkSource(source, other) end

function ED_AudioAPI.unlinkSource(...) end

---@param source SoundSource
---@param gain number
function ED_AudioAPI.setSourceGain(source, gain) end

---@param source SoundSource
---@param pitch number
function ED_AudioAPI.setSourcePitch(source, pitch) end

function ED_AudioAPI.setSourcePosition(...) end

function ED_AudioAPI.setSourceOrientation(...) end

function ED_AudioAPI.setSourceLowpass(...) end

function ED_AudioAPI.setSourceRadius(...) end

---Updates a world host from the onUpdate params (Tools.lua).
---@param host SoundHost
---@param params table onUpdate(params) argument.
function updateHost(host, params) end

---Values of every moving object (aircraft, vehicles, weapon stations, weapons).
---@class SounderParams
---@field posx number
---@field posy number
---@field posz number
---@field orienta number
---@field orientb number
---@field orientc number
---@field orientd number
---@field velx number
---@field vely number
---@field velz number
---@field velocity number m/s
---@field timestamp number

---Aircraft sounder. Engine values for N = 1..engines_count of the aircraft descriptor (at most 6), each with all five
---(coreRPM_N, fanRPM_N, flame_N, thrust_N, turbPower_N); fields of engine 1 below. Player: from the EFM; AI: from the
---SFM, every engine the same, turbPower_N = thrust_N, fanRPM_N = 0, APU_RPM = 0. EFM sources: ../../SKILL.md
---"Aircraft sounder".
---@class SounderAircraftParams: SounderParams
---@field coreRPM_1? number
---@field fanRPM_1? number
---@field flame_1? number
---@field thrust_1? number
---@field turbPower_1? number
---@field APU_RPM? number
---@field vTrue? number
---@field canopyPos? number
---@field canopyMoveDirection? number
---@field DBG_playEngines? number 0: AI_Lancaster stops its engine sounds
---@field GbreathEnabled? number only with a cockpit
---@field pilotGforceFiltered? number only with a cockpit

---Vehicle sounder (`GroundUnits/<folder>/<GT.Name>.lua`). Values seen on AI vehicles.
---@class SounderVehicleParams: SounderParams
---@field EngineState number 2 idling and driving
---@field EngineRPM number relative; stock copies idle at 0.14 or 0.196, a tank starting to drive has 0.41
---@field TurbineRPM number same as EngineRPM on these vehicles
---@field ThrottleState number 0 idle, 1 driving off
---@field GearNum number 1 idle, 2 driving off
---@field Velocity number m/s
---@field SurfType number surface type; 0 and 512 at an airfield
---@field IsHumanPlay number 0 for AI
---@field BrakeState? number listed by DCS, not seen on these vehicles
---@field RadarRotation? number listed by DCS, not seen on these vehicles
---@field WipersOnOff? number listed by DCS, not seen on these vehicles

---Weapon script (`GroundUnits/WeaponSystem/<folder>/<GT.Name>.lua`), one for all stations of the unit.
---@class SounderWeaponSystemParams: SounderParams
---@field WsId number weapon station index
---@field RotationSpeedY number 0 in all samples; meaning (turret rotation) only from the name

---Aircraft events. Modules can send their own.
---@class SounderAircraftEvents
---@field onEvent_cockpitCreate fun()
---@field onEvent_cockpitDestroy fun()

---Infantry events.
---@class SounderInfantryEvents
---@field onEvent_legsStep fun(surfType: number, stop: number, isRun: number) isRun 1: running step

---Weapon script events. `weapons` handles them; define one yourself only without `weapons`.
---A burst sends StartBurst, SingleShot per shot, then EndBurst. The optional events are known by name only.
---@class SounderWeaponSystemEvents
---@field onEvent_SingleShot fun(station: integer, launcher: integer)
---@field onEvent_StartBurst fun(station: integer, launcher: integer)
---@field onEvent_EndBurst fun(station: integer, launcher: integer)
---@field onEvent_ReloadFirstInside fun(station: integer, launcher: integer)
---@field onEvent_ReloadSecondInside fun(station: integer, launcher: integer)
---@field onEvent_StopTurret fun(station: integer)
---@field onEvent_ReloadFirst? function
---@field onEvent_ReloadSecond? function
---@field onEvent_ReloadFirstOutside? function
---@field onEvent_ReloadSecondOutside? function
---@field onEvent_IrLocking? function
---@field onEvent_IrLocked? function
---@field onEvent_IrQuiet? function
---@field onEvent_MissileLaunchEngine? function
---@field onEvent_ShotPrefire? function
---@field onEvent_BarrelPrefire? function
---@field onEvent_CreateTurret? function
---@field onEvent_CreateLauncher? function

---Bomb sounder and Weapons/Missile.
---@class SounderWeaponEvents
---@field onEvent_init fun(caliber: number) caliber in mm

---Sound set for weapons:addLauncher. Each value is an sdef key. weapons.lua reads exactly these keys;
---only single_shot, cycle_shot, end_burst, single_shot_hall, start_reload and end_reload have plaintext examples.
---@class LauncherSoundSet
---@field single_shot? string
---@field single_shot_hall? string
---@field single_shot_distant? string
---@field cycle_shot? string automatic gun
---@field cycle_shot_distant? string
---@field end_burst? string automatic gun
---@field end_burst_distant? string
---@field start_reload? string
---@field end_reload? string
---@field start_reload_outside? string
---@field start_reload_inside? string
---@field end_reload_outside? string
---@field end_reload_inside? string
---@field shell_casings? string
---@field sound_locking_target? string
---@field sound_locked_target? string
---@field missile_launch_engine? string
---@field missile_launch_distant? string
---@field shot_prefire? string
---@field barrel_prefire? string

---Ground-unit weapon-station sounds (`dofile("GroundUnits/WeaponSystem/Tools/weapons.lua")`, VFS only).
---Stock sound sets (tables) come from GroundUnits/WeaponSystem/Tools/CannonSounds.lua,
---AutoGunSounds.lua and MissileSounds.lua (VFS only), e.g. tank_gun_2A46, PKT, _9A330.
---Plaintext usage: $DCS_GAME_ROOT/CoreMods/aircraft/ChinaAssetPack/Sounds/Sounders/GroundUnits/WeaponSystem/
---(Tanks/ZTZ96B.lua, SAM/HQ-7_LN_SP.lua; sound-set tables: Tools/_cap_common_sounder.lua).
---@class weapons
weapons = {}

---Creates the weapon sound object for this unit.
---@return weapons
function weapons:new() end

---Turret rotation sound of a weapon station.
---@param station integer Weapon station index.
---@param rotationKey? string sdef key played while the turret rotates; HQ-7 omits it.
function weapons:addTurret(station, rotationKey) end

---Firing sounds of one launcher on a weapon station.
---@param station integer Weapon station index.
---@param launcher integer Launcher index on the station.
---@param soundSet LauncherSoundSet|any Stock sound set (GRAD_9M22U is a table here, not the wsType number), or a table such as {single_shot = "<sdef key>"} ({cycle_shot, end_burst} for automatic guns).
function weapons:addLauncher(station, launcher, soundSet) end
