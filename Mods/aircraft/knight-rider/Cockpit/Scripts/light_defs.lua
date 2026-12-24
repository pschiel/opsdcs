-- Brightness of the lights: the values that the devices write to the arguments of their lights (argument_defs.lua).
-- NAME: lit, NAME_DIM: the dim stage with power. Without a dim value, the light is dark until it is lit.
-- The model: the buttons, GUIDANCE and SYST. RDY show their lit paint from 0.11, so dim at most 0.1 and lit from 0.12.
-- The startup lamps: lit from 0.02.
lights = {
    -- All buttons of the consoles, the steering wheel, POWER and the drive modes, and the labels of the roof console.
    -- A device that needs other values gets its own BUTTON / BUTTON_DIM in its group.
    BUTTON = 0.15,
    BUTTON_DIM = 0.003,
    STARTUP = 0.07, -- the startup lamps POWER, FUEL ON, MIN RPM, IGNITORS, lit by the startup sequence (Electrics.lua)

    ELECTRICS = {
        DASH_BRIGHTNESS = 0.05, -- glow of all bars, lamp rows and lamp groups: one argument in the model
    },
    WHEEL = {
        LOGO = 0.05, -- logo on the horn
        BUTTON = 0.15, -- the 20 buttons: pressed
        BUTTON_DIM = 0.003, -- with power
    },
    CENTER_CONSOLE = {
        KEYPAD = 0.03, -- backlight of the keypad
        BUTTON = 0.15, -- MODE, SET, SYST, INIT, A to D, ...: pressed
        BUTTON_DIM = 0.003, -- with power
        KEY = 0.15, -- the keys of the keypad (CODING SPACEMAP): pressed
        KEY_DIM = 0.003, -- with power
    },
    ROOF_CONSOLE = {
        BUTTON = 0.15, -- SCAN, STOP, ...: pressed
        BUTTON_DIM = 0.003, -- with power
        LABEL = 0.15, -- INTEGRITY, SCANNING, KNIGHT 2000, ...: lit
        LABEL_DIM = 0.003, -- with power
    },
    DRIVE = {
        CRUISE = 0.15, -- the cruise lamps beside the voice box
    },
    VOICE = {
        BUTTON = 0.15, -- AIR, OIL, S1, S2, P1 to P4 beside the voice box, lit by the startup sequence (Electrics.lua)
        BUTTON_DIM = 0.008, -- the same buttons with power, before the startup sequence
        CELL = 0.6,    -- a full cell of the voice box (start of KITT_VOICE_BRIGHTNESS)
    },
    -- LCD segments: LCD = lit characters (0 to 1), LCD_UNLIT = faint glow of all segments while the display is on. The LCD
    -- page keeps only 8 bits, so UNLIT needs more than 0.01.
    SPEEDOMETER = {
        LABEL = 1, -- MPH
        LABEL_DIM = 0.25,
        LCD = 0.37,
        LCD_UNLIT = 0.045,
    },
    TACHOMETER = {
        LABEL = 1, -- kRPM
        LABEL_DIM = 0.25,
        LCD = 0.37,
        LCD_UNLIT = 0.045,
    },
    NAVIGATION = {
        GUIDANCE = 0.13,
        GUIDANCE_DIM = 0.025,
        SYST_RDY = 0.13,
        SYST_RDY_DIM = 0.025,
        LCD_NUMBER = 0.37,
        LCD_NUMBER_UNLIT = 0.045,
        LCD_TEXT = 0.3,
        LCD_TEXT_UNLIT = 0.05,
    },
    -- Start values of KITT_LEVEL_<NAME> in Lights.lua: brightness of each lamp while it is on
    LIGHTS = {
        HEADLIGHTS = 0.7,
        HEADLIGHT_BEAMS = 0.6,
        FOG = 0.8,          -- the fog lamps
        FOG_BEAMS = 0.48,   -- their two Spot lights
        TAIL = 0.02,        -- red rear lamps with the parking lights
        BRAKE = 0.7,
        REVERSE = 0.7,
        TURN = 0.7,         -- red rear lamps while they blink
        MARKER_FRONT = 0.5, -- side markers
        MARKER_REAR = 0.2,
        PLATE = 0.3,        -- license plate
        DOME = 0.5,
        FOOTWELL = 0.5,
        UNDERGLOW = 1.0,    -- the red lights at the wheels (SPM)
        NOZZLES = 1.0,      -- glow of the nozzles in the rear panel (SPM, Wings.lua)
        NAV_LIGHTS = 0.8,   -- glow of the red and green lamps on the wings (Wings.lua)
        NAV_BEAMS = 0.8,    -- their Point lights, which light the wings
    },
}
