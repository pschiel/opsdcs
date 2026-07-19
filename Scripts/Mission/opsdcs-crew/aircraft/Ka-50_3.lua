OpsdcsCrew["Ka-50_3"] = {
    options = {
        showHighlights = true,
        playSounds = false,
    },
    procedures = {
        {
            name = "Cold Start",
            start_state = "coldstart-system-activation",
        },
    },
    states = {
        -- Cold Start
        ["coldstart-system-activation"] = {
            text = "Systems Power On",
            needAllPrevious = true,
            conditions = {
                { text = "Set BAT1 and BAT2 to ON and covers DOWN", cond = { "arg_eq", "ENERG-AKK1-PTR", 1, "arg_eq", "ENERG-AKK2-PTR", 1, "arg_eq", "ENERG-COVER-AKK1-PTR", 0, "arg_eq", "ENERG-COVER-AKK2-PTR", 0 } },
                { text = "Set INV to AUTO", cond = { "arg_eq", "CONVERTER-PTR", 0.2 } },
                { text = "Set INT.COM to ON", cond = { "arg_eq", "COMM-PWR-AVSK-PTR", 1 } },
                { text = "(GPU) Set SPU-9 RADIO selector to GRND CREW", cond = { "arg_eq", "RADIO-RATE-PTR", 0.33 } },
                { text = "(GPU) Connect Ground Power", cond = { "skip" }, action = "connectGroundPower" },
                { text = "(GPU) Set EXT DC and EXT AC to ON", cond = { "arg_eq", "ENERG-AER-RIT-PTR", 1, "arg_eq", "RAMP-POWER-PTR", 1 } },
                { text = "Set EKRAN HUD TRANS PWR to OPER and cover DOWN", cond = { "arg_eq", "P-CONTR-VMG-HYDRO-PTR", 0, "arg_eq", "P-CONTR-VMG-HYDRO-COVER-PTR", 0 } },
                { text = "Check EKRAN FAILURE warning is OFF", cond = { "arg_eq", "P-CONTR-VMG-HYDRO-PTR", 0 }, duration = 2 },
                { text = "Press MWL to clear Caution", cond = { "arg_eq", "lamp_MasterWarning_brightness", 0 }, onlyOnce = true },
            },
            next_state = "coldstart-start-inu-alignment",

        },
        ["coldstart-start-inu-alignment"] = {
            text = "Start INU Alignment",
            needAllPrevious = true,
            conditions = {
                { text = "Set K-041 power to ON", cond = { "arg_eq", "K-041-PTR", 1 } },
                { text = "Set ABRIS power switch to ON", cond = { "arg_eq", "ABRIS-POWER_PTR", 1 } },
                { text = "Set PVI-800 mode selector to OPER", cond = { "arg_eq", "PVI-SWITCH-PTR", 0.3 } },
                { text = "Enable INU NORM or INU PREC if required", cond = { "skip" } },
                { text = "Set INU and INU HEAT to ON", cond = { "arg_eq", "IKV-PTR", 1, "arg_eq", "HEAT_IKV-PTR", 1 } },
                { text = "Set PVI-800 NAV power to ON", cond = { "arg_eq", "PNK-PTR", 1 } },
                { text = "Set SAI power to ON", cond = { "arg_eq", "RES-AG-PTR", 1 } },
            },
            next_state = "coldstart-lights-and-system-checks",
        },
        ["coldstart-lights-and-system-checks"] = {
            text = "Lights and System Checks",
            needAllPrevious = true,
            conditions = {
                { text = "Set COCKPIT LIGHTING (ADI, HSI, PANEL) as required", cond = { "skip" } },
                { text = "Set ANTI-COL BEACON and BLADE TIP LIGHTS to ON", cond = { "arg_eq", "FLASHER-PTR", 1, "arg_eq", "CONTUR-LIGHT-PTR", 1 } },
                { text = "Set FORM, NAV and LAND LIGHTS as required", cond = { "skip" } },
                { text = "Hold VL/ADV LAMP TEST and check all lights", cond = { "arg_eq", "CONTROL-ALARM-PTR", 1 }, onlyOnce = true },
                { text = "Hold MWL to initiate EKRAN SELFTEST", cond = { "arg_eq", "CSO-PTR", 0.3, "ind_match", 3, "txt_2", "SELFTEST" }, onlyOnce = true },
                { text = "Wait for test passed and EKRAN READY", cond = { "ind_match", 4, "txt_1", "READY" } },
                -- Hold ENGINE EGT TEST STOP and check for > 800 C - CONTROL-TEMP-NOTWORK-PTR 1, 2x gauges gt 800 C
                -- [Chuck] HMS to on, adjust HMS-BRT.
            },
            next_state = "coldstart-fire-test",
        },
        ["coldstart-fire-test"] = {
            text = "Fire Extinguish and Voice Test",
            needAllPrevious = true,
            conditions = {
                -- oper-off-test to test - FIREEXT-COVER-PTR = 0
                -- warn switch on - FIREEXT-INDICATION-PTR 1
                -- test to I GR, check 5 lights, mwl+fire on - EXTING-GROUPS-CTRL-01 = 0.1, lamp_Exting_LeftEngineFire, lamp_Exting_APU_Fire, lamp_Exting_HydraulicsFire, lamp_Exting_RightEngineFire, lamp_Exting_VentilatorFire = 1
                -- flip warning off and on
                -- test to II GR, check 5 lights - EXTING-GROUPS-CTRL-01 = 0.2 (lamps as above)
                -- flip warning off and on
                -- test to III GR, check 4 lights - EXTING-GROUPS-CTRL-01 = 0.3 (no lamp_Exting_APU_Fire)
                -- [BS3] APU fire light does not illuminate in III group BIT.
                -- flip warning off and on
                -- oper-off-test to oper FIREEXT-COVER-PTR = 0.2
                -- tanks to auto - BALOONS-PTR = 0
                -- check bottle indicator lights (1 and 2) show normal availability after test
                -- [BS3] VMU BETTY VOICE TEST / ALMAZ after fire-test sequence
                -- Set EJECT-SEAT-SYS switches to UP and cover DOWN
            }
        },
        ["coldstart-apu-startup"] = {
            text = "APU Startup",
            needAllPrevious = true,
            conditions = {
                -- APU STARTUP
                -- [Chuck] radio panel: FUEL-METER-PTR, COMM-PWR-UKV-1-PTR, COMM-PWR-UKV-2-PTR, COMM-PWR-TLK-PTR, COMM-PWR-UKV-TLK-PTR, COMM-PWR-SA-TLF-PTR all eq 1
                -- request startup
                -- Close cockpit
                -- Open APU shut-off valve
                -- Turn on fwd and aft fuel tank boost pumps, check lights
                -- Select engine start-up mode START
                -- select engine/apu to apu
                -- press START 2sec 
                -- check apu on light, egt 600-720 C, apu oil p. norm green light on Р МАСЛА ВСУ
                -- BS3 limits/notes:
                --   during APU start cycle EGT limit 850 C max
                --   APU ON standby no later than ~24 sec
                --   warmup about 1 minute before main-engine starts
                --   if abnormal start/no EGT response -> stop and perform crank procedure before retry
                --   no EGT response by ~9 sec -> abort start
                -- [BS3] APU FALSE START and CRANK procedures exist; use after failed/aborted APU start.
            }
        },
        ["coldstart-left-engine-startup"] = {
            text = "Left Engine Startup",
            needAllPrevious = true,
            conditions = {
                -- MAIN ENGINES STARTUP
                -- disengage rotor brake BRAKE OFF
                -- 1) FUEL SHUTOFF LEFT open, amber LH VLV CLOSED off
                -- EEG LH governor and EEG RH to ON
                -- engine start-up to START
                -- select LH ENG on engine/apu switch
                -- press START 2sec
                -- wait GG RPM 20%, open left cutoff lever to OPEN
                -- wait for oil pressure AGB OIL PRESS green light on
                --  egt increase, rotors move at GG RPM 25%
                --  hydraulic fluid pressure increase (aux panel)
                --  at GG 60-65% RPM, START VLV light go off
                -- wait for GG RPM stabilize >60%
                -- positive checks to keep in mind while validating in-game:
                --   START VLV on during start, off at disengage
                --   AGB oil pressure rise (green) and hydraulics pressure rise
                -- [BS3] if no rotor movement by ~25% GG or no ignition trend -> abort and crank before retry.
            }
        },
        ["coldstart-right-engine-startup"] = {
            text = "Right Engine Startup",
            needAllPrevious = true,
            conditions = {
                -- MAIN ENGINES STARTUP 2
                -- 2) FUEL SHUTOFF RIGHT open, amber RH VLV CLOSED off
                -- select RH ENG on engine/apu switch
                -- press START
                -- wait engine RPM 20%, open right cutoff lever to OPEN
                --  egt increase
                --  hydraulic fluid pressure increase (aux panel)
                --  at GG 60-65% RPM, START VLV light go off
                -- Check ROTOR RPM 95-100%
                -- set engine start-up to CENTRAL
                -- STOP APU
                -- close APU shut-off valve, cover DOWN, APU ON / VLV OPEN / OIL P.NORM off
                -- wait for oil temp engine min 30 C, main gearbox min -15 C
                -- [BS3] avoid rotor RPM 54-62% band; keep rotor around 62-70% at idle if needed.
                -- [BS3] do not switch engine/APU selector between engines before first engine reaches idle.
            }
        },
        ["coldstart-pre-flight-tests"] = {
                -- PRE FLIGHT TESTS
                -- collective down
                -- throttle to AUTO when engines warmed up
                -- RPM check 86-87%
                -- eng anti ice to anti-ice, EGT 60 C, GG RPM 2%, lights
                -- turn off anti ice, lights go off (or leave ON)
                -- check dust protectors: lights, egt inc 30 C, RPM inc. 0.5%
                -- check rotors anti ice system AIS, HEATING SYSTEM BIT BUTTON, 10sec ICE go ON
                -- ROTOR ANTI–ICE to ICE, check light
                -- ROTOR ANTI–ICE off, check light (or leave ON)
                -- [BS3] explicit abort criteria exist (EGT overlimit, no rotor motion by GG threshold, no START VLV drop, low oil/hydraulic pressure).
                -- implement failure branches later; keep positive flow now.
        },
        ["coldstart-eeg-rpm-flight-controls"] = {
                -- EEG GG TEST to GAS GEN
                -- throttle to MAX
                -- increase pitch, RMP drop to 86-87%, LH/RH POWER SET LIM go ON
                -- EEG GG TEST down, close cover, LIMIT lights off
                -- [BS3] PT contour checks (FT-1/OPER/FT-2) and overspeed annunciation checks follow:
                --        set EEG GG-TEST to FT-1, raise throttles from IDLE until LH/RH ENG OVERSPD lights illuminate (~rotor RPM around mid-80s),
                --        reduce rotor RPM by ~5-7% and confirm lights remain, set switch back to OPER and confirm lights extinguish,
                --        repeat in FT-2, then return switch to OPER and close cover.
                -- [BS3] PT-12-6 LH/RH EGT-threshold governor check is also done in this high-power test phase:
                --       with EGT >= ~850C and GG >= ~87%, pressing PT-12-6 should reduce EGT (~30C+) and GG (~to ~84% region).
                
                -- ...
                -- rotor rpm readjustment check
                -- test cyclic, pitch, yaw, 1/3 of range, check HYD PRESS min 65 kgf/sm2
        },
        ["coldstart-final-checks"] = {
                -- FINAL CHECKS
                -- AC SYS GEN RH and LH to ON
                -- EXT DC and AC to OFF
                -- shut off GPU
                -- [BS3] message-lamp checks are repeated through startup and final setup:
                --        verify pump status lamps after fuel pump ON,
                --        verify LH/RH VLV CLOSED cautions extinguish after fuel shutoff valves open,
                --        verify START VLV lamp behavior during each engine start,
                --        verify APU ON / APU VLV OPEN / APU OIL P NORM indications during APU run and extinguish after APU shutdown,
                --        verify no unexpected overhead/EKRAN cautions before taxi.

                -- overhead: no warnings
                -- ekran: no warnings
                -- radar alt dangerous alt set 10
                -- radar alt TEST hold until arrow stop. check lit when needle pass alt, sound check
                -- radar alt as required
        },
        ["coldstart-post-start-setup"] = {
                -- [BS3] secondary systems setup after pre-flight checks (order can vary):
                --       NAV ON, PVI mode/brightness, DL power + VHF-TLK, radio setup, ADF test/channel, R-828 channel.
                -- [BS3] enable W-SYS (Weapon Control System power) here, not in early before-start section.
                -- HSI DH/DTA AUTO MAN as required
                -- AP bank,pitch,hdg to ON
                -- SAI uncage
                -- adi, hsi, heat
                -- center weapons/shkval/hud
                -- left radio (?)
                -- fuel qty test
                -- PVI800 to COM
                -- DL power to ON
                -- PVI800 dl number to 1

                -- ODS ?? Onboard Defense System (BS3 defensive suite page/state on ABRIS).
        },
        ["coldstart-navigation-setup"] = {
                -- COURSE CORRECT (accelerated or normal INU) - 3min

                -- ADF CHECK AND ADJUST
                -- ADF CHAN to departure airport channel
                -- NDB to INNER
                -- COMPASS - ANT to ANT, check inner NDB morse code
                -- COMPASS - ANT to COMPASS, check bearing to radio beacon needle to inner NDB
                -- NDB to OUTER
                -- COMPASS to ANT, check outer NDB morse code
                -- COMPASS to COMPASS, check bearing to radio beacon needle to outer NDB
                -- NDB to AUT
                -- ADF CHAN by flight plan
        },
        ["coldstart-defense-setup"] = {
                -- DEFENSE SYSTEM
                -- IFF to UP
                -- UV-26 to OPER
                -- QUANT-NUM to NUM
                -- NUM SEQ to number of sequences
                -- SALVO to number ot flares in seq
                -- INTERVAL set delay between sequences
                -- QUANT-NUM to QUANT
                -- SIDE as required
                -- ABRIS to ODS page ODS NOT RDY, MWS NOT RDY, ODS STBY
                -- ABRIS to NAV page
                -- ODS ON switch to ON if required
        },
        ["coldstart-sensors-setup"] = {
                -- LASER WARN PREP
                -- L-140 to OPER
                -- press RESET
                -- press L-140 TEST, check laser bearing and hemisphere lit, check MWL and LASER flash
                -- press RESET

                -- INDICATION SYSTEM PREP
                -- checks: HUD NO READY (overhead) after ~3min?, red flags on gauges off, IT-23 TV display on
                -- inu check: К and Г disappear, after 3min, hud symbol, KC, АГ
                -- adjust HUD BRT, TV-BRT, TV-CONT
        },
        ["coldstart-complete"] = {
            text = "Cold start complete",
        },
    },
    args = {
        ["PTR-HUD-TEST"] = 7,
        ["PTR_HUD-BRIGHTNESS"] = 8,
        ["PTR_HUD-TMB-SETKA02"] = 9,
        ["PRC-CLEAN-PTR"] = 15,
        ["PRC-WINGMAN-ALL-PTR"] = 16,
        ["PRC-WINGMAN-1-PTR"] = 17,
        ["PRC-WINGMAN-2-PTR"] = 18,
        ["PRC-WINGMAN-3-PTR"] = 19,
        ["PRC-WINGMAN-4-PTR"] = 20,
        ["PRC-TARGET-1-PTR"] = 21,
        ["PRC-TARGET-2-PTR"] = 22,
        ["PRC-TARGET-3-PTR"] = 23,
        ["UV26-BOARD-PTR"] = 36,
        ["UV26-PROGR-PTR"] = 37,
        ["UV26-SERIES-PTR"] = 38,
        ["UV26-BURST-PTR"] = 39,
        ["UV26-STOP-PTR"] = 40,
        ["UV26-INTERVAL-PTR"] = 41,
        ["UV26-CANCELPRG-PTR"] = 42,
        ["UV26-START-PTR"] = 43,
        ["CSO-PTR"] = 44,
        ["CONTROL-ALARM-PTR"] = 45,
        ["MAIN-ROTOR-PTR"] = 46,
        ["BKO-PTR"] = 49,
        ["APUTemperature"] = 6,
        ["variometer_vy"] = 24,
        ["IAS"] = 51,
        ["RotorRPM"] = 52,
        ["RotorPitch"] = 53,
        ["PRC-TARGET-POINT-PTR"] = 50,
        ["ZPU-ZK-PTR"] = 54,
        ["CHOP-LDP-PTR"] = 55,
        ["LD-LDP-COVER-PTR"] = 57,
        ["GEAR-PTR"] = 65,
        ["AVAR-GEAR-PTR"] = 66,
        ["AVAR-GEAR-COVER-PTR"] = 67,
        ["CLOCK-LEFT-LEVER-PTR__76"] = 76,
        ["CLOCK-RIGHT-LEVER-PTR__77"] = 77,
        ["ALTIMETER-BARO-PTR"] = 90,
        ["ROTARY-DANGEROUS-HIGHT-PTR"] = 91,
        ["TEST-RADIO-HIGHT-PTR"] = 96,
        ["IKP-TANGAGE-PTR"] = 105,
        ["TEST-IKP-PTR"] = 110,
        ["TEST-PNP-PTR03"] = 113,
        ["LeftEngineTemperatureHund"] = 133,
        ["RightEngineTemperatureHund"] = 134,
        ["LeftEngineRPM"] = 135,
        ["RightEngineRPM"] = 136,
        ["ForwardTankAmount"] = 137,
        ["RearTankAmount"] = 138,
        ["ROTARY-ZPU-PTR"] = 126,
        ["ROTARY-ZK-PTR"] = 129,
        ["ABRIS-POWER_PTR"] = 130,
        ["CONTROL-TEMP-WORK-PTR"] = 131,
        ["CONTROL-TEMP-NOTWORK-PTR"] = 132,
        ["RES-AGD-PTR__141"] = 141,
        ["ANO-PTR"] = 146,
        ["WINDSCREEN-WIPER-PTR"] = 147,
        ["FEEDING-OZH-PTR"] = 148,
        ["BRIGHTNESS-PTR"] = 149,
        ["PRC-ESCAPE-PTR"] = 150,
        ["PVD-CLOCK-PTR"] = 151,
        ["POS-ROTORS-PTR"] = 153,
        ["POS-ENGINE-PZU-PTR"] = 154,
        ["KONTR-PVD-PTR"] = 156,
        ["PRC-SEND-PTR"] = 159,
        ["PRC-ERASE-PTR"] = 161,
        ["RIGHT-EMERG-SW1-PTR"] = 214,
        ["RIGHT-EMERG-SW2-PTR"] = 215,
        ["RIGHT-EMERG-SW3-PTR"] = 216,
        ["RIGHT-COVER-EMERG-VACATION-PTR"] = 217,
        ["SRO-PTR"] = 218,
        ["COVER-SRO-PTR"] = 219,
        ["HYDRO-PTR"] = 220,
        ["HYDRO-COVER-PTR02"] = 221,
        ["PNK-PTR"] = 222,
        ["WIPER-PTR"] = 224,
        ["FLASHER-PTR"] = 228,
        ["GYRO-MAG-MAN-HEADING-PTR"] = 229,
        ["RES-AG-PTR"] = 230,
        ["PUI800-AVARCHOP-PTR01"] = 236,
        ["PUI800-AVARCHOP-PTR02"] = 238,
        ["PUI800-AVARCHOP-PTR03"] = 240,
        ["PUI800-AVARCHOP-PTR04"] = 242,
        ["LeftEngineMode"] = 234,
        ["RightEngineMode"] = 235,
        ["BALOONS-PTR"] = 246,
        ["BALOONS-COVER-PTR"] = 247,
        ["FIREEXT-PTR"] = 248,
        ["FIREEXT-COVER-PTR"] = 249,
        ["FIREEXT-INDICATION-PTR"] = 250,
        ["EXTING-GROUPS-CTRL-01"] = 251,
        ["REDUCTOR-PTR"] = 258,
        ["HANGER-PTR"] = 259,
        ["ENERG-AER-RIT-PTR"] = 262,
        ["ENERG-COVER-AER-RIT-PTR"] = 263,
        ["ENERG-AKK1-PTR"] = 264,
        ["ENERG-COVER-AKK1-PTR"] = 265,
        ["RAMP-POWER-PTR"] = 267,
        ["GEN-LEFT-PTR"] = 268,
        ["GEN-RIGHT-PTR"] = 269,
        ["CONVERTER-PTR"] = 270,
        ["FUEL-PUMP-FRONT-PTR"] = 271,
        ["FUEL-PUMP-BACK-PTR"] = 272,
        ["FUEL-PUMP-INNER-PTR"] = 273,
        ["FUEL-PUMP-OUTER-PTR"] = 274,
        ["FUEL-METER-PTR"] = 275,
        ["PAV-CRANE-ENGINE-LEFT-PTR"] = 276,
        ["PAV-CRANE-COVER-ENGINE-LEFT-PTR"] = 277,
        ["PAV-CRANE-ENGINE-RIGHT-PTR"] = 278,
        ["PAV-CRANE-COVER-ENGINE-RIGHT-PTR"] = 279,
        ["PAV-CRANE-VSU-PTR"] = 280,
        ["PAV-CRANE-COVER-VSU-PTR"] = 281,
        ["PAV-CRANE-CYKLIZATION-PTR"] = 282,
        ["PAV-CRANE-COVER-CYKLIZATION-PTR"] = 283,
        ["COMM-PWR-AVSK-PTR"] = 284,
        ["COMM-PWR-UKV-1-PTR"] = 285,
        ["COMM-PWR-UKV-2-PTR"] = 286,
        ["COMM-PWR-TLK-PTR"] = 287,
        ["COMM-PWR-UKV-TLK-PTR"] = 288,
        ["COMM-PWR-SA-TLF-PTR"] = 289,
        ["ERD-LEFT-PTR"] = 290,
        ["ERD-LEFT-COVER-PTR"] = 291,
        ["ERD-RIGHT-PTR"] = 292,
        ["ERD-RIGHT-COVER-PTR"] = 293,
        ["PAV-CRANE-VSU-PTR01"] = 294,
        ["PAV-CRANE-VSU-PTR02"] = 295,
        ["CONTUR-LIGHT-PTR"] = 296,
        ["FORMATION-PTR"] = 297,
        ["AGR-PKP-PTR"] = 298,
        ["DEVICES-PTR"] = 299,
        ["DESK-PTR"] = 300,
        ["V-SCAN-PTR"] = 301,
        ["PVI-1-PTR"] = 303,
        ["PVI-2-PTR"] = 304,
        ["PVI-3-PTR"] = 305,
        ["PVI-4-PTR"] = 306,
        ["PVI-5-PTR"] = 307,
        ["PVI-6-PTR"] = 308,
        ["PVI-7-PTR"] = 309,
        ["PVI-8-PTR"] = 310,
        ["PVI-9-PTR"] = 311,
        ["PVI-0-PTR"] = 312,
        ["PVI-ENTER-PTR"] = 313,
        ["PVI-CANCEL-PTR"] = 314,
        ["PVI-PPM-PTR"] = 315,
        ["PVI-OP-PTR"] = 316,
        ["PVI-AER-PTR"] = 317,
        ["PVI-OT-PTR"] = 318,
        ["PVI-FILAMBDA-PTR"] = 319,
        ["PVI-FIZ-PTR"] = 320,
        ["PVI-DU-PTR"] = 321,
        ["PVI-FII-PTR"] = 322,
        ["PVI-ACDC-PTR"] = 323,
        ["PVI-SWITCH-PTR"] = 324,
        ["PVI_I251V_PTR"] = 325,
        ["PVI_VCU_PTR"] = 326,
        ["PVI-BRIGHTNESS-PTR"] = 327,
        ["DTLK-SELF-ID-PTR"] = 328,
        ["DTLK-MASTER-MODES-PTR"] = 329,
        ["PPR-K-PTR01"] = 330,
        ["PPR-T-PTR02"] = 331,
        ["PPR-N-PTR03"] = 332,
        ["PPR-V-PTR04"] = 333,
        ["PPR-DIRUPR-PTR05"] = 334,
        ["BAR-RV-PTR"] = 335,
        ["ZK-LZP-PTR"] = 336,
        ["DCLIN-PTR"] = 338,
        ["LATITUDE-PTR"] = 340,
        ["N-S-PTR"] = 341,
        ["VARK-VOLUME-PTR"] = 353,
        ["TLF-TLG-PTR"] = 354,
        ["ARK-CONTROL-PTR"] = 355,
        ["TLF-TLG-PTR01"] = 356,
        ["VARK-VOLUME-PTR01"] = 357,
        ["CHANNEL-PTR"] = 371,
        ["RADIO-VOLUME-PTR"] = 372,
        ["ASU-PTR"] = 373,
        ["RADIO-PSH-SWITCH-PTR"] = 374,
        ["SIGNAL-FLARE-1-PTR"] = 376,
        ["SIGNAL-FLARE-2-PTR"] = 377,
        ["SIGNAL-FLARE-3-PTR"] = 378,
        ["SIGNAL-FLARE-4-PTR"] = 379,
        ["SIGNAL-FLARE-SWITCH-PTR"] = 380,
        ["IANDING LIGHTS-DIR-LIGHT-PTR01"] = 381,
        ["LANDING LIGHTS-DIR-LIGHT-PTR"] = 382,
        ["LANDING LIGHTS-BASE-RESERV-PTR"] = 383,
        ["SPEECH-INFO-OFF-PTR01"] = 384,
        ["SPEECH-INFO-RETRY-PTR"] = 385,
        ["SPEECH-INFO-AVAR-PTR"] = 386,
        ["MASTER-ARM-PTR"] = 387,
        ["MASTER-EXPLODE-PTR"] = 396,
        ["MASTER-UNLOAD-PTR"] = 397,
        ["MT-PTR"] = 398,
        ["PUI800-OFBR-PTR"] = 399,
        ["SR-PTR"] = 400,
        ["PUI800-AVARSTART-PTR"] = 401,
        ["PUI800-AVARCHOP-PTR"] = 402,
        ["PUI800-AUTO-PTR"] = 403,
        ["PUR-BACKGROUND-PTR"] = 404,
        ["PUR-LIGHTNVU-PTR"] = 405,
        ["PUR-LIGHTIT-PTR"] = 406,
        ["PUR-CONTRAST-PTR"] = 407,
        ["PUR-LIT-PTR"] = 408,
        ["PUR-OGR-INF-PTR"] = 409,
        ["PUR-TR-PTR"] = 410,
        ["PUR-SF-PTR"] = 411,
        ["START-PANEL-START-PTR"] = 412,
        ["START-PANEL-STOP-START-PTR"] = 413,
        ["START-PANEL-STOP-START-PTR01"] = 414,
        ["START-PANEL-ROLLING-PTR"] = 415,
        ["START-ENGINE-SELECTOR-PTR"] = 416,
        ["CONTR-RADIO-CHM-AM-PTR"] = 417,
        ["START-PANEL-CONTROL-PTR"] = 418,
        ["CONTR-RADIO-50-100-PTR01"] = 420,
        ["CONTR-RADIO-AP-PTR"] = 421,
        ["CONTR-RADIO-ARK-PTR"] = 422,
        ["CONTR-RADIO-PSH-PTR"] = 423,
        ["RADIO-RATE-PTR"] = 428,
        ["PVR-MODE-PTR"] = 431,
        ["PVR-DRILL-PTR"] = 432,
        ["K-041-PTR"] = 433,
        ["PVR-OBZ-PTR"] = 434,
        ["PVR-IZL-PTR"] = 435,
        ["PVR-AS-PM-PTR"] = 436,
        ["PVR-ADV-PTR"] = 437,
        ["PVR-VC-PTR"] = 438,
        ["PVR-PPS-PTR"] = 439,
        ["PVR-NPC-PTR"] = 440,
        ["PVR-RESET-PTR"] = 441,
        ["SPEECH-BIT-PTR"] = 442,
        ["P-CONTR-ILLUM-PTR"] = 450,
        ["P-CONTR-BRIGHT-PTR"] = 451,
        ["P-CONTR-VMG-HYDRO-PTR"] = 452,
        ["P-CONTR-VMG-HYDRO-COVER-PTR"] = 453,
        ["RT-12-6-LEFT-PTR"] = 457,
        ["RT-12-6-RIGHT-PTR"] = 458,
        ["RT-12-6-IV-PTR"] = 459,
        ["CONTR-SAP-PTR"] = 460,
        ["CONTR-SAPROTATE-PTR"] = 462,
        ["PPK-BBTZ-PTR"] = 483,
        ["PPK-NRAKS-PTR"] = 484,
        ["PPK-RNP-PTR"] = 485,
        ["KCVM-PTR"] = 486,
        ["IKV-PTR"] = 487,
        ["HEAT_IKV-PTR"] = 488,
        ["AKS-PTR"] = 489,
        ["VnK-PTR"] = 490,
        ["ROPE-PTR"] = 491,
        ["FKP-PTR"] = 492,
        ["UV26-POWER-PTR"] = 496,
        ["UV26-POWER-COVER-PTR"] = 497,
        ["UV26-TEST-PTR"] = 498,
        ["UV26-TEST-COVER-PTR"] = 499,
        ["BRIGHT-DEV-PTR"] = 507,
        ["BRIGHT-AGR-PKP-PTR"] = 508,
        ["PTR_HUD-FILTER"] = 510,
        ["CLOCK-LEFT-LEVER-PTR__511"] = 511,
        ["PTR_BTN-ABRIS-01"] = 512,
        ["PTR_BTN-ABRIS-02"] = 513,
        ["PTR_BTN-ABRIS-03"] = 514,
        ["PTR_BTN-ABRIS-04"] = 515,
        ["PTR_BTN-ABRIS-05"] = 516,
        ["ABRIS_BRIGHTNESS_PTR"] = 517,
        ["ABRIS_SHUNT_PTR__518"] = 518,
        ["PVI-PZ-PTR"] = 519,
        ["PVI-TB-PTR"] = 520,
        ["PVI-HB-PTR"] = 521,
        ["PVI-KC-PTR"] = 522,
        ["ABRIS_SHUNT_PTR__523"] = 523,
        ["CLOCK-RIGHT-LEVER-PTR__525"] = 525,
        ["PPD-DUAS-PTR"] = 539,
        ["ENERG-AKK2-PTR"] = 543,
        ["ENERG-COVER-AKK2-PTR"] = 544,
        ["SUO-PTR"] = 547,
        ["SUO-COVER-PTR"] = 548,
        ["TEST-COVER-IKP-PTR"] = 550,
        ["EMERGENCY-BRAKE ENGINE-LEFT-PTR"] = 554,
        ["EMERGENCY-BRAKE ENGINE-RIGHT-PTR"] = 555,
        ["BRAKE-ROTOR-LOW-PTR01"] = 556,
        ["PAV-CRANE-COVER-VSU-PTR01"] = 569,
        ["PAV-CRANE-COVER-VSU-PTR02"] = 570,
        ["LeftEngineTemperatureTenth"] = 566,
        ["RightEngineTemperatureTenth"] = 567,
        ["G--PTR"] = 572,
        ["L140-SWITCH"] = 583,
        ["L140-CNOB"] = 584,
        ["BRIGHT-LEFT-RIGHT-PTR"] = 593,
        ["EnginesMode"] = 592,
        ["hydro_common_pressure"] = 471,
        ["hydro_main_pressure"] = 472,
        ["hydro_acc_brake_pressure"] = 473,
        ["hydro_gear_brake_pressure"] = 474,
        ["hydro_common_temperature"] = 475,
        ["hydro_main_temperature"] = 476,
        ["RES-AGD-PTR__597"] = 597,
        ["CONTROL-OIL-PTR"] = 616,
        ["LAMP-PTR"] = 1001,
        ["STICK_VISIBILITY"] = 1005,
        ["M_DOOR_1"] = 1020,

        -- lamps/lights
        ["LWS_LampAzimuth_0"] = 25,
        ["LWS_LampAzimuth_180"] = 26,
        ["LWS_LampAzimuth_270"] = 27,
        ["LWS_LampAzimuth_90"] = 28,
        ["LWS_LampAzimuth_UpperHemisphere"] = 31,
        ["LWS_LampAzimuth_LowerHemisphere"] = 32,
        ["LWS_LampAzimuth_LaserRangefinder"] = 33,
        ["LWS_LampAzimuth_LaserTargetingSystem"] = 34,
        ["lamp_UNDERFIREwarning"] = 47,
        ["lamp_LowerGear"] = 48,
        ["LGCP_Lamp_LeftMainGearUp"] = 59,
        ["LGCP_Lamp_LeftMainGearDown"] = 60,
        ["LGCP_Lamp_RightMainGearUp"] = 61,
        ["LGCP_Lamp_RightMainGearDown"] = 62,
        ["LGCP_Lamp_NoseGearUp"] = 63,
        ["LGCP_Lamp_NoseGearDown"] = 64,
        ["CLOCK_flight_hours"] = 72,
        ["CLOCK_flight_time_meter_status"] = 75,
        ["lamp_RPM_leftEngineMax"] = 78,
        ["lamp_RPM_rightEngineMax"] = 79,
        ["lamp_NyMax"] = 80,
        ["lamp_vibr_leftEngine"] = 81,
        ["lamp_vibr_rightEngine"] = 82,
        ["lamp_IAS_max"] = 83,
        ["lamp_mainTransmission"] = 84,
        ["lamp_Fire"] = 85,
        ["lamp_IFFfailure"] = 86,
        ["A_036_DangerRALT_lamp"] = 92,
        ["A_036_warning_flag"] = 95,
        ["ADI_steering_warning_flag"] = 102,
        ["ADI_attitude_warning_flag"] = 109,
        ["HSI_course_warning_flag"] = 114,
        ["HSI_heading_warning_flag"] = 119,
        ["HSI_glideslope_warning_flag"] = 125,
        ["lamp_ForwardTankTest"] = 139,
        ["lamp_RearTankTest"] = 140,
        ["lamp_LeftPitotHeatTest"] = 155,
        ["lamp_RightPitotHeatTest"] = 157,
        ["lamp_APUValveOpen"] = 162,
        ["lamp_EnginesStartValve"] = 163,
        ["lamp_RoughNAVcalc"] = 164,
        ["lamp_RouteHeadingSteering"] = 165,
        ["lamp_EndOfRoute"] = 166,
        ["lamp_WeapSysBUS_ON"] = 167,
        ["lamp_APUOilPres"] = 168,
        ["lamp_APUStoppedByRPM"] = 169,
        ["lamp_H_RALT_stab"] = 170,
        ["lamp_RouteCourseSteering"] = 171,
        ["lamp_Descent"] = 172,
        ["lamp_CannonMovingBarr"] = 173,
        ["lamp_APU_IsON"] = 174,
        ["lamp_Hover"] = 175,
        ["lamp_Waypoint"] = 176,
        ["lamp_CannonMovingBarr2"] = 177,
        ["lamp_Burst"] = 178,
        ["lamp_OBZOR_800"] = 179,
        ["lamp_TrainingMode"] = 180,
        ["lamp_AntiIceLeftEngine"] = 181,
        ["lamp_AntiIceRightEngine"] = 182,
        ["lamp_AntiIceRotors"] = 183,
        ["lamp_VUO_Heat"] = 184,
        ["lamp_LeftOuterTank"] = 185,
        ["lamp_RightOuterTank"] = 186,
        ["lamp_CouplerOff"] = 187,
        ["lamp_RANET"] = 188,
        ["lamp_CC_test"] = 189,
        ["lamp_DustProtectLeftEngine"] = 190,
        ["lamp_DustProtectRightEngine"] = 191,
        ["lamp_ForwardTank"] = 200,
        ["lamp_RearTank"] = 201,
        ["lamp_LeftInnerTank"] = 202,
        ["lamp_RightInnerTank"] = 203,
        ["lamp_ActuatorsOilPress"] = 204,
        ["lamp_I_251V"] = 205,
        ["lamp_CC_failure"] = 206,
        ["lamp_BackupModeLeftEngine"] = 207,
        ["lamp_BackupModeRightEngine"] = 208,
        ["lamp_LeftValveClosed"] = 209,
        ["lamp_RightValveClosed"] = 210,
        ["lamp_FuelCrossfeedOn"] = 211,
        ["lamp_DC_AC_Inverter"] = 212,
        ["lamp_LockOff"] = 213,
        ["lamp_Exting_LeftEngineFire"] = 237,
        ["lamp_Exting_APU_Fire"] = 239,
        ["lamp_Exting_RightEngineFire"] = 241,
        ["lamp_Exting_VentilatorFire"] = 243,
        ["lamp_Exting_Lamp1"] = 244,
        ["lamp_Exting_Lamp2"] = 245,
        ["lamp_DC_Ground_Power"] = 261,
        ["PShK7_LampAuto"] = 342,
        ["Radio_ASU_lamp"] = 375,
        ["lamp_PUI800_Sta1_WeapIsReady"] = 388,
        ["lamp_PUI800_Sta2_WeapIsReady"] = 389,
        ["lamp_PUI800_Sta3_WeapIsReady"] = 390,
        ["lamp_PUI800_Sta4_WeapIsReady"] = 391,
        ["lamp_PUI800_Sta1_WeapIsPresent"] = 392,
        ["lamp_PUI800_Sta2_WeapIsPresent"] = 393,
        ["lamp_PUI800_Sta3_WeapIsPresent"] = 394,
        ["lamp_PUI800_Sta4_WeapIsPresent"] = 395,
        ["Radio_Test_lamp"] = 419,
        ["EjectSystemTestLamp"] = 461,
        ["lamp_flap_hydro_1"] = 469,
        ["lamp_flap_hydro_2"] = 470,
        ["CLOCK_flight_minutes"] = 531,
        ["UV26_lampLeftBoard"] = 541,
        ["UV26_lampRightBoard"] = 542,
        ["Panels_buttons_light"] = 551,
        ["lamp_ABRIS_button1"] = 561,
        ["lamp_ABRIS_button2"] = 562,
        ["lamp_ABRIS_button3"] = 563,
        ["lamp_ABRIS_button4"] = 564,
        ["lamp_ABRIS_button5"] = 565,
        ["lamp_Exting_HydraulicsFire"] = 568,
        ["LWS_LampReady"] = 582,
        ["lamp_AC_Ground_Power"] = 586,
        ["lamp_MasterWarning_brightness"] = 1015,
        ["lamp_RotorRPM_brightness"] = 1016,
    },
    excludeDebugArgs = {
        44,
        84,
        70, -- clock seconds
        1015,
    },
    params = {
    },
    indications = {
        [1] = {
        },
        [2] = {
        },
        [3] = {
        },
        [4] = {
            "txt_2", -- ekran warning
        },
    },
    commands = {},
}
