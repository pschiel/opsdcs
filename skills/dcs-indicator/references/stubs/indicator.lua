---@meta
---------------------------------------------------------------------------
--- Environment: cockpit indicator
--- Used by: indicator init/page scripts
---
--- Shared cockpit functions: `../dcs-device/references/stubs/device.lua`,
--- section "Functions available in device and indicator env", and dbg_print.
---
--- Globals/modules: coroutine, io, lfs, log, LockOn_Options, math, os, require
--- Missing globals: net
---------------------------------------------------------------------------

------------------------------------------------------------------------------
--- Indicator page functions
------------------------------------------------------------------------------

--- Adds an element
---@param element Element
function Add(element) end

--- Copies an element
---@param element Element
---@return Element
function Copy(element) end

--- Creates an element
---@param type ElementType element type
---@return Element
function CreateElement(type) end

--- Returns aspect (height/width)
---@return number
function GetAspect() end

--- Returns assigned viewport
---@return number ULX
---@return number ULY
---@return number SZX
---@return number SZY
function GetAssignedViewport() end

--- Returns half the height
---@return number
function GetHalfHeight() end

--- Returns half the width
---@return number
function GetHalfWidth() end

--- Returns the zero-based render-target number N.
--- The Lua material is render_target_(N + 1); the cockpit texture is mfdN.
--- The device_init.lua geometry target number is one-based.
---@return number
function GetRenderTarget() end

--- Returns the page scale; with SetScale(FOV) the indicator half-width in metres
---@return number
function GetScale() end

--- Returns device
---@return avDevice
function GetSelf() end

--- Sets the page scale returned by GetScale(); affects non-screenspace FOV
--- geometry but not the pixel size of SCREENSPACE_TRUE overlay elements.
---@param scale number default 1.0
function SetCustomScale(scale) end

--- Sets scale
---@param scale number FOV, MILLYRADIANS, METERS (see element_defs)
function SetScale(scale) end

--- Returns a guid string
---@return string
function create_guid_string() end

------------------------------------------------------------------------------
--- Font descriptions for MakeFont
------------------------------------------------------------------------------

---@class DXUnicodeFontDescription
---@field used_DXUnicodeFontData string

---@class TTFFontDescription
---@field class 'ceUITTF'
---@field ttf string
---@field size number

---@class TextureFontDescription
---@field texture string
---@field size number[] Atlas rows and columns.
---@field resolution number[] Texture width and height in pixels.
---@field default number[] Default glyph width and height in pixels.
---@field chars number[][] Atlas cells as character code, width, and height.

------------------------------------------------------------------------------
--- Elements
------------------------------------------------------------------------------

