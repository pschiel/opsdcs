-- opsdcs-crew: checklist page for the stock kneeboard. Draws the OPSDCS_CREW_* cockpit parameters that
-- opsdcs-crew-mission.lua writes when the option output is "kneeboard" or "both".
-- Install: copy into Saved Games/DCS/Kneeboard/<type>/ (type name, e.g. CH-47Fbl1), or into
-- Saved Games/DCS/Kneeboard/ to add the page to every aircraft. DCS scans these folders at mission start.
-- The file name 1.lua makes it the default page: the stock kneeboard opens on the page whose file is "1.lua".
--
-- Parameters (written from the Export environment):
--   OPSDCS_CREW_TITLE, OPSDCS_CREW_FOOTER    text
--   OPSDCS_CREW_LINE_<n>                     text of line n (1..MAX_LINES)
--   OPSDCS_CREW_LINE_<n>_STATE               0 = empty, 1 = open, 2 = done, 3 = next (first open item)
dofile(LockOn_Options.common_script_path .. "KNEEBOARD/indicator/definitions.lua")
SetScale(FOV)

local MAX_LINES = 30 -- same as OpsdcsCrew.kneeboardLines in opsdcs-crew-mission.lua
local STATE_OPEN, STATE_DONE, STATE_NEXT = 1, 2, 3

local aspect = GetAspect()
local scale = GetScale()
local margin = 0.08
local baseStep = (2 * aspect - 2 * margin) / (MAX_LINES + 4) -- title, separator, lines, gap, footer
local left = -1 + 2 * margin
local top = aspect - margin - 2 * baseStep -- below the clip of the kneeboard clipboard
local step = 0.8 * baseStep
local glyph = 0.6 * step
local textLeft = left + 1.8 * glyph

local BLACK = { 0, 0, 0, 255 }
local BLUE = { 20, 40, 110, 255 } -- dark blue: active item, footer
local fonts = {
    title = MakeFont({ class = "ceUITTF", ttf = "PTM75F.ttf", size = 24 }, BLACK),
    footer = MakeFont({ class = "ceUITTF", ttf = "PTM75F.ttf", size = 20 }, BLUE),
    [STATE_OPEN] = MakeFont({ class = "ceUITTF", ttf = "PTM55F.ttf", size = 20 }, BLACK),
    [STATE_DONE] = MakeFont({ class = "ceUITTF", ttf = "PTM55F.ttf", size = 20 }, BLACK),
    [STATE_NEXT] = MakeFont({ class = "ceUITTF", ttf = "PTM75F.ttf", size = 20 }, BLUE),
}
local marks = { [STATE_OPEN] = "☐", [STATE_DONE] = "☑", [STATE_NEXT] = "☐" } -- UTF-8; this file must stay UTF-8

-- "%s" with a number crashes DCS, and a parameter that was never set is the number 0.
-- Give text parameters a string before the first draw; keep values the mission script already wrote.
local function textParam(name)
    local handle = get_param_handle(name)
    if type(handle:get()) ~= "string" then handle:set(" ") end
    return name
end

local count = 0
local function text(x, y, height, font, value, params, controllers)
    count = count + 1
    local element = CreateElement "ceStringPoly"
    element.name = "opsdcs_crew_text_" .. count
    element.value = value
    element.material = font
    element.stringdefs = { height * scale, 0.75 * height * scale, 0, 0 }
    element.alignment = "LeftCenter"
    element.init_pos = { x, y, 0 }
    element.use_mipfilter = true
    element.h_clip_relation = h_clip_relations.COMPARE
    element.level = DEFAULT_LEVEL
    if params then
        element.formats = { "%s" }
        element.element_params = params
        element.controllers = controllers
    end
    Add(element)
end

local function inState(paramIndex, state)
    return { "parameter_in_range", paramIndex, state - 0.5, state + 0.5 }
end

-- title and separator
text(left, top - 0.5 * step, 1.2 * glyph, fonts.title, "", { textParam("OPSDCS_CREW_TITLE") },
    { { "text_using_parameter", 0, 0 } })

local separator = CreateElement "ceMeshPoly"
separator.name = "opsdcs_crew_separator"
separator.primitivetype = "triangles"
separator.material = MakeMaterial(nil, BLACK)
local y0, y1 = top - 1.4 * step, top - 1.4 * step - 0.005
separator.vertices = { { left, y0 }, { 1 - margin, y0 }, { 1 - margin, y1 }, { left, y1 } }
separator.indices = { 0, 1, 2, 0, 2, 3 }
separator.h_clip_relation = h_clip_relations.COMPARE
separator.level = DEFAULT_LEVEL
Add(separator)

-- lines: per state one checkbox mark and one text element, shown by the line's state parameter
for n = 1, MAX_LINES do
    local y = top - (n + 1.5) * step
    local params = { textParam("OPSDCS_CREW_LINE_" .. n), "OPSDCS_CREW_LINE_" .. n .. "_STATE" }
    for _, state in ipairs({ STATE_OPEN, STATE_DONE, STATE_NEXT }) do
        text(left, y, glyph, fonts[state], marks[state], params, { inState(1, state) })
        text(textLeft, y, glyph, fonts[state], "", params, { inState(1, state), { "text_using_parameter", 0, 0 } })
    end
end

-- footer, e.g. "Press SPACEBAR to continue"
text(left, -aspect + margin + 0.5 * step, glyph, fonts.footer, "", { textParam("OPSDCS_CREW_FOOTER") },
    { { "text_using_parameter", 0, 0 } })
