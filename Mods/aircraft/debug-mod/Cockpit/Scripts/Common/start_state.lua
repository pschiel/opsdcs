-- Mission start type from LockOn_Options.init_conditions.birth_place.
-- Hot: GROUND_HOT, AIR_HOT; every other value is a cold start (all systems off).
-- Usage: local start = dofile(LockOn_Options.script_path .. "Common/start_state.lua")
local birth_place = LockOn_Options.init_conditions and LockOn_Options.init_conditions.birth_place
return {
    birth_place = birth_place,
    hot = birth_place == "GROUND_HOT" or birth_place == "AIR_HOT",
    in_air = birth_place == "AIR_HOT",
}