---@class Element
---@field name string element name
---@field parent_element string parent element name
---@field element_params string[] list of shared element parameters
---@field material string material name: a predefined name (e.g. "INDICATION_COMMON_BLACK") or the return of MakeMaterial()/MakeFont()
---@field init_pos number[] initial position {x, y} or {x, y, z}
---@field init_rot number[] initial rotation in degrees, e.g. {180, 0, 0}
---@field h_clip_relation h_clip_relations per-pixel test or change of the level; unset: levels are ignored
---@field level integer clipping level used by h_clip_relation; pixels without a mask have level 0
---@field collimated boolean if true, element is collimated (infinite focus)
---@field isvisible boolean false: not visible, still writes its clipping level
---@field z_enabled boolean depth test against cockpit geometry; stock: true on some glass and display masks
---@field use_mipfilter boolean mipmap filtering; stock: mostly true for text and textures
---@field additive_alpha boolean if true, final.rgb = src.rgb*alpha + dst.rgb, if false, final.rgb = src.rgb*alpha + dst.rgb*(1-alpha)
---@field change_opacity boolean stock: false on glass and field-of-view masks; likely excludes the element from brightness/opacity changes
---@field isdraw boolean false: not drawn, writes no clipping level; a visibility controller overrides it
---@field primitivetype PrimitiveType "triangles" or "lines"
---@field vertices number[][] list of {x, y} vertices
---@field indices number[] list of vertex indices (3 per triangle, 1 per point on line)
---@field width number line width
---@field UseBackground boolean draws BackgroundMaterial behind the text
---@field BackgroundMaterial string background material name
---@field controllers ElementController[] ordered controller calls
---@field screenspace ScreenType SCREENSPACE_TRUE draws a 2D overlay sized by its vertices; see render_purpose SCREENSPACE_*
---@field alignment ElementAlignment string alignment "LeftTop", "CenterTop", "RightTop", "LeftCenter", "CenterCenter", "RightCenter", "LeftBottom", "CenterBottom", "RightBottom"
---@field value string static text (string elements)
---@field stringdefs number[] {glyph height, glyph width, horizontal_spacing, vertical_spacing}; with SetScale(FOV) in metres (page units * GetScale()), not for SCREENSPACE_TRUE
---@field formats string[] format strings, selected by the zero-based format_index of text controllers, e.g. {"%s", "%03.0f"}
---@field tex_params table center x, center y, scale x, scale y
---@field blend_mode blend_mode blend mode 0-5, incorporates both isvisible field and additive alpha, see Scripts\Aircrafts\_Common\Cockpit\elements_defs.lua
---@field geometry_hosts string[] names of the elements the box encloses (ceBoundingMeshBox, ceBoundingTexBox)
---@field tex_coords table texture coordinates
---@field state_tex_coords number[][][] UV sets for states 1..n of change_texture_state_using_parameter; state 0 = tex_coords
---@field thickness number line thickness (ceSMultiLine, ceSCircle, ceSimpleLineObject)
---@field fuzziness number line edge fuzziness (ceSMultiLine, ceSCircle, ceSimpleLineObject)
---@field draw_as_wire boolean (ceSMultiLine, ceSCircle, ceSVarLenLine)
---@field points_set table point sets (ceSMultiLine)
---@field offset number (ceSimpleLineObject)
---@field scale number (ceSMultiLine, ceStringSLine, ceStringPoly)
---@field radius number[] {radius, radius} (ceSCircle, ceCircle)
---@field arc number[] {start, end} in radians, e.g. {0, math.pi * 2} (ceSCircle, ceCircle)
---@field dashed boolean (ceSCircle, ceCircle)
---@field segment number dash segment angle in radians (ceSCircle, ceCircle)
---@field gap number dash gap angle in radians (ceSCircle, ceCircle)
---@field segment_detail integer (ceSCircle, ceCircle)
---@field length number (ceHWLine, ceSVarLenLine)
---@field maxlength number (ceHWLine)
---@field use_sigle_line boolean ED spelling (ceHWLine)
---@field maskvertices number[][] {x, y} mask vertices (ceHWLine, ceHWSector)
---@field vertices1 number[][] (ceHWSector)
---@field vertices2 number[][] (ceHWSector)
---@field tex_params1 number[] (ceHWSector)
---@field tex_params2 number[] (ceHWSector)
---@field angle number radians (ceHWSector)
---@field minangle number radians (ceHWSector)
---@field maxangle number radians (ceHWSector)
---@field input_space_SRGB boolean (ceTexPoly)
---@field worldspace boolean (ceMeshPoly, ceTexPoly)
---@field hint_name string clickable hint name (ceHint)
---@field UseOutline boolean (ceStringSLineOutlined)
---@field OutlineMaterial string material name (ceStringSLineOutlined)
---@field elements string[] names of the clipped elements (ce_s_ClippableRegion)

---@alias ElementType
---| "ceBoundingMeshBox"
---| "ceBoundingTexBox"
---| "ceCircle"
---| "ceHWLine"
---| "ceHWSector"
---| "ceHint"
---| "ceMeshPoly"
---| "ceSCircle"
---| "ceSMultiLine"
---| "ceSVarLenLine"
---| "ceSimple"
---| "ceSimpleLineObject"
---| "ceStringPoly"
---| "ceStringSLine"
---| "ceStringSLineOutlined"
---| "ceStateTexPoly"
---| "ce_s_ClippableRegion"
---| "ceTMultiLine"
---| "ceTexPoly"

---@alias ElementAlignment
---| "LeftTop"
---| "CenterTop"
---| "RightTop"
---| "LeftCenter"
---| "CenterCenter"
---| "RightCenter"
---| "LeftBottom"
---| "CenterBottom"
---| "RightBottom"

---@alias PrimitiveType
---| "triangles"
---| "lines"

