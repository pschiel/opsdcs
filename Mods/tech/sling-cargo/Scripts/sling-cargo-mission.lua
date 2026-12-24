--- sling-cargo (mission script)

if SlingCargo and SlingCargo.stop then SlingCargo:stop() end

SlingCargoGeneration = (SlingCargoGeneration or 0) + 1

SlingCargo = {
    options = {
        debug = true,                  -- debug mode, set true for ingame debug messages
        timeDelta = 0.1,               -- seconds between updates
        liftAgl = 1,                   -- minimum height above terrain when lifting cargo
        groundAgl = 0,                 -- cargo at or below terrain is dropped
        glitchAgl = -20,               -- initial cargo below this height is respawned
        fuelTankType = "oc_fueltank_cargo", -- type of an explosive cargo, if available
        fuelImpactAgl = 1,             -- maximum height for fuel impact
        fuelImpactVerticalSpeed = -1,  -- vertical speed below which fuel explodes
        fuelExplosionPower = 100,      -- explosion power
        menuRadius = 200,              -- maximum horizontal distance to convertible units in metres
        menuMaxUnits = 10,             -- maximum nearby units in the F10 submenu
        menuRefreshSeconds = 3,        -- how often to update nearby-unit menus
    },

    ---@type table<string, string[]> cargo static type -> unit types; the first one is the conversion target
    staticToUnit = {
        ["oc_aaa_m1_37mm"] = { "M1_37mm" },
        ["oc_aaa_8_8cm_flak36"] = { "flak36" },
        ["oc_aaa_8_8cm_flak37"] = { "flak37" },
        ["oc_aaa_8_8cm_flak41"] = { "flak41" },
        ["oc_aaa_8_8cm_flak18"] = { "flak18" },
        ["oc_aaa_bofors_40mm"] = { "bofors40" },
        ["oc_aaa_fire_can_son_9"] = { "SON_9" },
        ["oc_aaa_flak38_20mm"] = { "flak30" },
        ["oc_aaa_flakvierling38_quad_20mm"] = { "flak38" },
        ["oc_aaa_kdo_g_40"] = { "KDO_Mod40" },
        ["oc_aaa_ks_19_100mm"] = { "KS-19" },
        ["oc_aaa_m45_quadmount_hb_12_7mm"] = { "M45_Quadmount" },
        ["oc_aaa_qf_3_7"] = { "QF_37_AA" },
        ["oc_aaa_s_60_57mm"] = { "S-60_Type59_Artillery" },
        ["oc_aaa_zu23_ural4320"] = { "Ural-375 ZU-23" },
        ["oc_allies_rangefinder_drt"] = { "Allies_Director" },
        ["oc_apc_m2a1_halftrack"] = { "M2A1_halftrack" },
        ["oc_apc_sd_kfz251_halftrack"] = { "Sd_Kfz_251" },
        ["oc_atg_hmmwv"] = { "M1045 HMMWV TOW" },
        ["oc_ch_ukr_brdm_2l1_arv"] = { "CH_BRDM2L1" },
        ["oc_car_daimler_armored"] = { "Daimler_AC" },
        ["oc_ch_ger_eagle_iv_mrap"] = { "CH_EagleIV" },
        ["oc_fh_lefh18_105mm"] = { "LeFH_18-40-105" },
        ["oc_fh_m2a1_105mm"] = { "M2A1-105" },
        ["oc_fh_pak40_75mm"] = { "Pak40" },
        ["oc_hq_7_ln"] = { "HQ-7_LN_P" },
        ["oc_hq_7_self_propelled_ln"] = { "HQ-7_LN_SP" },
        ["oc_hq_7_self_propelled_str"] = { "HQ-7_STR_SP" },
        ["oc_ch_ukr_kozak_5_apc"] = { "CH_Kozak5" },
        ["oc_ch_ukr_kraz_spartan_apc"] = { "CH_KrAZSpartan" },
        ["oc_ch_usa_m777"] = { "CH_M777LTH_M795" },
        ["oc_ch_usa_m777_excalibur"] = { "CH_M777LTH_M982" },
        ["oc_maschinensatz_33_gen"] = { "Maschinensatz_33" },
        ["oc_mlrs_hl_b8m1_80mm"] = { "HL_B8M1" },
        ["oc_mlrs_lc_b8m1_80mm"] = { "tt_B8M1" },
        ["oc_mortar_2b11_120mm"] = { "2B11 mortar" },
        ["oc_ch_usa_oshkosh_latv_m2"] = { "CH_OshkoshLATV_M2" },
        ["oc_ch_usa_oshkosh_latv_mk19"] = { "CH_OshkoshLATV_MK19" },
        ["oc_ch_usa_oshkosh_matv_mrap_mk19"] = { "CH_OshkoshMATV_MK19" },
        ["oc_ch_swe_rbs_90_stationary_sam_ln"] = { "CH_RBS-90" },
        ["oc_sam_avenger_stinger"] = { "M1097 Avenger" },
        ["oc_sam_chaparral_m48"] = { "M48 Chaparral" },
        ["oc_sam_hawk_cwar_an_mpq_55"] = { "Hawk cwar" },
        ["oc_sam_hawk_ln_m192"] = { "Hawk ln" },
        ["oc_sam_hawk_platoon_command_post_pcp"] = { "Hawk pcp" },
        ["oc_sam_hawk_sr_an_mpq_50"] = { "Hawk sr" },
        ["oc_sam_hawk_tr_an_mpq_46"] = { "Hawk tr" },
        ["oc_sam_nasams_c2"] = { "NASAMS_Command_Post" },
        ["oc_sam_nasams_ln_aim_120b"] = { "NASAMS_LN_B" },
        ["oc_sam_nasams_ln_aim_120c"] = { "NASAMS_LN_C" },
        ["oc_sam_nasams_sr_mpq64f1"] = { "NASAMS_Radar_MPQ64F1" },
        ["oc_sam_patriot_c2_icc"] = { "Patriot cp" },
        ["oc_sam_patriot_ecs"] = { "Patriot ECS" },
        ["oc_sam_rapier_blindfire_tr"] = { "rapier_fsa_blindfire_radar" },
        ["oc_sam_rapier_ln"] = { "rapier_fsa_launcher" },
        ["oc_sam_rapier_tracker"] = { "rapier_fsa_optical_tracker_unit" },
        ["oc_sam_sa_2_s_75_guideline_ln"] = { "S_75M_Volhov" },
        ["oc_sam_sa_2_s_75_rd_75_amazonka_rf"] = { "RD_75" },
        ["oc_sam_sa_9_strela_1_gaskin_tel"] = { "Strela-1 9P31" },
        ["oc_scout_bdrm2"] = { "BRDM2" },
        ["oc_scout_cobra"] = { "Cobra" },
        ["oc_scout_hl_dshk"] = { "HL_DSHK" },
        ["oc_scout_hl_kord"] = { "HL_KORD" },
        ["oc_scout_hmmwv"] = { "M1043 HMMWV Armament" },
        ["oc_cout_lc_dshk"] = { "tt_DSHK" },
        ["oc_scout_lc_kord"] = { "tt_KORD" },
        ["oc_scout_m8_greyhound_ac"] = { "M8_Greyhound" },
        ["oc_scout_puma_ac"] = { "Sd_Kfz_234_2_Puma" },
        ["oc_ch_ger_skyshield_c_ram_gun"] = { "CH_Skyshield_Gun" },
        ["oc_sl_flakscheinwerfer_37"] = { "Flakscheinwerfer_37" },
        ["oc_spaaa_hl_with_zu23"] = { "HL_ZU-23" },
        ["oc_spaaa_lc_with_zu23"] = { "tt_ZU-23" },
        ["oc_sph_sd_kfz124_wespe_105mm"] = { "Wespe124" },
        ["oc_spm_2s9_nona_120mm_m"] = { "SAU 2-C9" },
        ["oc_ch_rus_tigr_m"] = { "CH_TigrM" },
        ["oc_tk_tetrarch"] = { "Tetrarch" },
        ["oc_tractor_m4_high_speed"] = { "M4_Tractor" },
        ["oc_ch_swe_volvo_740_ifv"] = { "CH_Volvo740" },
        ["oc_ch_ger_wiesel_1a4_awc"] = { "CH_Wiesel1A4" },
        ["oc_ch_ger_wiesel_2_ozelot_vshorad"] = { "CH_Wiesel2Ozelot" },
    },

    generation = SlingCargoGeneration,
    isRunning = false,                  -- true while running
    trackedStatics = {},
    menus = {},
    playersByGroup = {},
    unitToStatic = {},
    nextMenuRefresh = 0,
    nextCargoId = 0,
    pendingConversions = {},
}

