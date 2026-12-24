-- TV screen: the channel pages, then the TV effects over all of them. TV_CHANNEL (device/TV.lua) selects the page;
-- the pages are files in Pages/, in the order of TV_page_list.lua (position = channel), each returns
-- function(channel, tv) with its channel and the helpers of TV_helpers.lua. Black while TV_POWER is off.
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
SetScale(FOV)

local path = LockOn_Options.script_path .. "Displays/TV/indicator/"
local tv = dofile(path .. "TV_helpers.lua")
local overlay = tv.new_screen()

-- Black background behind every channel.
overlay:quad({ 0, 0, 0, 255 }, -1, -tv.aspect, 1, tv.aspect)

-- Channel pages. Browser and discord share one capture element: load each file once.
local PAGE_FILES = { browser = "capture", discord = "capture" }
local loaded = {}
for channel, name in ipairs(dofile(path .. "TV_page_list.lua")) do
    local file = PAGE_FILES[name] or name
    if not loaded[file] then
        loaded[file] = true
        dofile(path .. "Pages/" .. file .. ".lua")(channel, tv)
    end
end

-- Effects over every channel: static (channel 0, and 8/9 until a window frame is live), then the old-TV overlay
-- (flicker, rolling band, vignette; scanlines only on the Atari page) and the power-off mask.
dofile(path .. "Pages/static.lua")(tv)
overlay:crt("TV_FLICKER", "TV_ROLL", { scanlines = false })
overlay:power_off_mask("TV_POWER")
