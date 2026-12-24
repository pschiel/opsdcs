-- Commands of the devices, grouped by the device that gets them; also used by the Input files and Macro_sequencies.lua.
-- Never change an ID: key bindings store it.
--   dofile(LockOn_Options.script_path .. "command_defs.lua")
-- Push buttons send 1 when pressed and 0 when released. Front-panel clickables on devices.SYNC reach their device
-- through Systems/Sync.lua on every crew seat.
device_commands = {
    -- The EFM gets these: they are bound or dispatched without a cockpit device, so no Lua device sees them. Same
    -- numbers in EFM/src/aircraft.cpp.
    EFM = {
        ENGINES_START = 3150,     -- autostart (Macro_sequencies.lua) and the engines start/stop button
        LAUNCH_BAR_TOGGLE = 3114,
        EFFECT_START = 3121,      -- pops ED_FM_EVENT_EFFECT "JetEngineStartup" gain 1, then advances the subtype 0..2
        EFFECT_STOP = 3122,       -- "JetEngineStartup" gain 0 for subtypes 0..2
        -- Piston exhaust params of engine 1 (DebugMod-Piston stack fire)
        PISTON = {
            RESET = 3140,            -- gain 0, RPM from throttle, mixture 1.0
            GAIN_DOWN = 3141,        -- ED_FM_ENGINE_1_GAIN -0.1
            GAIN_UP = 3142,          -- ED_FM_ENGINE_1_GAIN +0.1
            RPM_DOWN = 3143,         -- ED_FM_ENGINE_1_CORE_RPM -50
            RPM_UP = 3144,           -- ED_FM_ENGINE_1_CORE_RPM +50
            MIXTURE_DOWN = 3145,     -- ED_FM_ENGINE_1_MIXTURE_ALPHA -0.05
            MIXTURE_UP = 3146,       -- ED_FM_ENGINE_1_MIXTURE_ALPHA +0.05
            RPM_SET = 3147,          -- ED_FM_ENGINE_1_CORE_RPM = value (-1 = throttle); Export.LoSetCommand(3147, rpm)
            RELATED_RPM_DOWN = 3148, -- ED_FM_ENGINE_1_CORE_RELATED_RPM -0.05 (other clients' stack fire)
            RELATED_RPM_UP = 3149,   -- ED_FM_ENGINE_1_CORE_RELATED_RPM +0.05, max 1.275
        },
        -- Ground radar (EFM/src/cockpit/ground_radar.cpp, MFD page ground_radar)
        GROUND_RADAR = {
            RANGE_NEXT = 3193, -- 10 > 20 > 40 > 80 km
            MODE = 3194,       -- MAP (terrain and targets) <> GMT (moving targets only)
        },
    },

    LUA_DUMP = {
        COALITION = 3001, -- comm.lua sends the player's coalition once, when the radio root menu is first built
    },

    ELECTRICS = {
        BATTERY_TOGGLE = 3166,   -- push button
        GENERATOR_TOGGLE = 3167, -- push button: AC generator 1
        -- Autostart, no clickables: value 1 switches on, no effect when already on
        BATTERY_ON = 3188,
        GENERATOR_ON = 3189,
    },

    FRONT_PANEL = {
        -- -1 down / +1 up; the EFM owns the state
        GEAR_SWITCH = 3163,       -- sends iCommandPlaneGearDown/Up
        LAUNCH_BAR_SWITCH = 3164, -- toggles the EFM launch bar when it differs
        HOOK_SWITCH = 3165,       -- toggles the EFM hook when it differs
        ENGINE_START_STOP = 3168, -- push: engines start (EFM.ENGINES_START) or stop (310)
        STATION_SELECT = 3103,    -- spring switch -1/0/+1: weapon station previous / next, read by Systems/Weapons.lua
        -- Continuous knobs -1..1 and their key steps
        MIRROR_TILT = 3105,
        MIRROR_YAW = 3106,        -- also the radar scan knob (Sensors/Radar.lua)
        MIRROR_TILT_INCREASE = 3110,
        MIRROR_TILT_DECREASE = 3111,
        MIRROR_YAW_INCREASE = 3112,
        MIRROR_YAW_DECREASE = 3113,
        -- Canopy: knob -1..1 = canopy 0..1. CANOPY_SET: value >= 0 sets the canopy; value < 0 steps through test
        -- positions. CANOPY_2_SET: sets and holds the second test canopy (canopy_args tests).
        CANOPY_KNOB = 3171,
        CANOPY_SET = 3118,
        CANOPY_2_SET = 3119,
        -- Spring switches -1/0/+1: MFD page previous / next
        MFD_PAGE = { LEFT = 3160, CENTER = 3161, RIGHT = 3162 },
        GROUND_INTERCOM_TOGGLE = 3120, -- DEBUG_MOD_GROUND_INTERCOM (read by the EFM bridge)
        GROUND_INTERCOM_ON = 3191,     -- autostart
        RADIOS_ON = 3190,              -- autostart: power switches of all five radios
        RADIO_SELECT_NEXT = 3117,      -- DEBUG_MOD_RADIO_SELECT UHF1 > UHF2 > UHF G > VHF AM > VHF FM
        -- Per radio: POWER push (DEBUG_MOD_<radio>_POWER, read by the EFM bridge), TX push (transmit select),
        -- PRESET detent knob -1..1 in steps of 0.5 (presets 1..5), PRESET_NEXT push. UHF G has one preset.
        RADIO = {
            UHF1 = { POWER = 3116, TX = 3169, PRESET = 3170, PRESET_NEXT = 3115 },
            UHF2 = { POWER = 3174, TX = 3176, PRESET = 3178, PRESET_NEXT = 3180 },
            UHF_GUARD = { POWER = 3186, TX = 3187 },
            VHF_AM = { POWER = 3175, TX = 3177, PRESET = 3179, PRESET_NEXT = 3181 },
            VHF_FM = { POWER = 3182, TX = 3183, PRESET = 3184, PRESET_NEXT = 3185 },
        },
    },

    WEAPONS = {
        MASTER_ARM_TOGGLE = 3107, -- key
        MASTER_ARM_SWITCH = 3172, -- -1 off / +1 on
        RELEASE = 3108,           -- one store per press
        JETTISON = 3173,          -- push: emergency jettison of all stations
    },

    RADAR = {
        CURSOR_NEXT = 3192, -- cursor to the nearest target, again: next target
        -- Front panel right column (Sensors/Radar.lua)
        RANGE = 3196,          -- spring switch -1/+1: range 15 / 30 / 60 / 120 km down / up
        AZIMUTH_WIDTH = 3197,  -- push: scan width +-30 > +-15 > +-5 deg
        ELEVATION_UP = 3198,   -- push: antenna elevation +2 deg
        ELEVATION_DOWN = 3199, -- push: antenna elevation -2 deg
    },
}
