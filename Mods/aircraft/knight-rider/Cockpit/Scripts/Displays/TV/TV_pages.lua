-- Subpages of both TVs. The page wrapper (TV_left_pages.lua, TV_right_pages.lua) sets TV_PAGE_PARAM, the parameter with the
-- number of the subpage that the TV shows (Systems/Center_Console.lua), and TV_ZOOM_PARAM (0 to 1, the zoom of a page
-- that zooms in). The pages are files in Pages/, in the order of TV_page_list.lua (position = page number); each
-- returns function(page, tv) with its number and the helpers of TV_helpers.lua.
-- Coordinates: SetScale(FOV), x = -1 (left) to 1 (right), y = -GetAspect() (bottom) to GetAspect() (top).
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
dofile(LockOn_Options.script_path .. "Displays/TV/TV_fonts.lua")
SetScale(FOV)

local path = LockOn_Options.script_path .. "Displays/TV/"
local tv = dofile(path .. "TV_helpers.lua")

-- Black screen behind every subpage
local background = CreateElement "ceMeshPoly"
background.name = "tv_background"
background.material = MakeMaterial(nil, { 0, 0, 0, 255 })
background.primitivetype = "triangles"
background.vertices = { { -1, tv.aspect }, { -1, -tv.aspect }, { 1, -tv.aspect }, { 1, tv.aspect } }
background.indices = default_box_indices
Add(background)

for page, name in ipairs(dofile(path .. "TV_page_list.lua")) do
    dofile(path .. "Pages/" .. name .. ".lua")(page, tv)
end

-- On top of every subpage: the checkerboard reveal (TV_REVEAL_PARAM, TV_REVEAL_MODE_PARAM; Center_Console.lua decides
-- which pages use it)
dofile(path .. "Reveal/overlay.lua")(tv)
