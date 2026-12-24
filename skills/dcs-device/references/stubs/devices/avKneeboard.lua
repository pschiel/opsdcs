---@meta

--- Built-in kneeboard device without own methods; configured by the stock scripts in
--- `common_script_path .. "KNEEBOARD/"`, whose globals follow.
---@class avKneeboard: avDevice
avKneeboard = {}

---@class avKneeboardChartDefault
---@field scale number
---@field chart integer

---@class avKneeboardMapPage
---@field scale number
---@field chart integer
---@field x number|nil
---@field z number|nil
---@field rotation number|nil
---@field dont_use_in_waypoint_check boolean|nil

---@type number|nil
terrainVersion = nil

---@type string|nil
theatre = nil

---@type boolean|nil
use_lat_lon = nil

---@type number|nil
lat_lon_aspect = nil

---@type number|nil
meters_per_lon_degree = nil

---@type avKneeboardChartDefault[]|nil
chart_defaults = nil

---@type number|nil
default_scale = nil

---@type integer|nil
default_chart = nil

---@type avKneeboardMapPage[]|nil
map_pages = nil

---@type integer|nil
number_of_additional_pages = nil

---@type string|nil
note_generate_template = nil

---@param nm number
---@return number
function NM(nm) end

---@param index integer
---@param x number|nil
---@param z number|nil
---@return avKneeboardMapPage
function default_map(index, x, z) end

---@param map avKneeboardMapPage
---@param threshold number
---@param x number
---@param z number
---@return boolean
function test_contain(map, threshold, x, z) end

---@param x number
---@param z number
---@param course number
function on_waypoint_adding(x, z, course) end

function generate_maps() end

--- Indicator class paired with `avKneeboard` by the common declaration script.
---@class ccKneeboard: ccIndicator
ccKneeboard = {}

---@param self ccKneeboard
---@param page_subset_id integer
---@param script_path string
function ccKneeboard.Add_Map_Page(self, page_subset_id, script_path) end

-- Normal integration: no own creator; dofile the stock declaration in device_init.lua after
-- the indicators. It adds creators[devices.KNEEBOARD] (ID 100 without KNEEBOARD in devices.lua) and
-- appends ccKneeboard. Its render target is the `mfd3` livery texture: a cockpit livery
-- entry {"<material>", 0, "mfd3", true} shows the kneeboard on a 3D cockpit page.
-- dofile(LockOn_Options.common_script_path ..
--     "KNEEBOARD/declare_kneeboard_device.lua")
--
-- The declaration supports these integration globals:
-- is_left, disable_kneeboard_render_target, and kneeboard_implementation.
