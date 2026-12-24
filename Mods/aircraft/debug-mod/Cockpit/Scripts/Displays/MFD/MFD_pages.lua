-- Page set of the three MFDs. Each MFD loads it through its page subset (MFD_left_pages.lua, MFD_center_pages.lua,
-- MFD_right_pages.lua), which sets MFD_PAGE_PARAM (its page parameter) and MFD_CLIP_LEVEL (its own clipping levels)
-- first. The pages are files in Pages/, in the order of MFD_page_list.lua (position = page number); each returns
-- function(page, mfd) with its number and the helpers of MFD_helpers.lua.
-- Coordinates: SetScale(FOV), x = -1 (left) to 1 (right).
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
SetScale(FOV)

local path = LockOn_Options.script_path .. "Displays/MFD/"
local mfd = dofile(path .. "MFD_helpers.lua")
local list = dofile(path .. "MFD_page_list.lua")
MFD_PAGE_COUNT = #list -- page number "n/count" on the text pages

-- Black backing behind every page.
local background = CreateElement "ceMeshPoly"
background.name = "mfd_background"
background.material = MakeMaterial(nil, { 0, 0, 0, 255 })
background.primitivetype = "triangles"
background.vertices = { { -1, 1 }, { -1, -1 }, { 1, -1 }, { 1, 1 } }
background.indices = default_box_indices
Add(background)

for page, name in ipairs(list) do
    dofile(path .. "Pages/" .. name .. ".lua")(page, mfd)
end
