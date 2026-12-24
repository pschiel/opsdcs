-- Center MFD: page parameter DEBUG_MOD_MFD_C_PAGE, stepped by front panel switch C_Switch_2 (Systems/Front_Panel.lua).
-- Exported when the monitor setup assigns CENTER_MFCD.
dofile(LockOn_Options.script_path .. "Displays/MFD/MFD_init.lua")
update_screenspace_diplacement(1, false, 0)
try_find_assigned_viewport("CENTER_MFCD")
page_subsets = { LockOn_Options.script_path .. "Displays/MFD/MFD_center_pages.lua" }
