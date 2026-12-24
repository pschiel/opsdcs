-- Aircraft descriptor loaded by entry.lua in the plugin environment. It
-- registers the type with add_aircraft(...) at the end of this file.
-- Full field schema: $OPSDCS_ROOT/skills/dcs-aircraft/references/stubs/aircraft*.lua
-- SFM coefficients and human FM configuration: dcs-fm and FM/config.lua.
--
-- Layout: identity and registration, then blocks configured for this box-plane
-- fixture, then geometry matched to the boxes, then performance data
-- (placeholder values, not well tuned).
-- Coordinates are DCS aircraft axes {forward, up, right} in metres from the
-- model origin at ground level: DCS {x, y, z} = Blender {X, Z, -Y}.

-- aircraft typename (used as AircraftData.Name, and must match make_flyable/make_view_settings id)
local aircraft_id = "DebugMod"

-- AI light switching: each WOLALIGHT_* category drives the fake lights of the EDM.
local function ai_light_args(...)
    local lights = {}
    for i, argument in ipairs({ ... }) do
        lights[i] = { typename = "argumentlight", argument = argument }
    end
    return { typename = "collection", lights = lights }
end

local light_test = {
    typename = "collection",
    lights = {
        [2] = ai_light_args(208),           -- WOLALIGHT_LANDING_LIGHTS: orange
        [3] = ai_light_args(190, 191, 192), -- WOLALIGHT_NAVLIGHTS: red, green, white
        [4] = ai_light_args(200),           -- WOLALIGHT_FORMATION_LIGHTS: purple
        [6] = ai_light_args(209),           -- WOLALIGHT_TAXI_LIGHTS: yellow
        [7] = ai_light_args(193),           -- WOLALIGHT_BEACONS: blue
    },
}

-- Stock stores for the weapon and targeting tests; a new table per station.
local function outer_stores()
    return {
        -- Unguided rocket baseline.
        { CLSID = "{A021F29D-18AB-4d3e-985C-FC9C60E35E9E}" }, -- LAU-68 Hydra M151 HE

        -- Infrared homing.
        { CLSID = "{6CEB49FC-DED8-4DED-B053-E1F033FF72D3}" }, -- AIM-9M, IR
        { CLSID = "{88DAC840-9F75-4531-8689-B46E64E42E53}" }, -- R-27T, IR

        -- Radar homing.
        { CLSID = "{C8E06185-7CD6-4C90-959F-044679E90751}" }, -- AIM-120B, active radar
        { CLSID = "{8D399DDA-FF81-4F14-904D-099B34FE7918}" }, -- AIM-7M, semi-active radar
        { CLSID = "{9B25D316-0434-4954-868F-D51DB1A38DF0}" }, -- R-27R, semi-active radar

        -- Laser: APKWS and AGM-65E released; no guidance observed with the scripted 1688 spot.
        { CLSID = "{LAU-131 - 7 AGR-20A}" },                  -- LAU-131 APKWS M151, laser
        { CLSID = "{F16A4DE0-116C-4A71-97F0-2CF85B0313EF}" }, -- AGM-65E, laser

        -- Imaging IR: AGM-65D released; seeker slew and lock untested.
        { CLSID = "{444BA8AE-82A7-4345-842E-76154EFCCA46}" }, -- LAU-117 AGM-65D, IIR

        -- Anti-radiation: AGM-45A and AGM-88C released; neither acquired the active radar.
        { CLSID = "{AGM_45A}" },                              -- AGM-45A, anti-radiation
        { CLSID = "{B06DD79A-F21E-4EB9-BD9D-AB3844618C9C}" }, -- AGM-88C, anti-radiation
    }
end

local function inner_stores()
    return {
        -- Unguided release: single bomb, then rack.
        { CLSID = "{BCE4E030-38E9-423E-98ED-24BE3DA87C32}" }, -- Mk-82 low drag
        { CLSID = "{TER_9A_3*MK-82}" },                       -- TER-9/A with 3 Mk-82

        -- Laser: GBU-12 follows the spot after jettison; normal release did not guide.
        { CLSID = "{DB769D48-67D7-42ED-A2BE-108D566C8B1E}" }, -- GBU-12 Paveway II

        -- GPS/INS: GBU-38 released; no target coordinates supplied.
        { CLSID = "{GBU-38}" },                               -- GBU-38 JDAM

        -- Anti-ship: AGM-84D released; no ship target assigned.
        { CLSID = "{AGM_84D}" },                              -- AGM-84D Harpoon

        -- External fuel.
        { CLSID = "{PTB-150GAL}" },                           -- F-5 150 gal drop tank (EFM ed_fm_set_external_fuel test)
    }
