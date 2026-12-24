-- Commands of the devices, grouped by the device that gets them; also used by the Input files. Never change an ID: key
-- bindings store it.
--   dofile(LockOn_Options.script_path .. "command_defs.lua")
device_commands = {
    -- The EFM gets these: they are bound without cockpit_device_id, so no Lua device sees them. Same numbers in
    -- EFM/src/aircraft.cpp.
    EFM = {
        LAUNCH_BAR_TOGGLE = 3300,
        LIFT_AXIS = 3301,         -- vertical lift axis: centre adds nothing, forward (-1) = 1.5 g up, back (+1) = 1 g down
        LIFT_UP_PRESS = 3302,     -- vertical lift keys: hold for 1.5 g up / 1 g down
        LIFT_UP_RELEASE = 3303,
        LIFT_DOWN_PRESS = 3304,
        LIFT_DOWN_RELEASE = 3305,
    },

    TV = {
        POWER = 3001,     -- FULL-ON VOL push: toggles power on each press
        CONTRAST = 3002,  -- CONTRAST knob, 0..1
        FINE_TUNE = 3003, -- lower dial, 0..1
        CHANNEL = 3004,   -- upper dial, 0..0.9 in steps of 0.1 (channels 0..9)
    },

    ATARI = {
        SHIFT = 3200, -- held SHIFT from an input binding (1 down, 0 up)
        -- Keys: 1 while pressed, 0 when released
        KEYS = {
            ESC = 3100, ["1"] = 3101, ["2"] = 3102, ["3"] = 3103, ["4"] = 3104, ["5"] = 3105, ["6"] = 3106,
            ["7"] = 3107, ["8"] = 3108, ["9"] = 3109, ["0"] = 3110, LESS = 3111, GREATER = 3112, BACKSPACE = 3113,
            BREAK = 3114, TAB = 3115, Q = 3116, W = 3117, E = 3118, R = 3119, T = 3120, Y = 3121, U = 3122, I = 3123,
            O = 3124, P = 3125, MINUS = 3126, EQUALS = 3127, RETURN = 3128, CONTROL = 3129, A = 3130, S = 3131,
            D = 3132, F = 3133, G = 3134, H = 3135, J = 3136, K = 3137, L = 3138, SEMICOLON = 3139, PLUS = 3140,
            ASTERISK = 3141, CAPS = 3142, SHIFT_L = 3143, Z = 3144, X = 3145, C = 3146, V = 3147, B = 3148, N = 3149,
            M = 3150, COMMA = 3151, PERIOD = 3152, SLASH = 3153, SHIFT_R = 3154, INVERSE = 3155, SPACE = 3156,
            HELP = 3157, START = 3158, SELECT = 3159, OPTION = 3160, RESET = 3161,
        },
    },
}