------------------------------------------------------------------------------

--- debug log helper
---@param msg string message
---@param duration? number seconds on screen; default 10
function SlingCargo:log(msg, duration)
    if self.options.debug then
        trigger.action.outText("[sling-cargo] " .. msg, duration or 10)
    end
end

--- remembers a cargo static for later drop/conversion detection
function SlingCargo:trackStatic(static)
    local name = static:getName()
    local pos = static:getPosition()
    self.trackedStatics[name] = {
        id = static:getID(),
        country = static:getCountry(),
        type = static:getTypeName(),
        x = pos.p.x,
        y = pos.p.z,
        heading = math.atan2(pos.x.z, pos.x.x),
        state = "init",
    }
    self:log("tracking " .. name .. " type: " .. self.trackedStatics[name].type)
end

--- converts a ground unit whose type has a cargo counterpart into a cargo static
---@param unitName string name of the live unit
---@param playerGroupId number radio-menu group that requested conversion
function SlingCargo:convertUnitToStatic(unitName, playerGroupId)
    local player = self.playersByGroup[playerGroupId]
    local unit = Unit.getByName(unitName)
    if not player or not player:isExist() or not unit or not unit:isExist()
        or unit:getPlayerName() or unit:getCategoryEx() ~= Unit.Category.GROUND_UNIT
        or unit:getCoalition() ~= player:getCoalition() or self.pendingConversions[unitName] then
        return
    end

    local cargoType = self.unitToStatic[unit:getTypeName()]
    if not cargoType then return end
    local position = unit:getPosition()
    local playerPoint = player:getPoint()
    local dx = position.p.x - playerPoint.x
    local dz = position.p.z - playerPoint.z
    if dx * dx + dz * dz > self.options.menuRadius * self.options.menuRadius then return end

    self.nextCargoId = self.nextCargoId + 1
    local cargoName = "OC Cargo " .. tostring(unit:getID()) .. "-" .. tostring(self.nextCargoId)
    local countryId = unit:getCountry()
    local unitType = unit:getTypeName()
    local heading = math.atan2(position.x.z, position.x.x)
    local x, y = position.p.x, position.p.z
    self.pendingConversions[unitName] = true
    unit:destroy()
    self:refreshMenus()

    -- Spawning on the same frame as the unit occupies the cargo's space can
    -- leave it floating above the terrain. Wait until the destroyed unit is gone.
    timer.scheduleFunction(function()
        local ok, cargo = pcall(coalition.addStaticObject, countryId, {
            name = cargoName,
            type = cargoType,
            shape_name = cargoType,
            category = "Cargos",
            canCargo = true,
            x = x,
            y = y,
            heading = heading,
        })
        self.pendingConversions[unitName] = nil
        if ok and cargo and cargo:isExist() then
            self:trackStatic(cargo)
            trigger.action.outTextForGroup(playerGroupId, unitName .. " converted to " .. cargoType, 5)
            return
        end

        env.error("[sling-cargo] failed to create cargo for " .. unitName)
        local restored, group = pcall(coalition.addGroup, countryId, Group.Category.GROUND, {
            name = "OC restored " .. unitName,
            task = "Ground Nothing",
            route = {},
            units = {{ name = unitName, type = unitType, x = x, y = y,
                heading = heading, skill = AI.Skill.EXCELLENT }},
        })
        if not restored or not group then
            env.error("[sling-cargo] failed to restore " .. unitName)
        end
        trigger.action.outTextForGroup(playerGroupId, "Could not convert " .. unitName, 5)
    end, nil, timer.getTime() + self.options.timeDelta)
