-- Right MFD: page parameter DEBUG_MOD_MFD_R_PAGE, stepped by front panel switch C_Switch_3 (Systems/Front_Panel.lua).
-- Exported when the monitor setup assigns RIGHT_MFCD.
dofile(LockOn_Options.script_path .. "Displays/MFD/MFD_init.lua")
update_screenspace_diplacement(1, false, 0)
try_find_assigned_viewport("RIGHT_MFCD")
page_subsets = { LockOn_Options.script_path .. "Displays/MFD/MFD_right_pages.lua" }
