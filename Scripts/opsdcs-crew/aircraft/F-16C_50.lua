-- References:
-- "$DCS_GAME_ROOT\Mods\aircraft\F-16C\Doc\DCS F-16C Early Access Guide EN.pdf"
-- https://www.youtube.com/watch?v=YCOVyuz4uYQ F-16 Virtual Crew Chief by Bogey Dope
-- https://www.youtube.com/watch?v=ibdEoeL0Nx8 Definitive Realistic Cold Start Procedure by Carbon
-- https://www.youtube.com/watch?v=HQKxKIHIIRQ F16 In-Depth Cold Start Up by Rogue Specter Gaming
-- https://www.youtube.com/watch?v=8alrORIcHD8 Viper Startup Reflected / Bogey Dope / Carbon

-- needAllPrevious = all conditions before this must be true (when set in state block, applies to all)
-- onlyOnce = stays checked after being true once
-- duration = condition must stay true for this long (seconds)
-- 
-- Sounds:
-- pure communication (no checklist item/condition) via:
--   { text = "The text", cond = { "skip" }, snd = <length_in_sec>, hide = 1 },
-- snd = duration of sound (seconds), needed to wait until advancing to next item
-- seat = subfolder in soundpack ("cp" is default, using "plt" or "chief" here)

OpsdcsCrew["F-16C_50"] = {
    options = {
        showHighlights = false,
        playSounds = true,
        output = "kneeboard",
    },
    soundpack = {
        plt = "default",
        chief = "default",
    },
    procedures = {
        {
            name = "Cold Start",
            requires = { "onGround", "engineOff", "nearAirbase" },
            start_state = "coldstart-check-systems-off",
        },
    },
    states = {
        ---------------------------------------------------------------------------
        --- Cold Start
        ---------------------------------------------------------------------------
        ["coldstart-check-systems-off"] = {
            text = "Systems Power Off Check",
            conditions = {
                { text = "Place wheel chocks", cond = { "skip" }, hide = 1, action = "placeWheelChocks" },
                { text = "Check TEST panel all OFF", cond = { "arg_eq", "PTR-TESTCP-TMB-PROBE-578", 0, "arg_eq", "PTR-TESTCP-TMB-OXY-576", 0, "arg_eq", "PTR-TESTCP-TMB-TEST-585", 0 } },
                { text = "Check FLT CONTROL all OFF", cond = { "arg_eq", "PTR-FLTCP-TMB-DIGITAL-566", 0, "arg_eq", "PTR-FLTCP-TMB-AFLP-567", 0, "arg_eq", "PTR-FLTCP-TMB-MAN-568", 0, "arg_eq", "PTR-FLTCP-TMB-LEFLP-572", 0 } },
                { text = "Check MANUAL TRIM all centered, TRIM/AP on NORM", cond = { "arg_between", "PTR-MANTRIM-LVR-PITCH-562", -0.03, 0.03, "arg_between", "PTR-MANTRIM-LVR-PITCH-562", -0.03, 0.03, "arg_between", "PTR-MANTRIM-LVR-YAW-565", -0.3, 0.3, "arg_eq", "PTR-MANTRIM-TMB-MODE-564", 1 } },
                { text = "Check FUEL on MASTER, INTERTING OFF, ENG FEED NORM, AIR REFUEL CLOSE", cond = { "arg_eq", "PTR-FUELCP-CVR-MASTER-558", 0, "arg_eq", "PTR-FUELCP-TMB-MASTER-559", 0, "arg_eq", "PTR-FUELCP-TMB-TANK-557", 0, "arg_between", "PTR-FUELCP-TMB-ENGFEED-556", 0.09, 0.11, "arg_eq", "PTR-FUELCP-TMB-REFUEL-555", 0 } },
                { text = "Check IFF MASTER OFF", cond = { "arg_eq", "PTR-AUXCOM-LVR-MODE-540", 0 } },
                { text = "Check EXT LIGHTS ANTI-COLL ON, rest as needed", cond = { "arg_neq", "PTR-EXTLGT-TMB-ANTCOL-531", 0 } },
                { text = "Check MAIN PWR, MAX POWER, ECM OFF, ENG CONT on PRI", cond = { "arg_eq", "PTR-ELEC-TMB-MPWR-510", -1, "arg_eq", "PTR-ENGSTART-TMB-MAXPWR-451", 0, "arg_eq", "PTR-ECM-TMB-OPR-455", -1, "arg_eq", "PTR-ENGSTART-TMB-ENGCNT-449", 0 } },
                { text = "Check CMDS panel all OFF", cond = { "arg_eq", "PTR-LPAN-CMDS-TMB-RWR-375", 0, "arg_eq", "PTR-LPAN-CMDS-TMB-JMR-374", 0, "arg_eq", "PTR-LPAN-CMDS-TMB-MWS-373", 0, "arg_eq", "PTR-LPAN-CMDS-BTN-OSB1-365", 0, "arg_eq", "PTR-LPAN-CMDS-BTN-OSB2-366", 0, "arg_eq", "PTR-LPAN-CMDS-BTN-OSB3-367", 0, "arg_eq", "PTR-LPAN-CMDS-LVR-MODE-378", 0, "arg_eq", "PTR-LPAN-CMDS-TMB-JTSN-371", 0 } },
                { text = "Check GND JETT OFF, HOOK to UP, LANDING LIGHTS OFF", cond = { "arg_eq", "PTR-LGCP-TMB-GNDJETT-355", 0, "arg_eq", "PTR-LGCP-TMB-HOOK-354", 1, "arg_eq", "PTR-LGCP-TMB-LIGHTS-360", 0 } },
                { text = "Check MASTER ARM and LASER ARM OFF", cond = { "arg_eq", "PTR-CLCP-TMB-MASTER-105", 0, "arg_eq", "PTR-CLCP-TMB-LASER-103", 0 } },
                { text = "Check SNSR PWR panel all OFF ", cond = { "arg_eq", "PTR-SNSR-TMB-LEFT-670", 0, "arg_eq", "PTR-SNSR-TMB-RIGHT-671", 0, "arg_eq", "PTR-SNSR-TMB-FCR-672", 0, "arg_eq", "PTR-SNSR-TMB-RDR-673", -1 } },
                { text = "Check OXYGEN NORMAL, DILUTER NORM, SUPPLY ON", cond = { "arg_eq", "PTR-OXYCP-LVR-EMRG-726", 0, "arg_eq", "PTR-OXYCP-LVR-DUL-727", 0, "arg_between", "PTR-OXYCP-LVR-SUPP-728", 0.49, 0.51 } },
                { text = "Check AVIONICS POWER all OFF", cond = { "arg_eq", "PTR-AVIPWR-TMB-MMC-715", 0, "arg_eq", "PTR-AVIPWR-TMB-STSTA-716", 0, "arg_eq", "PTR-AVIPWR-TMB-MFD-717", 0, "arg_eq", "PTR-AVIPWR-TMB-UFC-718", 0, "arg_eq", "PTR-AVIPWR-LVR-INS-719", 0, "arg_eq", "PTR-AVIPWR-TMB-GPS-720", 0, "arg_eq", "PTR-AVIPWR-TMB-DL-721", 0, "arg_eq", "PTR-AVIPWR-TMB-MAP-722", 0, "arg_between", "PTR-AVIPWR-LVR-MIDS-723", 0.09, 0.11 } },
            },
            next_state = "coldstart-before-engine-start",
        },
        ["coldstart-before-engine-start"] = {
            text = "Before Engine Start",
            needAllPrevious = true,
            conditions = {
                { text = "Close canopy", cond = { "param_lt", "BASE_SENSOR_CANOPY_POS", 0.01 } },
                { text = "Canopy handle down", cond = { "arg_eq", "PTR-LARMS-CNPOPN-600", 1 } },
                { text = "MAIN PWR to BATT", cond = { "arg_eq", "PTR-ELEC-TMB-MPWR-510", 0 } },
                { text = "Check FLCS RLY light on", cond = { "arg_eq", "LAMP_FLCS_RLY_518", 1 }, onlyOnce = true },
                { text = "Set FLCS PWR TEST switch to TEST and hold", cond = { "arg_eq", "PTR-TESTCP-TMB-TEST-585", 1 }, duration = 0.5, onlyOnce = true },
                { text = "Check lights: FLCS PMG, MAIN GEN, STBY, TO FLCS", cond = { "arg_eq", "LAMP_FLCS_PMG_513", 1, "arg_eq", "LAMP_MAIN_GEN_512", 1, "arg_eq", "LAMP_STBY_GEN_515", 1, "arg_eq", "LAMP_TO_FLCS_519", 1 }, onlyOnce = true },
                { text = "Verify FLCS PWR A, B, C, D are on", cond = { "arg_eq", "LAMP_FLCS_PWR_A_581", 1, "arg_eq", "LAMP_FLCS_PWR_B_582", 1, "arg_eq", "LAMP_FLCS_PWR_C_583", 1, "arg_eq", "LAMP_FLCS_PWR_D_584", 1 }, onlyOnce = true },
                { text = "Release FLCS PWR TEST switch", cond = { "arg_eq", "PTR-TESTCP-TMB-TEST-585", 0 } },
                { text = "Check lights: FLCS PMG off, TO FLCS off, FLCS RLY on", cond = { "arg_eq", "LAMP_FLCS_PMG_513", 0, "arg_eq", "LAMP_TO_FLCS_519", 0, "arg_eq", "LAMP_FLCS_RLY_518", 1 }, onlyOnce = true },
                { text = "Open EPU switch cover and set EPU to OFF", cond = { "arg_eq", "PTR-EPU-CVR-EPUTMB-529", 1, "arg_eq", "PTR-EPU-TMB-EPUTMB-528", -1 } },
            },
            next_state = "coldstart-throttle-parking-brake-check",
        },
        ["coldstart-throttle-parking-brake-check"] = {
            text = "Before Engine Start",
            needAllPrevious = true,
            conditions = {
                { text = "Set parking brake to UP", cond = { "arg_eq", "PTR-LGCP-TMB-PRKNG-357", 1 }, onlyOnce = true },
                { text = "Move throttle full foward", cond = { "arg_gt", "THROTTLE_755", 0 }, onlyOnce = true },
                { text = "Check for parking brake disengaging", cond = { "arg_eq", "PTR-LGCP-TMB-PRKNG-357", 0 }, onlyOnce = true },
                { text = "Move throttle back to cutoff", cond = { "arg_eq", "THROTTLE_755", -1 }, onlyOnce = true },
                { text = "Set parking brake to UP", cond = { "arg_eq", "PTR-LGCP-TMB-PRKNG-357", 1 } },
                { text = "MAIN PWR to MAIN PWR", cond = { "arg_eq", "PTR-ELEC-TMB-MPWR-510", 1 } },
                { text = "Verify ENGINE and HYD/OIL warning lights are ON", cond = { "arg_eq", "LAMP_ENGINE_127", 1, "arg_eq", "LAMP_HYD_OIL_PRESS_129", 1 }, onlyOnce = true },
                { text = "Verify ELEC SYS and SEC caution lights are ON", cond = { "arg_eq", "LAMP_ELEC_SYS_634", 1, "arg_eq", "LAMP_SEC_635", 1 }, onlyOnce = true },
                { text = "Verify EPU GEN and EPU PMG lights are OFF", cond = { "arg_eq", "LAMP_EPU_GEN_517", 0, "arg_eq", "LAMP_EPU_PMG_516", 0 }, onlyOnce = true },
                { text = "C&I to BACKUP", cond = { "arg_eq", "PTR-AUXCOM-TMB-CNI-542", 0 } },
                { text = "BACKUP UHF to MAIN or BOTH, frequency as required", cond = { "arg_gt", "PTR-ANARC164-FUNCTION-417", 0 } },
            },
            next_state = "coldstart-engine-start",
        },
        ["coldstart-engine-start"] = {
            text = "Engine Start",
            needAllPrevious = true,
            conditions = {
                { text = "HOT MIC switch to HOT MIC", cond = { "arg_eq", "PTR-AUDIO2-TMB-MODE-443", 1 } },
                    { text = "Chief do you hear me", cond = { "skip" }, seat = "plt", snd = 2, hide = 1 },
                    { text = "Loud and clear sir how me", cond = { "skip" }, seat = "chief", snd = 2.5, hide = 1 },
                    { text = "Loud and clear", cond = { "skip" }, seat = "plt", snd = 0.8, hide = 1 },
                    { text = "Clear forward and aft ready for start 2", cond = { "skip" }, seat = "plt", snd = 4, hide = 1 },
                    { text = "Clear forward and aft ready for start 2", cond = { "skip" }, seat = "chief", snd = 2.5, hide = 1 },
                { text = "Wait for Start 2 clearance", cond = { "skip" } },
                { text = "Set JFS switch to START 2", cond = { "arg_eq", "PTR-ENGSTART-TMB-JETFUEL-447", -1 }, onlyOnce = true },
                    { text = "Doors open", cond = { "skip" }, seat = "chief", snd = 0.5, hide = 1 },
                { text = "Check for JFS RUN light", cond = { "arg_eq", "LAMP_JFS_RUN_446", 1 }, onlyOnce = true },
                { text = "Wait for RPM above 20%", cond = { "param_gt", "BASE_SENSOR_LEFT_ENGINE_RPM", 0.2 } },
                { text = "Check for SEC light OFF", cond = { "arg_eq", "LAMP_SEC_635", 0 } },
                { text = "Move throttle to IDLE", cond = { "arg_between", "THROTTLE_755", -0.9, -0.7 } },
                { text = "Check for FTIT rising and HYD/OIL PRESS light OFF", cond = { "arg_gt", "FTIT-96", 0.03, "arg_eq", "LAMP_HYD_OIL_PRESS_129", 0 } },
                { text = "Check for JFS and RUN light OFF", cond = { "arg_eq", "LAMP_JFS_RUN_446", 0, "arg_eq", "LAMP_FL_RUN_570", 0 } },
                { text = "Wait for RPM >60% and ENG light off", cond = { "param_gt", "BASE_SENSOR_LEFT_ENGINE_RPM", 0.6, "arg_eq", "LAMP_ENGINE_127", 0 } },
                { text = "Check for FUEL FLOW 700-1700, NOZ >94%, PSI >15", cond = { "param_between", "BASE_SENSOR_LEFT_ENGINE_FUEL_CONSUPMTION", 0.088, 0.214, "arg_gt", "NOZZLE_POS_94", 0.84, "arg_gt", "ENGINE_OIL_PSI_93", 0.15 } },
                { text = "Check for FTIT <650C, HYD A/B ~3000", cond = { "arg_lt", "FTIT-96", 0.31, "arg_between", "HYD_SYS_A_615", 0.664, 0.761, "arg_between", "HYD_SYS_B_616", 0.664, 0.761 } },
                    { text = "Good start down here sir six green", cond = { "skip" }, seat = "chief", snd = 3, hide = 1 },
                    { text = "Copy chief good startup here as well", cond = { "skip" }, seat = "plt", snd = 0, hide = 1 },
            },
            next_state = "coldstart-systems-checks",
        },
        ["coldstart-systems-checks"] = {
            text = "Systems Checks",
            needAllPrevious = true,
            conditions = {
                { text = "Reset MASTER CAUTION", cond = { "arg_eq", "LAMP_MASTER_CAUTION_117", 0 }, onlyOnce = true },
                { text = "Set PROBE HEAT to TEST and check CLP", cond = { "arg_eq", "PTR-TESTCP-TMB-PROBE-578", -1, "arg_eq", "LAMP_PROBE_HEAT_638", 1 }, onlyOnce = true },
                { text = "Hold FIRE & OHEAT DETECT and check ENG FIRE, OVERHEAT, MASTER CAUTION", cond = { "arg_eq", "PTR-TESTCP-BTN-FIRE-575", 1, "arg_eq", "LAMP_ENG_FIRE_126", 1, "arg_eq", "LAMP_OVERHEAT_647", 1, "arg_eq", "LAMP_MASTER_CAUTION_117", 1 }, onlyOnce = true, duration = 0.5 },
                { text = "Hold MAL & IND LTS and check lights", cond = { "arg_eq", "PTR-TESTCP-BTN-MAL-577", 1  }, onlyOnce = true, duration = 0.5 },
                    { text = "Switch FLCS RESET", cond = { "arg_eq", "PTR-FLTCP-TMB-FLCS-573", 1 }, onlyOnce = true, hide = 1 },
                    { text = "Turn DIGITAL BACKUP to ON", cond = { "arg_eq", "PTR-FLTCP-TMB-DIGITAL-566", 1 }, onlyOnce = true, hide = 1 },
                    { text = "Turn DIGITAL BACKUP to OFF", cond = { "arg_eq", "PTR-FLTCP-TMB-DIGITAL-566", 0, }, onlyOnce = true, hide = 1 },
                { text = "Switch FLCS RESET, toggle DBU ON/OFF, FLCS RESET", cond = { "arg_eq", "PTR-FLTCP-TMB-FLCS-573", 1 }, onlyOnce = true },
                { text = "Set FUEL QTY SEL to TEST, check TOTAL/AL/FR, warnings", cond = { "arg_eq", "PTR-CDCP-TMB-FMODE-158", 0, "arg_eq", "LAMP_FWD_FUEL_LOW_654", 1, "arg_eq", "LAMP_AFT_FUEL_LOW_658", 1 }, onlyOnce = true },
                { text = "Set FUEL QTY SEL to RSVR, check AL/FR ~500", cond = { "arg_between", "PTR-CDCP-TMB-FMODE-158", 0.19, 0.21 }, onlyOnce = true },
                { text = "Cycle INT/EXT checks (optional) and set back to NORM", cond = { "arg_between", "PTR-CDCP-TMB-FMODE-158", 0.09, 0.11 } },
                { text = "Set Altimeter to ELEC and check for ~80ft difference", cond = { "arg_eq", "PTR-ALT-TMB-MODE-60", -1 }, onlyOnce = true },
                { text = "Uncage SAI and center horizon", cond = { "arg_eq", "SAI_OFF_FLAG_65", 0, "arg_between", "SAI_AircraftReferenceSymbol-68", 0.14, 0.22 } },
                { text = "Set AVIONICS MMC, ST STA, MFD, UFC and GPS to ON", cond = { "arg_eq", "PTR-AVIPWR-TMB-MMC-715", 1, "arg_eq", "PTR-AVIPWR-TMB-STSTA-716", 1, "arg_eq", "PTR-AVIPWR-TMB-MFD-717", 1, "arg_eq", "PTR-AVIPWR-TMB-UFC-718", 1, "arg_eq", "PTR-AVIPWR-TMB-GPS-720", 1 } },
                { text = "Set INS to STOR HDG or NORM", cond = { "arg_gt", "PTR-AVIPWR-LVR-INS-719", 0 } },
                { text = "Set RDR ALT to STBY, FCR to ON, right/left HDPT as needed", cond = { "arg_eq", "PTR-SNSR-TMB-RDR-673", 0, "arg_eq", "PTR-SNSR-TMB-FCR-672", 1 } },
                { text = "Turn up HUD SYM brightness", cond = { "arg_gt", "PTR-ICP-LVR-SYM-190", 0.15 } },
            },
            next_state = "coldstart-epu-test",
        },
        ["coldstart-epu-test"] = {
            text = "EPU Test",
            needAllPrevious = true,
            conditions = {
                { text = "Set OXYGEN to 100% and SUPPLY to PBG", cond = { "arg_eq", "PTR-OXYCP-LVR-DUL-727", 1, "arg_eq", "PTR-OXYCP-LVR-SUPP-728", 1 }, onlyOnce = true },
                    { text = "Hey chief", cond = { "skip" }, seat = "plt", snd = 1, hide = 1 },
                    { text = "Yes sir", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "EPU off oxygen at 100 no lights clear to remove pin", cond = { "skip" }, seat = "plt", snd = 1.5, hide = 1 },
                    { text = "Copy standby", cond = { "skip" }, seat = "chief", snd = 4, hide = 1 },
                    { text = "All clear for runup", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Request runup clearance", cond = { "skip" } },
                    { text = "Alright running up", cond = { "arg_gt", "LEFT_WHEEL_BRAKE_781", 0.5, "arg_gt", "RIGHT_WHEEL_BRAKE_782", 0.5, "arg_gt", "THROTTLE_755", -0.7 }, hide = 1, onlyOnce = true },
                    { text = "Alright running up", cond = { "skip" }, seat = "plt", snd = 0, hide = 1, onlyOnce = true },
                { text = "Hold wheel brakes, throttle up to >85% RPM", cond = { "arg_gt", "LEFT_WHEEL_BRAKE_781", 0.5, "arg_gt", "RIGHT_WHEEL_BRAKE_782", 0.5, "param_gt", "BASE_SENSOR_LEFT_ENGINE_RPM", 0.85 }, onlyOnce = true },
                { text = "Set EPU to NORM, check EPU RUN/AIR lights OFF", cond = { "arg_eq", "PTR-EPU-TMB-EPUTMB-528", 0, "arg_eq", "LAMP_AIR_523", 0, "arg_eq", "LAMP_EPU_526", 0 }, onlyOnce = true },
                { text = "Hold EPU/GEN for 5 seconds, check EPU RUN/AIR lights ON", cond = { "arg_eq", "PTR-TESTCP-TMB-EPU-579", 1, "arg_eq", "LAMP_AIR_523", 1, "arg_eq", "LAMP_EPU_526", 1 }, duration = 4, onlyOnce = true },
                { text = "Release EPU/GEN and move throttle back to IDLE", cond = { "arg_eq", "PTR-TESTCP-TMB-EPU-579", 0, "arg_between", "THROTTLE_755", -0.9, -0.7 } },
                { text = "Check for no cautions or warnings", cond = { "arg_eq", "LAMP_AIR_523", 0, "arg_eq", "LAMP_EPU_526", 0, "arg_eq", "LAMP_MASTER_CAUTION_117", 0 } },
                { text = "Close EPU switch cover", cond = { "arg_eq", "PTR-EPU-CVR-EPUTMB-529", 0 } },
                    { text = "Hey chief EPU check good clear to check flow", cond = { "skip" }, seat = "plt", snd = 3, hide = 1 },
                    { text = "Standby just a sec", cond = { "skip" }, seat = "chief", snd = 3, hide = 1 },
                    { text = "No flow", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Set OXYGEN back to NORM and SUPPLY to ON", cond = { "arg_eq", "PTR-OXYCP-LVR-DUL-727", 0, "arg_between", "PTR-OXYCP-LVR-SUPP-728", 0.49, 0.51 }, onlyOnce = true },
            },
            next_state = "coldstart-sec-check",
        },
        ["coldstart-sec-check"] = {
            text = "SEC Check",
            needAllPrevious = true,
            conditions = {
                    { text = "Ready for SEC", cond = { "skip" }, seat = "plt", snd = 1, hide = 1 },
                    { text = "Clear for SEC check, spdbrk and flight controls all clear", cond = { "skip" }, seat = "chief", snd = 3, hide = 1 },
                { text = "Request SEC check clearance", cond = { "skip" }, onlyOnce = true },
                { text = "Open ENGINE CONT cover and set to SEC", cond = { "arg_eq", "PTR-ENGSTART-TMB-ENGCNT-449", 1, "arg_eq", "PTR-ENGSTART-CVR-ENGCNT-448", 1 }, onlyOnce = true },
                { text = "Check MASTER CAUTION and SEC warning ON", cond = { "arg_eq", "LAMP_MASTER_CAUTION_117", 1, "arg_eq", "LAMP_SEC_635", 1 }, onlyOnce = true },
                { text = "Check nozzle closed, wait for runup clearance", cond = { "arg_lt", "NOZZLE_POS_94", 0.11 }, onlyOnce = true },
                    { text = "Nozzle closed clear for runup", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Alright running up", cond = { "arg_gt", "LEFT_WHEEL_BRAKE_781", 0.5, "arg_gt", "RIGHT_WHEEL_BRAKE_782", 0.5, "arg_gt", "THROTTLE_755", -0.7 }, seat = "plt", hide = 1, onlyOnce = true },
                    { text = "Alright running up", cond = { "skip" }, seat = "plt", snd = 0, hide = 1, onlyOnce = true },
                { text = "Hold wheel brakes, throttle to MIL and back", cond = { "arg_gt", "LEFT_WHEEL_BRAKE_781", 0.5, "arg_gt", "RIGHT_WHEEL_BRAKE_782", 0.5, "arg_gt", "THROTTLE_755", 0 }, onlyOnce = true },
                { text = "Check for good engine response", cond = { "param_gt", "BASE_SENSOR_LEFT_ENGINE_RPM", 0.7 }, onlyOnce = true },
                { text = "Set ENGINE CONT back to PRI and close cover", cond = { "arg_eq", "PTR-ENGSTART-TMB-ENGCNT-449", 0, "arg_eq", "PTR-ENGSTART-CVR-ENGCNT-448", 0 } },
                    { text = "SEC check good, back to PRI", cond = { "skip" }, seat="plt", snd = 2.5, hide = 1 },
                { text = "Check nozzle open", cond = { "arg_gt", "NOZZLE_POS_94", 0.8 } },
                    { text = "Nozzle open", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
            },
            next_state = "coldstart-speed-brake-test",
        },
        ["coldstart-speed-brake-test"] = {
            text = "Speed Brake Check",
            needAllPrevious = true,
            conditions = {
                { text = "Set parking brake to UP", cond = { "arg_eq", "PTR-LGCP-TMB-PRKNG-357", 1 }, onlyOnce = true },
                    { text = "Speed brakes clear", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Extend speed brakes", cond = { "param_gt", "BASE_SENSOR_SPEED_BRAKE_POS", 0.5 }, onlyOnce = true },
                    { text = "Speed brakes open", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Retract speed brakes", cond = { "param_eq", "BASE_SENSOR_SPEED_BRAKE_POS", 0 }, onlyOnce = true },
                    { text = "And closed", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Switch FLCS RESET", cond = { "arg_eq", "PTR-FLTCP-TMB-FLCS-573", 1 }, onlyOnce = true, hide = 1 },
                    { text = "Turn DIGITAL BACKUP to ON", cond = { "arg_eq", "PTR-FLTCP-TMB-DIGITAL-566", 1 }, onlyOnce = true, hide = 1 },
                    { text = "Turn DIGITAL BACKUP to OFF", cond = { "arg_eq", "PTR-FLTCP-TMB-DIGITAL-566", 0, }, onlyOnce = true, hide = 1 },
                { text = "Switch FLCS RESET, toggle DBU ON/OFF, FLCS RESET", cond = { "arg_eq", "PTR-FLTCP-TMB-FLCS-573", 1 }, onlyOnce = true },
            },
            next_state = "coldstart-bit-test",
        },
        ["coldstart-bit-test"] = {
            text = "BIT Test",
            needAllPrevious = true,
            conditions = {
                    { text = "Clear for BIT", cond = { "skip" }, seat = "plt", snd = 1, hide = 1 },
                    { text = "Clear BIT", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Request BIT test clearance", cond = { "skip" } },
                { text = "Set left MFD to FCLS page", cond = { "any_ind_eq", 4, "FLCS", "any_ind_eq", 4, "CONTENT" } },
                { text = "Set BIT switch to BIT", cond = { "arg_eq", "PTR-FLTCP-TMB-BIT-574", 1 }, onlyOnce = true },
                    { text = "BIT running", cond = { "skip" }, seat = "plt", snd = 10, hide = 1 },
                    { text = "How are you doing chief", cond = { "skip" }, seat = "plt", snd = 4, hide = 1 },
                    { text = "Chatter", cond = { "skip" }, seat = "chief", snd = 5, hide = 1 },
                    { text = "Chatter2", cond = { "skip" }, seat = "chief", snd = 7, hide = 1 },
                    { text = "Chatter3", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Wait for BIT to complete", cond = { "arg_eq", "LAMP_FL_RUN_570", 0 } },
            },
            next_state = "coldstart-trim-check",
        },
        ["coldstart-trim-check"] = {
            text = "Trim Check",
            needAllPrevious = true,
            conditions = {
                    { text = "BIT pass, ready for trim check", cond = { "skip" }, seat = "plt", snd = 2, hide = 1 },
                    { text = "Ready for trim", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Request TRIM check clearance", cond = { "skip" } },
                { text = "Set TRIP/AP to DISC", cond = { "arg_eq", "PTR-MANTRIM-TMB-MODE-564", 0 }, onlyOnce = true },
                    { text = "Alright disconnected check no movement", cond = { "skip" }, seat = "plt", snd = 5, hide = 1 },
                    { text = "No movement", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Move TRIM buttons on stick in all directions", cond = { "skip" } },
                { text = "Set TRIP/AP to NORM", cond = { "arg_eq", "PTR-MANTRIM-TMB-MODE-564", 1 }, onlyOnce = true },
                    { text = "Connected", cond = { "skip" }, seat = "plt", snd = 1, hide = 1 },
                { text = "Move PITCH TRIM to NOSE UP", cond = { "param_lt", "ExternalFM:HumanInfo:Lstab", -1 }, onlyOnce = true },
                    { text = "Nose up", cond = { "skip" }, seat = "chief", snd = 0.5, hide = 1 },
                { text = "Move PITCH TRIM to NOSE DOWN", cond = { "param_gt", "ExternalFM:HumanInfo:Lstab", 1 }, onlyOnce = true },
                    { text = "Nose down", cond = { "skip" }, seat = "chief", snd = 0.5, hide = 1 },
                { text = "Center PITCH TRIM", cond = { "arg_between", "PTR-MANTRIM-LVR-PITCH-562", -0.03, 0.03, onlyOnce = true } },
                { text = "Move ROLL TRIM to L WING DN", cond = { "param_lt", "ExternalFM:HumanInfo:Lail", 18 }, onlyOnce = true },
                    { text = "Roll left", cond = { "skip" }, seat = "chief", snd = 0.5, hide = 1 },
                { text = "Move ROLL TRIM to R WING DN", cond = { "param_lt", "ExternalFM:HumanInfo:Rail", 18 }, onlyOnce = true },
                    { text = "Roll right", cond = { "skip" }, seat = "chief", snd = 0.5, hide = 1 },
                { text = "Center ROLL TRIM", cond = { "arg_between", "PTR-MANTRIM-LVR-PITCH-562", -0.03, 0.03 }, onlyOnce = true },
                { text = "Move YAW TRIM to LEFT", cond = { "param_lt", "ExternalFM:HumanInfo:Rud", -7 }, onlyOnce = true },
                    { text = "Yaw left", cond = { "skip" }, seat = "chief", snd = 0.5, hide = 1 },
                { text = "Move YAW TRIM to RIGHT", cond = { "param_gt", "ExternalFM:HumanInfo:Rud", 7 }, onlyOnce = true },
                    { text = "Yaw right", cond = { "skip" }, seat = "chief", snd = 0.5, hide = 1 },
                { text = "Center YAW TRIM", cond = { "arg_between", "PTR-MANTRIM-LVR-YAW-565", -0.3, 0.3 } },
            },
            next_state = "coldstart-big-movements",
        },
        ["coldstart-big-movements"] = {
            text = "Big Movements",
            needAllPrevious = true,
            conditions = {
                    { text = "Ready for big movements", cond = { "skip" }, seat = "plt", snd = 3, hide = 1 },
                    { text = "Clear big, flight controls still clear", cond = { "skip" }, seat = "chief", snd = 2, hide = 1 },
                { text = "Request flight controls clearance", cond = { "skip" } },
                    { text = "Nose up", cond = { "param_lt", "ExternalFM:HumanInfo:Lstab", -14 }, hide = 1, onlyOnce = true },
                    { text = "Nose up", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Nose down", cond = { "param_gt", "ExternalFM:HumanInfo:Lstab", 8 }, hide = 1, onlyOnce = true },
                    { text = "Nose down", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Move stick back, then forward", cond = { "skip" }, onlyOnce = true },
                { text = "Hold forward and press MANUAL PITCH OVRD", cond = { "param_gt", "ExternalFM:HumanInfo:Lstab", 20 }, onlyOnce = true },
                    { text = "Kick", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Roll left", cond = { "param_lt", "ExternalFM:HumanInfo:Lail", -17 }, hide = 1, onlyOnce = true },
                    { text = "Roll left", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Roll right", cond = { "param_lt", "ExternalFM:HumanInfo:Rail", -17 }, hide = 1, onlyOnce = true },
                    { text = "Roll right", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Move stick left, then right", cond = { "skip" }, onlyOnce = true },
                    { text = "Yaw left", cond = { "param_lt", "ExternalFM:HumanInfo:Rud", -28 }, hide = 1, onlyOnce = true },
                    { text = "Yaw left", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Yaw right", cond = { "param_gt", "ExternalFM:HumanInfo:Rud", 28 }, hide = 1, onlyOnce = true },
                    { text = "Yaw right", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Move rudder left, then right", cond = { "skip" }, onlyOnce = true },
                { text = "Turn DIGITAL BACKUP to ON", cond = { "arg_eq", "PTR-FLTCP-TMB-DIGITAL-566", 1 }, onlyOnce = true },
                    { text = "DBU, still clear", cond = { "skip" }, seat = "plt", snd = 2, hide = 1 },
                    { text = "Flight controls still clear", cond = { "skip" }, seat = "chief", snd = 2, hide = 1 },
                    { text = "Nose up", cond = { "param_lt", "ExternalFM:HumanInfo:Lstab", -14 }, hide = 1, onlyOnce = true },
                    { text = "Nose up", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Nose down", cond = { "param_gt", "ExternalFM:HumanInfo:Lstab", 8 }, hide = 1, onlyOnce = true },
                    { text = "Nose down", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Move stick back, then forward", cond = { "skip" }, onlyOnce = true },
                { text = "Hold forward and press MANUAL PITCH OVRD", cond = { "param_gt", "ExternalFM:HumanInfo:Lstab", 20 }, onlyOnce = true },
                    { text = "Kick", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Roll left", cond = { "param_lt", "ExternalFM:HumanInfo:Lail", -17 }, hide = 1, onlyOnce = true },
                    { text = "Roll left", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Roll right", cond = { "param_lt", "ExternalFM:HumanInfo:Rail", -17 }, hide = 1, onlyOnce = true },
                    { text = "Roll right", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Move stick left, then right", cond = { "skip" }, onlyOnce = true },
                    { text = "Yaw left", cond = { "param_lt", "ExternalFM:HumanInfo:Rud", -28 }, hide = 1, onlyOnce = true },
                    { text = "Yaw left", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "Yaw right", cond = { "param_gt", "ExternalFM:HumanInfo:Rud", 28 }, hide = 1, onlyOnce = true },
                    { text = "Yaw right", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Move rudder left, then right", cond = { "skip" }, onlyOnce = true },
                { text = "Turn DIGITAL BACKUP to OFF", cond = { "arg_eq", "PTR-FLTCP-TMB-DIGITAL-566", 0, } },
            },
            next_state = "coldstart-brake-check",
        },
        ["coldstart-brake-check"] = {
            text = "Brake Check",
            needAllPrevious = true,
            conditions = {
                    { text = "Ready on left brake when u ready", cond = { "skip" }, seat = "plt", snd = 3, hide = 1 },
                    { text = "Copy stand by", cond = { "skip" }, seat = "chief", snd = 4, hide = 1 },
                    { text = "Ready on left brake", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Request brake check clearance", cond = { "skip" } },
                { text = "Set BRAKES to CHAN 1", cond = { "arg_eq", "PTR-LGCP-TMB-BRK-356", 1 }, onlyOnce = true },
                    { text = "Movement", cond = { "arg_gt", "LEFT_WHEEL_BRAKE_781", 0.5 }, hide = 1, onlyOnce = true },
                    { text = "Movement", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "No movement", cond = { "arg_lt", "LEFT_WHEEL_BRAKE_781", 0.05 }, hide = 1, onlyOnce = true },
                    { text = "No movement", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Push left wheel brake, then release", cond = { "skip" } },
                { text = "Set BRAKES to CHAN 2", cond = { "arg_eq", "PTR-LGCP-TMB-BRK-356", 0 }, onlyOnce = true },
                    { text = "Movement", cond = { "arg_gt", "LEFT_WHEEL_BRAKE_781", 0.5 }, hide = 1, onlyOnce = true },
                    { text = "Movement", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "No movement", cond = { "arg_lt", "LEFT_WHEEL_BRAKE_781", 0.05 }, hide = 1, onlyOnce = true },
                    { text = "No movement", cond = { "skip" }, seat = "chief", snd = 2, hide = 1 },
                { text = "Push left wheel brake, then release", cond = { "skip" } },
                    { text = "Right brake when u ready", cond = { "skip" }, seat = "plt", snd = 1, hide = 1 },
                    { text = "Stand by", cond = { "skip" }, seat = "chief", snd = 3, hide = 1 },
                    { text = "Ready on left brake", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Wait for clearance", cond = { "skip" } },
                    { text = "Movement", cond = { "arg_gt", "RIGHT_WHEEL_BRAKE_782", 0.5 }, hide = 1, onlyOnce = true },
                    { text = "Movement", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "No movement", cond = { "arg_lt", "RIGHT_WHEEL_BRAKE_782", 0.05 }, hide = 1, onlyOnce = true },
                    { text = "No movement", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Push right wheel brake, then release", cond = { "skip" } },
                { text = "Set BRAKES to CHAN 1", cond = { "arg_eq", "PTR-LGCP-TMB-BRK-356", 1 }, onlyOnce = true },
                    { text = "Movement2", cond = { "arg_gt", "RIGHT_WHEEL_BRAKE_782", 0.5 }, hide = 1, onlyOnce = true },
                    { text = "Movement2", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                    { text = "No movement2", cond = { "arg_lt", "RIGHT_WHEEL_BRAKE_782", 0.05 }, hide = 1, onlyOnce = true },
                    { text = "No movement2", cond = { "skip" }, seat = "chief", snd = 1, hide = 1 },
                { text = "Push right wheel brake, then release", cond = { "skip" } },
            },
            next_state = "coldstart-clear-off",
        },
        ["coldstart-clear-off"] = {
            text = "Clear Off",
            needAllPrevious = true,
            conditions = {
                { text = "OK chief everything looks good you cleared off", cond = { "skip" }, seat = "plt", snd = 3, hide = 1 },
                { text = "Copy sir bring it back code 1 for me", cond = { "skip" }, seat = "chief", snd = 4, hide = 1 },
                { text = "Remove wheel chocks", cond = { "skip" }, hide = 1, action = "removeWheelChocks" },
            },
            next_state = "coldstart-complete",
        },
        ["coldstart-complete"] = {
            text = "Coldstart complete"
        },
        -- NAV, C&I to UFC, Lights (later?)

        ---------------------------------------------------------------------------
        --- Hotpit (outline only; not in procedures yet)
        --- procedure: { name = "Hot Pit", requires = { "onGround", "engineOn", "nearAirbase" }, start_state = "hotpit-safe-up" }
        ---------------------------------------------------------------------------
        ["hotpit-safe-up"] = {
            text = "Hot Pit Safe Up",
            conditions = {
                --reach zone *hotpit-safe*
                --chocks place
                --chaff flare, rwr, master arm etc
                --"pins inside", crew chief thumbs up
                --chocks remove
                --marshal out to the hotpit
            },
            next_state = "hotpit-refuel",
        },
        ["hotpit-refuel"] = {
            text = "Hot Pit Refuel",
            conditions = {
                --reach zone *hotpit-refuel* (fuel tank, 2 chiefs, driver)
                --chocks place
                --Set AIR REFUEL to OPEN , arg_eq, PTR-FUELCP-TMB-REFUEL-555, 1
                --Check for RDY light
                --action "rearmRefuel" 
                --chatter
                --wait for lastRearmEvent change (needs new cond)
                --Set AIR REFUEL to CLOSE, arg_eq, PTR-FUELCP-TMB-REFUEL-555, 0
                --chocks remove
                --"thanks chief"
            }
        },
    },
    args = {
        ["PTR-ADI-LVR-KNOB-22"] = 22, -- Pitch Trim Knob
        ["PTR-EHSI-LVR-HDG-45"] = 42, -- HDG Set Knob
        ["PTR-EHSI-LVR-CRS-44"] = 43, -- CRS Set / Brightness Control Knob
        ["PTR-EHSI-BTN-M-46"] = 46, -- Mode (M) Button
        ["PTR-ALT-TMB-MODE-60"] = 60, -- Mode Lever
        ["PTR-ALT-LVR-SET-62"] = 62, -- Barometric Setting Knob
        ["SAI_OFF_FLAG_65"] = 65, -- Standby Attitude Indicator OFF flag (1 = visible)
        ["PTR-SAI-LVR-CAGE-P-66"] = 66, -- SAI Cage Knob
        ["PTR-SAI-PULL-67"] = 67, -- SAI Cage Pull
        ["SAI_AircraftReferenceSymbol-68"] = 68, -- SAI Aircraft Reference Symbol
        ["SAI_KnobArrow-69"] = 69, -- SAI Knob Arrow
        ["PTR-SPD-LVR-SET-71"] = 71, -- SET INDEX Knob
        ["FUELFLOW_10K_88"] = 88, -- Fuel flow 10k digit (0..10 mapped to 0..1)
        ["FUELFLOW_1K_89"] = 89, -- Fuel flow 1k digit (0..10 mapped to 0..1; 1000 PPH ~ 0.10)
        ["FUELFLOW_100_90"] = 90, -- Fuel flow 100 digit (0..10 mapped to 0..1; 1200 PPH ~ 0.23)
        ["ENGINE_OIL_PSI_93"] = 93, -- Engine oil pressure gauge (0..100 PSI mapped to 0..1; 100 PSI = 1.00)
        ["NOZZLE_POS_94"] = 94, -- Nozzle position gauge (0..103 mapped to 0..1; 100% ~ 0.894)
        ["ENGINE_RPM_95"] = 95, -- Engine RPM gauge (0..110% mapped to 0..1)
        ["FTIT-96"] = 96, -- FTIT gauge (200C=0.026, 400C~0.152, 650C~0.310, 700C=0.341)
        ["PTR-CLCP-BTN-ADV-97"] = 97, -- ADV MODE Switch
        ["PTR-CLCP-TMB-RF-100"] = 100, -- RF Switch
        ["PTR-CLCP-TMB-LASER-103"] = 103, -- LASER ARM Switch
        ["PTR-CLCP-TMB-ALT-104"] = 104, -- ALT REL Button - Push to release
        ["PTR-CLCP-TMB-MASTER-105"] = 105, -- MASTER ARM Switch
        ["PTR-CLCP-TMB-ROLL-108"] = 108, -- Autopilot ROLL Switch
        ["PTR-CLCP-TMB-PITCH-109"] = 109, -- Autopilot PITCH Switch
        ["PTR-CPBC-BTN-MCAUT-116"] = 116, -- Master Caution Button - Push to reset
        ["PTR-CPBC-BTN-FACK-122"] = 122, -- F-ACK Button
        ["PTR-CPBC-BTN-IFF-125"] = 125, -- IFF IDENT Button
        ["PTR-CMSC-LVR-BRT-140"] = 140, -- RWR Intensity Knob - Rotate to adjust brightness
        ["PTR-CMSC-BTN-HNDOFF-141"] = 141, -- RWR Indicator Control HANDOFF Button
        ["PTR-CMSC-BTN-LNCH-143"] = 143, -- RWR Indicator Control LAUNCH Button
        ["PTR-CMSC-BTN-MODE-145"] = 145, -- RWR Indicator Control MODE Button
        ["PTR-CMSC-BTN-OBJ-147"] = 147, -- RWR Indicator Control UNKNOWN SHIP Button
        ["PTR-CMSC-BTN-STEST-149"] = 149, -- RWR Indicator Control SYS TEST Button
        ["PTR-CMSC-BTN-T-151"] = 151, -- RWR Indicator Control T Button
        ["PTR-CDCP-TMB-FMODE-158"] = 158, -- FUEL QTY SEL Knob
        ["PTR-CDCP-TMB-FTRANS-159"] = 159, -- External Fuel Transfer Switch
        ["PTR-ICP-BTN-COM1-165"] = 165, -- ICP COM Override Button
        ["PTR-ICP-BTN-COM2-166"] = 166, -- ICP COM Override Button
        ["PTR-ICP-BTN-IFF-167"] = 167, -- ICP IFF Override Button
        ["PTR-ICP-BTN-LIST-168"] = 168, -- ICP LIST Override Button
        ["PTR-ICP-BTN-AA-169"] = 169, -- ICP Master Mode Button
        ["PTR-ICP-BTN-AG-170"] = 170, -- ICP Master Mode Button
        ["PTR-ICP-BTN-NMB1-171"] = 171, -- ICP Priority Function Button
        ["PTR-ICP-BTN-NMB2-172"] = 172, -- ICP Priority Function Button
        ["PTR-ICP-BTN-NMB3-173"] = 173, -- ICP Priority Function Button
        ["PTR-ICP-BTN-RCL-174"] = 174, -- ICP Recall Button
        ["PTR-ICP-BTN-NMB4-175"] = 175, -- ICP Priority Function Button
        ["PTR-ICP-BTN-NMB5-176"] = 176, -- ICP Priority Function Button
        ["PTR-ICP-BTN-NMB6-177"] = 177, -- ICP Priority Function Button
        ["PTR-ICP-BTN-ENTR-178"] = 178, -- ICP Enter Button
        ["PTR-ICP-BTN-NMB7-179"] = 179, -- ICP Priority Function Button
        ["PTR-ICP-BTN-NMB8-180"] = 180, -- ICP Priority Function Button
        ["PTR-ICP-BTN-NMB9-181"] = 181, -- ICP Priority Function Button
        ["PTR-ICP-BTN-NMB0-182"] = 182, -- ICP Priority Function Button
        ["PTR-ICP-RS-OFF-DN-183"] = 183, -- ICP DED Increment/Decrement Switch
        ["PTR-ICP-RS-OFF-UP-183"] = 183, -- ICP DED Increment/Decrement Switch
        ["PTR-ICP-TMB-RTN-184"] = 184, -- ICP Data Control Switch
        ["PTR-ICP-TMB-SEQ-184"] = 184, -- ICP Data Control Switch
        ["PTR-ICP-TMB-RTNSEQ-DN-185"] = 185, -- ICP Data Control Switch
        ["PTR-ICP-TMB-RTNSEQ-UP-185"] = 185, -- ICP Data Control Switch
        ["PTR-ICP-TMB-DRIFT-186"] = 186, -- ICP DRIFT CUTOUT/WARN RESET Switch
        ["PTR-ICP-BTN-WX-187"] = 187, -- ICP FLIR Polarity Button
        ["PTR-ICP-RS-FLIR-DN-188"] = 188, -- ICP FLIR Increment/Decrement Switch
        ["PTR-ICP-RS-FLIR-UP-188"] = 188, -- ICP FLIR Increment/Decrement Switch
        ["PTR-ICP-TMB-GAIN-189"] = 189, -- ICP FLIR GAIN/LEVEL Switch
        ["PTR-ICP-LVR-SYM-190"] = 190, -- ICP HUD Symbology Intensity Knob
        ["PTR-ICP-LVR-BRT-191"] = 191, -- ICP Raster Intensity Knob
        ["PTR-ICP-LVR-RET-192"] = 192, -- ICP Reticle Depression Control Knob
        ["PTR-ICP-LVR-CONT-193"] = 193, -- ICP Raster Contrast Knob
        ["PTR-LMFCD-BTN-OSB1-300"] = 300, -- Left MFD OSB 1
        ["PTR-LMFCD-BTN-OSB2-301"] = 301, -- Left MFD OSB 2
        ["PTR-LMFCD-BTN-OSB3-302"] = 302, -- Left MFD OSB 3
        ["PTR-LMFCD-BTN-OSB4-303"] = 303, -- Left MFD OSB 4
        ["PTR-LMFCD-BTN-OSB5-304"] = 304, -- Left MFD OSB 5
        ["PTR-LMFCD-BTN-OSB6-305"] = 305, -- Left MFD OSB 6
        ["PTR-LMFCD-BTN-OSB7-306"] = 306, -- Left MFD OSB 7
        ["PTR-LMFCD-BTN-OSB8-307"] = 307, -- Left MFD OSB 8
        ["PTR-LMFCD-BTN-OSB9-308"] = 308, -- Left MFD OSB 9
        ["PTR-LMFCD-BTN-OSB10-309"] = 309, -- Left MFD OSB 10
        ["PTR-LMFCD-BTN-OSB11-310"] = 310, -- Left MFD OSB 11
        ["PTR-LMFCD-BTN-OSB12-311"] = 311, -- Left MFD OSB 12
        ["PTR-LMFCD-BTN-OSB13-312"] = 312, -- Left MFD OSB 13
        ["PTR-LMFCD-BTN-OSB14-313"] = 313, -- Left MFD OSB 14
        ["PTR-LMFCD-BTN-OSB15-314"] = 314, -- Left MFD OSB 15
        ["PTR-LMFCD-BTN-OSB16-315"] = 315, -- Left MFD OSB 16
        ["PTR-LMFCD-BTN-OSB17-316"] = 316, -- Left MFD OSB 17
        ["PTR-LMFCD-BTN-OSB18-317"] = 317, -- Left MFD OSB 18
        ["PTR-LMFCD-BTN-OSB19-318"] = 318, -- Left MFD OSB 19
        ["PTR-LMFCD-BTN-OSB20-319"] = 319, -- Left MFD OSB 20
        ["PTR-LMFCD-RS-GAIN-DN-320"] = 320, -- Left MFD GAIN Rocker Switch
        ["PTR-LMFCD-RS-GAIN-UP-320"] = 320, -- Left MFD GAIN Rocker Switch
        ["PTR-LMFCD-RS-SYM-DN-321"] = 321, -- Left MFD SYM Rocker Switch
        ["PTR-LMFCD-RS-SYM-UP-321"] = 321, -- Left MFD SYM Rocker Switch
        ["PTR-LMFCD-RS-CON-DN-322"] = 322, -- Left MFD CON Rocker Switch
        ["PTR-LMFCD-RS-CON-UP-322"] = 322, -- Left MFD CON Rocker Switch
        ["PTR-LMFCD-RS-BRT-DN-323"] = 323, -- Left MFD BRT Rocker Switch
        ["PTR-LMFCD-RS-BRT-UP-323"] = 323, -- Left MFD BRT Rocker Switch
        ["PTR-RMFCD-BTN-OSB1-326"] = 326, -- Right MFD OSB 1
        ["PTR-RMFCD-BTN-OSB2-327"] = 327, -- Right MFD OSB 2
        ["PTR-RMFCD-BTN-OSB3-328"] = 328, -- Right MFD OSB 3
        ["PTR-RMFCD-BTN-OSB4-329"] = 329, -- Right MFD OSB 4
        ["PTR-RMFCD-BTN-OSB5-330"] = 330, -- Right MFD OSB 5
        ["PTR-RMFCD-BTN-OSB6-331"] = 331, -- Right MFD OSB 6
        ["PTR-RMFCD-BTN-OSB7-332"] = 332, -- Right MFD OSB 7
        ["PTR-RMFCD-BTN-OSB8-333"] = 333, -- Right MFD OSB 8
        ["PTR-RMFCD-BTN-OSB9-334"] = 334, -- Right MFD OSB 9
        ["PTR-RMFCD-BTN-OSB10-335"] = 335, -- Right MFD OSB 10
        ["PTR-RMFCD-BTN-OSB11-336"] = 336, -- Right MFD OSB 11
        ["PTR-RMFCD-BTN-OSB12-337"] = 337, -- Right MFD OSB 12
        ["PTR-RMFCD-BTN-OSB13-338"] = 338, -- Right MFD OSB 13
        ["PTR-RMFCD-BTN-OSB14-339"] = 339, -- Right MFD OSB 14
        ["PTR-RMFCD-BTN-OSB15-340"] = 340, -- Right MFD OSB 15
        ["PTR-RMFCD-BTN-OSB16-341"] = 341, -- Right MFD OSB 16
        ["PTR-RMFCD-BTN-OSB17-342"] = 342, -- Right MFD OSB 17
        ["PTR-RMFCD-BTN-OSB18-343"] = 343, -- Right MFD OSB 18
        ["PTR-RMFCD-BTN-OSB19-344"] = 344, -- Right MFD OSB 19
        ["PTR-RMFCD-BTN-OSB20-345"] = 345, -- Right MFD OSB 20
        ["PTR-RMFCD-RS-GAIN-DN-346"] = 346, -- Right MFD GAIN Rocker Switch
        ["PTR-RMFCD-RS-GAIN-UP-346"] = 346, -- Right MFD GAIN Rocker Switch
        ["PTR-RMFCD-RS-SYM-DN-347"] = 347, -- Right MFD SYM Rocker Switch
        ["PTR-RMFCD-RS-SYM-UP-347"] = 347, -- Right MFD SYM Rocker Switch
        ["PTR-RMFCD-RS-CON-DN-348"] = 348, -- Right MFD CON Rocker Switch
        ["PTR-RMFCD-RS-CON-UP-348"] = 348, -- Right MFD CON Rocker Switch
        ["PTR-RMFCD-RS-BRT-DN-349"] = 349, -- Right MFD BRT Rocker Switch
        ["PTR-RMFCD-RS-BRT-UP-349"] = 349, -- Right MFD BRT Rocker Switch
        ["PTR-LGCP-BTN-ESJETT-353"] = 353, -- EMER STORES JETTISON Button - Push to jettison
        ["PTR-LGCP-TMB-HOOK-354"] = 354, -- HOOK Switch
        ["PTR-LGCP-TMB-GNDJETT-355"] = 355, -- GND JETT ENABLE Switch
        ["PTR-LGCP-TMB-BRK-356"] = 356, -- BRAKES Channel Switch
        ["PTR-LGCP-TMB-PRKNG-357"] = 357, -- ANTI-SKID Switch (off -1, anti-skid 0, parking brake 1)
        ["PTR-LGCP-TMB-STCONF-358"] = 358, -- STORES CONFIG Switch
        ["PTR-LGCP-BTN-HORN-359"] = 359, -- HORN SILENCER Button - Push to reset
        ["PTR-LGCP-TMB-LIGHTS-360"] = 360, -- LANDING TAXI LIGHTS Switch
        ["PTR-LGCP-BTN-DNLOCK-361"] = 361, -- DN LOCK REL Button - Push to reset
        ["PTR-LGCP-ARM-LG-362"] = 362, -- LG Handle
        ["PTR-LPAN-CMDS-BTN-OSB1-365"] = 365, -- O1 Expendable Category Switch
        ["PTR-LPAN-CMDS-BTN-OSB2-366"] = 366, -- O2 Expendable Category Switch
        ["PTR-LPAN-CMDS-BTN-OSB3-367"] = 367, -- CH Expendable Category Switch
        ["PTR-LPAN-CMDS-BTN-OSB4-368"] = 368, -- FL Expendable Category Switch
        ["PTR-LPAN-CMDS-TMB-JTSN-371"] = 371, -- Jettison Switch
        ["PTR-LPAN-CMDS-TMB-MWS-373"] = 373, -- MWS Source Switch
        ["PTR-LPAN-CMDS-TMB-JMR-374"] = 374, -- JMR Source Switch
        ["PTR-LPAN-CMDS-TMB-RWR-375"] = 375, -- RWR 555 Switch
        ["PTR-LPAN-CMDS-LVR-PRGM-377"] = 377, -- PROGRAM Knob
        ["PTR-LPAN-CMDS-LVR-MODE-378"] = 378, -- MODE Knob
        ["PTR-LGCP-ALTGEAR-380"] = 380, -- ALT GEAR Handle
        ["PTR-LGCP-BTN-RESET-381"] = 381, -- ALT GEAR Handle - Push to reset
        ["PTR-HMDP-LVR-SMBINT-392"] = 392, -- HMCS SYMBOLOGY INT Knob
        ["PTR-TWAP-BTN-SRCH-395"] = 395, -- RWR Indicator Control SEARCH Button
        ["PTR-TWAP-BTN-ACTPWR-397"] = 397, -- RWR Indicator Control ACT/PWR Button
        ["PTR-TWAP-BTN-ALT-399"] = 399, -- RWR Indicator Control ALTITUDE Button
        ["PTR-TWAP-BTN-PWR-401"] = 401, -- RWR Indicator Control POWER Button
        ["PTR-TWAP-LVR-DIM-404"] = 404, -- RWR Indicator Control DIM Knob - Rotate to adjust brightness
        ["PTR-ANARC164-CHNL-SELECTOR-410"] = 410, -- UHF CHAN Knob
        ["PTR-ANARC164-100MHZ-SEL-411"] = 411, -- UHF Manual Frequency Knob 100 MHz
        ["PTR-ANARC164-10MHZ-SEL-412"] = 412, -- UHF Manual Frequency Knob 10 MHz
        ["PTR-ANARC164-1MHZ-SEL-413"] = 413, -- UHF Manual Frequency Knob 1 MHz
        ["PTR-ANARC164-0.1MHZ-SEL-414"] = 414, -- UHF Manual Frequency Knob 0.1 MHz
        ["PTR-ANARC164-0.025MHZ-SEL-415"] = 415, -- UHF Manual Frequency Knob 0.025 MHz
        ["PTR-ANARC164-FREQMODE-416"] = 416, -- UHF Mode Knob
        ["PTR-ANARC164-FUNCTION-417"] = 417, -- UHF Function Knob (off 0, main 0.1, both 0.2, adf 0.3)
        ["PTR-ANARC164-T-TONE-418"] = 418, -- UHF Tone Button
        ["PTR-ANARC164-SQUELCH-419"] = 419, -- UHF SQUELCH Switch
        ["PTR-ANARC164-VOLUME-420"] = 420, -- UHF VOL Knob
        ["PTR-ANARC164-TEST-DISPLAY-421"] = 421, -- UHF TEST DISPLAY Button
        ["PTR-ANARC164-STATUS-422"] = 422, -- UHF STATUS Button
        ["PTR-MPCP-TMB-MP-425"] = 425, -- MANUAL PITCH Override Switch
        ["PTR-AUDIO1-LVR-COMM1-430"] = 430, -- COMM 1 Power Knob
        ["PTR-AUDIO1-LVR-COMM2-431"] = 431, -- COMM 2 Power Knob
        ["PTR-AUDIO1-LVR-SV-432"] = 432, -- SECURE VOICE Knob
        ["PTR-AUDIO1-LVR-MSL-433"] = 433, -- MSL Tone Knob
        ["PTR-AUDIO1-TMB-COMM1-434"] = 434, -- COMM 1 (UHF) Mode Knob
        ["PTR-AUDIO1-TMB-COMM2-435"] = 435, -- COMM 2 (VHF) Mode Knob
        ["PTR-AUDIO1-LVR-TF-436"] = 436, -- TF Tone Knob
        ["PTR-AUDIO1-LVR-THREAT-437"] = 437, -- THREAT Tone Knob
        ["PTR-AUDIO2-LVR-INTERCOM-440"] = 440, -- INTERCOM Knob
        ["PTR-AUDIO2-LVR-TACAN-441"] = 441, -- TACAN Knob
        ["PTR-AUDIO2-LVR-ILS-442"] = 442, -- ILS Power Knob
        ["PTR-AUDIO2-TMB-MODE-443"] = 443, -- HOT MIC CIPHER Switch (cipher -1, off 0, hot mic 1)
        ["PTR-ENGSTART-TMB-JETFUEL-447"] = 447, -- JFS Switch
        ["PTR-ENGSTART-CVR-ENGCNT-448"] = 448, -- ENG CONT Switch Cover
        ["PTR-ENGSTART-TMB-ENGCNT-449"] = 449, -- ENG CONT Switch
        ["PTR-ENGSTART-TMB-ABENG-450"] = 450, -- AB RESET Switch
        ["PTR-ENGSTART-TMB-MAXPWR-451"] = 451, -- MAX POWER Switch (is inoperative)
        ["PTR-ECM-TMB-OPR-455"] = 455, -- ECM Power Switch
        ["PTR-ECM-LVR-DIM-456"] = 456, -- ECM DIM Knob
        ["PTR-ECM-TMB-XMIT-457"] = 457, -- ECM XMIT Switch
        ["PTR-ECM-BTN-RESET-458"] = 458, -- ECM RESET Button
        ["PTR-ECM-BTN-BIT-459"] = 459, -- ECM BIT Button
        ["PTR-ECM-BTN-1-460"] = 460, -- ECM 1 Button
        ["PTR-ECM-BTN-2-465"] = 465, -- ECM 2 Button
        ["PTR-ECM-BTN-3-470"] = 470, -- ECM 3 Button
        ["PTR-ECM-BTN-4-475"] = 475, -- ECM 4 Button
        ["PTR-ECM-BTN-5-480"] = 480, -- ECM 5 Button
        ["PTR-ECM-BTN-6-485"] = 485, -- ECM 6 Button
        ["PTR-ECM-BTN-FRM-490"] = 490, -- ECM FRM Button
        ["PTR-ECM-BTN-SPL-495"] = 495, -- ECM SPL Button
        ["PTR-ELEC-TMB-MPWR-510"] = 510, -- MAIN PWR Switch (off -1, batt 0, main 1)
        ["PTR-ELEC-BTN-CRES-511"] = 511, -- ELEC CAUTION RESET Button - Push to reset
        ["PTR-EPU-CVR-EPUTMB-527"] = 527, -- EPU Switch Cover for ON
        ["PTR-EPU-TMB-EPUTMB-528"] = 528, -- EPU Switch
        ["PTR-EPU-CVR-EPUTMB-529"] = 529, -- EPU Switch Cover for OFF
        ["PTR-EXTLGT-TMB-ANTCOL-531"] = 531, -- ANTI-COLL Knob
        ["PTR-EXTLGT-TMB-FLSH-532"] = 532, -- FLASH STEADY Switch
        ["PTR-EXTLGT-TMB-WNGTAIL-533"] = 533, -- WING/TAIL Switch
        ["PTR-EXTLGT-TMB-FUS-534"] = 534, -- FUSELAGE Switch
        ["PTR-EXTLGT-LVR-FORM-535"] = 535, -- FORM Knob
        ["PTR-EXTLGT-TMB-MASTER-536"] = 536, -- MASTER Switch
        ["PTR-EXTLGT-LVR-AREF-537"] = 537, -- AERIAL REFUELING Knob
        ["PTR-AUXCOM-LVR-MODE-540"] = 539, -- IFF MASTER Knob
        ["PTR-AUXCOM-TMB-M4-541"] = 541, -- IFF M-4 CODE Switch
        ["PTR-AUXCOM-TMB-CNI-542"] = 542, -- C & I Knob (backup 0, ufc 1)
        ["PTR-AUXCOM-TMB-REPLY-543"] = 543, -- IFF MODE 4 REPLY Switch
        ["PTR-AUXCOM-TMB-MONITOR-544"] = 544, -- IFF MODE 4 MONITOR Switch
        ["PTR-AUXCOM-TMB-CHNL1-545"] = 545, -- IFF MODE 1 Selector Lever
        ["PTR-AUXCOM-TMB-CHNL2-547"] = 547, -- IFF MODE 1 Selector Lever
        ["PTR-AUXCOM-TMB-CHNL3-549"] = 549, -- IFF MODE 3 Selector Lever
        ["PTR-AUXCOM-TMB-CHNL4-551"] = 551, -- IFF MODE 3 Selector Lever
        ["PTR-AUXCOM-TMB-TACAN-553"] = 553, -- IFF ENABLE Switch
        ["PTR-FUELCP-TMB-REFUEL-555"] = 555, -- AIR REFUEL Switch
        ["PTR-FUELCP-TMB-ENGFEED-556"] = 556, -- ENGINE FEED Knob
        ["PTR-FUELCP-TMB-TANK-557"] = 557, -- TANK INERTING Switch
        ["PTR-FUELCP-CVR-MASTER-558"] = 558, -- FUEL MASTER Switch Cover
        ["PTR-FUELCP-TMB-MASTER-559"] = 559, -- FUEL MASTER Switch
        ["PTR-MANTRIM-LVR-ROLL-560"] = 560, -- ROLL TRIM Wheel
        ["PTR-MANTRIM-LVR-PITCH-562"] = 562, -- PITCH TRIM Wheel
        ["PTR-MANTRIM-TMB-MODE-564"] = 564, -- TRIM/AP DISC Switch
        ["PTR-MANTRIM-LVR-YAW-565"] = 565, -- YAW TRIM Knob
        ["PTR-FLTCP-TMB-DIGITAL-566"] = 566, -- DIGITAL BACKUP Switch
        ["PTR-FLTCP-TMB-AFLP-567"] = 567, -- ALT FLAPS Switch
        ["PTR-FLTCP-TMB-MAN-568"] = 568, -- MANUAL TF FLYUP Switch
        ["PTR-FLTCP-TMB-LEFLP-572"] = 572, -- LE FLAPS Switch
        ["PTR-FLTCP-TMB-FLCS-573"] = 573, -- FLCS RESET Switch
        ["PTR-FLTCP-TMB-BIT-574"] = 574, -- BIT Switch
        ["PTR-TESTCP-BTN-FIRE-575"] = 575, -- FIRE & OHEAT DETECT Test Button - Push to test
        ["PTR-TESTCP-TMB-OXY-576"] = 576, -- OBOGS BIT Switch
        ["PTR-TESTCP-BTN-MAL-577"] = 577, -- MAL & IND LTS Test Button - Push to test
        ["PTR-TESTCP-TMB-PROBE-578"] = 578, -- PROBE HEAT Switch
        ["PTR-TESTCP-TMB-EPU-579"] = 579, -- EPU/GEN Test Switch
        ["PTR-TESTCP-TMB-TEST-585"] = 585, -- FLCS PWR TEST Switch (maint -1, norm 0, test 1)
        ["PTR-LARMS-CNPOPN-600"] = 600, -- Canopy Handle (up 0, down 1)
        ["PTR-LARMS-CNPJETT-601"] = 601, -- CANOPY JETTISON T-Handle
        ["PTR-LARMS-DEFOG-602"] = 602, -- DEFOG Lever
        ["PTR-LSIDE-BTN-CHAFF-604"] = 604, -- CHAFF/FLARE Dispense Button - Push to dispense
        ["PTR-LARMS-TMB-OPN-606"] = 606, -- Canopy Switch (open -1, hold 0, close 1 momentary)
        ["PTR-RPAN-WATCH-BTN-CTRL-627"] = 627, -- Clock Elapsed Time Knob
        ["PTR-SNSR-TMB-LEFT-670"] = 670, -- LEFT HDPT Switch
        ["PTR-SNSR-TMB-RIGHT-671"] = 671, -- RIGHT HDPT Switch
        ["PTR-SNSR-TMB-FCR-672"] = 672, -- FCR Switch
        ["PTR-SNSR-TMB-RDR-673"] = 673, -- RDR ALT Switch
        ["PTR-SNSR-TMB-RDR-674"] = 674, -- Clock Winding and Setting Knob
        ["PTR-RHUD-TMB-WVAH-675"] = 675, -- HUD Scales Switch
        ["PTR-RHUD-TMB-ATT-676"] = 676, -- HUD Flightpath Marker Switch
        ["PTR-RHUD-TMB-DED-677"] = 677, -- HUD DED/PFLD Data Switch
        ["PTR-RHUD-TMB-DEPR-678"] = 678, -- HUD Depressible Reticle Switch
        ["PTR-RHUD-TMB-CAS-679"] = 679, -- HUD Velocity Switch
        ["PTR-RHUD-TMB-ALT-680"] = 680, -- HUD Altitude Switch
        ["PTR-RHUD-TMB-DAYNGT-681"] = 681, -- HUD Brightness Control Switch
        ["PTR-RHUD-TMB-TEST-682"] = 682, -- HUD TEST Switch
        ["PTR-RLGT-LVR-PRICNS-685"] = 685, -- PRIMARY CONSOLES BRT Knob
        ["PTR-RLGT-LVR-PRIPNL-686"] = 686, -- PRIMARY INST PNL BRT Knob
        ["PTR-RLGT-LVR-PRIDATA-687"] = 687, -- PRIMARY DATA ENTRY DISPLAY BRT Knob
        ["PTR-RLGT-LVR-FLDCNS-688"] = 688, -- FLOOD CONSOLES BRT Knob
        ["PTR-RLGT-LVR-FLDPNL-690"] = 690, -- FLOOD INST PNL BRT Knob
        ["PTR-RLGT-TMB-MALIND-691"] = 691, -- MAL & IND LTS Switch
        ["PTR-AIRCOND-TMB-TEMP-692"] = 692, -- TEMP Knob
        ["PTR-AIRCOND-TMB-SRC-693"] = 693, -- AIR SOURCE Knob
        ["PTR-ZROIZE-CVR-ZERO-694"] = 694, -- ZEROIZE Switch Cover
        ["PTR-ZROIZE-TMB-ZERO-695"] = 695, -- ZEROIZE Switch
        ["PTR-ZROIZE-TMB-VOICE-696"] = 696, -- Voice Message Inhibit Switch
        ["PTR-NUCLR-TMB-PLAIN-701"] = 701, -- PLAIN Cipher Switch
        ["PTR-KY58-LVR-MODE1-705"] = 705, -- KY-58 MODE Knob
        ["PTR-KY58-LVR-MODE2-706"] = 706, -- KY-58 FILL Knob
        ["PTR-KY58-LVR-MODE3-707"] = 707, -- KY-58 Power Knob
        ["PTR-KY58-LVR-VOL-708"] = 708, -- KY-58 VOLUME Knob
        ["PTR-ANTICE-TMB-ENG-710"] = 710, -- Engine ANTI ICE Switch
        ["PTR-ANTICE-TMB-IFF-711"] = 711, -- IFF ANT SEL Switch
        ["PTR-ANTICE-TMB-UHF-712"] = 712, -- UHF ANT SEL Switch
        ["PTR-AVIPWR-TMB-MMC-715"] = 715, -- MMC Switch
        ["PTR-AVIPWR-TMB-STSTA-716"] = 716, -- ST STA Switch
        ["PTR-AVIPWR-TMB-MFD-717"] = 717, -- MFD Switch
        ["PTR-AVIPWR-TMB-UFC-718"] = 718, -- UFC Switch
        ["PTR-AVIPWR-LVR-INS-719"] = 719, -- INS Knob
        ["PTR-AVIPWR-TMB-GPS-720"] = 720, -- GPS Switch
        ["PTR-AVIPWR-TMB-DL-721"] = 721, -- DL Switch
        ["PTR-AVIPWR-TMB-MAP-722"] = 722, -- MAP Switch
        ["PTR-AVIPWR-LVR-MIDS-723"] = 723, -- MIDS LVT Knob
        ["PTR-OXYCP-LVR-EMRG-726"] = 726, -- Emergency Lever
        ["PTR-OXYCP-LVR-DUL-727"] = 727, -- Diluter Lever
        ["PTR-OXYCP-LVR-SUPP-728"] = 728, -- Supply Lever
        ["PTR_ANARC164-CHNL-SELECTOR01-734"] = 734, -- Access Door
        ["STICK_PITCH_736"] = 736, -- Stick pitch (-1 up, 1 down)
        ["STICK_ROLL_737"] = 737, -- Stick roll (-1 left, 1 right)
        ["THROTTLE_755"] = 755, -- Throttle (-1 caged, -0.8 idle, 0.2-0.3 AB detent, 1.0 full AB)
        ["LEFT_WHEEL_BRAKE_781"] = 781, -- Left wheel brake (0 released, 1 full)
        ["RIGHT_WHEEL_BRAKE_782"] = 782, -- Right wheel brake (0 released, 1 full)
        ["PTR-SEAT-ARM-LOCK-785"] = 785, -- Ejection Safety Lever
        ["PTR-SEAT-TMB-ADJ-786"] = 786, -- SEAT ADJ Switch
        ["PTR-AOA-LVL-794"] = 794, -- AOA Indexer Dimming Lever
        ["PTR-AR-LVL-795"] = 795, -- AR Status Indicator Dimming Lever
        ["PTR-STICK-HIDE-796"] = 796, -- Hide Stick toggle

        -- lamps from MainPanel/lamps.lua (caution/rwr/cmds)
        ["LAMP_ACTIVE_106"] = 106, -- CautionLights.ACTIVE
        ["LAMP_STBY_107"] = 107, -- CautionLights.STBY
        ["LAMP_AOA_RED_110"] = 110, -- CautionLights.AOA_RED
        ["LAMP_AOA_GREEN_111"] = 111, -- CautionLights.AOA_GREEN
        ["LAMP_AOA_YELLOW_112"] = 112, -- CautionLights.AOA_YELLOW
        ["LAMP_RDY_113"] = 113, -- CautionLights.RDY
        ["LAMP_AR_NWS_114"] = 114, -- CautionLights.AR_NWS
        ["LAMP_DISC_115"] = 115, -- CautionLights.DISC
        ["LAMP_MASTER_CAUTION_117"] = 117, -- CautionLights.MASTER_CAUTION
        ["LAMP_TF_FAIL_121"] = 121, -- CautionLights.TF_FAIL
        ["LAMP_ENG_FIRE_126"] = 126, -- CautionLights.ENG_FIRE
        ["LAMP_ENGINE_127"] = 127, -- CautionLights.ENGINE
        ["LAMP_HYD_OIL_PRESS_129"] = 129, -- CautionLights.HYD_OIL_PRESS
        ["LAMP_FLCS_130"] = 130, -- CautionLights.FLCS
        ["LAMP_DBU_ON_131"] = 131, -- CautionLights.DBU_ON
        ["LAMP_TO_LDG_CONFIG_133"] = 133, -- CautionLights.TO_LDG_CONFIG
        ["LAMP_CANOPY_134"] = 134, -- CautionLights.CANOPY
        ["LAMP_OXY_LOW_135"] = 135, -- CautionLights.OXY_LOW
        ["LAMP_HANDOFF_H_136"] = 136, -- RWRLights.HANDOFF_H
        ["LAMP_MODE_OPEN_137"] = 137, -- RWRLights.MODE_OPEN
        ["LAMP_TGTSEP_DOWN_138"] = 138, -- RWRLights.TGTSEP_DOWN
        ["LAMP_HANDOFF_UP_142"] = 142, -- RWRLights.HANDOFF_UP
        ["LAMP_MSL_LAUNCH_144"] = 144, -- RWRLights.MSL_LAUNCH
        ["LAMP_MODE_PRI_146"] = 146, -- RWRLights.MODE_PRI
        ["LAMP_SHIP_UNKNOWN_148"] = 148, -- RWRLights.SHIP_UNKNOWN
        ["LAMP_SYSTEST_150"] = 150, -- RWRLights.SYSTEST
        ["LAMP_TGTSEP_UP_152"] = 152, -- RWRLights.TGTSEP_UP
        ["LAMP_SHIP_U_153"] = 153, -- RWRLights.SHIP_U
        ["LAMP_SYSTEST_ON_154"] = 154, -- RWRLights.SYSTEST_ON
        ["LAMP_MARKER_BEACON_157"] = 157, -- CautionLights.MARKER_BEACON
        ["LAMP_GEAR_NOSE_350"] = 350, -- CautionLights.GEAR_NOSE
        ["LAMP_GEAR_LEFT_351"] = 351, -- CautionLights.GEAR_LEFT
        ["LAMP_GEAR_RIGHT_352"] = 352, -- CautionLights.GEAR_RIGHT
        ["LAMP_GEAR_WARNING_369"] = 369, -- CautionLights.GEAR_WARNING
        ["LAMP_CMDS_NO_GO_370"] = 370, -- CmdsLights.NO_GO
        ["LAMP_CMDS_GO_372"] = 372, -- CmdsLights.GO
        ["LAMP_CMDS_DISP_376"] = 376, -- CmdsLights.DISP
        ["LAMP_CMDS_RDY_379"] = 379, -- CmdsLights.RDY
        ["LAMP_SEARCH_396"] = 396, -- RWRLights.SEARCH
        ["LAMP_ACTIVITY_398"] = 398, -- RWRLights.ACTIVITY
        ["LAMP_ALT_LOW_400"] = 400, -- RWRLights.ALT_LOW
        ["LAMP_POWER_402"] = 402, -- RWRLights.POWER
        ["LAMP_JFS_RUN_446"] = 446, -- CautionLights.JFS_RUN
        ["LAMP_MAIN_GEN_512"] = 512, -- CautionLights.MAIN_GEN
        ["LAMP_FLCS_PMG_513"] = 513, -- CautionLights.FLCS_PMG
        ["LAMP_STBY_GEN_515"] = 515, -- CautionLights.STBY_GEN
        ["LAMP_EPU_PMG_516"] = 516, -- CautionLights.EPU_PMG
        ["LAMP_EPU_GEN_517"] = 517, -- CautionLights.EPU_GEN
        ["HYD_SYS_A_615"] = 615, -- Hydraulic A pressure gauge (0..4000 PSI mapped to 0..1; 3000 PSI ~ 0.694)
        ["HYD_SYS_B_616"] = 616, -- Hydraulic B pressure gauge (0..4000 PSI mapped to 0..1; 3000 PSI ~ 0.694)
        ["LAMP_FLCS_RLY_518"] = 518, -- CautionLights.FLCS_RLY
        ["LAMP_TO_FLCS_519"] = 519, -- CautionLights.TO_FLCS
        ["LAMP_ACFT_BATT_FAIL_521"] = 521, -- CautionLights.ACFT_BATT_FAIL
        ["LAMP_AIR_523"] = 523, -- CautionLights.AIR
        ["LAMP_HYDRAZN_524"] = 524, -- CautionLights.HYDRAZN
        ["LAMP_EPU_526"] = 526, -- CautionLights.EPU
        ["PILOT_HIDDEN_540"] = 540, -- Pilot hidden
        ["LAMP_FL_RUN_570"] = 570, -- CautionLights.FL_RUN
        ["LAMP_FL_FAIL_571"] = 571, -- CautionLights.FL_FAIL
        ["LAMP_FLCS_PWR_A_581"] = 581, -- CautionLights.FLCS_PWR_A
        ["LAMP_FLCS_PWR_B_582"] = 582, -- CautionLights.FLCS_PWR_B
        ["LAMP_FLCS_PWR_C_583"] = 583, -- CautionLights.FLCS_PWR_C
        ["LAMP_FLCS_PWR_D_584"] = 584, -- CautionLights.FLCS_PWR_D
        ["FUEL_AL_613"] = 613, -- Fuel quantity AL gauge, 0.4 = 2000 lbs
        ["FUEL_FR_614"] = 614, -- Fuel quantity FR gauge, 0.4 = 2000 lbs
        ["FUEL_TOTAL_10K_730"] = 730, -- Fuel totalizer 10k digit (0..10 mapped to 0..1)
        ["FUEL_TOTAL_1K_731"] = 731, -- Fuel totalizer 1k digit, 0.7 = 7000 lbs
        ["FUEL_TOTAL_100_732"] = 732, -- Fuel totalizer 100 digit, 0.08 ~ 100 lbs
        ["LAMP_FLCS_FAULT_630"] = 630, -- CautionLights.FLCS_FAULT
        ["LAMP_ENGINE_FAULT_631"] = 631, -- CautionLights.ENGINE_FAULT
        ["LAMP_AVIONICS_FAULT_632"] = 632, -- CautionLights.AVIONICS_FAULT
        ["LAMP_SEAT_NOT_ARMED_633"] = 633, -- CautionLights.SEAT_NOT_ARMED
        ["LAMP_ELEC_SYS_634"] = 634, -- CautionLights.ELEC_SYS
        ["LAMP_SEC_635"] = 635, -- CautionLights.SEC
        ["LAMP_EQUIP_HOT_636"] = 636, -- CautionLights.EQUIP_HOT
        ["LAMP_NWS_FAIL_637"] = 637, -- CautionLights.NWS_FAIL
        ["LAMP_PROBE_HEAT_638"] = 638, -- CautionLights.PROBE_HEAT
        ["LAMP_FUEL_OIL_HOT_639"] = 639, -- CautionLights.FUEL_OIL_HOT
        ["LAMP_RADAR_ALT_640"] = 640, -- CautionLights.RADAR_ALT
        ["LAMP_ANTI_SKID_641"] = 641, -- CautionLights.ANTI_SKID
        ["LAMP_CADC_642"] = 642, -- CautionLights.CADC
        ["LAMP_INLET_ICING_643"] = 643, -- CautionLights.INLET_ICING
        ["LAMP_IFF_644"] = 644, -- CautionLights.IFF
        ["LAMP_HOOK_645"] = 645, -- CautionLights.HOOK
        ["LAMP_STORES_CONFIG_646"] = 646, -- CautionLights.STORES_CONFIG
        ["LAMP_OVERHEAT_647"] = 647, -- CautionLights.OVERHEAT
        ["LAMP_NUCLEAR_648"] = 648, -- CautionLights.NUCLEAR
        ["LAMP_OBOGS_649"] = 649, -- CautionLights.OBOGS
        ["LAMP_ATF_NOT_ENGAGED_650"] = 650, -- CautionLights.ATF_NOT_ENGAGED
        ["LAMP_EEC_651"] = 651, -- CautionLights.EEC
        ["LAMP_LIGHTS_MAX_652"] = 652, -- CautionLights.LIGHTS_MAX
        ["LAMP_CABIN_PRESS_653"] = 653, -- CautionLights.CABIN_PRESS
        ["LAMP_FWD_FUEL_LOW_654"] = 654, -- CautionLights.FWD_FUEL_LOW
        ["LAMP_BUC_655"] = 655, -- CautionLights.BUC
        ["LAMP_LIGHTS_MAX_656"] = 656, -- CautionLights.LIGHTS_MAX
        ["LAMP_LIGHTS_MAX_657"] = 657, -- CautionLights.LIGHTS_MAX
        ["LAMP_AFT_FUEL_LOW_658"] = 658, -- CautionLights.AFT_FUEL_LOW
        ["LAMP_LIGHTS_MAX_659"] = 659, -- CautionLights.LIGHTS_MAX
        ["LAMP_LIGHTS_MAX_660"] = 660, -- CautionLights.LIGHTS_MAX
        ["LAMP_LIGHTS_MAX_661"] = 661, -- CautionLights.LIGHTS_MAX
    },
    excludeDebugArgs = {
        -- pilot movements
        -- 540 > 0.1: hide head, 1.0: hide body
        [725] = true,
        [890] = true, -- head left/right
        [891] = true, -- head up/down
        [899] = true, -- left hand up/down
        -- 900 right hand fore/aft
        -- 901 right hand left/right
        -- 902 left hand thrust
        -- 903 both legs brake
        -- 904 right leg brake
        -- 905 left leg brake
        -- 908 left arm visor anim
        -- 909 visor
        [924] = true, -- body shake
        [930] = true, -- body fore/aft
        [931] = true, -- body left/right
        [932] = true, -- body up/down
        [933] = true, -- head roll
        [934] = true, -- oxygen hose
        [935] = true, -- oxygen hose
        [936] = true, -- oxygen hose
        [938] = true, -- legs up/down
        [1000] = true,
    },
    params = {
        "ATP_MAIN_CAM_INDICATOR_INDEX",
        "ATP_PIP_CAM_INDICATOR_INDEX",
        "BASE_SENSOR_ALTIMETER_ATMO_PRESSURE_HG",
        "BASE_SENSOR_AOA",
        "BASE_SENSOR_AOS",
        "BASE_SENSOR_BAROALT",
        "BASE_SENSOR_CANOPY_POS",
        "BASE_SENSOR_CANOPY_STATE",
        "BASE_SENSOR_FLAPS_POS",
        "BASE_SENSOR_FLAPS_RETRACTED",
        "BASE_SENSOR_FUEL_TOTAL", -- in kg (1kg = 2.20462 lbs)
        "BASE_SENSOR_GEAR_HANDLE",
        "BASE_SENSOR_HEADING",
        "BASE_SENSOR_HORIZONTAL_ACCEL",
        "BASE_SENSOR_IAS",
        "BASE_SENSOR_LATERAL_ACCEL",
        "BASE_SENSOR_LEFT_ENGINE_FAN_RPM",
        "BASE_SENSOR_LEFT_ENGINE_FUEL_CONSUPMTION", -- kg/s, for fuel flow * 7936.64
        "BASE_SENSOR_LEFT_ENGINE_RPM",
        "BASE_SENSOR_LEFT_GEAR_DOWN",
        "BASE_SENSOR_LEFT_GEAR_UP",
        "BASE_SENSOR_MACH",
        "BASE_SENSOR_MAG_HEADING",
        "BASE_SENSOR_NOSE_GEAR_DOWN",
        "BASE_SENSOR_NOSE_GEAR_UP",
        "BASE_SENSOR_PITCH",
        "BASE_SENSOR_PITCH_RATE",
        "BASE_SENSOR_RADALT",
        "BASE_SENSOR_RIGHT_GEAR_DOWN",
        "BASE_SENSOR_RIGHT_GEAR_UP",
        "BASE_SENSOR_ROLL",
        "BASE_SENSOR_ROLL_RATE",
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
        "COMM1_FREQ",
        "COMM2_FREQ",
        "EHSI_INDICATOR_INDEX",
        "EJECTION_BLOCKED_0",
        "EJECTION_INITIATED_0",
        "ExternalFM:HumanInfo:Alt",
        "ExternalFM:HumanInfo:AoA",
        "ExternalFM:HumanInfo:AoS",
        "ExternalFM:HumanInfo:CAS",
        "ExternalFM:HumanInfo:CenteringX",
        "ExternalFM:HumanInfo:CenteringY",
        "ExternalFM:HumanInfo:CenteringZ",
        "ExternalFM:HumanInfo:DI",
        "ExternalFM:HumanInfo:EAS",
        "ExternalFM:HumanInfo:EngN2",
        "ExternalFM:HumanInfo:EngRPM",
        "ExternalFM:HumanInfo:FAT",
        "ExternalFM:HumanInfo:FT",
        "ExternalFM:HumanInfo:Fx",
        "ExternalFM:HumanInfo:Fy",
        "ExternalFM:HumanInfo:IndAS",
        "ExternalFM:HumanInfo:KCAS",
        "ExternalFM:HumanInfo:KEAS",
        "ExternalFM:HumanInfo:KTAS",
        "ExternalFM:HumanInfo:Lail", -- ca. 20 .. -19
        "ExternalFM:HumanInfo:Lstab", -- ca. -20 .. 8, kick 20
        "ExternalFM:HumanInfo:M",
        "ExternalFM:HumanInfo:Mind",
        "ExternalFM:HumanInfo:Mx_a",
        "ExternalFM:HumanInfo:My_a",
        "ExternalFM:HumanInfo:Mz_a",
        "ExternalFM:HumanInfo:Pl",
        "ExternalFM:HumanInfo:Ps",
        "ExternalFM:HumanInfo:RAlt",
        "ExternalFM:HumanInfo:RT",
        "ExternalFM:HumanInfo:Rail", -- ca. 20 .. -19
        "ExternalFM:HumanInfo:Rud",
        "ExternalFM:HumanInfo:TAS",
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
        "MAV_FOV",
        "MAV_STATUS",
        "MAV_VIDEO",
        "MFD_LEFT_INDICATOR_INDEX",
        "MFD_RIGHT_INDICATOR_INDEX",
        "TGP_SCREEN_SYMBOLS_INDICATOR_INDEX"
    },
    -- indicator ids (list_indication) for ind_* conditions:
    --   1 HUD, 2 HUD DED, 3 HUD PFLD, 4 left MFD, 5 right MFD, 6 DED, 7 PFLD,
    --   12 UHF preset/channel list (access door), 13 HSI / compass rose, 16 CMDS
    commands = {},
}
