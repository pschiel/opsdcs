-- Load in SSE to watch configured cargo statics. A lifted static is replaced by
-- a unit when it settles, restored if it falls through terrain, or exploded on
-- a hard impact. The mappings below include the user's cargo-statics mod.

local updateInterval = 0.25
local liftAgl = 1
local landedAgl = 0.5
local fallThroughAgl = -2
local landedSpeed = 0.5
local settleSeconds = 1
local replacementSkill = AI.Skill.EXCELLENT
local impactAgl = 1
local impactVerticalSpeed = -1
local impactExplosionPower = 100

-- The oc_* types are not part of stock DCS.
-- Stock or other cargo mods use the same static-type -> unit-type mapping concept.
local staticToUnit = {
    ["m777_cargo"] = "CH_M777LTH_M795",
    ["oshkosh_latv_m2_cargo"] = "CH_OshkoshLATV_M2",
    ["eagle_iv_mrap_cargo"] = "CH_EagleIV",
    ["wiesel_1a4_awc_cargo"] = "CH_Wiesel1A4",
    ["oc_aaa_m1_37mm"] = "M1_37mm",
    ["oc_aaa_8_8cm_flak36"] = "flak36",
    ["oc_aaa_8_8cm_flak37"] = "flak37",
    ["oc_aaa_8_8cm_flak41"] = "flak41",
    ["oc_aaa_8_8cm_flak18"] = "flak18",
    ["oc_aaa_bofors_40mm"] = "bofors40",
    ["oc_aaa_fire_can_son_9"] = "SON_9",
    ["oc_aaa_flak38_20mm"] = "flak30",
    ["oc_aaa_flakvierling38_quad_20mm"] = "flak38",
    ["oc_aaa_kdo_g_40"] = "KDO_Mod40",
    ["oc_aaa_ks_19_100mm"] = "KS-19",
    ["oc_aaa_m45_quadmount_hb_12_7mm"] = "M45_Quadmount",
    ["oc_aaa_qf_3_7"] = "QF_37_AA",
    ["oc_aaa_s_60_57mm"] = "S-60_Type59_Artillery",
    ["oc_aaa_zu23_ural4320"] = "Ural-375 ZU-23",
    ["oc_allies_rangefinder_drt"] = "Allies_Director",
    ["oc_apc_m2a1_halftrack"] = "M2A1_halftrack",
    ["oc_apc_sd_kfz251_halftrack"] = "Sd_Kfz_251",
    ["oc_ch_usa_arleigh_burke_iia"] = "USS_Arleigh_Burke_IIa",
    ["oc_atg_hmmwv"] = "M1045 HMMWV TOW",
    ["oc_ch_ukr_brdm_2l1_arv"] = "CH_BRDM2L1",
    ["oc_ch_swe_bv_410_atv"] = "BV410",
    ["oc_car_daimler_armored"] = "Daimler_AC",
    ["oc_ch_ger_eagle_iv_mrap"] = "CH_EagleIV",
    ["oc_fh_lefh18_105mm"] = "LeFH_18-40-105",
    ["oc_fh_m2a1_105mm"] = "M2A1-105",
    ["oc_fh_pak40_75mm"] = "Pak40",
    ["oc_hq_7_ln"] = "HQ-7_LN_P",
    ["oc_hq_7_self_propelled_ln"] = "HQ-7_LN_SP",
    ["oc_hq_7_self_propelled_str"] = "HQ-7_STR_SP",
    ["oc_ch_ukr_kozak_5_apc"] = "CH_Kozak5",
    ["oc_ch_ukr_kraz_spartan_apc"] = "CH_KrAZSpartan",
    ["oc_ch_usa_m777"] = "CH_M777LTH_M795",
    ["oc_ch_usa_m777_excalibur"] = "CH_M777LTH_MTVR_M982",
    ["oc_maschinensatz_33_gen"] = "Maschinensatz_33",
    ["oc_mlrs_hl_b8m1_80mm"] = "HL_B8M1",
    ["oc_mlrs_lc_b8m1_80mm"] = "tt_B8M1",
    ["oc_mortar_2b11_120mm"] = "2B11 mortar",
    ["oc_ch_usa_oshkosh_latv_m2"] = "CH_OshkoshLATV_M2",
    ["oc_ch_usa_oshkosh_latv_mk19"] = "CH_OshkoshLATV_MK19",
    ["oc_ch_usa_oshkosh_matv_mrap_m2"] = "CH_OshkoshMATV_M2",
    ["oc_ch_usa_oshkosh_matv_mrap_mk19"] = "CH_OshkoshMATV_MK19",
    ["oc_ch_swe_rbs_90_stationary_sam_ln"] = "RBS-90",
    ["oc_sam_avenger_stinger"] = "M1097 Avenger",
    ["oc_sam_chaparral_m48"] = "M48 Chaparral",
    ["oc_sam_hawk_cwar_an_mpq_55"] = "Hawk cwar",
    ["oc_sam_hawk_ln_m192"] = "Hawk ln",
    ["oc_sam_hawk_platoon_command_post_pcp"] = "Hawk pcp",
    ["oc_sam_hawk_sr_an_mpq_50"] = "Hawk sr",
    ["oc_sam_hawk_tr_an_mpq_46"] = "Hawk tr",
    ["oc_sam_nasams_c2"] = "NASAMS_Command_Post",
    ["oc_sam_nasams_ln_aim_120b"] = "NASAMS_LN_B",
    ["oc_sam_nasams_ln_aim_120c"] = "NASAMS_LN_C",
    ["oc_sam_nasams_sr_mpq64f1"] = "NASAMS_Radar_MPQ64F1",
    ["oc_sam_patriot_c2_icc"] = "Patriot cp",
    ["oc_sam_patriot_ecs"] = "Patriot ECS",
    ["oc_sam_rapier_blindfire_tr"] = "rapier_fsa_blindfire_radar",
    ["oc_sam_rapier_ln"] = "rapier_fsa_launcher",
    ["oc_sam_rapier_tracker"] = "rapier_fsa_optical_tracker_unit",
    ["oc_sam_sa_2_s_75_guideline_ln"] = "S_75M_Volhov",
    ["oc_sam_sa_2_s_75_rd_75_amazonka_rf"] = "RD_75",
    ["oc_sam_sa_9_strela_1_gaskin_tel"] = "Strela-1 9P31",
    ["oc_scout_bdrm2"] = "BRDM2",
    ["oc_scout_cobra"] = "Cobra",
    ["oc_scout_hl_dshk"] = "HL_DSHK",
    ["oc_scout_hl_kord"] = "HL_KORD",
    ["oc_scout_hmmwv"] = "M1043",
    ["oc_scout_lc_dshk"] = "tt_DSHK",
    ["oc_scout_lc_kord"] = "tt_KORD",
    ["oc_scout_m8_greyhound_ac"] = "M8_Greyhound",
    ["oc_scout_puma_ac"] = "Sd_Kfz_234_2_Puma",
    ["oc_ch_ger_skyshield_c_ram_gun"] = "CH_Skyshield_Gun",
    ["oc_sl_flakscheinwerfer_37"] = "Flakscheinwerfer_37",
    ["oc_spaaa_hl_with_zu23"] = "HL_ZU-23",
    ["oc_spaaa_lc_with_zu23"] = "tt_ZU-23",
    ["oc_sph_sd_kfz124_wespe_105mm"] = "Wespe124",
    ["oc_spm_2s9_nona_120mm_m"] = "SAU 2-C9",
    ["oc_ch_rus_tigr_m"] = "CH_TigrM",
    ["oc_tk_tetrarch"] = "Tetrarch",
    ["oc_tractor_m4_high_speed"] = "M4_Tractor",
    ["oc_ch_swe_volvo_740_ifv"] = "Volvo740",
    ["oc_ch_ger_wiesel_1a4_awc"] = "CH_Wiesel1A4",
    ["oc_ch_ger_wiesel_2_ozelot_vshorad"] = "CH_Wiesel2Ozelot",
}

