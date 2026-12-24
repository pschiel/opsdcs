-- References:
-- "$USERPROFILE/Saved Games/DCS/Mods/aircraft/A-4E-C/Docs/A-4E-C Manual 2.3.pdf"
-- "$USERPROFILE/Saved Games/DCS/Mods/aircraft/A-4E-C/Cockpit/Scripts/clickabledata.lua"
-- "$USERPROFILE/Saved Games/DCS/Mods/aircraft/A-4E-C/Cockpit/Scripts/mainpanel_init.lua"

OpsdcsCrew["A-4E-C"] = {
    options = {
        showHighlights = true,
        playSounds = false,
    },
    procedures = {
        {
            name = "Cold Start",
            requires = { "onGround", "engineOff", "nearAirbase" },
            start_state = "coldstart-engine-start-checklist",
        },
    },
    states = {
        -- Cold Start
        ["coldstart-engine-start-checklist"] = {
            text = "Engine Start Checklist",
            conditions = {
                { text = "1. Canopy Lever OPEN", cond = { "skip" } },
                { text = "2. Ground Power ON", cond = { "skip" } },
                { text = "3. Engine Starter Switch DEPRESS", cond = { "skip" } },
                { text = "4. Tachometer Check RPM", cond = { "skip" } },
                { text = "A. 5% RPM THROTTLE STEP to IGN", cond = { "skip" } },
                { text = "B. 15% RPM THROTTLE STEP to IDLE", cond = { "skip" } },
                { text = "C. 40% RPM Ground Power OFF", cond = { "skip" } },
                { text = "D. 55% RPM Check ENGINE STABLE", cond = { "skip" } },
                { text = "5. Caution Panel Check FUEL BOOST OFF", cond = { "skip" } },
                { text = "6. Oil Pressure 35 - 50 PSI", cond = { "skip" } },
                { text = "7. Exhaust Temperature Check 200 - 340deg C", cond = { "skip" } },
            },
            next_state = "coldstart-equipment-warm-up-times",
        },
        ["coldstart-equipment-warm-up-times"] = {
            text = "Equipment Warm-Up Times",
            conditions = {
                { text = "Systems and that require warm-up recieve generator", cond = { "skip" } },
                { text = "power once the engine is stable at 55% RPM.", cond = { "skip" } },
                { text = "AN/APG-53A Radar 3 MIN.", cond = { "skip" } },
                { text = "AFCS 90 SEC.", cond = { "skip" } },
                { text = "AN/APN-153 Doppler Navigation Radar 5 MIN.", cond = { "skip" } },
                { text = "AN/ASN-41 Navigation Computer 2 MIN.", cond = { "skip" } },
                { text = "AN/ARC-51A UHF Radio 3 MIN.", cond = { "skip" } },
                { text = "AN/ARN-52 TACAN 3 MIN.", cond = { "skip" } },
                { text = "AN/ARA-63 MCL (ILCS) zero (solid state)", cond = { "skip" } },
            },
            next_state = "coldstart-pre-taxi-checklist",
        },
        ["coldstart-pre-taxi-checklist"] = {
            text = "Pre-Taxi Checklist",
            conditions = {
                { text = "1. Ground Power OFF", cond = { "skip" } },
                { text = "2. Canopy Lever CLOSED", cond = { "skip" } },
                { text = "3. AN/ARC-51A UHF Radio Mode T/R+G", cond = { "skip" } },
                { text = "4. AN/ARN-52 TACAN Mode REC", cond = { "skip" } },
                { text = "5. AFCS Standby Switch STBY", cond = { "skip" } },
                { text = "6. Altimeter Set PRESSURE", cond = { "skip" } },
                { text = "7. Master Test Switch ON (Hold)", cond = { "skip" } },
                { text = "Check CAUTION PANEL & DASH WARNING", cond = { "skip" } },
                { text = "A. Liquid Oxygen Indicator Check", cond = { "skip" } },
                { text = "B. Fuel Quantity Indicator Check", cond = { "skip" } },
                { text = "8. AN/APN-153 Doppler Nav Radar Mode TEST", cond = { "skip" } },
                { text = "A. Check SPEED reading 121 +/- 5 KIAS", cond = { "skip" } },
                { text = "B. Check ANGLE reading 0 +/- 2deg", cond = { "skip" } },
                { text = "9. AN/ASN-41 Navigation Computer", cond = { "skip" } },
                { text = "A. AN/ASN-41 Function Selector TEST", cond = { "skip" } },
                { text = "A1. BDHI switch NAV CMPTR", cond = { "skip" } },
                { text = "A2. Check WIND SPEED 223 KIAS", cond = { "skip" } },
                { text = "A3. Check HEADING 91deg", cond = { "skip" } },
                { text = "A4. Check BDHI POINTER 2 CURRENT LOC.", cond = { "skip" } },
                { text = "A5. Check BDHI POINTER 1 30deg RIGHT", cond = { "skip" } },
                { text = "B. AN/ASN-41 Function Selector STBY", cond = { "skip" } },
                { text = "B1. Input MAGVAR, WIND DIRECTION,", cond = { "skip" } },
                { text = "WIND SPEED, and WAYPOINTS", cond = { "skip" } },
                { text = "10. Oxygen Switch ON", cond = { "skip" } },
                { text = "11. AN/APG-53A Radar Mode STBY", cond = { "skip" } },
                { text = "12. Wheels and Flaps Check WHEELS DOWN", cond = { "skip" } },
                { text = "13. Master Exterior Lights Switch ON", cond = { "skip" } },
                { text = "A. Day CVN EXTERIOR LIGHTS OFF", cond = { "skip" } },
                { text = "B. Night CVN EXTERIOR LIGHTS ON", cond = { "skip" } },
                { text = "Excepting TAXI LIGHT", cond = { "skip" } },
                { text = "C. Day/Night AF EXTERIOR LIGHTS ON", cond = { "skip" } },
                { text = "14. Exhaust Temperature Indicator 200 - 340deg C", cond = { "skip" } },
                { text = "Ground handling", cond = { "skip" } },
            },
            next_state = "coldstart-pre-takeoff-checklist",
        },
        ["coldstart-pre-takeoff-checklist"] = {
            text = "Pre-Takeoff Checklist",
            conditions = {
                { text = "1. AN/APN-141 Radar Altimeter ON", cond = { "skip" } },
                { text = "Set LAWS INDEXER", cond = { "skip" } },
                { text = "2. Armament Panel", cond = { "skip" } },
                { text = "A. Master Armament Switch OFF", cond = { "skip" } },
                { text = "B. Gun Charging Switch SAFE", cond = { "skip" } },
                { text = "C. Station Select Switches DOWN / OFF", cond = { "skip" } },
                { text = "D. Bomb Arm Switch OFF", cond = { "skip" } },
                { text = "E. Weapon Function Selector Switch OFF", cond = { "skip" } },
                { text = "3. AN/APN-153 LAND/SEA AS REQD (Light Extg.)", cond = { "skip" } },
                { text = "4. AN/ASN-41 Set MODE to STBY", cond = { "skip" } },
                { text = "Check MAG VAR, WIND DIRECTION,", cond = { "skip" } },
                { text = "WIND SPEED, and WAYPOINTS", cond = { "skip" } },
                { text = "5. AN/ASN-41 Function Selector Switch D1", cond = { "skip" } },
                { text = "6. Oxygen Switch ON", cond = { "skip" } },
                { text = "7. AFCS Panel", cond = { "skip" } },
                { text = "A. AFCS Standby Switch STBY", cond = { "skip" } },
                { text = "B. AFCS Stability Augmentation STAB AUG", cond = { "skip" } },
                { text = "8. AN/APG-53A Radar Mode Switch STBY", cond = { "skip" } },
                { text = "9. Spoiler Arm Switch ARM", cond = { "skip" } },
                { text = "10. APC Power Switch OFF (Light Extg.)", cond = { "skip" } },
                { text = "11. Chaff Power Switch ON", cond = { "skip" } },
                { text = "12. MCL Power Switch ON", cond = { "skip" } },
                { text = "13. MCL Power Switch Perform BIT TEST", cond = { "skip" } },
                { text = "14. MCL Channel Selector Knob AS REQD", cond = { "skip" } },
                { text = "15. ECM Panel APR-25 Switch ON", cond = { "skip" } },
                { text = "Function Selector to STBY (Light Extg.)", cond = { "skip" } },
                { text = "set PRF & MSL VOLUME", cond = { "skip" } },
                { text = "16. Rudder Trim Switch Center", cond = { "skip" } },
                { text = "17. Trim Position Indicator Panel Rudder: 0", cond = { "skip" } },
                { text = "Nose: 8 UP", cond = { "skip" } },
                { text = "18. Flaps 1/2 to FULL", cond = { "skip" } },
                { text = "Takeoff diagram", cond = { "skip" } },
            },
            next_state = "coldstart-taxi",
        },
        ["coldstart-taxi"] = {
            text = "Taxi",
            conditions = {
                { text = "1. Extend flaps, open speedbrake & actuate spoilers", cond = { "skip" } },
                { text = "2. Wheels roll at 75% RPM", cond = { "skip" } },
                { text = "3. Reduce throttle to 65-70% RPM", cond = { "skip" } },
                { text = "4. Pump brake in direction of turn to caster nosewheel  - Happy feet!", cond = { "skip" } },
                { text = "5. Thrust overcomes wheel brakes at 90% RPM", cond = { "skip" } },
                { text = "6. Takeoff point speed increases with weight", cond = { "skip" } },
                { text = "(up to 160 KIAS at maximum load)", cond = { "skip" } },
            },
            next_state = "coldstart-complete",
        },
        ["coldstart-complete"] = {
            text = "Cold start complete",
        },
    },
    args = {
        ["STICK_PITCH_2"] = 2, -- StickPitch: STICK_PITCH
        ["STICK_ROLL_3"] = 3, -- StickBank: STICK_ROLL
        ["RUDDER_PEDALS_4"] = 4, -- RudderPedals: RUDDER_PEDALS
        ["LEFT_BRAKE_PEDAL_5"] = 5, -- LeftBrakePedal: LEFT_BRAKE_PEDAL
        ["RIGHT_BRAKE_PEDAL_6"] = 6, -- RightBrakePedal: RIGHT_BRAKE_PEDAL
        ["PNT_8"] = 8, -- Landing Gear Handle
        ["PNT_10"] = 10, -- Arresting Hook Handle
        ["mirrors_draw_16"] = 16, -- mirrors_draw
        ["GEAR_NOSE_20"] = 20, -- GearNose: GEAR_NOSE
        ["GEAR_LEFT_21"] = 21, -- GearLeft: GEAR_LEFT
        ["GEAR_RIGHT_22"] = 22, -- GearRight: GEAR_RIGHT
        ["D_FLAPS_IND_23"] = 23, -- FlapsIndicator: D_FLAPS_IND
        ["PNT_24"] = 24, -- Shoulder Harness Control Handle
        ["PNT_25"] = 25, -- Alternate Ejection Handle
        ["Canopy_26"] = 26, -- Canopy
        ["PITCH_TRIM_KNOB_28"] = 28, -- PitchTrimKnob: PITCH_TRIM_KNOB
        ["ROLL_TRIM_KNOB_29"] = 29, -- RollTrimKnob: ROLL_TRIM_KNOB
        ["THROTTLE_POSITION_80"] = 80, -- Throttle: THROTTLE_POSITION
        ["PNT_82"] = 82, -- Rudder Trim Switch
        ["PNT_83"] = 83, -- Master Exterior Lights Switch
        ["PNT_84"] = 84, -- Spoiler Arm Switch
        ["PNT_85"] = 85, -- Speedbrake Switch
        ["PNT_100"] = 100, -- Engine Starter Switch
        ["PNT_101"] = 101, -- Drop Tank Pressurization Switch
        ["PNT_103"] = 103, -- Fuel Dump Switch
        ["PNT_104"] = 104, -- Fuel Control Switch
        ["PNT_106"] = 106, -- Instrument Lights Control
        ["PNT_107"] = 107, -- Console Lights Control
        ["PNT_108"] = 108, -- Instrument Lights Brightness
        ["PNT_110"] = 110, -- White Floodlights Control
        ["LIGHTS-FLOOD-WHITE_111"] = 111, -- FloodWhite: LIGHTS-FLOOD-WHITE
        ["LIGHTS-FLOOD-RED_114"] = 114, -- FloodRed: LIGHTS-FLOOD-RED
        ["APG53A_GLOW_115"] = 115, -- APG53A_Glow: APG53A_GLOW
        ["LIGHTS-INST_117"] = 117, -- InstLightsPrimary: LIGHTS-INST
        ["LIGHTS-CONSOLE_119"] = 119, -- ConsoleLights: LIGHTS-CONSOLE
        ["PNT_120"] = 120, -- AN/APG-53A Radar Mode Switch
        ["PNT_121"] = 121, -- Radar AoA Compensation Switch
        ["PNT_122"] = 122, -- Radar Antenna Tilt Switch
        ["PNT_123"] = 123, -- Radar Obstacle Tone Volume
        ["PNT_125"] = 125, -- Oxygen Switch
        ["PNT_128"] = 128, -- Emergency Speedbrake Knob
        ["CanopyLever_129"] = 129, -- CanopyLever
        ["PNT_130"] = 130, -- Manual Fuel Shutoff Control Lever
        ["PNT_131"] = 131, -- Manual Fuel Shutoff Control Catch
        ["PNT_132"] = 132, -- Flap Handle
        ["PNT_133"] = 133, -- JATO Arming Switch
        ["PNT_134"] = 134, -- JATO Jettison Switch
        ["PNT_135"] = 135, -- APC Power Switch
        ["PNT_136"] = 136, -- APC Temperature Switch
        ["ACCEL_MAX_137"] = 137, -- Accel_max: ACCEL_MAX
        ["ACCEL_MIN_138"] = 138, -- Accel_min: ACCEL_MIN
        ["PNT_139"] = 139, -- Accelerometer Reset
        ["STOPWATCH_MINS_144"] = 144, -- Stopwatch_mins: STOPWATCH_MINS
        ["STOPWATCH_SECS_145"] = 145, -- Stopwatch_secs: STOPWATCH_SECS
        ["PNT_146"] = 146, -- Elapsed-Time Clock
        ["COMPASS_HDG_148"] = 148, -- BackupCompass: COMPASS_HDG
        ["PRESSURE_RATIO_151"] = 151, -- PressureRatio: PRESSURE_RATIO
        ["OIL_PRESSURE_152"] = 152, -- OilPressure: OIL_PRESSURE
        ["HIDE_STICK_153"] = 153, -- HideStick: HIDE_STICK
        ["PNT_160"] = 160, -- AFCS Standby Switch
        ["PNT_161"] = 161, -- AFCS Engage Switch
        ["PNT_162"] = 162, -- AFCS Heading Select Switch
        ["PNT_163"] = 163, -- AFCS Altitude Switch
        ["PNT_164"] = 164, -- AFCS Heading Select Pull-to-Set Knob
        ["PNT_165"] = 165, -- AFCS Stability Augmentation Switch (Yaw Damper)
        ["PNT_166"] = 166, -- AFCS Aileron Trim Switch (unimplemented)
        ["AFCS_HDG_100s_167"] = 167, -- AFCS_HDG_100s
        ["AFCS_HDG_10s_168"] = 168, -- AFCS_HDG_10s
        ["AFCS_HDG_1s_169"] = 169, -- AFCS_HDG_1s
        ["PNT_170"] = 170, -- AN/APN-153 Doppler Navigation Radar Mode Switch
        ["APN153-DRIFT-GAUGE_172"] = 172, -- Doppler_Drift: APN153-DRIFT-GAUGE
        ["APN153-SPEED-Xnn_173"] = 173, -- Doppler_Speed_Xnn: APN153-SPEED-Xnn
        ["APN153-SPEED-nXn_174"] = 174, -- Doppler_Speed_nXn: APN153-SPEED-nXn
        ["APN153-SPEED-nnX_175"] = 175, -- Doppler_Speed_nnX: APN153-SPEED-nnX
        ["PNT_176"] = 176, -- AN/ASN-41 Function Selector Switch
        ["PNT_177"] = 177, -- Present Latitude Push-to-Set Knob
        ["NAV_CURPOS_LAT_Xnnnn_178"] = 178, -- Nav_CurPos_Lat_Xnnnn: NAV_CURPOS_LAT_Xnnnn
        ["NAV_CURPOS_LAT_nXnnn_179"] = 179, -- Nav_CurPos_Lat_nXnnn: NAV_CURPOS_LAT_nXnnn
        ["NAV_CURPOS_LAT_nnXnn_180"] = 180, -- Nav_CurPos_Lat_nnXnn: NAV_CURPOS_LAT_nnXnn
        ["NAV_CURPOS_LAT_nnnXn_181"] = 181, -- Nav_CurPos_Lat_nnnXn: NAV_CURPOS_LAT_nnnXn
        ["NAV_CURPOS_LAT_nnnnX_182"] = 182, -- Nav_CurPos_Lat_nnnnX: NAV_CURPOS_LAT_nnnnX
        ["PNT_183"] = 183, -- Present Longitude Push-to-Set Knob
        ["NAV_CURPOS_LON_Xnnnnn_184"] = 184, -- Nav_CurPos_Lon_Xnnnnn: NAV_CURPOS_LON_Xnnnnn
        ["NAV_CURPOS_LON_nXnnnn_185"] = 185, -- Nav_CurPos_Lon_nXnnnn: NAV_CURPOS_LON_nXnnnn
        ["NAV_CURPOS_LON_nnXnnn_186"] = 186, -- Nav_CurPos_Lon_nnXnnn: NAV_CURPOS_LON_nnXnnn
        ["NAV_CURPOS_LON_nnnXnn_187"] = 187, -- Nav_CurPos_Lon_nnnXnn: NAV_CURPOS_LON_nnnXnn
        ["NAV_CURPOS_LON_nnnnXn_188"] = 188, -- Nav_CurPos_Lon_nnnnXn: NAV_CURPOS_LON_nnnnXn
        ["NAV_CURPOS_LON_nnnnnX_189"] = 189, -- Nav_CurPos_Lon_nnnnnX: NAV_CURPOS_LON_nnnnnX
        ["PNT_190"] = 190, -- Destination Latitude Push-to-Set Knob
        ["NAV_DEST_LAT_Xnnnn_191"] = 191, -- Nav_Dest_Lat_Xnnnn: NAV_DEST_LAT_Xnnnn
        ["NAV_DEST_LAT_nXnnn_192"] = 192, -- Nav_Dest_Lat_nXnnn: NAV_DEST_LAT_nXnnn
        ["NAV_DEST_LAT_nnXnn_193"] = 193, -- Nav_Dest_Lat_nnXnn: NAV_DEST_LAT_nnXnn
        ["NAV_DEST_LAT_nnnXn_194"] = 194, -- Nav_Dest_Lat_nnnXn: NAV_DEST_LAT_nnnXn
        ["NAV_DEST_LAT_nnnnX_195"] = 195, -- Nav_Dest_Lat_nnnnX: NAV_DEST_LAT_nnnnX
        ["PNT_196"] = 196, -- Destination Longitude Push-to-Set Knob
        ["NAV_DEST_LON_Xnnnnn_197"] = 197, -- Nav_Dest_Lon_Xnnnnn: NAV_DEST_LON_Xnnnnn
        ["NAV_DEST_LON_nXnnnn_198"] = 198, -- Nav_Dest_Lon_nXnnnn: NAV_DEST_LON_nXnnnn
        ["NAV_DEST_LON_nnXnnn_199"] = 199, -- Nav_Dest_Lon_nnXnnn: NAV_DEST_LON_nnXnnn
        ["NAV_DEST_LON_nnnXnn_200"] = 200, -- Nav_Dest_Lon_nnnXnn: NAV_DEST_LON_nnnXnn
        ["NAV_DEST_LON_nnnnXn_201"] = 201, -- Nav_Dest_Lon_nnnnXn: NAV_DEST_LON_nnnnXn
        ["NAV_DEST_LON_nnnnnX_202"] = 202, -- Nav_Dest_Lon_nnnnnX: NAV_DEST_LON_nnnnnX
        ["PNT_203"] = 203, -- Magnetic Variation Push-to-Set Knob
        ["ASN41-MAGVAR-Xxxxx_204"] = 204, -- Nav_Magvar_Xxxxx: ASN41-MAGVAR-Xxxxx
        ["ASN41-MAGVAR-xXxxx_205"] = 205, -- Nav_Magvar_xXxxx: ASN41-MAGVAR-xXxxx
        ["ASN41-MAGVAR-xxXxx_206"] = 206, -- Nav_Magvar_xxXxx: ASN41-MAGVAR-xxXxx
        ["ASN41-MAGVAR-xxxXx_207"] = 207, -- Nav_Magvar_xxxXx: ASN41-MAGVAR-xxxXx
        ["ASN41-MAGVAR-xxxxX_208"] = 208, -- Nav_Magvar_xxxxX: ASN41-MAGVAR-xxxxX
        ["PNT_209"] = 209, -- Wind Speed Push-to-Set Knob
        ["ASN41-WINDSPEED-Xxx_210"] = 210, -- Nav_WindSpeed_Xxx: ASN41-WINDSPEED-Xxx
        ["ASN41-WINDSPEED-xXx_211"] = 211, -- Nav_WindSpeed_xXx: ASN41-WINDSPEED-xXx
        ["ASN41-WINDSPEED-xxX_212"] = 212, -- Nav_WindSpeed_xxX: ASN41-WINDSPEED-xxX
        ["PNT_213"] = 213, -- Wind Direction Push-to-Set Knob
        ["ASN41-WINDDIR-Xxx_214"] = 214, -- Nav_WindDir_Xxx: ASN41-WINDDIR-Xxx
        ["ASN41-WINDDIR-xXx_215"] = 215, -- Nav_WindDir_xXx: ASN41-WINDDIR-xXx
        ["ASN41-WINDDIR-xxX_216"] = 216, -- Nav_WindDir_xxX: ASN41-WINDDIR-xxX
        ["PNT_217"] = 217, -- Probe Light Switch
        ["PNT_218"] = 218, -- Taxi Light Switch
        ["PNT_219"] = 219, -- Anti-Collision Light Switch
        ["PNT_220"] = 220, -- Fuselage Light Switch
        ["PNT_221"] = 221, -- Lighting Flash/Steady Switch
        ["PNT_222"] = 222, -- Navigation Lights Switch
        ["PNT_223"] = 223, -- Tail Light Switch
        ["PNT_1251_224"] = 224, -- Cabin Pressure Switch
        ["PNT_225"] = 225, -- Windshield Defrost Switch
        ["PNT_226"] = 226, -- Cabin Temperature Knob
        ["PNT_177_236"] = 236, -- Present Latitude Push-to-Set Knob
        ["PNT_183_237"] = 237, -- Present Longitude Push-to-Set Knob
        ["PNT_190_238"] = 238, -- Destination Latitude Push-to-Set Knob
        ["PNT_196_239"] = 239, -- Destination Longitude Push-to-Set Knob
        ["PNT_203_240"] = 240, -- Magnetic Variation Push-to-Set Knob
        ["PNT_209_241"] = 241, -- Wind Speed Push-to-Set Knob
        ["PNT_213_242"] = 242, -- Wind Direction Push-to-Set Knob
        ["PNT_247"] = 247, -- AN/APN-153 Memory Light Test
        ["PNT_248"] = 248, -- Destination Latitude Slew Knob
        ["PNT_249"] = 249, -- Destination Longitude Slew Knob
        ["PNT_250"] = 250, -- MCL Channel Selector Switch
        ["PNT_251"] = 251, -- Seat Adjustment Switch
        ["PNT_252"] = 252, -- Emergency Generator Switch
        ["PNT_253"] = 253, -- AN/ARA-63 MCL Power Switch
        ["PNT_254"] = 254, -- TACAN Antenna Control Switch (unimplemented)
        ["PNT_255"] = 255, -- Navigation Dead Reckoning/Doppler Switch (unimplemented)
        ["PNT_256"] = 256, -- Fuel Transfer Switch
        ["PNT_257"] = 257, -- Rain Removal Switch (unimplemented)
        ["PNT_258"] = 258, -- AFCS 1-N-2 Guard Switch
        ["PNT_259"] = 259, -- AFCS 1-N-2 Switch
        ["AFCS_TEST_ROLL_260"] = 260, -- AFCS_TEST_ROLL
        ["AFCS_TEST_YAW_261"] = 261, -- AFCS_TEST_YAW
        ["AFCS_TEST_PITCH_262"] = 262, -- AFCS_TEST_PITCH
        ["ACCEL_CUR_360"] = 360, -- Accel_cur: ACCEL_CUR
        ["PNT_361"] = 361, -- Radio Preset Channel Selector
        ["ARC51-FREQ-XXxxx_362"] = 362, -- ARC51_Freq_XXxxx: ARC51-FREQ-XXxxx
        ["ARC51-FREQ-xxXxx_363"] = 363, -- ARC51_Freq_xxXxx: ARC51-FREQ-xxXxx
        ["ARC51-FREQ-xxxXX_364"] = 364, -- ARC51_Freq_xxxXX: ARC51-FREQ-xxxXX
        ["PNT_365"] = 365, -- Radio Volume
        ["PNT_366"] = 366, -- Radio Frequency Mode
        ["PNT_367"] = 367, -- Radio Frequency 10 MHz
        ["PNT_368"] = 368, -- Radio Frequency 1 MHz
        ["PNT_369"] = 369, -- Radio Frequency 50 kHz
        ["PNT_370"] = 370, -- Radio Squelch Disable
        ["ARC51-FREQ-PRESET_371"] = 371, -- ARC51_Freq_Preset: ARC51-FREQ-PRESET
        ["PNT_372"] = 372, -- AN/ARC-51A UHF Radio Mode Switch
        ["BDHI_ILS_GS_381"] = 381, -- BDHI_ILS_GS
        ["BDHI_ILS_LOC_382"] = 382, -- BDHI_ILS_LOC
        ["ADI_PITCH_383"] = 383, -- ADIPitch: ADI_PITCH
        ["ADI_ROLL_384"] = 384, -- ADIRoll: ADI_ROLL
        ["ADI_HDG_385"] = 385, -- ADIHeading: ADI_HDG
        ["ADI_OFF_387"] = 387, -- ADIOFF: ADI_OFF
        ["ADI_SLIP_388"] = 388, -- ADISlip: ADI_SLIP
        ["ADI_TURN_389"] = 389, -- ADITurn: ADI_TURN
        ["PNT_390"] = 390, -- Gunpod Switch
        ["PNT_391"] = 391, -- Gunpod Station LH Switch
        ["PNT_392"] = 392, -- Gunpod Station CTR Switch
        ["PNT_393"] = 393, -- Gunpod Station RH Switch
        ["PNT_400"] = 400, -- Radar Indicator Storage
        ["PNT_401"] = 401, -- Radar Indicator Brilliance
        ["PNT_402"] = 402, -- Radar Indicator Detail
        ["PNT_403"] = 403, -- Radar Indicator Gain
        ["PNT_404"] = 404, -- Radar Indicator Reticle
        ["PNT_405"] = 405, -- Radar Indicator Filter Plate
        ["APG53A-LEFTRANGE_406"] = 406, -- APG53A_LeftRange: APG53A-LEFTRANGE
        ["APG53A-BOTTOMRANGE_407"] = 407, -- APG53A_BottomRange: APG53A-BOTTOMRANGE
        ["CURRTIME_HOURS_440"] = 440, -- CurrTime_hours: CURRTIME_HOURS
        ["CURRTIME_MINS_441"] = 441, -- CurrTime_mins: CURRTIME_MINS
        ["CURRTIME_SECS_442"] = 442, -- CurrTime_secs: CURRTIME_SECS
        ["ECM_REC_500"] = 500, -- ECM_REC
        ["PNT_501"] = 501, -- APR-27 Switch
        ["PNT_502"] = 502, -- AN/APR-25 Function Selector Switch
        ["PNT_503"] = 503, -- Audio ALQ Switch
        ["PNT_504"] = 504, -- APR-25 Switch
        ["PNT_505"] = 505, -- Missile Alert Volume
        ["PNT_506"] = 506, -- PRF Volume
        ["PNT_509"] = 509, -- Compass Latitude Knob (unimplemented)
        ["PNT_511"] = 511, -- Compass Heading Set Knob (unimplemented)
        ["PNT_512"] = 512, -- Compass Mode (unimplemented)
        ["PNT_513"] = 513, -- Compass Push-to-Sync (unimplemented)
        ["RPM_520"] = 520, -- Engine_RPM: RPM
        ["RPM_DECI_521"] = 521, -- Engine_RPMsub: RPM_DECI
        ["PNT_522"] = 522, -- Dispenser Select
        ["PNT_523"] = 523, -- Chaff AUTO Pushbutton (ALE-29A Salvo)
        ["PNT_524"] = 524, -- Dispenser 1 Counter
        ["PNT_525"] = 525, -- Dispenser 2 Counter
        ["CM_BANK1_Xx_526"] = 526, -- CM_bank1_Xx: CM_BANK1_Xx
        ["CM_BANK1_xX_527"] = 527, -- CM_bank1_xX: CM_BANK1_xX
        ["CM_BANK2_Xx_528"] = 528, -- CM_bank2_Xx: CM_BANK2_Xx
        ["CM_BANK2_xX_529"] = 529, -- CM_bank2_xX: CM_BANK2_xX
        ["PNT_530"] = 530, -- Chaff Power Switch
        ["ECM_VIS_531"] = 531, -- ECM_Visibilty: ECM_VIS
        ["EGT_C_540"] = 540, -- EGT: EGT_C
        ["D_FUEL_FLOW_560"] = 560, -- Engine_Fuel_Flow: D_FUEL_FLOW
        ["D_FUEL_580"] = 580, -- FuelGauge: D_FUEL
        ["D_RADAR_ALT_600"] = 600, -- RadarAltimeter: D_RADAR_ALT
        ["D_RADAR_IDX_601"] = 601, -- LAWS_indexer: D_RADAR_IDX
        ["PNT_602"] = 602, -- AN/APN-141 Radar Altimeter
        ["PNT_602_603"] = 603, -- AN/APN-141 Radar Altimeter
        ["D_RADAR_OFF_604"] = 604, -- LAWS_OFF: D_RADAR_OFF
        ["ATTGYRO_STBY_PITCH_660"] = 660, -- AttGyroStbyPitch: ATTGYRO_STBY_PITCH
        ["ATTGYRO_STBY_ROLL_661"] = 661, -- AttGyroStbyRoll: ATTGYRO_STBY_ROLL
        ["PNT_662"] = 662, -- Standby Attitude Horizon
        ["PNT_662_663"] = 663, -- Standby Attitude Horizon
        ["ATTGYRO_STBY_OFF_664"] = 664, -- AttGyroStbyOFF: ATTGYRO_STBY_OFF
        ["ATTGYRO_STBY_HORIZ_665"] = 665, -- StandbyAttHorizon: ATTGYRO_STBY_HORIZ
        ["PNT_700"] = 700, -- Emergency Release Selector
        ["PNT_701"] = 701, -- Guns Charging Switch
        ["PNT_702"] = 702, -- Bomb Arm Switch
        ["PNT_703"] = 703, -- Station 1 Selector Switch
        ["PNT_704"] = 704, -- Station 2 Selector Switch
        ["PNT_705"] = 705, -- Station 3 Selector Switch
        ["PNT_706"] = 706, -- Station 4 Selector Switch
        ["PNT_707"] = 707, -- Station 5 Selector Switch
        ["PNT_708"] = 708, -- Weapon Function Selector Switch
        ["PNT_709"] = 709, -- Master Armament Switch
        ["CABIN_ALT_710"] = 710, -- CabinAlt: CABIN_ALT
        ["PNT_720"] = 720, -- Internal-External Fuel Switch
        ["PNT_721"] = 721, -- Radar Terrain Clearance Switch
        ["PNT_722"] = 722, -- Radar Range Switch
        ["PNT_723"] = 723, -- Master Test Switch
        ["PNT_724"] = 724, -- BDHI Switch
        ["PNT_725"] = 725, -- Shrike Selector Knob
        ["PNT_726"] = 726, -- Shrike/Sidewinder Volume Knob
        ["PNT_740"] = 740, -- AWRS Quantity Selector Switch
        ["AWRS_POWER_741"] = 741, -- AWRSPower: AWRS_POWER
        ["PNT_742"] = 742, -- AWRS Drop Interval Knob
        ["PNT_743"] = 743, -- AWRS Multiplier Switch
        ["PNT_744"] = 744, -- AWRS Mode Selector Switch
        ["LIQUID_O2_760"] = 760, -- LiquidOxygen: LIQUID_O2
        ["D_OXYGEN_OFF_762"] = 762, -- Oxygen_flag_gauge: D_OXYGEN_OFF
        ["BDHI_HDG_780"] = 780, -- BDHI_Heading: BDHI_HDG
        ["BDHI_NEEDLE1_781"] = 781, -- BDHI_Needle1: BDHI_NEEDLE1
        ["BDHI_NEEDLE2_782"] = 782, -- BDHI_Needle2: BDHI_NEEDLE2
        ["BDHI_DME_xxX_783"] = 783, -- BDHI_DME_xxX
        ["BDHI_DME_xXx_784"] = 784, -- BDHI_DME_xXx
        ["BDHI_DME_Xxx_785"] = 785, -- BDHI_DME_Xxx
        ["BDHI_DME_FLAG_786"] = 786, -- BDHI_DME_Flag: BDHI_DME_FLAG
        ["VVI_800"] = 800, -- VerticalVelocity: VVI
        ["D_ALT_NEEDLE_820"] = 820, -- Altimeter: D_ALT_NEEDLE
        ["D_ALT_10K_821"] = 821, -- Altimeter10K: D_ALT_10K
        ["D_ALT_1K_822"] = 822, -- Altimeter1K: D_ALT_1K
        ["D_ALT_100S_823"] = 823, -- Altimeter100s: D_ALT_100S
        ["ALT_ADJ_NNxx_824"] = 824, -- AltAdjNNxx: ALT_ADJ_NNxx
        ["ALT_ADJ_xxNx_825"] = 825, -- AltAdjxxNx: ALT_ADJ_xxNx
        ["ALT_ADJ_xxxN_826"] = 826, -- AltAdjxxxN: ALT_ADJ_xxxN
        ["PNT_827"] = 827, -- Altimeter Pressure
        ["FM_AOA_UNITS_840"] = 840, -- AngleOfAttack: FM_AOA_UNITS
        ["PNT_853"] = 853, -- AoA Indexer Dimming Wheel
        ["D_INDICATOR_BRIGHTNESS_856"] = 856, -- INDICATOR_BRIGHTNESS: D_INDICATOR_BRIGHTNESS
        ["D_AOA_BRIGHTNESS_857"] = 857, -- AOA_BRIGHTNESS: D_AOA_BRIGHTNESS
        ["D_GLARE_BRIGHTNESS_858"] = 858, -- Glareshield_BRIGHTNESS: D_GLARE_BRIGHTNESS
        ["D_LADDER_BRIGHTNESS_859"] = 859, -- Ladder_Brightness: D_LADDER_BRIGHTNESS
        ["PITCH_TRIM_GAUGE_870"] = 870, -- PitchTrim: PITCH_TRIM_GAUGE
        ["YAW_TRIM_GAUGE_871"] = 871, -- RollTrim: YAW_TRIM_GAUGE
        ["D_IAS_DEG_880"] = 880, -- IASGauge: D_IAS_DEG
        ["D_IAS_MACH_DEG_881"] = 881, -- MachDisc: D_IAS_MACH_DEG
        ["D_IAS_IDX_882"] = 882, -- IASIndex: D_IAS_IDX
        ["D_MACH_IDX_883"] = 883, -- MachIndex: D_MACH_IDX
        ["PNT_884"] = 884, -- IAS Index
        ["PNT_884_885"] = 885, -- IAS Index
        ["PNT_891"] = 891, -- Gunsight Day-Night Switch
        ["PNT_892"] = 892, -- Gunsight Elevation Control
        ["D_GUNSIGHT_REFLECTOR_894"] = 894, -- GunsightReflector: D_GUNSIGHT_REFLECTOR
        ["PNT_895"] = 895, -- Gunsight Light Control
        ["PNT_900"] = 900, -- AN/ARN-52 TACAN Mode Switch
        ["PNT_901"] = 901, -- TACAN Channel 10s
        ["PNT_902"] = 902, -- TACAN Channel 1s
        ["PNT_903"] = 903, -- TACAN Volume
        ["PNT_1240"] = 1240, -- Emergency Landing Gear Release Handle
        ["PNT_1241"] = 1241, -- Emergency Stores Release Handle
        ["PNT_1242"] = 1242, -- Manual Flight Control Handle
        ["PNT_1243"] = 1243, -- Emergency Generator Release Handle

        -- lamps
        ["GEAR_LIGHT_27"] = 27, -- GearLight: GEAR_LIGHT
        ["MANUAL_FUEL_CONTROL_WARN_105"] = 105, -- ManualFuelControl_Warn: MANUAL_FUEL_CONTROL_WARN
        ["APC_LIGHT_147"] = 147, -- APCLight: APC_LIGHT
        ["D_OIL_LOW_150"] = 150, -- Oil_light_gauge: D_OIL_LOW
        ["D_GLARE_WHEELS_154"] = 154, -- Glareshield_WHEELS: D_GLARE_WHEELS
        ["D_GLARE_LABS_155"] = 155, -- Glareshield_LABS: D_GLARE_LABS
        ["D_RADAR_WARN_156"] = 156, -- Glareshield_LAWS: D_RADAR_WARN
        ["D_GLARE_OBST_157"] = 157, -- Glareshield_OBST: D_GLARE_OBST
        ["D_GLARE_IFF_158"] = 158, -- Glareshield_IFF: D_GLARE_IFF
        ["D_GLARE_FIRE_159"] = 159, -- Glareshield_FIRE: D_GLARE_FIRE
        ["APN153-MEMORYLIGHT_171"] = 171, -- Doppler_MemoryLight: APN153-MEMORYLIGHT
        ["ECM_TEST_514"] = 514, -- ECM_TEST
        ["ECM_GO_515"] = 515, -- ECM_GO
        ["ECM_NO_GO_516"] = 516, -- ECM_NO_GO
        ["ECM_SAM_517"] = 517, -- ECM_SAM
        ["ECM_RPT_518"] = 518, -- ECM_RPT
        ["ECM_STBY_519"] = 519, -- ECM_STBY
        ["D_RADAR_WARN_605"] = 605, -- LAWS_light_gauge: D_RADAR_WARN
        ["D_OXYGEN_LOW_761"] = 761, -- Oxygen_light_gauge: D_OXYGEN_LOW
        ["AOA_GREEN_850"] = 850, -- AoA_Green: AOA_GREEN
        ["AOA_YELLOW_851"] = 851, -- AoA_Yellow: AOA_YELLOW
        ["AOA_RED_852"] = 852, -- AoA_Red: AOA_RED
        ["D_FUELBOOST_CAUTION_860"] = 860, -- Ladder_FuelBoostCaution: D_FUELBOOST_CAUTION
        ["D_CONTHYD_CAUTION_861"] = 861, -- Ladder_ControlHydraulicCaution: D_CONTHYD_CAUTION
        ["D_UTILHYD_CAUTION_862"] = 862, -- Ladder_UtilityHydraulicCaution: D_UTILHYD_CAUTION
        ["D_FUELTRANS_CAUTION_863"] = 863, -- Ladder_FuelTransCaution: D_FUELTRANS_CAUTION
        ["D_SPDBRK_CAUTION_864"] = 864, -- Ladder_SpdBrkCaution: D_SPDBRK_CAUTION
        ["D_SPOILER_CAUTION_865"] = 865, -- Ladder_SpoilerCaution: D_SPOILER_CAUTION
        ["D_ADVISORY_INRANGE_866"] = 866, -- Advisory_InRange: D_ADVISORY_INRANGE
        ["D_ADVISORY_SETRANGE_867"] = 867, -- Advisory_SetRange: D_ADVISORY_SETRANGE
        ["D_ADVISORY_DIVE_868"] = 868, -- Advisory_Dive: D_ADVISORY_DIVE
    },
    excludeDebugArgs = {
    },
    params = {
    },
    commands = {},
}