end

-- aircraft data, needed by add_aircraft()
---@type AircraftData
local aircraft_data = {

    ---------------------------------------------------------------------------
    -- Identity and registration
    ---------------------------------------------------------------------------
    Name = aircraft_id,           -- aircraft name/id
    DisplayName = _("[ops] Debug Mod"), -- localized display name
    input_profile_entry = aircraft_id, -- match entry.lua InputProfiles["DebugMod"]
    Picture = "MQ-9_Reaper.png",  -- stock Mission Editor picture placeholder
    Shape = "debug-mod",          -- shape name (without extension), used for model and visual shape
    shape_table_data = {
        {
            file = "debug-mod", -- lods file
            life = 18,          -- lifebar
            vis = 3,            -- visibility gain
            desrt = "self",     -- name of destroyed object file name
            fire = { 300, 2 },  -- fire on the ground after destoyed: 300sec 2m
            username = aircraft_id, -- might by some display name, possibly localized
            index = WSTYPE_PLACEHOLDER,
            classname = "lLandPlane",
            positioning = "BYNORMAL",
            drawonmap = true,
        },
    },
    attribute = { wsType_Air, wsType_Airplane, wsType_Fighter, WSTYPE_PLACEHOLDER, "Battleplanes", "UAVs", "Refuelable" },
    country_of_origin = "USA",
    Countries = { "USA", "Italy", "UK", "Turkey", "France" },

    ---------------------------------------------------------------------------
    -- Configured for this fixture
    ---------------------------------------------------------------------------

    -- AI, statics and the player SFM place the aircraft from these references;
    -- the player EFM uses the EDM wheel lines (FM/config.lua). Both agree when:
    -- - y equals the EDM's fully extended tire bottom (wheel-line lower end, Z=-0.04);
    -- - reversal_stroke equals the EDM strut travel (0.35 m at strut arg 1).
    -- Nose Blender (1.90, 0, -0.04) on the centreline; mains X=-1.4875, Y=+/-1.055.
    -- Parked, an AI aircraft's origin sits -y + normal_weight_stroke = 0.035 m above the
    -- surface with strut args 0.005 / 0.35 = 0.014. Below 0.02 m an AI aircraft on a
    -- carrier deck alternates between deck and hull every frame.
    -- normal_weight_stroke also sets the player's weight-on-wheels threshold: a strut counts
    -- as loaded when its arg_amortizer exceeds 0.1 or -normal_weight_stroke / 0.35. The EFM
    -- struts rest about 6 mm compressed (FM/config.lua preload above static load), arg 0.017-0.019;
    -- ground crew wheel chocks need the left main strut loaded.
    nose_gear_pos = { 1.90, -0.04, 0 },
    nose_gear_amortizer_direct_stroke = 0,
    nose_gear_amortizer_reversal_stroke = -0.35,
    nose_gear_amortizer_normal_weight_stroke = -0.005,

    main_gear_pos = { -1.4875, -0.04, -1.055 }, -- left main, mirrored for right
    main_gear_amortizer_direct_stroke = 0,
    main_gear_amortizer_reversal_stroke = -0.35,
    main_gear_amortizer_normal_weight_stroke = -0.005,

    tand_gear_max = 0.4831, -- tan(25.8 deg): EDM steering at arg 2 = +/-1 and EFM gear_yaw_limit 0.45 rad
    -- Twice the FM/config.lua wheel radii (0.2935 nose, 0.38 mains).
    nose_gear_wheel_diameter = 0.587, -- meters
    main_gear_wheel_diameter = 0.76, -- meters

    -- Probe tip at EDM argument 22 = 1. Blender (3.42, 0.95, 2.24)
    -- maps to DCS aircraft coordinates {forward, up, right}.
    tanker_type = 2, -- probe-and-drogue receiver, not a fuel-supplying tanker
    air_refuel_receptacle_pos = { 3.42, 2.24, -0.95 },

    -- Descriptor radio defaults only: no cockpit-power/transmitter behavior.
    HumanRadio = {
        frequency = 262.0,
        editable = true,
        minFrequency = 225.0,
        maxFrequency = 399.975,
        modulation = MODULATION_AM,
    },
    -- Mission Editor radio presets (Radio tab). Order = index in the cockpit's
    -- get_aircraft_mission_data("Radio"); defaults match Cockpit/Scripts/Common/radio_presets.lua.
    -- connect = true ties a channel to the group frequency (and to every other connected
    -- channel), so only UHF1 channel 1 has it.
    panelRadio = {
        [1] = {
            name = _("UHF1"),
            range = { { min = 225.0, max = 399.975 } },
            channels = {
                [1] = { name = _("Channel 1"), default = 262.0, modulation = _("AM"), connect = true }, -- Kobuleti ATC
                [2] = { name = _("Channel 2"), default = 260.0, modulation = _("AM") },                 -- Batumi ATC
                [3] = { name = _("Channel 3"), default = 251.0, modulation = _("AM") },                 -- tanker
                [4] = { name = _("Channel 4"), default = 263.0, modulation = _("AM") },                 -- Kutaisi ATC
                [5] = { name = _("Channel 5"), default = 243.0, modulation = _("AM") },                 -- guard
            },
        },
        [2] = {
            name = _("UHF2"),
            range = { { min = 225.0, max = 399.975 } },
            channels = {
                [1] = { name = _("Channel 1"), default = 251.0, modulation = _("AM") },                 -- tanker
                [2] = { name = _("Channel 2"), default = 262.0, modulation = _("AM") },                 -- Kobuleti ATC
                [3] = { name = _("Channel 3"), default = 260.0, modulation = _("AM") },                 -- Batumi ATC
                [4] = { name = _("Channel 4"), default = 263.0, modulation = _("AM") },                 -- Kutaisi ATC
                [5] = { name = _("Channel 5"), default = 243.0, modulation = _("AM") },                 -- guard
            },
        },
        [3] = {
            name = _("VHF AM"),
            range = { { min = 116.0, max = 151.975, modulation = MODULATION_AM } },
            channels = {
                [1] = { name = _("Channel 1"), default = 133.0, modulation = _("AM") }, -- Kobuleti ATC
                [2] = { name = _("Channel 2"), default = 131.0, modulation = _("AM") }, -- Batumi ATC
                [3] = { name = _("Channel 3"), default = 134.0, modulation = _("AM") }, -- Kutaisi ATC
                [4] = { name = _("Channel 4"), default = 132.0, modulation = _("AM") }, -- Senaki ATC
                [5] = { name = _("Channel 5"), default = 121.5, modulation = _("AM") }, -- guard
            },
        },
        [4] = {
            name = _("VHF FM"),
            -- AM and FM per channel: Caucasus airfields use AM in this band. Channels start on the
            -- group modulation (AM); channel modulation below is only a label, so select FM on
            -- channel 5 in the Mission Editor.
            range = { { min = 30.0, max = 87.975, modulation = MODULATION_AM_AND_FM, modulationDef = MODULATION_FM } },
            channels = {
                [1] = { name = _("Channel 1"), default = 40.8, modulation = _("AM") }, -- Kobuleti ATC
                [2] = { name = _("Channel 2"), default = 40.4, modulation = _("AM") }, -- Batumi ATC
                [3] = { name = _("Channel 3"), default = 41.0, modulation = _("AM") }, -- Kutaisi ATC
                [4] = { name = _("Channel 4"), default = 40.6, modulation = _("AM") }, -- Senaki ATC
                [5] = { name = _("Channel 5"), default = 40.8, modulation = _("FM") }, -- Kobuleti, FM
            },
        },
    },

    brakeshute_name = "debug-mod_landed-chute", -- Resource for the native released-chute shape
    sounderName = "Aircraft/Planes/DebugMod",   -- Lua sounder under Sounds/Sounders/

    -- Abstract sensors back the cockpit avLua devices; no real radar model.
    Sensors = {
        RWR = "Abstract RWR",
        -- avSimpleRadar detection range is set by max_available_distance in Sensors/Radar.lua, not by this entry.
        RADAR = "AN/APG-63",
        -- OPTIC = { "RQ-1 Predator CAM", "RQ-1 Predator FLIR" },
        -- RADAR = "RQ-1 Predator SAR"
    },
    Countermeasures = { ECM = "AN/ALQ-135" },
    laserEquipment = {
        --laserDesignator = true,
    },

    -- Pylon1..4 are exported exterior-model connectors. Outer stations are rails, inner
    -- stations ejectors (store lists: above the table). Store names on the MFD:
    -- store_names in Cockpit/Scripts/Systems/Weapons.lua.
    Pylons = {
        pylon(1, 0, 0, 0, 0, { connector = "Pylon1", use_full_connector_position = true }, outer_stores()),
        pylon(2, 1, 0, 0, 0, { connector = "Pylon2", use_full_connector_position = true }, inner_stores()),
        pylon(3, 1, 0, 0, 0, { connector = "Pylon3", use_full_connector_position = true }, inner_stores()),
        pylon(4, 0, 0, 0, 0, { connector = "Pylon4", use_full_connector_position = true }, outer_stores()),
    },
    Tasks = {
        aircraft_task(GroundAttack),
        aircraft_task(CAS),
        aircraft_task(AFAC),
        aircraft_task(Reconnaissance),
    },
    DefaultTask = aircraft_task(Reconnaissance),

    -- Every Damage cell has a same-named collision shell or line in debug-mod.edm,
    -- and every shell or line has a cell; a mismatch logs "Corrupt damage model".
    -- Cell indices: damage_cells in Scripts/Aircrafts/_Common/Damage.lua.
    Damage = {
        [82] = { critical_damage = 2, args = { 152 } },  -- FUSELAGE_BOTTOM: body shell

        -- Wing breakoff fixture, one wing per debris style. WING_L_OUT / WING_R_OUT
        -- drive the outer-wing EDM damage arguments 223 / 213 and are hit through
        -- same-named collision shells. droppable = true lets a cell be destroyed
        -- (argument 1.0); not set behaves as true; false stops at 0.9 and nothing
        -- breaks off.
        -- Left (23), old style: no droppable_shape, so DCS drops the built-in slot
        -- for this cell index, DamageParts[2] (left wing).
        -- Right (24), new style: droppable_shape names the debris model directly;
        -- it needs no DamageParts entry and takes precedence over slot [1].
        [23] = { critical_damage = 10, args = { 223 }, droppable = true },
        [24] = { critical_damage = 10, args = { 213 }, droppable = true, droppable_shape = "debug-mod_oblomok_wing_r" },

        -- Inner-wing cells on the stumps (fire fixture): left with deps_cells on
        -- the outer cell, right without, otherwise identical.
        [35] = { critical_damage = 10, args = { 225 }, droppable = true, deps_cells = { 23 } }, -- WING_L_IN
        [36] = { critical_damage = 10, args = { 215 }, droppable = true },                     -- WING_R_IN

        -- WHEEL_F / WHEEL_L / WHEEL_R collision lines.
        [83] = { critical_damage = 2, args = { 134 } },
        [84] = { critical_damage = 2, args = { 136 } },
        [85] = { critical_damage = 2, args = { 135 } },
        -- HOOK collision line (arresting hook, arg 25).
        [98] = { critical_damage = 20 },
        -- Body contact lines, one cell per corner (build_debug_mod.py BODY_LINES).
        [1] = { critical_damage = 100 },  -- NOSE_LEFT_SIDE
        [2] = { critical_damage = 100 },  -- NOSE_RIGHT_SIDE
        [56] = { critical_damage = 100 }, -- TAIL_LEFT_SIDE
        [57] = { critical_damage = 100 }, -- TAIL_RIGHT_SIDE
    },

    DamageParts = {
        -- Old-style slots with fixed meaning: [1] right wing, [2] left wing, [3] nose,
        -- [4] tail. DCS picks the slot from the destroyed cell's index. [1] is left
        -- empty: the right wing uses the cell's droppable_shape instead (see Damage).
        [2] = "debug-mod_oblomok_wing_l", -- left wing, cell 23
    },

    ---------------------------------------------------------------------------
    -- Geometry matched to the box model (build_debug_mod.py); nozzles, wing tips,
    -- crew/canopy and wing fire slots checked in DCS. Fuselage X -2.225..2.225, Z(up) 1.11..2.13; wings X -0.30..0.10,
    -- span +/-4.20 at height 1.72; tail top 3.29; probe tip X 2.52 retracted.
    ---------------------------------------------------------------------------
    wing_span = 8.4,
    length = 4.75,
    height = 3.3,
    wing_tip_pos = { -0.1, 1.72, 4.2 }, -- right tip, mirrored; wingtip trail origin

    -- Two playable seats; seat n uses ViewSettings.Cockpit[n] (Views.lua).
    -- Multiplayer seat switching as in most official two-seaters (F-14, F-4E, AH-64D).
    crew_stations = "HumanOrchestra",
    crew_members = {
        [1] = {
            pos = { 0.3, 1.6, 0 }, -- cockpit opening
            ejection_seat_name = 17,
            drop_canopy_name = 12,        -- FONAR_OTK generic canopy; required for seat ejection
            canopy_pos = { 0.3, 2.2, 0 }, -- above the cockpit opening
            can_be_playable = true,
            role = "pilot",
            role_display_name = _("Pilot"),
        },
        [2] = {
            pos = { -0.5, 1.6, 0 }, -- 0.8 m behind seat 1
            ejection_seat_name = 17,
            drop_canopy_name = 12,
            canopy_pos = { -0.5, 2.2, 0 },
            canopy_arg = 38,              -- shared canopy; the default for seats after the first is none (counts as open)
            can_be_playable = true,
            role = "copilot",
            role_display_name = _("Copilot"),
        },
    },

    -- Mission Editor unit options. NetCrewControlPriority decides a "Request Aircraft Control"
    -- (iCommandNetCrewRequestControl) from the seat without control: -2 grants it directly.
    AddPropAircraft = {
        { id = "NetCrewControlPriority", control = "comboList", label = _("Aircraft Control Priority"), playerOnly = true,
            values = {
                { id = 0, dispName = _("Pilot") },
                { id = 1, dispName = _("Copilot") },
                { id = -1, dispName = _("Ask Always") },
                { id = -2, dispName = _("Equally Responsible") },
            },
            defValue = 0,
            wCtrl = 150,
        },
    },

    -- Fire and smoke positions by fixed slot (slot meanings from stock module
    -- comments). Twin-engine layout: unused outer-engine slots sit at the tail.
    fires_pos = {
        [1] = { -0.5, 1.15, 0 },    -- fuselage (bottom, fuel tank)
        [2] = { -0.1, 1.72, 1.31 },  -- right inner wing: lit by WING_R_IN
        [3] = { -0.1, 1.72, -1.31 }, -- left inner wing: lit by WING_L_IN
        [4] = { -0.1, 1.72, 2.55 },  -- right wing center
        [5] = { -0.1, 1.72, -2.55 }, -- left wing center
        -- [6]/[7] lit by WING_R_OUT / WING_L_OUT. They sit on the stump tip, inboard
        -- of the break line (|z| 1.725): a slot on the outer wing burns on in the air
        -- after the outer cell breaks off. After the stump breaks, the right fire
        -- burns on in the air; the left one goes out (WING_L_IN deps_cells).
        [6] = { -0.1, 1.72, 1.65 },  -- right outer-wing cell, on the stump tip
        [7] = { -0.1, 1.72, -1.65 }, -- left outer-wing cell, on the stump tip
        -- [8]/[9] lit by ENGINE_R / ENGINE_L (cells 12/11); this fixture has no engine cells.
        [8] = { -2.2, 1.62, 0.6 },   -- right inner engine (eng 2): fuselage tail
        [9] = { -2.2, 1.62, -0.6 },  -- left inner engine (eng 1): fuselage tail
        [10] = { -2.2, 1.62, 0 },    -- right outer engine (eng 4): unused
        [11] = { -2.2, 1.62, 0 },    -- left outer engine (eng 3): unused
    },

    -- Two nozzles at the fuselage tail; texture from the
    -- stock F-15E (CoreMods/aircraft/F-15E/Textures/F-15E_Common.zip, plus its _circle texture).
    engines_count = 2,
    engines_nozzles = {
        [1] = {
            pos = { -2.225, 1.62, -0.6 },
            elevation = 0,
            diameter = 0.5,
            exhaust_length_ab = 3.0,
            exhaust_length_ab_K = 1,
            smokiness_level = 0.01,
            afterburner_circles_count = 8,
            afterburner_circles_pos = { 0.2, 0.8 },
            afterburner_circles_scale = 1.3,
            afterburner_effect_texture = "afterburner_F-15E_SE",
        },
        [2] = {
            pos = { -2.225, 1.62, 0.6 },
            elevation = 0,
            diameter = 0.5,
            exhaust_length_ab = 3.0,
            exhaust_length_ab_K = 1,
            smokiness_level = 0.01,
            afterburner_circles_count = 8,
            afterburner_circles_pos = { 0.2, 0.8 },
            afterburner_circles_scale = 1.3,
            afterburner_effect_texture = "afterburner_F-15E_SE",
        },
    },

    -- Startup flame for the EFM event ED_FM_EVENT_EFFECT "JetEngineStartup" (RAlt+E):
    -- subtype -1 -> EDM connector EXHAUST_1, 0/1/2 -> EXHAUST_1_1/2_1/3_1; the flame
    -- emits along connector +X. preset: stock F18 / mi8mtv2 / ka50 from
    -- Config/Effects/ParticleSystem2/UH1H_pipeJetFire.lua, or the custom preset that the
    -- APU_STARTUP_BLAST file registers as "DebugModUH1H_pipeJetFire.lua" (DCS logs that ED
    -- will discard custom uh1h_pipeJetFire presets). scale multiplies the flame size, ttl
    -- ends it. Without the JET entry DCS draws a large default flame until gain 0.
    effects_presets = {
        { effect = "APU_STARTUP_BLAST", file = current_mod_path .. "/Effects/debug-mod_startup_flame.lua" }, -- registers "DebugModUH1H_pipeJetFire.lua"
        { effect = "JET_ENGINE_STARTUP_BLAST", preset = "DebugModUH1H_pipeJetFire.lua", scale = 10.0, ttl = 10.0 },
        { effect = "OVERWING_VAPOR", file = current_mod_path .. "/Effects/debug-mod_overwingVapor.lua" },
    },

    ---------------------------------------------------------------------------
    -- Not configured yet: semantics unclear or left at defaults.
    ---------------------------------------------------------------------------
    -- AI switching of the EDM fake lights; see light_test above.
    lights_data = light_test,
    -- AI catapult launch needs LaunchBar and FoldableWings entries (arg 85 / arg 8;
    -- the model has neither, so they only drive the carrier state machine).
    mechanimations = {
        LaunchBar = {
            { Transition = { "Retract", "Extend" }, Sequence = { { C = { { "ChangeDriveTo", "HydraulicGravityAssisted" }, { "VelType", 3 }, { "Arg", 85, "to", 0.881, "in", 4.4 } } } } },
            { Transition = { "Retract", "Stage" }, Sequence = { { C = { { "ChangeDriveTo", "HydraulicGravityAssisted" }, { "VelType", 3 }, { "Arg", 85, "to", 0.815, "in", 4.4 } } } } },
            { Transition = { "Any", "Retract" }, Sequence = { { C = { { "ChangeDriveTo", "Hydraulic" }, { "VelType", 2 }, { "Arg", 85, "to", 0.000, "in", 4.5 } } } } },
            { Transition = { "Extend", "Stage" }, Sequence = {
                { C = { { "ChangeDriveTo", "Mechanical" }, { "Sleep", "for", 0.000 } } },
                { C = { { "Arg", 85, "from", 0.881, "to", 0.766, "in", 0.600 } } },
                { C = { { "Arg", 85, "from", 0.766, "to", 0.753, "in", 0.200 } } },
                { C = { { "Sleep", "for", 0.15 } } },
                { C = { { "Arg", 85, "from", 0.753, "to", 0.784, "in", 0.1, "sign", 2 } } },
                { C = { { "Arg", 85, "from", 0.784, "to", 0.881, "in", 1.0 } } },
            } },
            { Transition = { "Stage", "Pull" }, Sequence = { { C = { { "ChangeDriveTo", "Mechanical" }, { "VelType", 2 }, { "Arg", 85, "from", 0.881, "to", 0.87, "in", 0.27 } } } } },
            { Transition = { "Stage", "Extend" }, Sequence = { { C = { { "ChangeDriveTo", "HydraulicGravityAssisted" }, { "VelType", 3 }, { "Arg", 85, "from", 0.815, "to", 0.881, "in", 0.2 } } } } },
        },
        -- Optional pilot salute animation (the Supercarrier deck crew works
        -- without it). DCS runs GestureSaluteTaxi on each taxi-start salute,
        -- GestureSaluteLeft on the launch salute and GestureSaluteTakeOffFinalize
        -- after the launch. Replace the Sleep with pilot-model Arg commands.
        Crewman0Gestures = {
            { Transition = { "Any", "GestureSaluteTaxi" }, Sequence = { { C = { { "Sleep", "for", 2.0 } } } } },
            { Transition = { "Any", "GestureSaluteLeft" }, Sequence = { { C = { { "Sleep", "for", 2.0 } } } } },
            { Transition = { "Any", "GestureSaluteTakeOffFinalize" }, Sequence = { { C = { { "Sleep", "for", 0.0 } } } } },
        },
        -- Canopy (arg 38). A mechanimations table replaces the default one, so
        -- Door0 must be listed: player ejection runs its Any -> Bailout transition.
        Door0 = {
            { Transition = { "Close", "Open" }, Sequence = { { C = { { "Arg", 38, "to", 0.9, "in", 9.0 } } } }, Flags = { "Reversible" } },
            { Transition = { "Open", "Close" }, Sequence = { { C = { { "Arg", 38, "to", 0.0, "in", 6.0 } } } }, Flags = { "Reversible", "StepsBackwards" } },
            { Transition = { "Any", "Bailout" }, Sequence = { { C = { { "JettisonCanopy", 0 } } } } },
        },
        FoldableWings = {
            { Transition = { "Retract", "Extend" }, Sequence = { { C = { { "Arg", 8, "to", 0.0, "in", 5.0 } } } }, Flags = { "Reversible" } },
            { Transition = { "Extend", "Retract" }, Sequence = { { C = { { "Arg", 8, "to", 1.0, "in", 5.0 } } } }, Flags = { "Reversible", "StepsBackwards" } },
        },
    },
    launch_bar_connected_arg_value = 0.87,
    -- Arresting hook (arg 25, written by the EFM): synced to other clients.
    net_animation = { 25 },
    TakeOffRWCategories = { { Name = "AircraftCarrier With Catapult" } },
    LandRWCategories = { { Name = "AircraftCarrier With Arresting Gear" } },
    singleInFlight = true,
    CanopyGeometry = makeAirplaneCanopyGeometry(LOOK_BAD, LOOK_BAD, LOOK_BAD),
    EPLRS = true,
    detection_range_max = 0, -- no effect on avSimpleRadar (Sensors/Radar.lua)
    radar_can_see_ground = true,
    mapclasskey = "P0091000023",
    Categories = { "{78EFB7A2-FD52-4b57-A6A6-3BF0E1D6555F}", "Interceptor" },
    Rate = 40,                    -- RewardPoint in Multiplayer

    ---------------------------------------------------------------------------
    -- Performance data (aerodynamics, AI limits, masses, thrust, SFM engine table):
    -- placeholder values, not well tuned.
    -- AI flies with these SFM values; the player's EFM is selected separately
    -- by make_flyable(...) in entry.lua. The SFM lift model uses wing_area.
    ---------------------------------------------------------------------------
    SFM_Data = {
        aerodynamics = {
            -- Lift: Cy = Cy0 + Cya * AoA_deg (+ cy_flap), limited by Cymax; L = 0.5 * rho * V^2 * wing_area * Cy.
            -- Drag: Cx = Cx0 + B2*Cy^2 + B4*Cy^4, plus gear/flap/speed-brake increments.
            Cy0 = 0,           -- zero-AoA lift coefficient
            Mzalfa = 6,        -- pitch stiffness: higher = faster AoA response to stick
            Mzalfadt = 1,      -- pitch damping: lower = AoA overshoot and oscillation
            kjx = 2.95,        -- roll response: higher = faster roll-rate build-up toward Omxmax
            kjz = 0.00125,     -- player pitch-response gain, scaled by dynamic pressure
            Czbe = -0.016,     -- side force from sideslip; negative opposes sideslip
            cx_gear = 0.0268,  -- drag increment, gear fully down
            cx_flap = 0.06,    -- drag increment, flaps fully down
            cy_flap = 0.4,     -- lift increment, flaps fully down
            cx_brk = 0.06,     -- drag increment, speed brake fully out (AI only; a nil-FM player cannot deploy it)
            table_data = {
                -- Mach, Cx0, Cya, B2, B4, Omxmax, Aldop, Cymax; rows are linearly interpolated by Mach
                -- Cx0    = zero-lift drag coefficient
                -- Cya    = lift slope per degree AoA
                -- B2, B4 = quadratic/quartic drag-polar coefficients
                -- Omxmax = maximum roll rate (rad/s) at full roll stick
                -- Aldop  = player AoA at full aft stick (deg); also the AoA warning reference
                -- Cymax  = maximum lift coefficient
                { 0, 0.0215, 0.055, 0.08, 0.22, 0.65, 25, 1.2 },
                { 0.2, 0.0215, 0.055, 0.08, 0.22, 1.8, 25, 1.2 },
                { 0.4, 0.0215, 0.055, 0.08, 0.22, 3, 25, 1.2 },
                { 0.6, 0.0215, 0.055, 0.05, 0.28, 4.2, 25, 1.2 },
                { 0.7, 0.0215, 0.055, 0.05, 0.28, 4.2, 23, 1.15 },
                { 0.8, 0.0215, 0.055, 0.05, 0.28, 4.2, 21.7, 1.1 },
                { 0.9, 0.023, 0.058, 0.09, 0.2, 4.2, 20.1, 1.07 },
                { 1, 0.032, 0.062, 0.17, 0.15, 4.2, 18.9, 1.04 },
                { 1.1, 0.043, 0.062, 0.235, 0.09, 3.78, 17.4, 1.02 },
                { 1.2, 0.046, 0.062, 0.285, 0.08, 2.94, 17, 1 },
                { 1.3, 0.047, 0.06, 0.29, 0.1, 2.1, 16, 0.92 },
                { 1.4, 0.047, 0.056, 0.3, 0.136, 1.8, 15, 0.8 },
                { 1.6, 0.047, 0.052, 0.34, 0.21, 1.08, 13, 0.7 },
                { 1.8, 0.046, 0.042, 0.34, 2.43, 0.96, 12, 0.55 },
                { 2.2, 0.042, 0.037, 0.49, 3.5, 0.84, 10, 0.37 },
                { 2.5, 0.042, 0.033, 0.6, 4.7, 0.84, 9, 0.3 },
                { 3.9, 0.04, 0.023, 0.9, 6, 0.84, 7, 0.2 },
            },
        },
        engine = {
            Nmg = 66,          -- idle RPM (%); RPM = Nmg + (100 - Nmg) * throttle / MaksRUD
            MinRUD = 0,        -- minimum normalized throttle
            MaxRUD = 1,        -- maximum normalized throttle (no effect found)
            MaksRUD = 0.85,    -- throttle at 100% dry RPM
            ForsRUD = 0.91,    -- throttle above which the afterburner lights (has_afteburner = true)
            type = "TurboJet", -- engine type; "Piston" switches AI to piston logic
            hMaxEng = 19.5,    -- max engine altitude (km), stock comment; no effect found
            dcx_eng = 0.0114,  -- engine-out drag: player Cx += 0.92 * dcx_eng * engines_count with no fuel
            cemax = 1.24,      -- stock comment: AI flight-time estimate only; burn, handling, g and FC3 bingo unchanged
            cefor = 2.56,      -- same as cemax, afterburner
            dpdh_m = 6000,     -- dry thrust loss, N per km altitude (legacy table_data path)
            dpdh_f = 14000,    -- afterburner thrust loss, N per km altitude (legacy table_data path)
            -- Mach, dry thrust Pmax (N), afterburning thrust Pfor (N); built-in fuel model
            table_data = {
                { 0, 115000, 212000 },
                { 0.2, 94000, 200000 },
                { 0.4, 92000, 205000 },
                { 0.6, 103000, 207000 },
                { 0.7, 105000, 210000 },
                { 0.8, 105000, 220000 },
                { 0.9, 105000, 235000 },
                { 1, 107000, 250000 },
                { 1.1, 103000, 258000 },
                { 1.2, 94000, 268000 },
                { 1.3, 84000, 285000 },
                { 1.4, 71000, 300000 },
                { 1.6, 34000, 318000 },
                { 1.8, 19000, 337000 },
                { 2.2, 17000, 370000 },
                { 2.5, 19000, 390000 },
                { 3.9, 82000, 310000 },
            },
        },
    },
    wing_area = 56.5,
    wing_type = 0,
    flaps_maneuver = 1,

    M_empty = 13380,
    M_nominal = 19000,
    M_max = 30845,
    M_fuel_max = 6103,
    thrust_sum_max = 13347, -- kgf
    thrust_sum_ab = 21952, -- kgf
    has_afteburner = true,                        -- AFB yes/no
    has_speedbrake = true,                        -- Speedbrake yes/no
    has_differential_stabilizer = false,          -- differential stabilizers

    -- AI performance limits and planning values.
    H_max = 18300,
    average_fuel_consumption = 0.271,
    CAS_min = 58,
    V_opt = 220,
    V_take_off = 61,
    V_land = 71,
    V_max_sea_level = 403,
    V_max_h = 736.11,
    Vy_max = 275,
    Mach_max = 2.5,
    Ny_min = -3,
    Ny_max = 8,
    Ny_max_e = 8,
    AOA_take_off = 0.16,
    bank_angle_max = 60,
    range = 2540,

    RCS = 5,
    IR_emission_coeff = 0.15,
    IR_emission_coeff_ab = 0.3,
}

-- common module pattern: register aircraft inside aircraft file
add_aircraft(aircraft_data)