-- Parameter indexes are zero-based positions in element_params; format indexes are
-- zero-based positions in formats. Specialized indicators may add controller names.
---@alias ElementControllerType
---| "text_using_parameter" # {"text_using_parameter", param_index, format_index?}: format parameter as text
---| "move_left_right_using_parameter" # {"move_left_right_using_parameter", param_index, gain?, mode?}: mode=0/omitted sets X offset = value * gain; mode>0 continues at gain * dvalue/dtime from the last two writes.
---| "move_up_down_using_parameter" # {"move_up_down_using_parameter", param_index, gain?, mode?}: mode=0/omitted sets Y offset = value * gain; mode>0 continues at gain * dvalue/dtime from the last two writes.
---| "rotate_using_parameter" # {"rotate_using_parameter", param_index, gain?, mode?}: mode=0/omitted uses value * gain as the angle (rad); mode>0 continues at gain * dvalue/dtime (rad/s) from the last two writes.
---| "opacity_using_parameter" # {"opacity_using_parameter", param_index}: opacity from parameter
---| "parameter_in_range" # {"parameter_in_range", param_index, lower, upper?}: with upper, visible when lower < value < upper; without upper, visible when |value - lower| < 1e-7.
---| "compare_parameters" # {"compare_parameters", first_param_index, second_param_index, comparison_code?, show_on_match?}: code -1 less, 0/omitted equal, 1 greater; show_on_match=0 shows nonmatches, omitted/>0 shows matches.
---| "parameter_compare_with_number" # {"parameter_compare_with_number", param_index, number, comparison_code?, show_on_match?}: code -1 less, 0/omitted equal, 1 greater; show_on_match=0 shows nonmatches, omitted/>0 shows matches.
---| "change_color_when_parameter_equal_to_number" # {"change_color_when_parameter_equal_to_number", param_index, number, red, green, blue}: RGB 0..1
---| "line_object_set_point_using_parameters" # {"line_object_set_point_using_parameters", point_index, x_param_index, y_param_index, x_gain, y_gain}: offsets from base vertex
---| "change_texture_state_using_parameter" # {"change_texture_state_using_parameter", param_index, scale?, offset?}: scale defaults to 1, offset to 0; nonnegative state = (round(value * scale) + offset) modulo state count; state 0 uses tex_coords, later states use state_tex_coords.
---| "draw_argument_in_range" # {"draw_argument_in_range", cockpit_arg, lower, upper}: visible when lower < cockpit argument < upper
---| "render_purpose" # {"render_purpose", purpose, ...}: visible in any listed render_purpose pass
---| "screenspace_position" # {"screenspace_position", purpose, local_x, local_y}: displace only in the matching render_purpose pass
---| "set_origin_to_cockpit_shape" # {"set_origin_to_cockpit_shape"}: align origin with cockpit geometry
---| "show" # {"show"}: used by specialized indicators; not in the common ccIndicator map
---| "fov_control" # {"fov_control", mode}: effect unknown
---| "increase_render_target_counter" # {"increase_render_target_counter"}: counts draws using this indicator's own render_target_K material; not needed to bake a page
---| "to_render_target" # {"to_render_target", 0|1}: kneeboard-only; shows the element only outside (0) or inside (1) the kneeboard's target pass
---| "txt_UTF8_substr" # {"txt_UTF8_substr", start, count}: zero-based UTF-8 character substring of a ceStringPoly runtime text buffer; use after a text-producing controller.

---Hardware clipping relation of an element's `level` to the stencil level (elements_defs.lua).
---@enum h_clip_relations
h_clip_relations = {
    NULL = 0,              -- no clipping
    COMPARE = 1,           -- draw a pixel only where the existing level equals the element level
    REWRITE_LEVEL = 2,     -- draw; set the level to the element level at all its pixels
    INCREASE_LEVEL = 3,    -- draw; existing level + 1 at all its pixels
    INCREASE_IF_LEVEL = 4, -- only where the existing level equals the element level: draw, level + 1
    DECREASE_LEVEL = 5,    -- draw; existing level - 1 at all its pixels
    DECREASE_IF_LEVEL = 6, -- only where the existing level equals the element level: draw, level - 1
}

