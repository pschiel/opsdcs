-- Left MFD: page parameter DEBUG_MOD_MFD_L_PAGE, stepped by front panel switch C_Switch_1 (Systems/Front_Panel.lua).
-- Exported when the monitor setup assigns LEFT_MFCD.
dofile(LockOn_Options.script_path .. "Displays/MFD/MFD_init.lua")
update_screenspace_diplacement(1, true, 0)
try_find_assigned_viewport("LEFT_MFCD")
page_subsets = { LockOn_Options.script_path .. "Displays/MFD/MFD_left_pages.lua" }
