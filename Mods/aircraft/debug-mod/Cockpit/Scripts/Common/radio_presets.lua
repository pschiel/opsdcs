-- Radio presets: presets.get(name) -> list of { frequency Hz, modulation (0 AM, 1 FM), label }.
-- Preset 1 is the start frequency (Radio/UHF_Radio.lua, Radio/VHF_Radio.lua);
-- Systems/Front_Panel.lua selects presets with the detent knobs (one position per preset).
-- UHF1, UHF2, VHF AM, VHF FM are Mission Editor radios 1-4 (debug-mod.lua panelRadio, same defaults):
-- the mission's channel frequencies replace the defaults below; the label stays when the
-- frequency matches the default, else "MISSION".
--   local presets = dofile(LockOn_Options.script_path .. "Common/radio_presets.lua")
-- Caucasus ATC (UHF / VHF AM / VHF 30-88 MHz, Mods/terrains/Caucasus/Radio.lua): Kobuleti 262 /
-- 133 / 40.8, Batumi 260 / 131 / 40.4, Kutaisi 263 / 134 / 41.0, Senaki 261 / 132 / 40.6.
local AM, FM = 0, 1
local defaults = {
    UHF1 = {
        { 262E6, AM, "KOBULETI ATC" },
        { 260E6, AM, "BATUMI ATC" },
        { 251E6, AM, "TANKER" },
        { 263E6, AM, "KUTAISI ATC" },
        { 243E6, AM, "GUARD" },
    },
    UHF2 = {
        { 251E6, AM, "TANKER" },
        { 262E6, AM, "KOBULETI ATC" },
        { 260E6, AM, "BATUMI ATC" },
        { 263E6, AM, "KUTAISI ATC" },
        { 243E6, AM, "GUARD" },
    },
    ["UHF G"] = { -- fixed frequency, no preset knob
        { 243E6, AM, "GUARD" },
    },
    ["VHF AM"] = {
        { 133E6, AM, "KOBULETI ATC" },
        { 131E6, AM, "BATUMI ATC" },
        { 134E6, AM, "KUTAISI ATC" },
        { 132E6, AM, "SENAKI ATC" },
        { 121.5E6, AM, "GUARD" },
    },
    -- Airfield frequencies are AM in Mods/terrains/Caucasus/Radio.lua (VHF_LOW); 5 is FM.
    ["VHF FM"] = {
        { 40.8E6, AM, "KOBULETI ATC" },
        { 40.4E6, AM, "BATUMI ATC" },
        { 41E6, AM, "KUTAISI ATC" },
        { 40.6E6, AM, "SENAKI ATC" },
        { 40.8E6, FM, "KOBULETI FM" },
    },
}
-- Index in mission unit data "Radio" (panelRadio order); UHF G has no Mission Editor presets.
local mission_radio = { UHF1 = 1, UHF2 = 2, ["VHF AM"] = 3, ["VHF FM"] = 4 }

-- Mission unit data "Radio"[i] = { channels = { MHz, ... }, modulations = { 0/1, ... } }.
local function mission_channels(index)
    if not index or not get_aircraft_mission_data then return nil end
    local ok, radio = pcall(get_aircraft_mission_data, "Radio")
    local entry = ok and type(radio) == "table" and radio[index]
    return type(entry) == "table" and entry or nil
end

local presets = {}

function presets.get(name)
    local list = {}
    local mission = mission_channels(mission_radio[name])
    for i, preset in ipairs(defaults[name]) do
        local frequency, modulation, label = preset[1], preset[2], preset[3]
        if mission and type(mission.channels) == "table" then
            local mhz = tonumber(mission.channels[i])
            if mhz and math.abs(mhz * 1E6 - frequency) > 1 then
                frequency, label = mhz * 1E6, "MISSION"
            end
        end
        if mission and type(mission.modulations) == "table" then
            local mod = tonumber(mission.modulations[i])
            if mod == AM then
                modulation = AM
            elseif mod == FM then
                modulation = FM
            end
        end
        list[i] = { frequency, modulation, label }
    end
    return list
end

return presets