---Element `blend_mode`; combines isvisible and additive_alpha (elements_defs.lua).
---@enum blend_mode
blend_mode = {
    IBM_NO_WRITECOLOR = 0,                   -- rendered only to the stencil buffer
    IBM_REGULAR = 1,                         -- write mask RGBA
    IBM_REGULAR_ADDITIVE_ALPHA = 2,          -- write mask RGBA, additive alpha (HUD)
    IBM_REGULAR_RGB_ONLY = 3,                -- write mask RGB, no alpha
    IBM_REGULAR_RGB_ONLY_ADDITIVE_ALPHA = 4, -- write mask RGB, additive alpha (HUD)
    IBM_ONLY_ALPHA = 5,                      -- write mask alpha only
}

---@class ElementController
---@field [1] ElementControllerType controller name
---@field [2] number? first argument; see corresponding controller signature
---@field [3] number? second argument
---@field [4] number? third argument
---@field [5] number? fourth argument
---@field [6] number? fifth argument

-- Indicator classes
-- ccAIHelperBase
-- ccCargoIndicatorBase
-- ccChart
-- ccControlsIndicatorBase
-- ccCrewIndicatorBase
-- ccEkranIndicator
-- ccGC_AimHelper
-- ccGC_Info
-- ccGC_MainHelper
-- ccGC_SightCorrector
-- ccGC_Target
-- ccGenericGC
-- ccIndicator
-- ccK14GunSight
-- ccKneeboard
-- ccMainPanel
-- ccPadlock
-- ccUV_26

------------------------------------------------------------------------------
--- Indicator init globals
--- Load dofile(LockOn_Options.common_script_path.."devices_defs.lua") for
--- indicator_types/render_purpose and "elements_defs.lua" for ScreenType.
--- Working init: $OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/Displays/MFD/MFD_init.lua
------------------------------------------------------------------------------

---Indicator projection type (devices_defs.lua).
---@enum indicator_types
indicator_types = {
    COMMON = 0,     -- ordinary page/MFD on cockpit geometry or a dedicated viewport
    COLLIMATOR = 1, -- collimated HUD/sight; SetScale(MILLYRADIANS), elements collimated = true
    HELMET = 2,     -- positioned by the current view transform
}

---Render passes for `purposes`; the indicator draws in every listed pass (devices_defs.lua).
---Values 4..9 are described by their stock users only.
---@enum render_purpose
render_purpose = {
    GENERAL = 0,                          -- page on its cockpit geometry in cockpit view (Debug Mod displays)
    HUD_ONLY_VIEW = 1,                    -- HUD-only view, cockpit hidden
    SCREENSPACE_INSIDE_COCKPIT = 2,       -- screenspace overlay in cockpit view (spacex telemetry, TF-51D ControlsIndicator)
    SCREENSPACE_OUTSIDE_COCKPIT = 3,      -- screenspace overlay in external views (spacex telemetry)
    GROUND_UNIT_OPERATOR = 4,             -- stock: Combined Arms sights (Mods/tech/CombinedArms/Cockpit)
    GROUND_UNIT_OPERATOR_SCREENSPACE = 5, -- stock: Combined Arms sight overlays
    AUXILLARY_SIGHT = 6,                  -- stock: Mi-24P 9K113_CAM and HelperAI wheel, VR branch
    AUXILLARY_SIGHT_SCREENSPACE = 7,      -- stock: same, non-VR branch
    GENERAL_AFTER_POSTEFFECTS = 8,        -- stock: A-10C II Scorpion HMCS, F-14 JesterAI, AH-64D PrestonAI VR
    HUD_ONLY_VIEW_AFTER_POSTEFFECTS = 9,  -- stock: same modules, HUD-only counterpart
    BAKE = 100,                           -- no direct draw; a native producer renders the page into render_target
}

---Element `screenspace` mode (elements_defs.lua).
---@enum ScreenType
ScreenType = {
    SCREENSPACE_FALSE = 0,  -- geometry in indicator/FOV space
    SCREENSPACE_TRUE = 1,   -- 2D overlay sized by its vertices; draw with a SCREENSPACE_* purpose
    SCREENSPACE_VOLUME = 2,
}

---@type indicator_types
indicator_type = nil

---COLLIMATOR: reference vector for angular size and collimation; stock mostly {0.6, 0, 0}.
---@type number[]|nil
collimator_default_distance_factor = nil

