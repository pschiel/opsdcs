-- Commands of the devices, grouped by the device that gets them; also used by the Input files. Never change an ID: key
-- bindings store it.
--   dofile(LockOn_Options.script_path .. "command_defs.lua")
-- Keys and clickables send 1 when pressed; buttons, the horn, the door handles and the window keys also 0 when released.
device_commands = {
    -- Electrics.lua sends it to every device that needs power
    POWER = 3029, -- 1 = the device has power (after its delay in Electrics.lua), 0 = no power

    -- The EFM gets these: they are bound without cockpit_device_id, so no Lua device sees them. Same numbers in
    -- EFM/src/aircraft.cpp. Axes, -1..1.
    EFM = {
        STEERING_AXIS = 3017,
        GAS_AXIS = 3018,
        BRAKE_AXIS = 3019,
        PEDALS_AXIS = 3020, -- one axis for both: above 0 = gas, below 0 = brake
        ENGINE_START_STOP = 3030, -- value: engine_actions below; the key sends TOGGLE
        HANDBRAKE = 3035,         -- key: 1 while held, 0 on release; locks the rear wheels
        PITCH_AXIS = 3036,        -- flying mode (wings fully open): 1 = pull (nose up), -1 = push
    },

    ELECTRICS = {
        POWER = 3146,             -- the POWER button: battery on/off
        LIGHT_TEST_TOGGLE = 3028, -- KITT_LIGHT_TEST on/off
    },
    SCANNER = {
        TOGGLE = 3001,
        SPEED_CHANGE = 3016, -- 1 = faster, -1 = slower
        RESET = 3034,        -- starts over (all lamps, then the sweep); turns the scanner on
        SOUND_TOGGLE = 3033, -- KITT_SCANNER_SOUND on/off
    },
    WIPERS = { NEXT = 3002 },
    WINGS = { TOGGLE = 3003 },
    DOORS = {
        DOOR_LEFT_TOGGLE = 3004,
        DOOR_RIGHT_TOGGLE = 3005,
        WINDOW_LEFT_MOVE = 3006, -- 1 = down, -1 = up, 0 = stop
        WINDOW_RIGHT_MOVE = 3007,
    },
    -- Removed, not to be reused: 3008, 3009 (light switch in/out), 3011, 3012 (brake and reverse lights by hand)
    LIGHTS = {
        HEADLIGHTS_TOGGLE = 3032,
        FRONT_LIGHTS_TOGGLE = 3010,
        TURN_LEFT_TOGGLE = 3013,
        TURN_RIGHT_TOGGLE = 3014,
        HAZARD_TOGGLE = 3015,
        DOME_TOGGLE = 3026, -- next position of KITT_DOME_SWITCH: off, auto, on
        FOOTWELL_TOGGLE = 3027,
        UNDERGLOW_TOGGLE = 3031, -- the red lights at the wheels (SPM)
    },
    MIRRORS = {
        -- The clickables send changes: ADJUST left/right, UP_DOWN up/down
        LEFT_ADJUST = 3024,
        RIGHT_ADJUST = 3025,
        LEFT_UP_DOWN = 3040,
        RIGHT_UP_DOWN = 3041,
        -- Keys, while held: 1 or -1 (up / right), 0 on release
        LEFT_MOVE_UP_DOWN = 3042,
        LEFT_MOVE_LEFT_RIGHT = 3043,
        RIGHT_MOVE_UP_DOWN = 3044,
        RIGHT_MOVE_LEFT_RIGHT = 3045,
    },
    WHEEL = {
        HORN = 3023,
        BUTTONS = {
            ["5F"] = 3100, P_AUX = 3101, TURBO_BOOST = 3102, ["6RM"] = 3103, SKI_MODE = 3104, LASER = 3105,
            ["7DLA"] = 3106, P_ENG = 3107, AUTO_ROOF_L = 3108, MICRO_JAM = 3109, ["8PL1"] = 3110, AUTO_ROOF_R = 3111,
            SILENT_MODE = 3112, H6 = 3113, GRPLG_HOOK = 3114, OIL_SLICK = 3115, EJECT_L = 3116, LIC_PLATE = 3117,
            P_IND = 3118, EJECT_R = 3119,
        },
    },
    GEAR_SELECTOR = {
        GEAR = 3021, -- the lever (clickable): -1 = R, -0.5 = N, 0 = D, 0.5 = 2, 1 = 1
        STEP = 3022, -- keys: 1 = forward (to R), -1 = back (to 1)
    },
    DRIVE = {
        BUTTONS = { AUTO = 3147, NORM = 3148, PURSUIT = 3149 },
    },
    CENTER_CONSOLE = {
        BUTTONS = {
            MODE = 3120, SET = 3121, SYST = 3122, INIT = 3123, D = 3124, C = 3125, B = 3126, QUESTION = 3127, A = 3128,
            D1 = 3129, C1 = 3130, B1 = 3131, QUESTION_1 = 3132, R1 = 3133,
        },
        KEYS = {
            ["1"] = 3150, ["2"] = 3151, ["3"] = 3152, N = 3153, ["4"] = 3154, ["5"] = 3155, ["6"] = 3156, S = 3157,
            ["7"] = 3158, ["8"] = 3159, ["9"] = 3160, W = 3161, HASH = 3162, ["0"] = 3163, DOT = 3164, E = 3165,
            MINUS = 3166, UP = 3167, PLUS = 3168, X = 3169, LEFT = 3170, CENTER = 3171, RIGHT = 3172, Y = 3173,
            CLEAR = 3174, DOWN = 3175, OK = 3176, Z = 3177, A = 3178, B = 3179, C = 3180, D = 3181,
        },
        TRAJECTORY_GUIDE = 3037, -- from the roof console (Roof_Console.lua): the active TV shows the Trajectory Guide
        MUSIC_PAGE = 3189,       -- DATA on the roof console (Roof_Console.lua): the active TV shows the music player
    },
    VOICE = {
        PROJECTION = 3038, -- VOICE PROJECTION on the roof console (Roof_Console.lua): KITT speaks
        CONTACTS = 3039,   -- 6RM on the steering wheel (Wheel.lua): contacts report from the radar
        -- From the map page (Center_Console.lua, Displays/Moving_Map/route.lua): a new route
        PLOT_COURSE = 3191,      -- "plotting a course"
        ROUTE_TO_AIRBASE = 3192, -- "setting a route to" + KITT_VOICE_ROUTE_AIRBASE, else "navigating to nearest airbase"
    },
    CHASE_CAMERA = { -- Systems/Chase_Camera.lua
        TOGGLE = 3194, -- key only: the chase camera on (F2) or off (F1)
    },
    TRAILER_RAMP = { -- Systems/Trailer_Ramp.lua, keys only
        TOGGLE = 3195, -- the ramp open or closed (by hand)
        AUTO = 3196,   -- its automatic on or off
    },
    NAVIGATION = { -- Systems/Navigation.lua
        PAGE = 3193, -- P AUX on the steering wheel (Wheel.lua): the next screen of the text display in guidance mode
    },
    MUSIC_PLAYER = { -- Systems/Music_Player.lua; RUN, STOP, FWD, REW on the roof console (Roof_Console.lua)
        PLAY = 3182, STOP = 3183, NEXT = 3184, PREVIOUS = 3185,
        -- From the center console on the music page (Center_Console.lua): arrows, OK, + and -
        SELECT = 3186, -- value -1 = up, 1 = down
        PLAY_SELECTED = 3187,
        VOLUME = 3188, -- value 1 = louder, -1 = quieter
        PLAYLIST = 3190, -- value 1 = the next playlist, -1 = the previous one (N, E)
    },
    ROOF_CONSOLE = {
        BUTTONS = {
            SCAN = 3134, STOP = 3135, REW = 3136, COMM = 3137, TEST = 3138, SELECT = 3139, RESET = 3140, FWD = 3141,
            DATA = 3142, RUN = 3143, WHITE = 3144, RED = 3145,
        },
    },
}

-- Values of device_commands.EFM.ENGINE_START_STOP (EFM/src/aircraft.cpp). Cockpit Lua sends START and STOP, never the
-- toggle: a track records the dispatched command and replays it while the replayed cockpit dispatches it again.
engine_actions = { TOGGLE = 1, START = 2, STOP = 3 }
