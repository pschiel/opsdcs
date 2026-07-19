OpsdcsCrew["A-10C_2"] = {
    options = {
        showHighlights = true,
        playSounds = false,
    },
    procedures = {
        {
            name = "Cold Start",
            start_state = "coldstart",
        },
    },
    states = {
        -- Cold Start
        ["coldstart"] = {
            text = "Coldstart",
            conditions = {
            },
            next_state = "coldstart-complete",
        },
        ["coldstart-complete"] = {
            text = "Cold start complete",
        },
    },
    args = {
        -- non-clickable mainpanel/control args
        ["CANOPY_7"] = 7,
        ["LEFT_ENGINE_THROTTLE_8"] = 8,
        ["RIGHT_ENGINE_THROTTLE_9"] = 9,
        ["STICK_PITCH_10"] = 10,
        ["STICK_ROLL_11"] = 11,
        ["RUDDER_PEDALS_93"] = 93,
        ["WHEEL_BRAKE_RIGHT_94"] = 94,
        ["WHEEL_BRAKE_LEFT_95"] = 95,

        -- clickabledata.lua-derived element names (arg -> element mapping)
        ["PNT-LVR-RWR"] = 16, -- Adjust Display Brightness
        ["PNT-LVR-ADI-KNOB"] = 22, -- ADI Pitch Trim Knob
        ["PNT-LVR-HSI-CRS"] = 44, -- Course Set Knob
        ["PNT-LVR-HSI-HDG"] = 45, -- Heading Set Knob
        ["PNT-ALT-LEVR-R"] = 60, -- ELECT/PNEU
        ["PNT-ALT-LEVR-L"] = 62, -- Set Pressure
        ["PNT-LVR-WATCH-SET"] = 68, -- Toggle Clock and Elapsed Time Modes
        ["PNT-LVR-WATCH-CTRL"] = 69, -- Start, Stop and Reset Elapsed Timer
        ["PTR-EXT-STORES-JETT"] = 101, -- Emergency Jettison External Stores
        ["PTR-FIRE-LENG-PULL"] = 102, -- Left Engine Fire T-Handle
        ["PTR-FIRE-APU-PULL"] = 103, -- APU Fire T-Handle
        ["PTR-FIRE-RENG-PULL"] = 104, -- Right Engine Fire T-Handle
        ["PTR-FIRE-EXTING-DISCH"] = 105, -- Fire Extinguishing Agent Discharge
        ["PTR-FSCP-EXT-TANKS-WING"] = 106, -- External Wing Tanks Boost Pumps
        ["PTR-FSCP-EXT-TANKS-FUS"] = 107, -- External Fuselage Tank Boost Pump
        ["PTR-FSCP-TK-GATE"] = 108, -- Tank Gate
        ["PTR-FSCP-CROSS-FEED"] = 109, -- Cross Feed
        ["PTR-FSCP-BOOST-PUMPS-WING-L"] = 110, -- Boost Pumps Left Wing
        ["PTR-FSCP-BOOST-PUMPS-WING-R"] = 111, -- Boost Pumps Right Wing
        ["PTR-FSCP-BOOST-PUMPS-MAIN-L"] = 112, -- Boost Pumps Main Fuselage Left
        ["PTR-FSCP-BOOST-PUMPS-MAIN-R"] = 113, -- Boost Pumps Main Fuselage Right
        ["PTR-FSCP-SIG-AMPL"] = 114, -- Signal Amplifier Norm/Override
        ["PTR-FSCP-LINE-CHECK"] = 115, -- Line Check
        ["PTR-FSCP-RCVR-LT"] = 116, -- Refueling Lighting Dial
        ["PTR-FSCP-FILLDISABLE-WING-L"] = 117, -- Fill Disable Wing Left
        ["PTR-FSCP-FILLDISABLE-WING-R"] = 118, -- Fill Disable Wing Right
        ["PTR-FSCP-FILLDISABLE-MAIN-L"] = 119, -- Fill Disable Main Left
        ["PTR-FSCP-FILLDISABLE-MAIN-R"] = 120, -- Fill Disable Main Right
        ["PTR-FSCP-RCVR-LEVER"] = 121, -- Aerial Refueling Slipway Control Lever
        ["PTR-FUEL-FLOW-L"] = 122, -- Left Engine Fuel Flow Control
        ["PTR-FUEL-FLOW-R"] = 123, -- Right Engine Fuel Flow Control
        ["PTR-ENGINE-OPER-L"] = 124, -- Engine Operate Left
        ["PTR-ENGINE-OPER-R"] = 125, -- Engine Operate Right
        ["PTR-APU-START"] = 126, -- APU On/Off
        ["PTR-LG-WRN-SILENCE"] = 127, -- Landing Gear Horn Silence Button
        ["PTR-THROTTLE-FRICTION"] = 128, -- Throttle Friction Control
        ["PTR-LCP-EAC"] = 129, -- EAC On/Off
        ["PTR-LCP-RDRALTM"] = 130, -- Radar Altimeter Normal/Disabled
        ["PTR-LCP-AUTOPILOT-ENGAGE"] = 131, -- Autopilot Engage/Disengage
        ["PTR-LCP-AUTOPILOT-PATH-ALT"] = 132, -- Autopilot Mode Select Switch
        ["PTR-ANARC186-VHFAM-VOLUME"] = 133, -- Volume
        ["PTR-ANARC186-VHFAM-SQUELCH"] = 134, -- Squelch / TONE
        ["PTR-ANARC186-VHFAM-FREQEMER-CONTROL"] = 135, -- Frequency Selection Dial
        ["PTR-ANARC186-VHFAM-LOAD"] = 136, -- Load
        ["PTR-ANARC186-VHFAM-PRESET"] = 137, -- Preset Channel Selector
        ["PTR-ANARC186-VHFAM-MODE"] = 138, -- Frequency Mode Dial
        ["PTR-ANARC186-VHFAM-FREQ-1"] = 139, -- Frequency Selector the 1st
        ["PTR-ANARC186-VHFAM-FREQ-2"] = 140, -- Frequency Selector the 2nd
        ["PTR-ANARC186-VHFAM-FREQ-3"] = 141, -- Frequency Selector the 3rd
        ["PTR-ANARC186-VHFAM-FREQ-4"] = 142, -- Frequency Selector the 4th
        ["PTR-ANARC186-VHFFM-VOLUME"] = 147, -- Volume
        ["PTR-ANARC186-VHFFM-SQUELCH"] = 148, -- Squelch / TONE
        ["PTR-ANARC186-VHFFM-FREQEMER-CONTROL"] = 149, -- Frequency Selection Dial
        ["PTR-ANARC186-VHFFM-LOAD"] = 150, -- Load
        ["PTR-ANARC186-VHFFM-PRESET"] = 151, -- Preset Channel Selector
        ["PTR-ANARC186-VHFFM-MODE"] = 152, -- Frequency Mode Dial
        ["PTR-ANARC186-VHFFM-FREQ-1"] = 153, -- Frequency Selector the 1st
        ["PTR-ANARC186-VHFFM-FREQ-2"] = 154, -- Frequency Selector the 2nd
        ["PTR-ANARC186-VHFFM-FREQ-3"] = 155, -- Frequency Selector the 3rd
        ["PTR-ANARC186-VHFFM-FREQ-4"] = 156, -- Frequency Selector the 4th
        ["PTR-ANARC164-CHANNEL-SELECTOR"] = 161, -- Preset Channel Selector
        ["PTR-ANARC164-100MHZ-SELECTOR"] = 162, -- 100 MHz Selector
        ["PTR-ANARC164-10MHZ-SELECTOR"] = 163, -- 10 MHz Selector
        ["PTR-ANARC164-1MHZ-SELECTOR"] = 164, -- 1 MHz Selector
        ["PTR-ANARC164-0.1MHZ-SELECTOR"] = 165, -- 0.1 MHz Selector
        ["PTR-ANARC164-0.025MHZ-SELECTOR"] = 166, -- 0.025 MHz Selector
        ["PTR-ANARC164-FREQMODE"] = 167, -- Frequency Mode Dial
        ["PTR-ANARC164-FUNCTION"] = 168, -- Function Dial
        ["PTR-ANARC164-SQUELCH"] = 170, -- Squelch
        ["PTR-ANARC164-VOLUME"] = 171, -- Volume
        ["PTR-ANARC164-TEST-DISPLAY"] = 172, -- Test Display
        ["PTR-ANARC164-STATUS"] = 173, -- Status
        ["PTR-EFCP-SPDBK-EMER-RETR"] = 174, -- Speed Brake Emergency Retract
        ["PTR-EFCP-PTCHROLL-TRIM"] = 175, -- Pitch/Roll Trim Norm/Emergency Override
        ["PTR-EFCP-TRIM-LWINGDN"] = 176, -- Trim Emergency Left Wing Down
        ["PTR-EFCP-AILERON-EMER-DISENGAGE"] = 177, -- Aileron Emergency Disengage
        ["PTR-EFCP-ELEVATOR-EMER-DISENGAGE"] = 180, -- Elevator Emergency Disengage
        ["PTR-EFCP-FLAP-EMER-RETR"] = 183, -- Flaps Emergency Retract
        ["PTR-EFCP-MRFCS"] = 184, -- Manual Reversion Flight Control System (MRFCS)
        ["PTR-SASP-YAW-SASENGAGE-L"] = 185, -- Yaw SAS Engage left
        ["PTR-SASP-YAW-SASENGAGE-R"] = 186, -- Yaw SAS Engage right
        ["PTR-SASP-PITCH-SASENGAGE-L"] = 187, -- Pitch SAS Engage left
        ["PTR-SASP-PITCH-SASENGAGE-R"] = 188, -- Pitch SAS Engage right
        ["PTR-SASP-MONITOR-TEST"] = 189, -- Monitor Test Left/Right
        ["PTR-SASP-TO-TRIM"] = 190, -- Set Takeoff Trim
        ["PTR-ALCP-RSIL"] = 193, -- Refuel Status Indexer Lights
        ["PTR-ALCP-NVIS-LTS"] = 194, -- Nightvision Lights
        ["PTR-ALCP-HARSSAS"] = 196, -- HARS-SAS Override/NORM
        ["PTR-ALCP-SIGLIGHTS-LAMP-TEST"] = 197, -- Test Cockpit Indication Lights
        ["PTR-ALCP-FDBAL-TEST"] = 198, -- Fire Detect Bleed Air Test
        ["PTR-IFFCP-CODE"] = 199, -- Code
        ["PTR-IFFCP-MASTER"] = 200, -- Master
        ["PTR-IFFCP-OUT-AUDIO-LIGHT"] = 201, -- Audio/light
        ["PTR-IFFCP-TEST-M-1"] = 202, -- Test M-1
        ["PTR-IFFCP-TEST-M-2"] = 203, -- Test M-2
        ["PTR-IFFCP-TEST-M-3A"] = 204, -- Test M-3A
        ["PTR-IFFCP-TEST-M-C"] = 205, -- Test M-C
        ["PTR-IFFCP-RADTEST"] = 206, -- RAD Test/Mon
        ["PTR-IFFCP-MIC-IDENT"] = 207, -- Ident/Mic
        ["PTR-IFFCP-ON-OUT"] = 208, -- IFF On/Out
        ["PTR-IFFCP-MODE1-WHEEL1"] = 209, -- MODE1-WHEEL1
        ["PTR-IFFCP-MODE1-WHEEL2"] = 210, -- MODE1-WHEEL2
        ["PTR-IFFCP-MODE3A-WHEEL1"] = 211, -- MODE3A-WHEEL1
        ["PTR-IFFCP-MODE3A-WHEEL2"] = 212, -- MODE3A-WHEEL2
        ["PTR-IFFCP-MODE3A-WHEEL3"] = 213, -- MODE3A-WHEEL3
        ["PTR-IFFCP-MODE3A-WHEEL4"] = 214, -- MODE3A-WHEEL4
        ["PTR-INTERCOM-HM"] = 237, -- HM Switch
        ["PTR-INTERCOM-VOL"] = 238, -- Intercom volume
        ["PTR-INTERCOM-MODE"] = 239, -- Selector switch
        ["PTR-INTERCOM-CALL"] = 240, -- Call button
        ["PTR-EPP-APU-GEN-PWR"] = 241, -- APU Generator On/Off
        ["PTR-EPP-INVERTER"] = 242, -- Inverter Switch
        ["PTR-EPP-EMER-FLOOD"] = 243, -- Emergency Flood Light
        ["PTR-EPP-AC-GEN-PWR-L"] = 244, -- Left AC Generator Power
        ["PTR-EPP-AC-GEN-PWR-R"] = 245, -- Right AC generator Power
        ["PTR-EPP-BATTERY-PWR"] = 246, -- Battery Power
        ["PTR-TACAN-TEST"] = 259, -- Test TACAN Signal on HSI
        ["PTR-TACAN-VOL"] = 261, -- Signal Volume
        ["PTR-TACAN-MODE"] = 262, -- Mode Dial
        ["PTR-HARS-CP-SLAVE"] = 270, -- HARS SLAVE-DG mode
        ["PTR-HARS-CP-LATITUDE"] = 271, -- HARS Latitude Dial
        ["PTR-HARS-CP-MAG-VAR"] = 272, -- HARS MAG VAR
        ["PTR-HARS-CP-N-S"] = 273, -- HARS N/S toggle switch
        ["PTR-ENVCP-OXY-TEST"] = 275, -- Oxygen Indicator Test
        ["PTR-ENVCP-WINDSHIELD-DEFOG"] = 276, -- Windshield Defog/Deice
        ["PTR-ENVCP-CANOPY-DEFOG"] = 277, -- Canopy Defog
        ["PTR-ENVCP-WINDSHIELD-RREMOVE-WASH"] = 278, -- Windshield Rain Removal/Wash
        ["PTR-ENVCP-PITOT-HEAT"] = 279, -- Pitot Heater
        ["PTR-ENVCP-BLEED-AIR"] = 280, -- Bleed Air
        ["PTR-ENVCP-TEMP-PRESS"] = 282, -- Temperature/Pressure Control
        ["PTR-ENVCP-MAIN-AIR-SUPPLY"] = 283, -- Main Air Supply
        ["PTR-ENVCP-FLOW-LEVEL"] = 284, -- Flow Level Control
        ["PTR-ENVCP-CABIN-AIR-COND-OPER-COLD"] = 285, -- Air Conditioner to COLD
        ["PTR-ENVCP-TEM-LEVEL"] = 286, -- Temp Level Control
        ["PTR-LGHTCP-POSITION"] = 287, -- Position Lights, FLASH/OFF/STEADY
        ["PTR-LGHTCP-FORMATION"] = 288, -- Formation Lights
        ["PTR-LGHTCP-ANTICOLLISION"] = 289, -- Anticollision Lights
        ["PTR-LGHTCP-ENG-INST"] = 290, -- Engine Instruments Lights
        ["PTR-LGHTCP-NOSE-ILLUM"] = 291, -- Nose Illumination
        ["PTR-LGHTCP-FLIGHT-INST"] = 292, -- Flight Instruments Lights
        ["PTR-LGHTCP-AUX-INST"] = 293, -- Auxiliary Instruments Lights
        ["PTR-LGHTCP-SIGNAL-LTS"] = 294, -- Signal Lights
        ["PTR-LGHTCP-ACCEL-COMP"] = 295, -- Accelerometer & Compass Lights
        ["PTR-LGHTCP-FLOOD"] = 296, -- Flood Light
        ["PTR-LGHTCP-CONSOLE"] = 297, -- Console Light
        ["PNT-BTN-MFD-L-01"] = 300, -- OSB 1
        ["PNT-BTN-MFD-L-02"] = 301, -- OSB 2
        ["PNT-BTN-MFD-L-03"] = 302, -- OSB 3
        ["PNT-BTN-MFD-L-04"] = 303, -- OSB 4
        ["PNT-BTN-MFD-L-05"] = 304, -- OSB 5
        ["PNT-BTN-MFD-L-06"] = 305, -- OSB 6
        ["PNT-BTN-MFD-L-07"] = 306, -- OSB 7
        ["PNT-BTN-MFD-L-08"] = 307, -- OSB 8
        ["PNT-BTN-MFD-L-09"] = 308, -- OSB 9
        ["PNT-BTN-MFD-L-10"] = 309, -- OSB 10
        ["PNT-BTN-MFD-L-11"] = 310, -- OSB 11
        ["PNT-BTN-MFD-L-12"] = 311, -- OSB 12
        ["PNT-BTN-MFD-L-13"] = 312, -- OSB 13
        ["PNT-BTN-MFD-L-14"] = 313, -- OSB 14
        ["PNT-BTN-MFD-L-15"] = 314, -- OSB 15
        ["PNT-BTN-MFD-L-16"] = 315, -- OSB 16
        ["PNT-BTN-MFD-L-17"] = 316, -- OSB 17
        ["PNT-BTN-MFD-L-18"] = 317, -- OSB 18
        ["PNT-BTN-MFD-L-19"] = 318, -- OSB 19
        ["PNT-BTN-MFD-L-20"] = 319, -- OSB 20
        ["PNT-MFCD-L-ADJ-DN"] = 320, -- Moving Map Scale Adjust Decrease
        ["PNT-MFCD-L-DSP-DN"] = 321, -- Decrease Backlight Brightness
        ["PNT-MFD-L-BRT-DN"] = 322, -- Decrease Brightness
        ["PNT-MFD-L-CON-DN"] = 323, -- Decrease Contrast
        ["PNT-MFD-L-SYM-DN"] = 324, -- Decrease Symbol Levels
        ["PNT-LVR-MFD-L"] = 325, -- DAY/NIGHT/OFF
        ["PNT-BTN-MFD-R-01"] = 326, -- OSB 1
        ["PNT-BTN-MFD-R-02"] = 327, -- OSB 2
        ["PNT-BTN-MFD-R-03"] = 328, -- OSB 3
        ["PNT-BTN-MFD-R-04"] = 329, -- OSB 4
        ["PNT-BTN-MFD-R-05"] = 330, -- OSB 5
        ["PNT-BTN-MFD-R-06"] = 331, -- OSB 6
        ["PNT-BTN-MFD-R-07"] = 332, -- OSB 7
        ["PNT-BTN-MFD-R-08"] = 333, -- OSB 8
        ["PNT-BTN-MFD-R-09"] = 334, -- OSB 9
        ["PNT-BTN-MFD-R-10"] = 335, -- OSB 10
        ["PNT-BTN-MFD-R-11"] = 336, -- OSB 11
        ["PNT-BTN-MFD-R-12"] = 337, -- OSB 12
        ["PNT-BTN-MFD-R-13"] = 338, -- OSB 13
        ["PNT-BTN-MFD-R-14"] = 339, -- OSB 14
        ["PNT-BTN-MFD-R-15"] = 340, -- OSB 15
        ["PNT-BTN-MFD-R-16"] = 341, -- OSB 16
        ["PNT-BTN-MFD-R-17"] = 342, -- OSB 17
        ["PNT-BTN-MFD-R-18"] = 343, -- OSB 18
        ["PNT-BTN-MFD-R-19"] = 344, -- OSB 19
        ["PNT-BTN-MFD-R-20"] = 345, -- OSB 20
        ["PNT-MFCD-R-ADJ-DN"] = 346, -- Moving Map Scale Adjust Decrease
        ["PNT-MFCD-R-DSP-DN"] = 347, -- Decrease Backlight Brightness
        ["PNT-MFD-R-BRT-DN"] = 348, -- Decrease Brightness
        ["PNT-MFD-R-CON-DN"] = 349, -- Decrease Contrast
        ["PNT-MFD-R-SYM-DN"] = 350, -- Decrease Symbol Levels
        ["PNT-LVR-MFD-R"] = 351, -- DAY/NIGHT/OFF
        ["PNT-BTN-CMSP-ARW1"] = 352, -- Edit Program Value
        ["PNT-BTN-CMSP-ARW2"] = 353, -- Edit Program Value
        ["PNT-BTN-CMSP-ARW3"] = 354, -- Edit Program Value
        ["PNT-BTN-CMSP-ARW4"] = 355, -- Edit Program Value
        ["PNT-BTN-CMSP-BRT-DN"] = 356, -- Cycle Program or Value Down
        ["PNT-BTN-CMSP-RTN"] = 357, -- Save and Return Program
        ["PNT-TMB-CMSP-JTSN"] = 358, -- Jettison Countermeasures
        ["PNT-LEV-CMSP-BRT"] = 359, -- Adjust Display Brightness
        ["PNT-TMB-CMSP-MWS"] = 360, -- Missile Warning System (MWS). Left mouse - OFF, Right mouse - ON/MENU (No Function)
        ["PNT-TMB-CMSP-JMR"] = 361, -- Electronic Countermeasure Jammer (JMR). Left mouse - OFF, Right mouse - ON/MENU (No Function)
        ["PNT-TMB-CMSP-RWR"] = 362, -- Radar Warning Receiver (RWR). Left mouse - OFF, Right mouse - ON/MENU
        ["PNT-TMB-CMSP-DISP"] = 363, -- Countermeasure Dispenser (DISP). Left mouse - OFF, Right mouse - ON/MENU
        ["PNT-LEV-CMSP-MODE"] = 364, -- Master CMS Mode Select
        ["PNT-BTN-RWR-JMR"] = 365, -- Select Jammer Program
        ["PNT-BTN-RWR-MWS"] = 366, -- Cycle Missile Warning System Programs. No function
        ["PNT-LEV-RWR-BRT"] = 367, -- Adjust Display Brightness
        ["PNT-LEV-RWR-AUD"] = 368, -- Adjust RWR Volume
        ["PNT-BTN-RWR-PRI"] = 369, -- Toggle between 5 and 16 Priority Threats Displayed
        ["PNT-BTN-RWR-SEP"] = 370, -- Separate RWR Symbols
        ["PNT-BTN-RWR-UNK"] = 371, -- Display Unknown Threats
        ["PNT-TMB-AHCP-MARM"] = 375, -- Master Arm
        ["PNT-TMB-AHCP-GUNPAC"] = 376, -- Gun Arm Mode
        ["PNT-TMB-AHCP-LARM"] = 377, -- Laser Arm
        ["PNT-TMB-AHCP-TGP"] = 378, -- Targeting Pod Power On/Off
        ["PNT-TMB-AHCP-ALT"] = 379, -- Altimeter Source
        ["PNT-TMB-AHCP-TIME"] = 380, -- Day/Night HUD Mode
        ["PNT-TMB-AHCP-NORM"] = 381, -- NORM/Standby HUD Mode
        ["PNT-TMB-AHCP-CICU"] = 382, -- Turn CICU On/Off
        ["PNT-TMB-AHCP-JTRS"] = 383, -- JTRS Datalink On/Off
        ["PNT-TMB-AHCP-IFFCC"] = 384, -- Turn IFFCC On/Off/Test
        ["PNT-BTN-UFC-1"] = 385,
        ["PNT-BTN-UFC-2"] = 386,
        ["PNT-BTN-UFC-3"] = 387,
        ["PNT-BTN-UFC-4"] = 388,
        ["PNT-BTN-UFC-5"] = 389,
        ["PNT-BTN-UFC-6"] = 390,
        ["PNT-BTN-UFC-7"] = 391,
        ["PNT-BTN-UFC-8"] = 392,
        ["PNT-BTN-UFC-9"] = 393,
        ["PNT-BTN-UFC-HACK"] = 394, -- Display Hack Time
        ["PNT-BTN-UFC-0"] = 395,
        ["PNT-BTN-UFC-SPC"] = 396, -- Space
        ["PNT-BTN-UFC-FUNC"] = 397, -- Select Function Mode
        ["PNT-BTN-UFC-LTR"] = 398, -- Select Letter Mode
        ["PNT-BTN-UFC-CLR"] = 399, -- Clear
        ["PNT-BTN-UFC-ENT"] = 400, -- Enter
        ["PNT-BTN-UFC-MK"] = 401, -- Create Overhead Mark Point
        ["PNT-BTN-UFC-ALT"] = 402, -- Display and Adjust Altitude Alert Values
        ["PNT-BTN-UFC-MASTWARN"] = 403, -- Master Caution Light
        ["PNT-BTN-UFC-STEER-DN"] = 405,
        ["PNT-BTN-UFC-DATA-DN"] = 406,
        ["PNT-BTN-UFC-SEL-DN"] = 407,
        ["PNT-BTN-UFC-DEPR-DN"] = 408, -- Adjust Depressible Pipper
        ["PNT-BTN-UFC-INTEN-LFT"] = 409, -- Adjust HUD Brightness (Hold rocker)
        ["PNT-BTN-CDU-ARW-L1"] = 410, -- LSK 3L
        ["PNT-BTN-CDU-ARW-L2"] = 411, -- LSK 5L
        ["PNT-BTN-CDU-ARW-L3"] = 412, -- LSK 7L
        ["PNT-BTN-CDU-ARW-L4"] = 413, -- LSK 9L
        ["PNT-BTN-CDU-ARW-R1"] = 414, -- LSK 3R
        ["PNT-BTN-CDU-ARW-R2"] = 415, -- LSK 5R
        ["PNT-BTN-CDU-ARW-R3"] = 416, -- LSK 7R
        ["PNT-BTN-CDU-ARW-R4"] = 417, -- LSK 9R
        ["PNT-BTN-CDU-SYS"] = 418, -- Display System (SYS) Page
        ["PNT-BTN-CDU-NAV"] = 419, -- Display Navigation (NAV) Page
        ["PNT-BTN-CDU-WP"] = 420, -- Display Waypoint Menu (WP MENU) Page
        ["PNT-BTN-CDU-OSET"] = 421, -- Display Offset (OFFSET) Page
        ["PNT-BTN-CDU-FPM"] = 422, -- Display Flight Plan Menu (FPMENU) Page
        ["PNT-BTN-CDU-PREV"] = 423, -- Go to previous page
        ["PNT-BTN-CDU-DIMBRT-L"] = 424, -- Decrease Display Brightness
        ["PNT-BTN-CDU-1"] = 425,
        ["PNT-BTN-CDU-2"] = 426,
        ["PNT-BTN-CDU-3"] = 427,
        ["PNT-BTN-CDU-4"] = 428,
        ["PNT-BTN-CDU-5"] = 429,
        ["PNT-BTN-CDU-6"] = 430,
        ["PNT-BTN-CDU-7"] = 431,
        ["PNT-BTN-CDU-8"] = 432,
        ["PNT-BTN-CDU-9"] = 433,
        ["PNT-BTN-CDU-0"] = 434,
        ["PNT-BTN-CDU-PNT"] = 435,
        ["PNT-BTN-CDU-SLASH"] = 436,
        ["PNT-BTN-CDU-A"] = 437,
        ["PNT-BTN-CDU-B"] = 438,
        ["PNT-BTN-CDU-C"] = 439,
        ["PNT-BTN-CDU-D"] = 440,
        ["PNT-BTN-CDU-E"] = 441,
        ["PNT-BTN-CDU-F"] = 442,
        ["PNT-BTN-CDU-G"] = 443,
        ["PNT-BTN-CDU-H"] = 444,
        ["PNT-BTN-CDU-I"] = 445,
        ["PNT-BTN-CDU-J"] = 446,
        ["PNT-BTN-CDU-K"] = 447,
        ["PNT-BTN-CDU-L"] = 448,
        ["PNT-BTN-CDU-M"] = 449,
        ["PNT-BTN-CDU-N"] = 450,
        ["PNT-BTN-CDU-O"] = 451,
        ["PNT-BTN-CDU-P"] = 452,
        ["PNT-BTN-CDU-Q"] = 453,
        ["PNT-BTN-CDU-R"] = 454,
        ["PNT-BTN-CDU-S"] = 455,
        ["PNT-BTN-CDU-T"] = 456,
        ["PNT-BTN-CDU-U"] = 457,
        ["PNT-BTN-CDU-V"] = 458,
        ["PNT-BTN-CDU-W"] = 459,
        ["PNT-BTN-CDU-X"] = 460,
        ["PNT-BTN-CDU-Y"] = 461,
        ["PNT-BTN-CDU-Z"] = 462,
        ["PNT-BTN-CDU-PG-DN"] = 463, -- Page Down To Additional Pages When Available
        ["PNT-BTN-CDU-V1"] = 464, -- No function
        ["PNT-BTN-CDU-V2"] = 465, -- No function
        ["PNT-BTN-CDU-MK"] = 466, -- Create Overhead Mark Point
        ["PNT-BTN-CDU-BCK"] = 467, -- Erase Single Character. Hold for repeated erase
        ["PNT-BTN-CDU-SPC"] = 468, -- Insert Space Into Scratchpad
        ["PNT-BTN-CDU-BLANC-L"] = 469, -- Scroll Waypoint Names During Search
        ["PNT-BTN-CDU-CLR"] = 470, -- Erase Entire Scratchpad
        ["PNT-BTN-CDU-FA"] = 471, -- Fault Acknowledge/Clear Fault Display
        ["PNT-BTN-CDU-MINUS"] = 472, -- Increment/Decrement Data Indicated With +/- Symbol
        ["PNT-LVR-STEER-PT-SEL-SWITCH"] = 473, -- Use Steerpoint From Active Flight Plan
        ["PNT-TMB-STEER-SPRING-LD-SWITCH"] = 474, -- Toggle Steerpoint
        ["PNT-LEV-PAGE-SEL-SWITCH"] = 475, -- CDU Page Select
        ["PTR-TMB-CDU-SWITCH"] = 476, -- CDU Power On/Off
        ["PTR-TMB-EGI-SWITCH"] = 477, -- EGI Power On/Off
        ["PNT-BTN-UFC-FWD"] = 531, -- Control VHF AM Radio
        ["PNT-BTN-UFC-MID"] = 532, -- No function
        ["PNT-BTN-UFC-AFT"] = 533, -- No Function
        ["PNT-BTN-UFC-ADD-4"] = 534, -- Toggle ARC-210 RT2 Status (long press)
        ["PNT-BTN-UFC-ADD-5"] = 535, -- No Function
        ["PNT-BTN-UFC-ADD-6"] = 536, -- No Function
        ["HVI_switch_point"] = 550, -- Scorpion HMCS Power
        ["VHFUHF1P"] = 551, -- ARC-210, master switch
        ["VHFUHF2P"] = 552, -- ARC-210, channel select knob
        ["VHFUHF3P"] = 553, -- ARC-210, secondary switch
        ["VHFUHF4P"] = 554, -- ARC-210, 100 MHz Selector
        ["VHFUHF5P"] = 555, -- ARC-210, 10 MHz Selector
        ["VHFUHF6P"] = 556, -- ARC-210, 1 MHz Selector
        ["VHFUHF7P"] = 557, -- ARC-210, 100 KHz Selector
        ["VHFUHF8P"] = 558, -- ARC-210, 25  KHz Selector
        ["VHFUHF23P"] = 559, -- ARC-210, brightness decrease
        ["VHFUHF22P"] = 560, -- ARC-210, brightness increase
        ["VHFUHF21P"] = 561, -- ARC-210, lower FSK
        ["VHFUHF20P"] = 562, -- ARC-210, middle FSK
        ["VHFUHF19P"] = 563, -- ARC-210, upper FSK
        ["VHFUHF18P"] = 564, -- ARC-210, Time of day send, No function
        ["VHFUHF17P"] = 565, -- ARC-210, Time of day receive, No function
        ["VHFUHF16P"] = 566, -- ARC-210, Global positioning system, No function
        ["VHFUHF15P"] = 567, -- ARC-210, Select receiver - transmitter, No function
        ["VHFUHF14P"] = 568, -- ARC-210, Squelch on/off
        ["VHFUHF13P"] = 569, -- ARC-210, Menu pages
        ["VHFUHF12P"] = 570, -- ARC-210, Amplitude modulation / frequency modulation select
        ["VHFUHF11P"] = 571, -- ARC-210, Transmit / receive function toggle
        ["VHFUHF10P"] = 572, -- ARC-210, Offset frequency
        ["VHFUHF9P"] = 573, -- ARC-210, Enter, No function
        ["PTR-OXYGENCP-EMERGENCY"] = 601, -- Oxygen Flow Emergency/Normal/Test Mask
        ["PTR-OXYGENCP-OXYGEN-DILUTER"] = 602, -- Oxygen Normal/100%
        ["PTR-OXYGENCP-SUPPLY"] = 603, -- Oxygen Supply On/Off
        ["PTR-NMSP-HARS"] = 605, -- HARS Backup Navigation Mode
        ["PTR-NMSP-EGI"] = 607, -- EGI Navigation Mode
        ["PTR-NMSP-TISL"] = 609, -- TISL No Function
        ["PTR-NMSP-STARTPT"] = 611, -- STEERPT Mode
        ["PTR-NMSP-ANCHR"] = 613, -- ANCHR Mode
        ["PTR-NMSP-TCN"] = 615, -- TCN Mode
        ["PTR-NMSP-ILS"] = 617, -- ILS Mode
        ["PTR-NMSP-ABLE-STOW"] = 621, -- ABLE-STOW ADI Localizer Bar
        ["PTR-FQIS-SELECT"] = 645, -- Fuel display selector
        ["PTR-FQIS-TEST"] = 646, -- Fuel Gauge Test
        ["PTR-DOWNLOCK-OVERRIDE"] = 651, -- Downlock Override
        ["PTR-TEMS-DATA"] = 652, -- TEMS DATA
        ["PTR-ANTI-SKID"] = 654, -- Anti Skid
        ["PTR-LIGHTS-LAND"] = 655, -- Land Taxi Lights
        ["PTR-CBP-AILERON-DISC-L"] = 666, -- AILERON DISC L
        ["PTR-CBP-AILERON-DISC-R"] = 667, -- AILERON DISC R
        ["PTR-CBP-SPS-RUDDER-AUTH-LIM"] = 668, -- SPS & RUDDER AUTH LIMIT
        ["PTR-CBP-ELEVATION-DISC-L"] = 669, -- ELEVATION DISC L
        ["PTR-CBP-ELEVATION-DISC-R"] = 670, -- ELEVATION DISC R
        ["PTR-CBP-AILERON-TAB-L"] = 671, -- AILERON TAB L
        ["PTR-CBP-AILERON-TAB-R"] = 672, -- AILERON TAB R
        ["PTR-CBP-EMER-FLAP"] = 673, -- EMER FLAP
        ["PTR-CBP-EMER-TRIM"] = 674, -- EMER TRIM
        ["PTR-CBP-LAND-GEAR"] = 675, -- LAND GEAR
        ["PTR-CBP-ENGINE-START-L"] = 676, -- ENGINE START L
        ["PTR-CBP-ENGINE-START-R"] = 677, -- ENGINE START R
        ["PTR-CBP-APU-CONT"] = 678, -- APU CONT
        ["PTR-CBP-ANG-IGNITOR-1"] = 679, -- ENG IGNITOR L/R-1
        ["PTR-CBP-ANG-IGNITOR-2"] = 680, -- ENG IGNITOR L/R-2
        ["PTR-CBP-EMER-FUEL-SHUTOFF-ENG-L"] = 681, -- EMER FUEL SHUTOFF ENG L
        ["PTR-CBP-EMER-FUEL-SHUTOFF-ENG-R"] = 682, -- EMER FUEL SHUTOFF ENG R
        ["PTR-CBP-DC-FUEL-PUMP"] = 683, -- DC FUEL PUMP
        ["PTR-CBP-BLEED-AIR-CONT-L"] = 684, -- BLEED AIR CONT L
        ["PTR-CBP-BLEED-AIR-CONT-R"] = 685, -- BLEED AIR CONT R
        ["PTR-CBP-EXT-STORES-JETT-1"] = 686, -- EXT STORES JETT 1
        ["PTR-CBP-EXT-STORES-JETT-2"] = 687, -- EXT STORES JETT 2
        ["PTR-CBP-STBY-ATT-IND"] = 688, -- STBY ATT IND
        ["PTR-CBP-MASTER-CAUT"] = 689, -- MASTER CAUT
        ["PTR-CBP-PITOT-HEAT-AC"] = 690, -- PITOT HEAT AC
        ["PTR-CBP-IFF"] = 691, -- IFF
        ["PTR-CBP-UHF-COMM"] = 692, -- UHF COMM
        ["PTR-CBP-INTER-COMM"] = 693, -- INTER COMM
        ["PTR-CBP-GENERATOR-CONT-L"] = 694, -- GENERATOR CONT L
        ["PTR-CBP-GENERATOR-CONT-R"] = 695, -- GENERATOR CONT R
        ["PTR-CBP-CONVERTER-L"] = 696, -- CONVERTER L
        ["PTR-CBP-AUX-ESS-BUS-0A"] = 697, -- AUX ESS BUS 0A
        ["PTR-CBP-AUX-ESS-BUS-0B"] = 698, -- AUX ESS BUS 0B
        ["PTR-CBP-AUX-ESS-BUS-0C"] = 699, -- AUX ESS BUS 0C
        ["PTR-CBP-BATTERY-BUS-TRANS"] = 700, -- BATTERY BUS TRANS
        ["PTR-CBP-INVERTER-PWR"] = 701, -- INVERTER PWR
        ["PTR-CBP-INVERTER-CONT"] = 702, -- INVERTER CONT
        ["PTR-CBP-AUX-ESS-BUS-TIE"] = 703, -- AUX ESS BUS TIE
        ["PTR-STALLWCP-STALL"] = 704, -- Stall Volume
        ["PTR-STALLWCP-PEAK"] = 705, -- Peak Volume
        ["PTR-ANTSP-IFF"] = 706, -- IFF antenna switch
        ["PTR-ANTSP-UHF"] = 707, -- UHF antenna switch
        ["PTR-ANTSP-EGI-HQ-TOD"] = 708, -- EGI HQ TOD
        ["PTR-ARMGS-COVER"] = 709, -- Arm Ground Safety Override Cover
        ["PTR-ARMGS-OVERRIDE-SWITCH"] = 710, -- Arm Ground Safety Override Switch
        ["PTR-HARS-FAST-ERECT"] = 711, -- HARS Fast Erect
        ["PTR-CANOPY-OPEN"] = 712, -- Canopy Open/Hold/Close
        ["PNT-LNDGEAR"] = 716, -- Landing Gear Lever
        ["PNT-MIRROR-FRONT"] = 719, -- Toggle Mirrors
        ["PTR-BTN-ARM-DWNC-L"] = 722, -- Auxiliary Landing Gear Handle Lock button
        ["PTR-ARM-SEAT-HANDLE"] = 733, -- Seat Arm Handle
        ["PTR-ANARC164-LOAD"] = 735, -- Load button
        ["PTR-SEAT-ADJBUTTON"] = 770, -- Seat Height Adjustment
        ["PTR-FLAPS"] = 773, -- Flap Setting
        ["ANTI-G-VALVE-PTR"] = 776, -- Anti-G suit valve test button
        ["CANOPY-DISENGAGE-LEVER-PTR"] = 777, -- Internal canopy actuator disengage lever
        ["PTR-ZEROIZE-COVER"] = 778, -- Zeroise Cover
        ["PTR-ZEROIZE-SWITCH"] = 779, -- Zeroise Switch
        ["PTR-DELAY-SWITCH"] = 780, -- Delay Switch
        ["PTR-LVR-PANKY58-PLAIN"] = 781, -- C/RAD switch
        ["PTR-LVR-PANKY58-1TO5"] = 782, -- Full switch
        ["PTR-LVR-PANKY58-MODE"] = 783, -- Mode switch
        ["PTR-TMB-PANKY58-POWER"] = 784, -- Power switch
        ["PTR-CNP-JETT-BTN"] = 786, -- Canopy Jettison Lever Unlock Button
        ["BOARD-LADDER-COVER-PTR"] = 787, -- Extend boarding ladder cover
        ["BOARD-LADDER-BUTTON-PTR"] = 788, -- Extend boarding ladder button
        ["DVADR-RC-FUNC-CONTROL-SW-PTR"] = 789, -- Function control toggle switch
        ["DVADR-VIDEO-SW-PTR"] = 790, -- Video selector toggle switch (N/A)
        ["ACCEL_KNOB_PTR"] = 904, -- Push to set
        ["stick_visibility_PNT"] = 999, -- Hide Stick toggle
    },
    excludeDebugArgs = {
        [600] = true,
        [1020] = true,
        [1021] = true,
        [1023] = true,
        [1030] = true,
        [1031] = true,
        [1034] = true,
        [1035] = true,
        [1036] = true,
        [1039] = true,
    },
    params = {
        "BASE_SENSOR_ALTIMETER_ATMO_PRESSURE_HG",
        "BASE_SENSOR_AOA",
        "BASE_SENSOR_AOS",
        "BASE_SENSOR_BAROALT",
        "BASE_SENSOR_CANOPY_POS",
        "BASE_SENSOR_CANOPY_STATE",
        "BASE_SENSOR_FFB_PEDALS_FACTOR",
        "BASE_SENSOR_FFB_PEDALS_FRICTION",
        "BASE_SENSOR_FFB_PEDALS_NEUTRAL",
        "BASE_SENSOR_FFB_STICK_FACTOR_X",
        "BASE_SENSOR_FFB_STICK_FACTOR_Y",
        "BASE_SENSOR_FFB_STICK_FRICTION_AMP_X",
        "BASE_SENSOR_FFB_STICK_FRICTION_AMP_Y",
        "BASE_SENSOR_FFB_STICK_FRICTION_FREQ_X",
        "BASE_SENSOR_FFB_STICK_FRICTION_FREQ_Y",
        "BASE_SENSOR_FFB_STICK_NEUTRAL_X",
        "BASE_SENSOR_FFB_STICK_NEUTRAL_Y",
        "BASE_SENSOR_FLAPS_POS",
        "BASE_SENSOR_FLAPS_RETRACTED",
        "BASE_SENSOR_FUEL_TOTAL",
        "BASE_SENSOR_GEAR_HANDLE",
        "BASE_SENSOR_HEADING",
        "BASE_SENSOR_HELI_COLLECTIVE",
        "BASE_SENSOR_HELI_CORRECTION",
        "BASE_SENSOR_HORIZONTAL_ACCEL",
        "BASE_SENSOR_IAS",
        "BASE_SENSOR_LATERAL_ACCEL",
        "BASE_SENSOR_LEFT_ENGINE_FAN_RPM",
        "BASE_SENSOR_LEFT_ENGINE_FUEL_CONSUPMTION",
        "BASE_SENSOR_LEFT_ENGINE_RPM",
        "BASE_SENSOR_LEFT_ENGINE_TEMP_BEFORE_TURBINE",
        "BASE_SENSOR_LEFT_GEAR_DOWN",
        "BASE_SENSOR_LEFT_GEAR_UP",
        "BASE_SENSOR_LEFT_THROTTLE_POS",
        "BASE_SENSOR_LEFT_THROTTLE_RAW_CONTROL",
        "BASE_SENSOR_MACH",
        "BASE_SENSOR_MAG_HEADING",
        "BASE_SENSOR_NOSE_GEAR_DOWN",
        "BASE_SENSOR_NOSE_GEAR_UP",
        "BASE_SENSOR_PITCH",
        "BASE_SENSOR_PITCH_RATE",
        "BASE_SENSOR_PROPELLER_PITCH",
        "BASE_SENSOR_PROPELLER_RPM",
        "BASE_SENSOR_PROPELLER_TILT",
        "BASE_SENSOR_RADALT",
        "BASE_SENSOR_RELATIVE_TORQUE",
        "BASE_SENSOR_RIGHT_ENGINE_FAN_RPM",
        "BASE_SENSOR_RIGHT_ENGINE_FUEL_CONSUMPTION",
        "BASE_SENSOR_RIGHT_ENGINE_RPM",
        "BASE_SENSOR_RIGHT_ENGINE_TEMP_BEFORE_TURBINE",
        "BASE_SENSOR_RIGHT_GEAR_DOWN",
        "BASE_SENSOR_RIGHT_GEAR_UP",
        "BASE_SENSOR_RIGHT_THROTTLE_POS",
        "BASE_SENSOR_RIGHT_THROTTLE_RAW_CONTROL",
        "BASE_SENSOR_ROLL",
        "BASE_SENSOR_ROLL_RATE",
        "BASE_SENSOR_RUDDER_NORMED",
        "BASE_SENSOR_RUDDER_POS",
        "BASE_SENSOR_SPEED_BRAKE_POS",
        "BASE_SENSOR_STICK_PITCH_NORMED",
        "BASE_SENSOR_STICK_PITCH_POS",
        "BASE_SENSOR_STICK_ROLL_NORMED",
        "BASE_SENSOR_STICK_ROLL_POS",
        "BASE_SENSOR_TAS",
        "BASE_SENSOR_VERTICAL_ACCEL",
        "BASE_SENSOR_VERTICAL_SPEED",
        "BASE_SENSOR_WOW_LEFT_GEAR",
        "BASE_SENSOR_WOW_NOSE_GEAR",
        "BASE_SENSOR_WOW_RIGHT_GEAR",
        "BASE_SENSOR_YAW_RATE",

        "ExternalFM:HumanInfo:Alt",
        "ExternalFM:HumanInfo:AoA",
        "ExternalFM:HumanInfo:AoA_U",
        "ExternalFM:HumanInfo:AoS",
        "ExternalFM:HumanInfo:BAlt",
        "ExternalFM:HumanInfo:Br",
        "ExternalFM:HumanInfo:CAS",
        "ExternalFM:HumanInfo:CG_X_inch",
        "ExternalFM:HumanInfo:CG_X_m",
        "ExternalFM:HumanInfo:CG_X_mm",
        "ExternalFM:HumanInfo:CenteringX",
        "ExternalFM:HumanInfo:CenteringY",
        "ExternalFM:HumanInfo:CenteringZ",
        "ExternalFM:HumanInfo:CgX_Relative",
        "ExternalFM:HumanInfo:Collective",
        "ExternalFM:HumanInfo:DI",
        "ExternalFM:HumanInfo:DT",
        "ExternalFM:HumanInfo:DT_C",
        "ExternalFM:HumanInfo:DT_L",
        "ExternalFM:HumanInfo:DT_R",
        "ExternalFM:HumanInfo:EAS",
        "ExternalFM:HumanInfo:EGT",
        "ExternalFM:HumanInfo:EGT_L",
        "ExternalFM:HumanInfo:EGT_R",
        "ExternalFM:HumanInfo:EngN2",
        "ExternalFM:HumanInfo:EngRPM",
        "ExternalFM:HumanInfo:FAT",
        "ExternalFM:HumanInfo:FT",
        "ExternalFM:HumanInfo:FUT",
        "ExternalFM:HumanInfo:FinFx",
        "ExternalFM:HumanInfo:FinFy",
        "ExternalFM:HumanInfo:FinFz",
        "ExternalFM:HumanInfo:FinMx",
        "ExternalFM:HumanInfo:FinMy",
        "ExternalFM:HumanInfo:FinMz",
        "ExternalFM:HumanInfo:FuselageFx",
        "ExternalFM:HumanInfo:FuselageFy",
        "ExternalFM:HumanInfo:FuselageFz",
        "ExternalFM:HumanInfo:FuselageMx",
        "ExternalFM:HumanInfo:FuselageMy",
        "ExternalFM:HumanInfo:FuselageMz",
        "ExternalFM:HumanInfo:Fx",
        "ExternalFM:HumanInfo:Fy",
        "ExternalFM:HumanInfo:IAS",
        "ExternalFM:HumanInfo:I_TS",
        "ExternalFM:HumanInfo:IndAS",
        "ExternalFM:HumanInfo:K",
        "ExternalFM:HumanInfo:KCAS",
        "ExternalFM:HumanInfo:KEAS",
        "ExternalFM:HumanInfo:KIAS",
        "ExternalFM:HumanInfo:KTAS",
        "ExternalFM:HumanInfo:Lail",
        "ExternalFM:HumanInfo:Lstab",
        "ExternalFM:HumanInfo:M",
        "ExternalFM:HumanInfo:MainRotFx",
        "ExternalFM:HumanInfo:MainRotFy",
        "ExternalFM:HumanInfo:MainRotFz",
        "ExternalFM:HumanInfo:MainRotMx",
        "ExternalFM:HumanInfo:MainRotMy",
        "ExternalFM:HumanInfo:MainRotMz",
        "ExternalFM:HumanInfo:MainRotPitch",
        "ExternalFM:HumanInfo:Mind",
        "ExternalFM:HumanInfo:Mx",
        "ExternalFM:HumanInfo:Mx_a",
        "ExternalFM:HumanInfo:My",
        "ExternalFM:HumanInfo:My_a",
        "ExternalFM:HumanInfo:Mz",
        "ExternalFM:HumanInfo:Mz_a",
        "ExternalFM:HumanInfo:N1_L",
        "ExternalFM:HumanInfo:N1_R",
        "ExternalFM:HumanInfo:N2_L",
        "ExternalFM:HumanInfo:N2_R",
        "ExternalFM:HumanInfo:NF_L",
        "ExternalFM:HumanInfo:NF_R",
        "ExternalFM:HumanInfo:Pl",
        "ExternalFM:HumanInfo:PlateP",
        "ExternalFM:HumanInfo:PlateR",
        "ExternalFM:HumanInfo:Pr",
        "ExternalFM:HumanInfo:Ps",
        "ExternalFM:HumanInfo:RAlt",
        "ExternalFM:HumanInfo:RT",
        "ExternalFM:HumanInfo:Rail",
        "ExternalFM:HumanInfo:RotorRPM",
        "ExternalFM:HumanInfo:Rstab",
        "ExternalFM:HumanInfo:Rud",
        "ExternalFM:HumanInfo:SFC",
        "ExternalFM:HumanInfo:S_IS",
        "ExternalFM:HumanInfo:S_M",
        "ExternalFM:HumanInfo:S_TS",
        "ExternalFM:HumanInfo:StickP",
        "ExternalFM:HumanInfo:StickR",
        "ExternalFM:HumanInfo:TAS",
        "ExternalFM:HumanInfo:TGT_L",
        "ExternalFM:HumanInfo:TGT_R",
        "ExternalFM:HumanInfo:TailRotF",
        "ExternalFM:HumanInfo:TailRotFx",
        "ExternalFM:HumanInfo:TailRotFy",
        "ExternalFM:HumanInfo:TailRotFz",
        "ExternalFM:HumanInfo:TailRotMx",
        "ExternalFM:HumanInfo:TailRotMy",
        "ExternalFM:HumanInfo:TailRotMz",
        "ExternalFM:HumanInfo:TailRotPitch",
        "ExternalFM:HumanInfo:Torq",
        "ExternalFM:HumanInfo:Torq_L",
        "ExternalFM:HumanInfo:Torq_R",
        "ExternalFM:HumanInfo:Vx",
        "ExternalFM:HumanInfo:Vx_l",
        "ExternalFM:HumanInfo:Vx_w",
        "ExternalFM:HumanInfo:Vy",
        "ExternalFM:HumanInfo:Vy_l",
        "ExternalFM:HumanInfo:Vy_w",
        "ExternalFM:HumanInfo:Vz",
        "ExternalFM:HumanInfo:Vz_l",
        "ExternalFM:HumanInfo:Vz_w",
        "ExternalFM:HumanInfo:X",
        "ExternalFM:HumanInfo:ax",
        "ExternalFM:HumanInfo:ay",
        "ExternalFM:HumanInfo:az",
        "ExternalFM:HumanInfo:dPsi",
        "ExternalFM:HumanInfo:dPsiC",
        "ExternalFM:HumanInfo:dTR",
        "ExternalFM:HumanInfo:mass",
        "ExternalFM:HumanInfo:mass_lb",
        "ExternalFM:HumanInfo:nx",
        "ExternalFM:HumanInfo:nxV",
        "ExternalFM:HumanInfo:ny",
        "ExternalFM:HumanInfo:nz",
        "ExternalFM:HumanInfo:pitch",
        "ExternalFM:HumanInfo:roll",
        "ExternalFM:HumanInfo:wx",
        "ExternalFM:HumanInfo:wy",
        "ExternalFM:HumanInfo:wz",
        "ExternalFM:HumanInfo:x",
        "ExternalFM:HumanInfo:y",
        "ExternalFM:HumanInfo:z",
    },
    indications = {
        [1] = {
        },
    },
    commands = {},
}