---Render passes this indicator draws in. try_find_assigned_viewport() replaces it with
---{GENERAL, HUD_ONLY_VIEW, SCREENSPACE_OUTSIDE_COCKPIT, SCREENSPACE_INSIDE_COCKPIT}.
---@type render_purpose[]
purposes = nil

---@class IndicatorInitGeometry
---@field Width? number Full indicator width; takes precedence over HalfWidth.
---@field Height? number Full indicator height; takes precedence over HalfHeight.
---@field HalfWidth? number Half-width used when Width is absent.
---@field HalfHeight? number Half-height used when Height is absent.

---@type IndicatorInitGeometry|nil
geometry = nil

---No observed effect in cockpit or HUD-only overlays; likely legacy. Runtime default unknown.
---@type number|nil
screenspace_scale = nil

---page_subsets[subset_id] = page Lua path.
---@type table<integer, string>
page_subsets = nil

---pages[page_id] = subset IDs in draw order (shared backgrounds/overlays first).
---@type table<integer, integer[]>
pages = nil

---Page shown at init.
---@type integer
init_pageID = nil

---pages_by_mode[master][L2][L3][L4] = page_id; read by devices_defs.lua get_page_by_mode_global(),
---which falls back to [master][0][0][0], then the default page. clear_mode_table() builds the nesting.
---@type table
pages_by_mode = nil

---Effect unknown; stock: mostly false.
---@type boolean
use_parser = nil
---Material and font names that follow the display's brightness.
---@type string[]
brightness_sensitive_materials = nil
---Material and font names that follow the display's opacity.
---@type string[]
opacity_sensitive_materials = nil
---Material and font names that follow the display's color.
---@type string[]
color_sensitive_materials = nil
---@type boolean
is_colored = nil
---RGB 0..1, e.g. {0, 0.5, 0}.
---@type number[]
day_color = nil
---RGB 0..1, e.g. {0, 1.0, 0}.
---@type number[]
night_color = nil

---Stroke lines (ceSMultiLine, ceSCircle, ceSVarLenLine): element thickness/fuzziness can change at runtime.
---@type boolean|nil
shaderLineParamsUpdatable = nil
---Default stroke thickness; stock 0.8.
---@type number|nil
shaderLineDefaultThickness = nil
---Default stroke edge fuzziness; stock 0.5.
---@type number|nil
shaderLineDefaultFuzziness = nil
---Draw strokes as wireframe (debugging).
---@type boolean|nil
shaderLineDrawAsWire = nil
---Effect unknown; stock: both true and false.
---@type boolean|nil
shaderLineUseSpecularPass = nil

---Texture bound as the second layer of this indicator's render_target_K material, e.g. "interleave.dds".
---@type string|nil
used_render_mask = nil

---Effect unknown; stock: false.
---@type boolean
always_show_ground = nil

---Optional zero-based render-target id N (same target as device_init.lua geometry [3] = N + 1).
---Native producer classes (camera, moving map, kneeboard, bake indicators) fill it; a plain
---ccIndicator page leaves it empty. Material `render_target_(N + 1)` samples it for camera/map
---producers; a baked Lua page is consumed through runtime texture `mfdN`.
---This is a rendered drawable source, not a raw pixel-upload interface.
---@type integer|nil
render_target = nil

---Keep an active indicator render target updating outside its own cockpit,
---including external and other-aircraft views.
---@type boolean
render_target_always = false

---Dedicated monitor viewport {x, y, width, height}; set by ViewportHandling.lua
---set_full_viewport_coverage() (via try_find_assigned_viewport()) or, as a default, by update_screenspace_diplacement().
---@type number[]|nil
dedicated_viewport = nil

---Set to the same rectangle as dedicated_viewport by set_full_viewport_coverage(); with y = 0 by
---update_screenspace_diplacement().
---@type number[]|nil
dedicated_viewport_arcade = nil

---Circle helper: draws circles and arcs, with optional thickness.
---Load dofile(LockOn_Options.common_script_path.."elements_defs.lua").
---@param obj Element element object; the function sets its vertices and indices
---@param radius_outer number outer radius of the circle
---@param radius_inner number|nil inner radius (nil or 0 for a solid circle)
---@param arc number|nil arc angle in degrees, defaults to 360
---@param sides number|nil number of sides, defaults to 32
function set_circle(obj, radius_outer, radius_inner, arc, sides) end