end

--- collect the nearest eligible friendly ground units around a player
function SlingCargo:nearbyUnits(player)
    local playerPoint = player:getPoint()
    local center = {
        x = playerPoint.x,
        y = land.getHeight({ x = playerPoint.x, y = playerPoint.z }),
        z = playerPoint.z,
    }
    local matches = {}
    world.searchObjects(Object.Category.UNIT, {
        id = world.VolumeType.SPHERE,
        params = { point = center, radius = self.options.menuRadius },
    }, function(unit)
        if unit:isExist() and unit:getCategoryEx() == Unit.Category.GROUND_UNIT
            and not unit:getPlayerName() and unit:getCoalition() == player:getCoalition()
            and self.unitToStatic[unit:getTypeName()] then
            local point = unit:getPoint()
            local dx = point.x - center.x
            local dz = point.z - center.z
            local distanceSquared = dx * dx + dz * dz
            if distanceSquared <= self.options.menuRadius * self.options.menuRadius then
                matches[#matches + 1] = { name = unit:getName(), distanceSquared = distanceSquared }
            end
        end
        return true
    end)
    table.sort(matches, function(a, b)
        if a.distanceSquared == b.distanceSquared then return a.name < b.name end
        return a.distanceSquared < b.distanceSquared
    end)
    return matches
end

--- rebuild group-specific F10 choices when the nearest eligible units change
function SlingCargo:refreshMenus()
    local players = {}
    for _, side in ipairs({ coalition.side.RED, coalition.side.BLUE }) do
        for _, player in ipairs(coalition.getPlayers(side) or {}) do
            if player:isExist() and player:getPlayerName() then
                local group = player:getGroup()
                if group then players[group:getID()] = player end
            end
        end
    end
    self.playersByGroup = players

    for groupId, menu in pairs(self.menus) do
        if not players[groupId] then
            missionCommands.removeItemForGroup(groupId, menu.path)
            self.menus[groupId] = nil
        end
    end

    for groupId, player in pairs(players) do
        local nearby = self:nearbyUnits(player)
        local names = {}
        for i = 1, math.min(#nearby, self.options.menuMaxUnits) do
            names[i] = nearby[i].name
        end
        local signature = table.concat(names, "\n")
        local menu = self.menus[groupId]
        if not menu or menu.signature ~= signature then
            if menu then missionCommands.removeItemForGroup(groupId, menu.path) end
            local path = missionCommands.addSubMenuForGroup(groupId, "Convert unit to cargo", nil)
            for _, name in ipairs(names) do
                local unitName = name
                missionCommands.addCommandForGroup(groupId, unitName, path,
                    function() self:convertUnitToStatic(unitName, groupId) end)
            end
            self.menus[groupId] = { path = path, signature = signature }
        end
    end
end

--- starts script
function SlingCargo:start()
    self:log("start")
    -- A unit type can have more than one cargo variant; use the first key alphabetically.
    local cargoTypes = {}
    for cargoType in pairs(self.staticToUnit) do cargoTypes[#cargoTypes + 1] = cargoType end
    table.sort(cargoTypes)
    for _, cargoType in ipairs(cargoTypes) do
        local unitType = self.staticToUnit[cargoType][1]
        if unitType and not self.unitToStatic[unitType] then
            self.unitToStatic[unitType] = cargoType
        end
    end

    for _, side in ipairs({ coalition.side.RED, coalition.side.BLUE, coalition.side.NEUTRAL }) do
        for _, static in ipairs(coalition.getStaticObjects(side) or {}) do
            if static:isExist() and (self.staticToUnit[static:getTypeName()]
                or static:getTypeName() == self.options.fuelTankType) then
                self:trackStatic(static)
            end
        end
    end
    self.isRunning = true
    self:update()
end

--- stops script
function SlingCargo:stop()
    self.isRunning = false
    for groupId, menu in pairs(self.menus or {}) do
        missionCommands.removeItemForGroup(groupId, menu.path)
    end
    self.menus = {}
    self:log("stop")
end

--- converts tracked static to unit
---@param name string object name
function SlingCargo:convertStaticToUnit(name)
    local s = self.trackedStatics[name]
    local mapping = self.staticToUnit[s.type]
    if not mapping then return end
    local type = mapping[1]
    if type == nil then
        return self:respawnStatic(name)
    end
    self:log("convert " .. name .. " to unit " .. type)
    local groupData = {
        ["visible"] = false,
        ["taskSelected"] = false,
        ["route"] = {},
        ["tasks"] = {},
        ["hidden"] = false,
        ["units"] = {
            [1] = {
                ["name"] = name,
                ["type"] = type,
                ["skill"] = AI.Skill.EXCELLENT,
                ["x"] = s.x,
                ["y"] = s.y,
                ["alt"] = 0,
                ["speed"] = 0,
                ["alt_type"] = AI.Task.AltitudeType.RADIO,
                ["heading"] = s.heading
            },
        },
        ["name"] = name .. "-group",
        ["start_time"] = 0,
        ["task"] = "Ground Nothing",
    }
    coalition.addGroup(s.country, Group.Category.GROUND, groupData)
end

--- respawns a static at its last known position
---@param name string object name
function SlingCargo:respawnStatic(name)
    local s = self.trackedStatics[name]
    --self:log("respawn static " .. name)
    local staticObj = {
        ["name"] = name,
        ["type"] = s.type,
        ["shape_name"] = self.staticToUnit[s.type][2] or s.type,
        ["category"] = self.staticToUnit[s.type][3] or "Cargos",
        ["heading"] = s.heading,
        ["x"] = s.x,
        ["y"] = s.y,
    }
    coalition.addStaticObject(s.country, staticObj)
end

--- recover a static that fell through terrain before or during transport
function SlingCargo:handleGlitchedCargo(name, data, static, agl)
    if not self.staticToUnit[data.type] then return false end
    if data.state == "init" and agl < self.options.glitchAgl then
        data.state = "dropped"
        static:destroy()
        self:respawnStatic(name)
        return true
    end
    if data.state == "transport" and agl < self.options.groundAgl then
        data.state = "dropped"
        static:destroy()
        self:convertStaticToUnit(name)
        return true
    end
    return false
end

--- explode an explosive cargo when it hits the ground at speed
function SlingCargo:handleFuelTankImpact(data, static, agl, verticalSpeed)
    if data.type ~= self.options.fuelTankType or data.state ~= "transport"
        or agl >= self.options.fuelImpactAgl
        or verticalSpeed >= self.options.fuelImpactVerticalSpeed then
        return false
    end
    data.state = "dropped"
    trigger.action.explosion(static:getPoint(), self.options.fuelExplosionPower)
    static:destroy()
    return true
end

--- update loop
function SlingCargo:update()
    if not self.isRunning or self.generation ~= SlingCargoGeneration then return end
    local timeDelta = self.options.timeDelta
    local msg = ""
    for name, data in pairs(self.trackedStatics) do
        local s = StaticObject.getByName(name)
        msg = msg .. string.format("\n%s: state=%s", name, data.state)
        -- unforeseen lost in nirvana
        if s == nil then
            local u = Unit.getByName(name)
            if u == nil then
                msg = msg .. " [LOST]"
                if data.state == "transport" then
                    --self:log(name .. " was lost")
                    data.state = "dropped"
                    self:convertStaticToUnit(name)
                end
            else
                --self:log(name .. " was found")
                msg = msg .. " [ALIVE] (" .. u:getTypeName() .. ")"
            end
        else
            local pos = s:getPosition()
            local heading = math.atan2(pos.x.z, pos.x.x)
            -- save last known position in case of loss
            data.x = pos.p.x
            data.y = pos.p.z
            data.heading = heading
            local deg = math.deg(heading)
            local agl = pos.p.y - land.getHeight({ x = pos.p.x, y = pos.p.z })
            local v_y = s:getVelocity().y
            msg = msg .. string.format(" AGL=%.1f, v_y=%.5f, hdg:%.2f (%s)", agl, v_y, deg, self.trackedStatics[name].type)
            -- transport state: needs to be in air first
            if data.state == "init" and agl > self.options.liftAgl and v_y > 0 then
                --self:log(name .. " is in transport")
                data.state = "transport"
            elseif self:handleFuelTankImpact(data, s, agl, v_y) then
                -- explosive cargo is removed by the impact handler
            elseif self:handleGlitchedCargo(name, data, s, agl) then
                -- terrain fall-through is handled separately from normal landing
            elseif data.state == "transport" and v_y == 0 then
                --self:log(name .. " was dropped")
                data.state = "dropped"
                s:destroy()
                self:convertStaticToUnit(name)
            end
        end
    end

    trigger.action.outText(msg, 1, true)

    local now = timer.getTime()
    if now >= self.nextMenuRefresh then
        self.nextMenuRefresh = now + self.options.menuRefreshSeconds
        self:refreshMenus()
    end
    timer.scheduleFunction(self.update, self, now + timeDelta)
end

SlingCargo:start()
