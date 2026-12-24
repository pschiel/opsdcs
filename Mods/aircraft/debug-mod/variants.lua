-- Registers DebugMod (debug-mod.lua) unchanged, then variants "DebugMod-<name>" built from a copy of its table.
-- Variants are AI-only unless entry.lua also calls make_flyable for them (DebugMod-SFM).
-- entry.lua loads this file instead of debug-mod.lua. Add temporary test variants at the end of the installed copy.
local captured
local orig_add = add_aircraft
add_aircraft = function(t) captured = t; orig_add(t) end
dofile(current_mod_path .. "/debug-mod.lua")
add_aircraft = orig_add

local function copy(v)
    if type(v) ~= "table" then return v end
    local o = {}
    for k, x in pairs(v) do o[k] = copy(x) end
    return o
end

function variant(name, fn)
    local v = copy(captured)
    v.Name = captured.Name .. "-" .. name
    v.DisplayName = captured.DisplayName .. " " .. name
    fn(v)
    orig_add(v)
end

-- Piston engine: Merlin SFM engine from AI_Lancaster (a hit on an XEng<n>Case innard crashes DCS on a jet).
function piston_engine(v)
    local e = v.SFM_Data.engine
    e.type = nil
    e.typeng = 2 -- E_PISTON
    e.Nmg, e.Nominal_RPM, e.MinRUD, e.MaxRUD, e.MaksRUD, e.ForsRUD = 20, 3000, 0, 1, 0.93, 1
    e.hMaxEng, e.name, e.dcx_eng, e.cemax, e.cefor, e.dpdh_m, e.dpdh_f = 12.5, "RollsRoyceMerlin", 0.015, 0.37, 0.37, 1800, 1800
    e.MAX_Manifold_P_1, e.MAX_Manifold_P_2, e.MAX_Manifold_P_3 = 142722, 160406, 160406
    e.Displ, e.Stroke, e.V_pist_0 = 27, 0.152, 12
    e.cylinder_firing_order = { 1, 12, 4, 9, 2, 11, 6, 7, 3, 10, 5, 8 }
    e.Nu_0, e.Nu_1, e.Nu_2, e.N_indic_0, e.N_fr_0, e.N_fr_1, e.Init_Mom = 1.2, 0.9, 0.001, 1023040, 0.072, 0.02, 220
    e.k_adiab_1, e.k_adiab_2, e.k_gearbox, e.k_boost, e.k_cfug, e.k_oil = 0.0325, 0.042, 2.38, 3, 0.003, 0.00004
    e.k_piston, e.k_reg, e.k_vel, e.k_Eps, e.k_after_cool, e.P_oil = 3000, 0.003, 0.017, 6, 0.54, 495000
    e.table_data = { { 0.0, 17020 }, { 0.1, 16900 }, { 0.2, 15640 }, { 0.3, 14420 }, { 0.4, 13230 }, { 0.5, 12300 },
        { 0.6, 11600 }, { 0.7, 11050 }, { 0.8, 10820 }, { 0.9, 6902 }, { 1.9, 3469 } }
    e.Startup_Prework, e.Startup_Ignition_Time, e.Shutdown_Duration = 10, 6, 6
    e.Startup_RPMs = { { 0, 0 }, { 2, 120 }, { 5.6, 120 }, { 6.5, 1100 }, { 8.5, 900 }, { 13, 900 }, { 21, 550 } }
    e.D_prop, e.MOI_prop, e.prop_pitch_min, e.prop_pitch_max, e.prop_pitch_feather = 4, 80, 23, 65, 91
    e.prop_blades_count, e.prop_direction = 3, 1
    -- Masses of a twin-Merlin aircraft (Mosquito FB Mk VI): at the jet's 19 t the AI reached only about
    -- 210 km/h at the end of the runway and needs about 280 km/h to lift off. Also the player's mass.
    v.M_empty, v.M_nominal, v.M_max, v.M_fuel_max = 7500, 9900, 11000, 1483
    v.V_take_off = 53
end

-- X-ray damage model (Shapes/debug-mod_x-ray.edm, built by Shapes/Sources/build_debug_xray.py).
-- Every shell of the X-ray EDM needs its innard here, otherwise the unit does not spawn.
function xray_damage(v)
    v.XRayShape = "debug-mod_x-ray"
    v.M_fuel_per_tank = { v.M_fuel_max / 2, v.M_fuel_max / 2 }
    v.Damage[82] = { critical_damage = 200, args = { 152 }, droppable = false,
        construction = { durability = 1, skin = "Aluminum" },
        innards = {
            { id = "XArmor00", skin = "Steel", wall = 0.01 },
            { id = "XCrew0", skin = "Fabric", wall = 0.01 },
            { id = "XFuelTank0", skin = "Rubber", wall = 0.01, lining = "Rubber" },
            { id = "XArmor01", skin = "Steel", wall = 0.01 },
            { id = "XFuelTank1", skin = "Rubber", wall = 0.01, lining = "Rubber" },
            { id = "XEng0WaterRadiator", skin = "Aluminum", wall = 0.004 },
            { id = "XEng0OilTank", skin = "Aluminum", wall = 0.004 },
            { id = "XEng0Carb", skin = "Aluminum", wall = 0.01 },
            { id = "XEng0Case", skin = "CastIron", wall = 0.01 },
        } }
    v.Damage[24] = { critical_damage = 10, args = { 213 }, droppable = true, droppable_shape = "debug-mod_oblomok_wing_r",
        construction = { durability = 1, skin = "Aluminum", spar = "FlangeBeam" },
        innards = {
            { id = "XJoint", skin = "Aluminum", wall = 0.005 },
            { id = "XSparWRHOut", skin = "Aluminum", wall = 0.005, count = 1 },
        } }
end

-- Player-flyable built-in SFM (entry.lua: make_flyable without an FM table), from the
-- same SFM_Data that AI DebugMod units fly. Compare with the EFM type.
variant("SFM", function(v) end)

-- Player-flyable debug EFM with the piston engine (entry.lua: make_flyable with DEBUG_MOD_FM).
-- DCS draws pistonEnginePipeFire at EXHAUST_1_1..EXHAUST_1_12 from the EFM's
-- ED_FM_ENGINE_1_GAIN, CORE_RPM and MIXTURE_ALPHA (keys RCtrl+RShift+1..6, 0).
-- Firing order 12..1: the stacks flash front to back (order {1..12} runs back to front).
variant("Piston", function(v)
    piston_engine(v)
    v.SFM_Data.engine.cylinder_firing_order = { 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1 }
end)

variant("XRay", function(v)
    piston_engine(v)
    xray_damage(v)
end)

-- AI shooter for repeated weapon tests: built-in SFM, air-to-air and air-to-ground tasks, radar
-- detection and laser designation. The outer stations also carry the custom missile of
-- Weapons/debug_aam.lua. Altered test weapons go only into the installed copy.
variant("Weapons", function(v)
    v.detection_range_max = 100
    v.laserEquipment = { laserDesignator = true }
    for _, station in ipairs({ 1, 4 }) do
        local stores = v.Pylons[station].Launchers
        stores[#stores + 1] = { CLSID = "{DEBUGMOD_AAM}" }
    end
    v.Tasks = {
        aircraft_task(CAP),
        aircraft_task(Intercept),
        aircraft_task(FighterSweep),
        aircraft_task(GroundAttack),
        aircraft_task(CAS),
        aircraft_task(PinpointStrike),
        aircraft_task(SEAD --[[@as integer]]),
        aircraft_task(AntishipStrike),
    }
    v.DefaultTask = aircraft_task(CAP)
end)