-- Cargo types without unit replacements are respawned as statics;
-- explodeOnImpact enables their special hard-impact handling.
local staticFallback = {
    ["oc_fueltank_cargo"] = { type = "fueltank_cargo", shapeName = "fueltank_cargo", category = "Cargos", explodeOnImpact = true },
}

-- Override the default ground-group category for replacements that spawn as ships.
local replacementCategories = {
    ["oc_ch_usa_arleigh_burke_iia"] = Group.Category.SHIP,
}

local tracked = {}
-- Reloading the script increments this token so callbacks from the old copy stop.
CargoStaticConversionGeneration = (CargoStaticConversionGeneration or 0) + 1
local generation = CargoStaticConversionGeneration

local function speed(velocity)
    return math.sqrt(velocity.x * velocity.x + velocity.y * velocity.y + velocity.z * velocity.z)
end

local function remember(data, object)
    local position = object:getPosition()
    data.point = position.p
    data.heading = math.atan2(position.x.z, position.x.x)
end

local function restoreStatic(data)
    local fallback = staticFallback[data.type]
    local ok, object = pcall(coalition.addStaticObject, data.country, {
        name = data.name .. "-restored",
        type = fallback.type,
        shape_name = fallback.shapeName,
        category = fallback.category,
        x = data.point.x,
        y = data.point.z,
        heading = data.heading,
    })
    return ok and object ~= nil
