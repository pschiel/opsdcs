---@meta
------------------------------------------------------------------------------
--- Module: `require("terrain")`
------------------------------------------------------------------------------

---@class Terrain
Terrain = {}

--- Creates terrain object internals.
function Terrain.Create() end

--- Finds nearest point for route-network queries.
---@param x number
---@param y number
---@param range number
---@return number x
---@return number y
function Terrain.FindNearestPoint(x, y, range) end

--- Finds optimal route path between two points.
---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@return table
function Terrain.FindOptimalPath(x1, y1, x2, y2) end

--- Returns terrain height at point.
---@param x number
---@param y number
---@return number
function Terrain.GetHeight(x, y) end

--- Returns MGRS coordinate string for map point.
---@param x number
---@param y number
---@return string
function Terrain.GetMGRScoordinates(x, y) end

--- Returns season table.
---@return table
function Terrain.GetSeasons() end

--- Returns surface height and seabed depth at point.
---@param x number
---@param y number
---@return number surface_height
---@return number seabed_depth
function Terrain.GetSurfaceHeightWithSeabed(x, y) end

--- Returns a string surface classification for a map point. This is not a
--- string form of SSE land.getSurfaceType(): classifications can differ.
--- A current runway probe returned "land" here and RUNWAY in SSE.
---@param x number
---@param y number
---@return string
function Terrain.GetSurfaceType(x, y) end

--- Returns a value of the terrain config; also in the cockpit.
---@overload fun(type: "id"): string # theatre ID, as env.mission.theatre ("GermanyCW")
---@overload fun(type: "SummerTimeDelta"): number # hours the map's local time is ahead of UTC
---@param type string
---@return any
function Terrain.GetTerrainConfig(type) end

--- Initializes terrain runtime.
---@param terrain_config table
---@param reason any
---@param date any
function Terrain.Init(terrain_config, reason, date) end

--- Initializes terrain runtime (light path).
---@param terrain_config table
---@param reason any
---@param date any
function Terrain.InitLight(terrain_config, reason, date) end

--- Releases terrain runtime resources.
function Terrain.Release() end

--- Converts latitude/longitude to map meters.
---@param lat number
---@param lon number
---@return number x
---@return number y
function Terrain.convertLatLonToMeters(lat, lon) end

--- Converts MGRS to map meters.
---@param mgrs string
---@return number x
---@return number y
function Terrain.convertMGRStoMeters(mgrs) end

--- Converts map meters to latitude/longitude.
---@param x number
---@param y number
---@return number lat
---@return number lon
function Terrain.convertMetersToLatLon(x, y) end

--- Finds path on selected network type.
---@param type string # "roads"|"railroads"
---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@return table
function Terrain.findPathOnRoads(type, x1, y1, x2, y2) end

--- Returns terrain beacons table.
---@return table
function Terrain.getBeacons() end

--- Finds closest point on selected network type.
---@param type string # "roads"|"railroads"
---@param x number
---@param y number
---@return number x
---@return number y
function Terrain.getClosestPointOnRoads(type, x, y) end

--- Finds closest valid point for requested type.
---@param type string
---@param x number
---@param y number
---@return number x
---@return number y
function Terrain.getClosestValidPoint(type, x, y) end

--- Returns route cross parameter data.
function Terrain.getCrossParam() end

--- Returns object map position.
---@param o Object
---@return number x
---@return number y
function Terrain.getObjectPosition(o) end

--- Returns objects around map point.
---@param mapX number
---@param mapY number
---@return table
function Terrain.getObjectsAtMapPoint(mapX, mapY) end

--- Returns radio table for roadnet.
---@param roadnet string
---@return table
function Terrain.getRadio(roadnet) end

--- Returns runway heading for roadnet.
---@param roadnet string
---@return number
function Terrain.getRunwayHeading(roadnet) end

---@class terrainRunway
---@field course number
---@field edge1name string
---@field edge1x number
---@field edge1y number
---@field edge2name string
---@field edge2x number
---@field edge2y number

---@class terrainStandParams
---@field WIDTH? number
---@field LENGTH? number
---@field HEIGHT? number
---@field SHELTER? boolean
---@field FOR_HELICOPTERS? boolean
---@field FOR_AIRPLANES? boolean

---@class terrainStand
---@field name number|string
---@field x number
---@field y number
---@field crossroad_index number
---@field flag number
---@field params terrainStandParams Requested parameter values, keyed by parameter name.

--- Returns runway endpoints for an airdrome roadnet. Runway width and length
--- are not included; derive length from the endpoints if needed.
---@param roadnet string
---@return terrainRunway[]
function Terrain.getRunwayList(roadnet) end

--- Returns stands for an airdrome roadnet. Pass parameter names to populate
--- each stand's `params` table; verified names are WIDTH, LENGTH, HEIGHT,
--- SHELTER, FOR_HELICOPTERS, and FOR_AIRPLANES.
---@param roadnet string
---@param requestedParams? string[]
---@return terrainStand[]
function Terrain.getStandList(roadnet, requestedParams) end

--- Returns tech skin by date.
---@param day number
---@param month number
function Terrain.getTechSkinByDate(day, month) end

--- Returns min/max temperature by date.
---@param day number
---@param month number
---@return number min
---@return number max
function Terrain.getTempratureRangeByDate(day, month) end

--- Returns terrain shape data.
function Terrain.getTerrainShpare() end

--- Returns line-of-sight visibility between points.
---@param x1 number
---@param alt1 number
---@param y1 number
---@param x2 number
---@param alt2 number
---@param y2 number
---@return boolean
function Terrain.isVisible(x1, alt1, y1, x2, alt2, y2) end