end

local function convert(data, object)
    local unitType = staticToUnit[data.type]
    local converted = false
    if unitType then
        local groupCategory = replacementCategories[data.type] or Group.Category.GROUND
        local ok, group = pcall(coalition.addGroup, data.country, groupCategory, {
            name = data.name .. "-group",
            task = groupCategory == Group.Category.SHIP and "Nothing" or "Ground Nothing",
            route = {},
            units = {
                {
                    name = data.name .. "-unit",
                    type = unitType,
                    skill = replacementSkill,
                    x = data.point.x,
                    y = data.point.z,
                    heading = data.heading,
                },
            },
        })
        converted = ok and group ~= nil
    elseif staticFallback[data.type] then
        converted = restoreStatic(data)
    end

    if converted then
        if object and object:isExist() then object:destroy() end
        env.info("[cargo-convert] converted " .. data.name)
        tracked[data.name] = nil
    else
        env.error("[cargo-convert] failed to convert " .. data.name)
    end
end

local function discover()
    for _, side in ipairs({ coalition.side.RED, coalition.side.BLUE, coalition.side.NEUTRAL }) do
        for _, object in ipairs(coalition.getStaticObjects(side) or {}) do
            local typeName = object:getTypeName()
            local name = object:getName()
            if not tracked[name] and (staticToUnit[typeName] or staticFallback[typeName]) then
                tracked[name] = {
                    name = name,
                    type = typeName,
                    country = object:getCountry(),
                    state = "waiting",
                }
                remember(tracked[name], object)
                env.info("[cargo-convert] tracking " .. name .. " (" .. typeName .. ")")
            end
        end
    end
end

-- Discover new cargo, then advance tracked objects through waiting, airborne,
-- impact, fall-through, and settled states.
local function update(_, time)
    if generation ~= CargoStaticConversionGeneration then return end
    discover()

    for name, data in pairs(tracked) do
        local object = StaticObject.getByName(name)
        if not object or not object:isExist() then
            -- Airborne cargo can disappear when its collision shell falls through terrain.
            if data.state == "airborne" then convert(data) else tracked[name] = nil end
        else
            remember(data, object)
            local velocity = object:getVelocity()
            local agl = data.point.y - land.getHeight({ x = data.point.x, y = data.point.z })

            if data.state == "waiting" and agl > liftAgl then
                data.state = "airborne"
                env.info("[cargo-convert] airborne " .. name)
            elseif data.state == "airborne" then
                local fallback = staticFallback[data.type]
                if fallback and fallback.explodeOnImpact
                    and agl < impactAgl and velocity.y < impactVerticalSpeed then
                    trigger.action.explosion(data.point, impactExplosionPower)
                    object:destroy()
                    tracked[name] = nil
                elseif agl < fallThroughAgl then
                    -- Negative AGL is the explicit terrain fall-through recovery path.
                    convert(data, object)
                elseif agl <= landedAgl and speed(velocity) <= landedSpeed then
                    data.settledSince = data.settledSince or time
                    if time - data.settledSince >= settleSeconds then convert(data, object) end
                else
                    data.settledSince = nil
                end
            end
        end
    end
    return time + updateInterval
end

env.info("[cargo-convert] started")
timer.scheduleFunction(update, nil, timer.getTime() + updateInterval)
